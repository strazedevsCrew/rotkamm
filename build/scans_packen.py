"""Two pictures per scan: colour + height, and normal x/y + roughness + cavity shade.
Usage: python build/scans_packen.py SCANS TARGET ; afterwards build/scans_packen.gd
makes BC7 textures with mipmaps of them for game/assets/boden."""
import sys
from pathlib import Path
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
# name, folder, saturation, brightness, tint
SETS=[('wiese','Grass004',.92,1.,(1,1,1)),('laub','leaves_forest_ground',.50,.74,(1.,.95,.88)),('moos','Ground037',.80,.72,(1.,.98,.95)),
('schotter','gravel_floor_02',1.,.85,(1,.98,.95)),('acker','farm_soil',.85,1.05,(1,1,1)),('fels','mossy_rock',.72,.92,(1,1,1)),
('beton','concrete_floor_worn_001',1.,1.,(1,1,1)),('asphalt','asphalt_track',.6,1.,(1,1,1)),('altasphalt','asphalt_02',.8,1.,(1,1,1)),('granit','rock_face_03',.34,.96,(.97,1.,1.05))]
def grey(f,lo=0,hi=100):
    a=np.asarray(Image.open(f));a=a.astype('f') if a.ndim==2 else a[...,0].astype('f')
    if a.shape!=(4096,4096):a=np.asarray(Image.fromarray(a).resize((4096,4096),3))
    if hi<100:
        p,q=np.percentile(a[::8,::8],[lo,hi]);a=np.clip((a-p)/max(q-p,1e-3),0,1)*255
    elif a.max()>255:a=a/257
    return np.clip(a+.5,0,255).astype('u1')
def one(job):
    name,folder,sat,light,tint=job;d=SRC/folder
    c=np.asarray(Image.open(d/'c.jpg').convert('RGB')).astype('f')
    l=c@np.array([.299,.587,.114],'f');c=(l[...,None]+(c-l[...,None])*sat)*light*np.array(tint,'f')
    h=next(d.glob('h.*'));high=grey(h,.5,99.5)
    Image.fromarray(np.dstack([np.clip(c+.5,0,255).astype('u1'),high])).save(OUT/(name+'_c.png'),compress_level=1)
    n=np.asarray(Image.open(d/'n.jpg').convert('RGB'))
    Image.fromarray(np.dstack([n[...,0],n[...,1],grey(d/'r.jpg'),grey(d/'a.jpg')])).save(OUT/(name+'_n.png'),compress_level=1)
    return name,[round(float(v)) for v in c[::16,::16].mean((0,1))],round(float(high[::8,::8].mean()))
SRC,OUT=Path(sys.argv[1]),Path(sys.argv[2])
if __name__=='__main__':
    OUT.mkdir(exist_ok=True)
    with ProcessPoolExecutor(4) as pool:
        for r in pool.map(one,SETS):print(*r,flush=True)
