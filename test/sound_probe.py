"""Run after the Godot import. Render the in-game controls at 48 kHz, no device."""
from pathlib import Path
import json
import os
import subprocess
import tempfile
import wave
import numpy as np

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'licht'/'klang'
ASSETS=ROOT/'game'/'assets'/'audio'
GODOT=ROOT/'tools'/'godot48'/'Godot_v4.8-stable_win64_console.exe'
RATE=48000
BLOCK=RATE//60
CYL=[10,8,4,6,8,6]

def controls():
    profile=OUT/'profil'
    profile.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory(dir=profile) as tmp:
        result=subprocess.run([GODOT,'--headless','--path','game','--script','../test/sound.gd','--','--probe'],
            cwd=ROOT,env=dict(os.environ,APPDATA=tmp,LOCALAPPDATA=tmp),stdout=subprocess.PIPE,
            encoding='utf8',timeout=120)
        print(result.stdout.strip())
        result.check_returncode()
        assert result.stdout.rstrip().endswith('FAILURES []')
        with (Path(tmp)/'Rotkamm'/'controls.jsonl').open() as f:
            layout=json.loads(next(f))
            traces=[([json.loads(next(f)) for i in range(1140)],json.loads(next(f))) for j in range(6)]
    return layout,traces

def read(name):
    with wave.open(str(ASSETS/(name+'.wav')),'rb') as w:
        assert w.getnchannels()==1 and w.getsampwidth()==2
        return np.frombuffer(w.readframes(w.getnframes()),'<i2')/32768.,w.getframerate()

def db(x):return 20*np.log10(np.maximum(1e-12,x))

def sample(x,phase):
    u=phase%len(x)
    i=u.astype(np.int64)
    return x[i]+(u-i)*(x[(i+1)%len(x)]-x[i])

def loop(y,x,position,volume):
    # Only resample blocks with audible endpoints. The shared clock never stops.
    start=np.r_[0.,volume[:-1]]
    live=np.flatnonzero(np.maximum(start,volume)>.00011)
    idx=live[:,None]*BLOCK+np.arange(BLOCK)
    gain=start[live,None]+(volume-start)[live,None]*np.arange(BLOCK)/BLOCK
    y[idx]+=gain*sample(x,position[idx])

def render(frames,bank,periods,loops,master):
    size=len(frames)*BLOCK
    out=np.zeros(size)
    step=np.array([r[0] for r in frames])
    crank=np.cumsum(np.repeat(step,BLOCK))
    crank-=np.repeat(step,BLOCK)
    levels=np.array([r[2] for r in frames])*np.array([r[1] for r in frames])[:,None]
    for i,x in enumerate(bank):
        loop(out,x,crank*periods[i//2],levels[:,i])
    motor=out.copy()
    for j,key in enumerate(loops):
        vol,speed=np.array([r[j+4] for r in frames]).T
        if vol.max()<.00011:continue
        x,rate=read(key)
        delta=np.repeat(speed*rate/RATE,BLOCK)
        loop(out,x,np.cumsum(delta)-delta,vol)
    events=[]
    for i,row in enumerate(frames):
        for key,amp,pitch in row[3]:
            events.append(key)
            x,rate=read(key)
            delta=pitch*rate/RATE
            start=i*BLOCK
            count=min(int((len(x)-1)/delta),size-start)
            out[start:start+count]+=amp*sample(x,np.arange(count)*delta)
    check(events.count('shift')==2 and any(e.startswith('crack') for e in events),'shift/lift events')
    return out*master,motor,events

failures=[]

def check(ok,reason):
    if not ok:failures.append(reason)

def inspect(name,cyl,periods,sweep):
    bank=[]
    feature=[]
    halves=[]
    previous={}
    road=name=='r6'
    limits={'v10':(1400,2400),'v8':(850,1600),'t4':(1000,1800),
            'v6':(1100,2000),'lc':(1000,1800),'r6':(450,900)}
    for p in periods:
        rpm=120*RATE/p
        for state in ['coast','pull']:
            key='%s_%d_%s'%(name,round(rpm),state)
            x,rate=read(key)
            check(rate==RATE and len(x)>=2.5*rate and len(x)%p==0,key+' format/cycles')
            bank.append(x)
            seams=abs(x[-1]-x[0])/np.std(np.diff(x))
            rms=np.std(x)
            check(seams<4.,key+' seam')
            check(np.max(abs(x))<1.,key+' clipping')
            check(abs(db(rms/.175))<.1,key+' RMS')
            # Rectangular window on whole cycles. A bin every two crank
            # revolutions is half an engine order. Sidebands do not count.
            power=abs(np.fft.rfft(x))**2
            freq=np.fft.rfftfreq(len(x),1./rate)
            power/=power.sum()
            centroid=np.sum(freq*power)
            cycles=len(x)//p
            k=cycles*cyl
            radius=cycles//2
            peak=k-radius+np.argmax(power[k-radius:k+radius+1])
            check(abs(freq[peak]-rpm/60*cyl/2)<.5 and power[peak]>.005,key+' ignition')
            orders=power[cycles:6*k+1:cycles]
            halves.append(orders[::2].sum())
            feature.extend(np.sqrt(orders[:20]))
            strongest=power.max()
            relative=db(np.sqrt(orders/strongest))
            firing=relative[cyl-1::cyl]
            side=relative[np.arange(1,6*cyl+1)%cyl!=0]
            count=sum(firing[1:5]>=(-14 if road else -12))
            other=sum(side>=(-12 if name in ['lc','v8'] else -14))
            # Leave headroom for 1.35x interpolation and the largest Doppler shift.
            high=power[freq>=10800].sum()
            check(high<1e-6,key+' HF guard')
            if state in previous:
                ratio=centroid/previous[state]
                check(1.<ratio<=1.45,key+' centroid ratio %.3f'%ratio)
            previous[state]=centroid
            if state=='pull':
                check(centroid>previous['coast'],key+' load')
                if rpm>=2000:
                    check(strongest<=(.4 if road else .3),key+' strongest')
                    check(count>=(2 if road else 3),key+' firing 2-5')
                    check(orders.sum()>=.65,key+' order energy')
                    if name in ['lc','v8']:check(other>=3,key+' V8 side orders')
                    if name in ['v10','v6']:check(other>=1,key+' side orders')
                if rpm>=6000:
                    lo,hi=limits[name]
                    check(lo<=centroid<=hi,key+' centroid')
            print('%-15s %4.1f%% %4.1f%% %d %2d %4.0fHz rms %.4f seam %.2f fire %.2fHz dB %s'%
                (key,100*strongest,100*orders.sum(),count,other,centroid,rms,seams,freq[peak],
                 ' '.join('%5.1f'%v for v in firing)))
    if name in ['lc','v8']:check(np.mean(halves)>.015,name+' half orders')
    # Align complete cycles like the mixer. Covariance includes coherent orders.
    phase=np.arange(24*2048)/2048
    layers=np.array([sample(x,phase*periods[i//2]) for i,x in enumerate(bank)])
    cov=layers@layers.T/layers.shape[1]
    gains=np.array(sweep)
    check(np.max(np.sum(gains>.0001,axis=1))==4,name+' layer count')
    levels=db(np.sqrt(np.sum((gains@cov)*gains,axis=1))).reshape(9,11,3)
    span=max(np.ptp(levels,axis=(1,2)))
    check(span<2.,name+' fade')
    print('%s fade %.2f dB'%(name,span))
    return bank,np.array(feature)

def repetition(x):
    # Steady throttle, much longer than two loop periods. Measure both raw
    # pressure and residual texture after rejecting narrow firing harmonics.
    x=x[9*RATE:]
    n=len(x)
    f=np.fft.rfftfreq(n,1./RATE)
    result=[]
    for signal in [x,np.fft.irfft(np.fft.rfft(x)*(abs(f-np.rint(f/30.)*30.)>6.),n=n)]:
        corr=np.fft.irfft(abs(np.fft.rfft(signal,2*n))**2)[:n]
        corr=corr/corr[0]*n/(n-np.arange(n))
        result.append(max(abs(corr[int(2.5*RATE):4*RATE])))
    return result

def main():
    (names,periods,loops,gain),traces=controls()
    check(max(np.array(periods[:-1])/periods[1:])<=1.35,'anchor spacing')
    total=sum(p.stat().st_size for p in ASSETS.glob('*.wav'))
    check(sum(p.stat().st_size for p in ASSETS.iterdir() if p.is_file())<=45000000,'audio size')
    print('loop            peak% order% #2-5 #side centroid RMS seam(sigma) ignition firing orders 1-6')
    features=[]
    for j,(frames,sweep) in enumerate(traces):
        name=names[j]
        bank,feature=inspect(name,CYL[j],periods,sweep)
        features.append(feature/np.linalg.norm(feature))
        drift=max(abs(r[0]*RATE*120/3600-1.) for r in frames[540:])
        check(drift<=.0035,name+' pitch drift')
        out,motor,events=render(frames,bank,periods,loops,10**(gain/20))
        check(('valve' in events)==(j in [2,3,5]),name+' turbo valve')
        peak=db(max(abs(out)))
        raw,residual=repetition(motor)
        print('  mix peak %.2f dBFS | steady autocorrelation %.3f residual %.3f'%(peak,raw,residual))
        check(peak<=-1. and raw<.5 and residual<.25,name+' peak/repetition')
        if peak>=0:continue
        with wave.open(str(OUT/(name+'.wav')),'wb') as w:
            w.setparams((1,2,RATE,0,'NONE','NONE'))
            w.writeframes((out*32767).astype('<i2').tobytes())
    distance=min(np.linalg.norm(a-b) for i,a in enumerate(features) for b in features[:i])
    print('WAV bytes',total,'minimum order spectrum distance %.3f'%distance)
    check(distance>.12,'model distance')
    print('SOUND PROBE 6 FAILURES',failures)
    if failures:raise SystemExit(1)

if __name__=='__main__':main()
