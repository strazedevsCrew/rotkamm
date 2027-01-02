"""Baked light of the wood. The sun of the game stands still, so hills and all surveyed trees
can be traced once: red = open sky above the ground, green = sun on the ground,
blue = sun on the crowns. Same rectangle as boden.webp (boden_lage in wiese.gdshaderinc)."""
from streams import *
from scipy.ndimage import gaussian_filter,zoom
from PIL import Image
import time
LAGE=np.array([4003.025,3502.647,8006.05,7005.294]);W,H_=4096,3584
SUN=np.array([.456,.568,-.778]);SUN=SUN/np.linalg.norm(SUN)
def trees():
    f=(OUT/'wald.dat').open('rb');count,_=struct.unpack('<II',f.read(8));z=zstd.ZstdDecompressor();rows=[]
    for _ in range(count):
        code=struct.unpack('<IIii',f.read(16))[0];raw,packed=struct.unpack('<II',f.read(8));data=f.read(packed)
        if code==0:rows.append(np.frombuffer(z.decompress(data,max_output_size=raw),'<f4').reshape(-1,20))
    return np.concatenate(rows)
def shifted(a,dx,dy):
    # Value of a at (x+dx,y+dy), edges repeated.
    y=np.clip(np.arange(a.shape[0])+dy,0,a.shape[0]-1);x=np.clip(np.arange(a.shape[1])+dx,0,a.shape[1]-1)
    return a[y][:,x]
def main():
    start=time.time();t=Track();cx,cz=LAGE[2]/W,LAGE[3]/H_
    # Ground every 4 cells is enough, the survey is smooth at that size.
    gx=(np.arange(W//4)*4+2)*cx-LAGE[0];gz=(np.arange(H_//4)*4+2)*cz-LAGE[1]
    xy=np.stack(np.meshgrid(gx,-gz),-1).reshape(-1,2)
    land=t.land(xy).reshape(H_//4,W//4).astype('f');land=np.nan_to_num(land,nan=float(np.nanmedian(land)))
    land=zoom(land,4,order=1,mode='nearest',grid_mode=True).astype('f');print('Gelaende',land.shape,land.min(),land.max(),round(time.time()-start,1))
    T=trees();meta=json.loads((OUT/'wald.json').read_text('utf8'));radius=np.array([v['radius'] for v in meta.values()])
    kind=T[:,16].astype(int);high=T[:,17]*T[:,5];wide=radius[kind]*np.hypot(T[:,0],T[:,2])
    px=(T[:,3]+LAGE[0])/cx;pz=(T[:,11]+LAGE[1])/cz;tall=np.zeros_like(land)
    for i in range(-5,6):
        for j in range(-5,6):
            x=np.floor(px).astype(int)+i;y=np.floor(pz).astype(int)+j;r=np.hypot((x+.5-px)*cx,(y+.5-pz)*cz)/np.maximum(wide,.5)
            ok=(r<1)&(x>=0)&(x<W)&(y>=0)&(y<H_);np.maximum.at(tall,(y[ok],x[ok]),(high*(1-.55*r*r))[ok].astype('f'))
    print('Baeume',len(T),'bedeckt',round(float((tall>2).mean()),3),round(time.time()-start,1))
    top=land+tall
    # Sky: horizon in 16 directions. Crowns let some light through, the sky near the horizon counts little.
    sky=np.zeros_like(land);eye=land+.4
    for k in range(16):
        a=(k+.5)*np.pi/8;hor=np.zeros_like(land)
        for d in (4,7,11,16,23,33,48,75,120,210,380):
            dx,dy=int(round(np.cos(a)*d/cx)),int(round(np.sin(a)*d/cz));hor=np.maximum(hor,(shifted(top,dx,dy)-eye)/d)
        sky+=1/(1+hor*hor)/16
    over=gaussian_filter((tall>3).astype('f'),1.2);sky=(.10+.90*sky)*(1-.55*over)
    print('Himmel',round(time.time()-start,1))
    side=np.hypot(SUN[0],SUN[2]);ux,uz=SUN[0]/side,SUN[2]/side;rise=SUN[1]/side
    def sun(eye,steps):
        block=np.full_like(land,-1e3)
        for d in steps:block=np.maximum(block,shifted(top,int(round(ux*d/cx)),int(round(uz*d/cz)))-eye-rise*d)
        return np.clip(.5-block/3.,0,1)
    steps=list(np.arange(3,60,3.))+list(np.arange(60,800,12.))
    ground=sun(eye,steps);ground*=1-.8*over;crown=sun(land+np.maximum(tall*.72,1.),[d for d in steps if d>8])
    print('Sonne',round(time.time()-start,1))
    rgb=[]
    for a in (sky,ground,crown):
        a=gaussian_filter(a,.7);rgb.append(a.reshape(H_//2,2,W//2,2).mean((1,3)))
    pic=(np.clip(np.stack(rgb,-1),0,1)*255+.5).astype('u1');Image.fromarray(pic).save(OUT/'waldlicht.webp',lossless=True,quality=80,method=4)
    print(pic.shape,round((OUT/'waldlicht.webp').stat().st_size/1e6,2),'MB, Mittel',pic.mean((0,1)).round(),round(time.time()-start,1),'s')
if __name__=='__main__':main()
