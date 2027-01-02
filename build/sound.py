"""Parametric engine firing, wind, wet tyres, spot effects. No external recordings."""
from pathlib import Path
import numpy as np
from math import pi
import wave
import sys
rate=48000
rng=np.random.default_rng(8116)
P=Path(__file__).resolve().parents[1]/'game'/'assets'/'audio'
TAU=2*pi
def seconds(d):return np.arange(int(d*rate))/rate
def save(name,x,vol=.81,oneshot=False):
    x=x-x.mean()
    if oneshot:
        n=int(.007*rate)
        x[:n]*=np.linspace(0,1,n)
        x[-n:]*=np.linspace(1,0,n)
    if vol is not None:x=x/max(.02,np.max(np.abs(x)))*vol
    with wave.open(str(P/(name+'.wav')),'wb') as w:
        w.setsampwidth(2)
        w.setnchannels(1)
        w.setframerate(rate)
        w.writeframes((x*32767).astype('<i2').tobytes())
def noise(t,f0,f1,slope=3):
    f=np.fft.rfftfreq(len(t),1/rate)
    x=rng.normal(size=len(t))
    B=(1+(f/f1)**(2*slope))**(-.5)*(1+(f0/np.maximum(1,f))**(2*slope))**(-.5)
    y=np.fft.irfft(np.fft.rfft(x)*B,n=len(t))
    return y/np.std(y)
def sine(t,f,a=0):return np.sin(t*f*TAU+a)
# Samples per 720 degrees. Common factors keep the playback clocks in step.
PERIODS=[6080,4640,3520,2720,2080,1600,1280,960,800,640]
# Firing order, bank by cylinder, primary lengths (m), collector, can and intake
# modes (Hz), upper rolloff. Odd/even banks on both V8s.
ENGINES={
    'v10':([1,6,5,10,2,7,3,8,4,9],'0000011111',[.48,.57,.53,.44,.49,.59,.56,.47,.54,.51],390,215,2650,5300),
    'v8': ([1,8,4,3,6,5,7,2],'01010101',[.68,.54,.81,.62,.75,.49,.56,.84],158,94,880,2350),
    't4': ([1,3,4,2],'0000',[.32,.19,.23,.35],315,143,1470,3100),
    'v6': ([1,4,2,5,3,6],'000111',[.26,.19,.29,.21,.24,.31],254,167,1910,3600),
    'lc': ([1,8,7,3,6,5,4,2],'01010101',[.52,.68,.44,.55,.49,.61,.41,.58],276,126,1690,4050),
    'r6': ([1,5,3,6,2,4],'000111',[.29,.21,.16,.17,.22,.28],188,105,660,1760)
}

# Pressure rise in crank degrees, effective level of the far bank and
# intake transmission. Two separate branches also feed the twin-scroll six.
PORTS={'v10':(2.3,.44,.17),'v8':(3.6,.18,.11),'lc':(3.25,.25,.14),
       'v6':(3.05,.43,.15),'t4':(4.06,1.,.15),'r6':(6.55,.37,.08)}

def response(name,period,pull,f):
    pipe,can,box,top=ENGINES[name][3:]
    angle,_,induction=PORTS[name]
    def mode(hz,q):
        return 1/(1+1j*q*(f/hz-hz/np.maximum(f,1)))
    # Finite valve opening, rapid blowdown and slower negative return.
    # The widths are specified in crank angle. All pipe modes stay in Hz.
    rev=period/rate/2
    w=TAU*f
    release=1.42 if name=='r6' else 1.65
    rise=rev*angle/360*(1. if pull else release)
    fall=rise*.54
    front=np.exp(-.5*(w*rise)**2)
    pulse=front*(1/(1+1j*w*fall)-1.01/(1+1j*w*rise*(4. if name=="r6" else 5.5)))
    chamber=1+.13*mode(can,1.3)+.1*mode(pipe,1.4)+.18*mode(pipe*2.7,1.3)
    collector=1-.08*np.exp(-1j*w*.5/pipe)
    intake=induction*(.45+.55*pull)*mode(box,1.35)
    shell=1/np.sqrt(1+(f/top)**4)
    speed=120*rate/period/9000
    tap={'v10':.18,'v8':.14,'lc':.16,'t4':.35,'v6':.27,'r6':.07}[name]
    valve=tap*mode(3960,2.4)**2*np.exp(-.5*(w*rev*.75/360)**2)*speed*pull
    # Phase dispersion through two chambers spreads the pressure peak.
    dispersion=((1-1j*f/pipe)/(1+1j*f/pipe))**2
    return dispersion*pulse*chamber*collector*shell,pulse*intake+valve

def paths(name,pull):
    order,banks,lengths=ENGINES[name][:3]
    balance=PORTS[name][1]
    idx=np.array(order)-1
    bank=np.array(list(map(int,banks)))[idx]
    header=np.array(lengths)[idx]
    delay=(header-header.mean())/(490+80*pull)
    if name=='r6' and not pull:balance=.26
    amp=(1-bank*(1-balance))*(1+.34*(header-header.mean()))
    return delay,amp

def motor(name,period,pull):
    rpm=rate*120/period
    cycles=int(np.ceil(rate*(2.94+.27*rng.random())/period))
    n=period*cycles
    f=np.fft.rfftfreq(n,1/rate)
    def events(pos,energy):
        # Split each arrival over two samples, including the wrap.
        i=np.floor(pos).astype(int)
        a=pos-i
        train=np.bincount(i%n,energy*(1-a),n)+np.bincount((i+1)%n,energy*a,n)
        return np.fft.rfft(train)
    def unit(x):return (x-x.mean())/x.std()
    delay,amp=paths(name,pull)
    count=len(delay)
    size=cycles*count
    rough=(.68 if name=='r6' else 1.)*(1.15-.15*pull)
    crank=np.arange(size)*period/count
    crank+=period*rough*(.0011*rng.normal(size=cycles).repeat(count)+.00065*rng.normal(size=size))
    pressure=1+rough*(.052*rng.normal(size=size)+.038*rng.normal(size=cycles).repeat(count))
    # Effective delay at the collector after the primary tubes merge.
    pipe,intake=response(name,period,pull,f)
    out=events(crank+.23*rate*np.tile(delay,cycles),pressure*np.tile(amp,cycles))
    ports=events(crank+.486*period,pressure)
    wavefront=out*pipe+ports*intake
    # Oversample the pressure/flow interaction and soft compression.
    signal=unit(np.fft.irfft(wavefront,n=4*n))
    # Small, broadband port flow riding on the pressure pulses.
    air=np.fft.rfft(rng.normal(size=n))
    air*=f/np.hypot(f,190)/(1+(f/(490+rpm*.19))**4)
    signal+=unit(np.fft.irfft(air,n=4*n))*(.105+.065*np.abs(signal))*rough
    excess=np.maximum(0.,np.abs(signal)-4.)
    signal+=np.sign(signal)*(np.tanh(excess)-excess)
    # Anti-alias guard for resampling followed by the maximum Doppler shift.
    band=np.clip((10800-f)/2600,0.,1.)
    signal=np.fft.irfft(np.fft.rfft(signal)[:len(f)]*(.5-.5*np.cos(pi*band)),n=n)
    x=np.roll(unit(signal),period//(2*count))*.175
    key='%s_%d_%s'%(name,round(rpm),'pull' if pull else 'coast')
    return key,x

for name in ENGINES:
    for period in PERIODS:
        for pull in [0,1]:
            key,x=motor(name,period,pull)
            peak=np.max(np.abs(x))
            assert peak<1.,(key,peak)
            save(key,x,None)
if '--motors' in sys.argv:sys.exit(0)

rate=32000
t=seconds(3.2)
save('air',noise(t,49,562,2)*.82+noise(t,240,2400,2)*.16+noise(t,1190,4800)*.05)
hiss=noise(t,417,3011)*.45+noise(t,2300,6400)*.34+noise(t,140,717,2)*.51
hiss*=1+noise(t,.6,3)*.099
for i in range(406):
    n=int(rng.uniform(0,len(t)))
    dur=int(.017*rate)
    seg=t[:dur]
    a=np.exp(-seg*rng.uniform(202,720))
    pat=(noise(seg,1070,7912)*.52+np.sin(TAU*(rng.uniform(485,1718)+9200*seg)*seg)*.92)*a
    hiss[(n+np.arange(dur))%len(t)]+=pat*rng.uniform(.34,2.38)
save('rain',hiss)
save('spray',noise(t,1250,5400)*.6+noise(t,693,3100)*.79+noise(t,117,470)*.25)
t=seconds(3.)
phase=t+.00029*noise(t,1.2,12)+.000094*noise(t,21,80)
save('skid',.51*noise(t,540,1849)+.22*noise(t,1700,3810)+sine(phase,856)*.68+.46*sine(phase,935)+.24*sine(phase,1612)+noise(t,204,1130)*.44)
save('rumble',noise(t,38,95)*.59+noise(t,90,281)*(.68+.33*sine(t,15))+np.tanh(sine(t,31)*3.)*.45)
t=seconds(.65)
save('impact',(noise(t,56,721)*.61+noise(t,1800,4100)*.45+np.sin(t*(92-45*t)*TAU))*np.exp(-t*10)+noise(t,260,1840)*np.exp(-abs(t-.114)*41)*.32,.93,True)
t=seconds(.29)
save('shift',np.exp(-t*19)*(noise(t,87,641)*.471+np.sin(TAU*(136-231*t)*t))+.64*noise(t,140,1550)*np.exp(-abs(t-.059)*72),.87,True)
t=seconds(.13)
save('select',(.65*noise(t,1830,4420)+.33*sine(t,780)+sine(t,173))*np.exp(-t*58),.68,True)
t=seconds(.21)
save('accept',(.48*noise(t,800,4000)+np.sin(TAU*t*(490.-1221*t))*.64)*np.exp(-t*19)+noise(t,67,211)*np.exp(-abs(t-.041)*54),.91,True)
for name,f,d in [('tick',531,.238),('go',1039,.5)]:
    t=seconds(d)
    save(name,(sine(t,f)+sine(t,f*2)*.143)*np.minimum(1.,np.exp((d*.58-t)*21.)),.56,True)
t=seconds(.42)
save('valve',(noise(t,1500,6500)*.87+noise(t,530,1600)*.54+sine(t,1764)*.078)*np.exp(-t*9)*(1.+.55*sine(t,24)*np.exp(-t*4.)),.68,True)
t=seconds(.86)
chips=noise(t,1240,7981)*.58*np.exp(-t*11.3)
for i in range(63):
    start=min(.702,rng.exponential(.119))
    duration=t-start
    sig=np.exp(-np.abs(duration)*rng.uniform(41.,191.))
    chips+=sig*sine(t,rng.uniform(1934.,7920.))*.161
save('shards',chips,.846,True)
t=seconds(.9)
metal=noise(t,245,760)*.52+noise(t,923,4764)*.26+noise(t,117,342)*.48
metal*=1.+noise(t,5,39)*.37
metal+=sine(t+.00031*noise(t,.7,17),573)*.18
save('scrape',metal*np.exp(-t*4.67),.77,True)
# Tread, wet contact patch and cabin panel vibration.
t=seconds(3.5)
save('road',(noise(t,47,197)+.52*noise(t,205,843)+.16*noise(t,720,2300))*(1+.095*noise(t,1,7)))
save('grass',(noise(t,68,335)+.61*noise(t,410,2220))*(1+.32*noise(t,4,36)))
save('body',noise(t,48,125)*(.8+.24*noise(t,4,13))+.33*noise(t,125,261))
save('rail',noise(t,337,4000)*(.8+.24*noise(t,9,47))+.43*noise(t,117,470)+.5*noise(t,1260,1400,17))
roof=noise(t,120,1680)*.24
for i in range(510):
    seg=t[:1600]
    drop=np.sin(TAU*seg*rng.uniform(340,1530))*np.exp(-seg*rng.uniform(72,235))
    roof[(rng.integers(len(t))+np.arange(len(seg)))%len(t)]+=drop*rng.uniform(.31,2.1)
save('roof',roof)
phase=t+.000024*noise(t,1.3,12)
save('gears',(sine(phase,800)+.29*sine(phase,1600)+.16*sine(phase,2400))*(.84+.07*noise(t,9,22))+.16*noise(t,680,995))
save('boost',.68*sine(phase,2180)+.13*sine(phase,4360)+noise(t,1050,3860)+noise(t,421,1503)*.65,.62)
t=seconds(.58)
for i in range(3):
    crack=t*0
    for start in [0.,.052+.02*i,.165+.031*i,.317+.011*i]:
        u=np.maximum(0,t-start)
        spark=np.minimum(1,u*1900)*np.exp(-u*rng.uniform(32,61))
        crack+=spark*(noise(t,93,1150)+.62*noise(t,1400,4690)+1.4*sine(u,rng.uniform(83,141)))
    save('crack%d'%i,crack,.85,True)
t=seconds(2.5)
save('rattle',(noise(t,87,472)+.339*noise(t,608,1113))*np.maximum(.0,sine(t,12.4))**7+.123*noise(t,55,142),.71)
print(len(list(P.glob('*.wav'))),'sound effects generated')
