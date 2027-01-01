"""Generate a tileable 3D fBm texture for the real-time cloud integration."""
from pathlib import Path
import numpy as np
rng=np.random.default_rng(4118)
dim=128
def texture(n):
    field=rng.standard_normal((n,n,n),dtype='f')
    a=np.arange(dim,dtype='f')/dim*n
    i=a.astype('i')
    t=a-i
    t=(t*t*(3-2*t)).astype('f')
    for axis in range(3):
        q=t.reshape([dim if j==axis else 1 for j in range(3)])
        field=np.take(field,i,axis=axis)*(1-q)+np.take(field,(i+1)%n,axis=axis)*q
    return field
d=sum(texture(n)*w for n,w in [(4,.65),(9,.35),(17,.22),(32,.134),(68,.08),(116,.043)])
print(d.min(),d.max(),d.mean(),d.std())
np.clip((d-d.mean())*(48/d.std())+128,0,255).astype('uint8').tofile(Path(__file__).resolve().parents[1]/'game'/'assets'/'clouds.dat')
