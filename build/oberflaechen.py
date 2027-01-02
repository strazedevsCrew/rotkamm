"""Car and cabin surfaces in high resolution, seamless. python oberflaechen.py [name ...]
Writes game/assets/surface/{leder,mikrofaser,paint,metal,carbon}_n.png and carbon_c.png.
Each keeps the tile size and the mean slope of the small picture it replaces."""
import sys,pathlib,numpy as np
from PIL import Image
OUT=pathlib.Path(__file__).resolve().parents[1]/'game/assets/surface'

def blur(a,sx,sy=None):
    sy=sx if sy is None else sy;h,w=a.shape
    fx=np.fft.rfftfreq(w)[None];fy=np.fft.fftfreq(h)[:,None]
    return np.fft.irfft2(np.fft.rfft2(a)*np.exp(-2*np.pi**2*((fx*sx)**2+(fy*sy)**2)),s=a.shape)
def noise(n,s,seed,sy=None):
    a=blur(np.random.default_rng(seed).normal(size=(n,n)),s,sy);return a/a.std()
def save_n(h,name,slope):
    """slope = wanted mean steepness (rms of the x and y parts of the normal)."""
    gx=(np.roll(h,-1,1)-np.roll(h,1,1))*.5;gy=(np.roll(h,-1,0)-np.roll(h,1,0))*.5
    k=slope/np.sqrt((gx**2+gy**2).mean()/2);n=np.stack((-gx*k,gy*k,np.ones_like(h)),-1)
    n/=np.linalg.norm(n,axis=-1,keepdims=True)
    Image.fromarray(np.round((n*.5+.5)*255).astype('u1')).save(OUT/(name+'_n.png'),optimize=True);print(name,n.shape)
def cells(n,count,seed,warp):
    """Distance to the border between two cells of a jittered net, in cells."""
    r=np.random.default_rng(seed);f=np.float32;jy,jx=r.uniform(.07,.93,(2,count,count)).astype(f)
    y,x=np.mgrid[0:n,0:n].astype(f)*(count/n)
    y=y+f(warp)*noise(n,n/count*.45,seed+1).astype(f);x=x+f(warp)*noise(n,n/count*.45,seed+2).astype(f)
    cy=np.floor(y).astype(int);cx=np.floor(x).astype(int)
    def point(a,b):
        k=cy+a;l=cx+b;return k+jy[k%count,l%count]-y,l+jx[k%count,l%count]-x
    best=np.full((n,n),9.,f);py=np.zeros((n,n),f);px=np.zeros((n,n),f)
    for a in(-1,0,1):
        for b in(-1,0,1):
            u,v=point(a,b);d=u*u+v*v;m=d<best;best=np.where(m,d,best);py=np.where(m,u,py);px=np.where(m,v,px)
    edge=np.full((n,n),9.,f)
    for a in range(-2,3):
        for b in range(-2,3):
            if abs(a)+abs(b)==4:continue
            u,v=point(a,b);ey=u-py;ex=v-px;l=np.sqrt(ey*ey+ex*ex)
            d=(.5*(u+py)*ey+.5*(v+px)*ex)/np.maximum(l,1e-4);edge=np.where((l>1e-3)&(d<edge),d,edge)
    return edge
def leder():
    n=2048;d=cells(n,46,5,.16);size=1+.22*noise(n,60,9)
    grain=1-np.exp(-(np.clip(d,0,None)/(.13*size.clip(.5,2)))**1.35)           # rounded pebbles, narrow valleys
    fold=1-np.exp(-np.clip(cells(n,118,31,.25),0,None)/.10)                     # fine creases on every pebble
    pore=blur((np.random.default_rng(3).random((n,n))<.0011).astype(float),1.7)*60
    save_n(16*blur(grain,1.3)+1.5*blur(fold,1.)+.11*noise(n,1.2,7)-1.2*pore.clip(0,1)+1.2*noise(n,26,8),'leder',.28)
def mikrofaser():
    n=2048;h=np.zeros((n,n))
    for k,(a,b) in enumerate(((9,1.1),(1.1,9),(5,1.3),(1.3,5))):h+=noise(n,a,40+k,b)*(1.,.8,.7,.6)[k]
    save_n(h+2.2*noise(n,7,50)+2.*noise(n,24,51),'mikrofaser',.34)
def old(name):
    a=np.asarray(Image.open(OUT/(name+'_n.png')).convert('RGB'),float)/127.5-1;return float(np.sqrt((a[...,:2]**2).mean()))
def paint():save_n(noise(2048,15,60)*6+.05*noise(2048,1.4,61),'paint',.012)     # orange peel of real lacquer, hardly any
def lochleder():
    """Fine nappa with punched holes, 12 by 14 staggered on 31.2 x 31.5 mm. Writes the colour as well."""
    n=2048;y,x=np.mgrid[0:n,0:n]/n;d=np.full((n,n),9.)
    for j in range(14):
        for i in range(12):
            u=(x-(i+.25+.5*(j%2))/12+.5)%1-.5;v=(y-(j+.5)/14+.5)%1-.5;d=np.minimum(d,np.hypot(u*31.2,v*31.5))
    hole=1/(1+np.exp((d-.46)/.045));dent=np.exp(-(d/.85)**4)
    save_n(-9.*hole-2.2*dent+.10*noise(n,6.,90)+.35*noise(n,32,91),'lochleder',.20)
    c=np.array((29,31,35))[None,None]*(1-.86*hole-.10*dent)[...,None];Image.fromarray(c.round().astype('u1')).save(OUT/'lochleder_c.png',optimize=True)
def metal():
    n=2048;save_n(3.*noise(n,11,70)+.5*noise(n,3.2,71)+.10*noise(n,1.1,72)+6*noise(n,40,73),'metal',.037)
def carbon():
    """2x2 twill: 20 tows across, every tow made of fine filaments."""
    n=2048;t=20;y,x=np.mgrid[0:n,0:n]/n*t;i=np.floor(x).astype(int);j=np.floor(y).astype(int)
    u=x-i-.5;v=y-j-.5;warp=((i+j)%4)<2                                           # which thread lies on top
    along=np.where(warp,y,x);across=np.where(warp,u,v)
    # position within the float of two cells: threads dive under at both ends
    k=np.where(warp,(i+j)%4,(i+j)%4-2);w=np.where(warp,v,u);f=(k+w+.5)/2
    arch=np.sqrt(np.clip(1-(2*f-1)**4,0,1));round_=np.sqrt(np.clip(1-(across*1.96)**2,0,1))
    r=np.random.default_rng(80);line=blur(r.normal(size=(1,n)),.9)[0];line/=line.std()
    pos=np.where(warp,x,y)*n/t;fil=line[np.round(pos).astype(int)%n]
    h=9*arch*round_+.34*fil;save_n(blur(h,.8),'carbon',.060)
    c=(.030+.060*arch*round_)*(1+.13*fil)*np.where(warp,1.16,.90)*(1+.05*noise(n,90,81))
    rgb=np.stack((c*.96,c,c*1.06),-1).clip(0,1);rgb=np.where(rgb<.0031308,rgb*12.92,1.055*rgb**(1/2.4)-.055)
    ref=np.asarray(Image.open(OUT/'carbon_c.png').convert('RGB'),float).mean();rgb*=ref/255/rgb.mean() if ref>5 else 1
    Image.fromarray((rgb.clip(0,1)*255).astype('u1')).save(OUT/'carbon_c.png',optimize=True)
if __name__=='__main__':
    todo=sys.argv[1:] or ['leder','mikrofaser','paint','metal','carbon']
    for k in todo:
        if k not in ('carbon','lochleder'):print(k,'before',old(k))
        globals()[k]()
