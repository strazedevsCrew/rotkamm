"""Parametric engine firing, wind, wet tyres, spot effects. No external recordings."""
from pathlib import Path
import numpy as np
from math import pi
import wave
rate=32000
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
    x=x/max(.02,np.max(np.abs(x)))*vol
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
def v8(rpm):
    # Eight exhaust pulses over two revolutions, unequal bank and header responses.
    rev=int(round(rpm/60*1.52))
    rev=rev+(rev%2)
    t=seconds(rev*60/rpm)
    u=rev*np.arange(len(t))/len(t)
    lo=rpm/8400
    pulse_width=17-8*lo
    phase=u+(.014-.009*lo)*noise(t,.12,3,2)+.002*noise(t,6,18)
    amp=np.array([1.13,.77,.96,.68,1.05,1.09,.73,.85])
    pulse=t*0
    for j in range(8):
        d=(phase-j*.25+.016*rng.normal()+2)%2.
        a=amp[j]
        pulse+=a*((1-np.exp(-d*pulse_width*8))*np.exp(-d*pulse_width*1.58)-.38*np.exp(-d*pulse_width*.61))
    f=np.fft.rfftfreq(len(t),1/rate)
    rfft=np.fft.rfft(pulse)
    gain=(.55+np.exp(-((f-145)/58)**2)+.68*np.exp(-((f-327)/119)**2)+.64*np.exp(-((f-749)/185)**2)+.68*lo*np.exp(-((f-1420)/223)**2))
    exhaust=np.fft.irfft(rfft*gain,n=len(t))
    exhaust/=np.std(exhaust)
    x=exhaust*.502
    x+=sine(phase,1.5,.7)*.177+sine(phase,2.,-.3)*.258+sine(phase,3.,1.4)*.154
    x+=sine(phase,4.,1.28)*.39+sine(phase,5.5,.86)*.091+sine(phase,8.,.27)*.197+sine(phase,12.,1.1)*.056
    x*=.94+.08*noise(t,.65,9.)
    x+=noise(t,41,134)*.17+noise(t,120,680)*.101+noise(t,680,2460)*(.052+.04*lo)
    x=np.tanh(x*1.73)
    x+=.087*noise(t,900,4150)*(1.+pulse*.51)+sine(phase,18.,.3)*.019
    x+=np.roll(x,int(rate*.00468))*.154+np.roll(x,int(rate*.00117))*.143
    x+=noise(t,70,226)*.066
    x=np.fft.irfft(np.fft.rfft(x)*np.minimum(1.,f/38.)/(1.+(f/(1170+lo*3360))**2.5),n=len(t))
    save('v8_%d'%rpm,x,.79)
for rpm in [1120,2680,4630,7080]:v8(rpm)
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
t=seconds(2.)
phase=t+.00037*noise(t,1.2,12)+.00013*noise(t,21,80)
save('skid',.4*noise(t,540,1849)+.14*noise(t,1700,3810)+sine(phase,856)*.51+.3*sine(phase,935)+.28*sine(phase,1612)+noise(t,204,1130)*.44)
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
# Additional car-specific sources. Synthetic, non-musical pressure pulses,
# filter resonances, air flow, turbo relief valve and accident transients.
def motor(rpm,count,prefix):
    rev=round(rpm/60*1.53)
    rev+=rev%2
    t=seconds(rev*60/rpm)
    u=rev*np.arange(len(t))/len(t)
    ratio=rpm/8500
    phase=u+(.015-.008*ratio)*noise(t,.14,3,2)+.002*noise(t,8,22)
    form=t*0
    for j in range(count):
        d=(phase-j*(2/count)+rng.uniform(-.005,.005)+2)%2.
        strength=1.+rng.uniform(-.237,.193)
        width=(13.-5.6*ratio)*(count/6.)
        form+=strength*((1-np.exp(-d*width*9.13))*np.exp(-d*width*1.817)-.58*np.exp(-d*width*.71))
    f=np.fft.rfftfreq(len(t),1/rate)
    mode=1. if count==10 else (.916 if count==6 else .77)
    response=.445+1.23*np.exp(-((f-187*mode)/67)**2)+.73*np.exp(-((f-435*mode)/163)**2)+.81*np.exp(-((f-821*mode)/167)**2)+.331*ratio*np.exp(-((f-1919*mode)/322)**2)
    pipe=np.fft.irfft(np.fft.rfft(form)*response,n=len(t))
    x=pipe*(.45/np.std(pipe))
    for k,amp in [(1.,.093),(1.5,.167),(count/2,.389),(count,.24),(count*1.5,.14),(count*2,.087)]:
        x+=amp*sine(phase,k,.472*k)
    x+=.214*noise(t,45,144)+noise(t,180,787)*.149+noise(t,643,2338)*(.063+ratio*.058)
    x*=.94+noise(t,.4,9)*.076
    x=np.tanh(1.47*x)+np.roll(x,int(rate*.0036))*.253+np.roll(x,int(rate*.00145))*.138
    x+=noise(t,1100,3800)*(.087+.11*ratio)
    if prefix=='r6':x+=.16*sine(phase,3,.2)+.05*sine(phase,6,1.1)+.030*noise(t,1700,2600)*ratio
    elif count==6:
        x+=.083*ratio*sine(phase,12,.07)+.053*ratio*sine(phase,16.5,.319)
        x+=.031*noise(t,2400,3870)+.042*noise(t,1700,2050)*ratio
    if count==4:x+=sine(phase,17)*.034*ratio+noise(t,600,2200)*.061
    x=np.fft.irfft(np.fft.rfft(x)*(np.minimum(1.,f/37.)/(1.+(f/(1279.+ratio*2830))**2.5)),n=len(t))
    save(prefix+'_%d'%rpm,x,.799)

for rpm in [1120,2680,4630,7080]:
    motor(rpm,10,'v10')
    motor(rpm,4,'t4')
    motor(rpm,6,'v6')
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
t=seconds(2.4)
save('rattle',(noise(t,87,472)+.339*noise(t,608,1113))*np.maximum(.0,sine(t,12.5))**7+.123*noise(t,55,142),.71)
save('boost',.247*sine(t,2040)+noise(t,811,3941)+noise(t,421,1503)*.827,.581)
# Straight six of the saloon: evenly spaced, softer. Last, so that all other files stay the same.
for rpm in [1120,2680,4630,7080]:motor(rpm,6,'r6')
print(len(list(P.glob('*.wav'))),'sound effects generated')
