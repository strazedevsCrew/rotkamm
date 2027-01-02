"""Open-pored dark ash: colour and normal map, seamless. python esche.py
Writes game/assets/surface/esche_c.png and esche_n.png (2048, half a metre)."""
import numpy as np,pathlib
from PIL import Image
N=2048;S=N//1024;rng=np.random.default_rng(11);ROOT=pathlib.Path(__file__).resolve().parents[2]/'game/assets/surface'
y,x=np.mgrid[0:N,0:N]/N
def wave(kx,ky,n,seed):
    """Smooth periodic noise out of whole waves."""
    r=np.random.default_rng(seed);o=np.zeros((N,N))
    for _ in range(n):a,b=r.integers(-kx,kx+1),r.integers(-ky,ky+1);o+=np.cos(2*np.pi*(a*x+b*y+r.random()))/(1+.35*np.hypot(a/kx,b/ky)*3)
    return o/np.sqrt(n/2)
h=y*13+1.25*wave(1,3,10,3)+.36*wave(3,6,20,4)+.10*wave(10,40,30,5)        # growth rings, seen as flames
r=h%1.;ring=np.exp(-((r-.82)/.13)**2)+np.exp(-((r+.18)/.13)**2)             # dark late wood at the end of each ring
def blur(a,sx,sy):
    fx=np.fft.fftfreq(N)[None];fy=np.fft.fftfreq(N)[:,None];return np.fft.ifft2(np.fft.fft2(a)*np.exp(-2*np.pi**2*((fx*sx)**2+(fy*sy)**2))).real
fibre=blur(rng.normal(size=(N,N)),26*S,.7*S)+.45*S*S*blur(rng.normal(size=(N,N)),22*S,.45)/6;fibre/=fibre.std();pore=np.clip(blur((rng.random((N,N))<(.010+.050*ring)/S**2).astype(float),9*S,.8*S)*9*S**2-.25,0,1)
c=.168-.046*ring*(.75+.25*wave(3,3,9,8).clip(-1,1))+.014*fibre-.05*pore+.014*wave(2,3,8,9);rgb=np.clip(np.stack((c*.99,c*1.0,c*1.06),-1),.02,1);Image.fromarray((rgb*255).astype('u1')).save(ROOT/'esche_c.png',optimize=True)
d=-.5*blur(ring,1.5*S,1.5*S)-.16*fibre-1.3*blur(pore,S,S);gx=(np.roll(d,-1,1)-np.roll(d,1,1))*.9*S;gy=(np.roll(d,-1,0)-np.roll(d,1,0))*.9*S;n=np.stack((-gx,gy,np.ones_like(d)),-1);n/=np.linalg.norm(n,axis=-1,keepdims=True);Image.fromarray(((n*.5+.5)*255).astype('u1')).save(ROOT/'esche_n.png',optimize=True)
