"""Colour of the real ground, 1 m per pixel, from the survey photo: tree crowns, their
shadows, cars and roofs are replaced by the ground around them. Row 0 is the north edge.
Writes game/assets/eifel/boden.webp (colour) and boden_art.webp (asphalt, gravel, field, wood)."""
from base import *
from flaechen import photo,X0,Y0,W,HH
from scipy.ndimage import gaussian_filter,median_filter,binary_dilation,distance_transform_edt
from PIL import Image
from concurrent.futures import ThreadPoolExecutor
def half(a):
    # An odd last row or column is repeated, so that no edge is lost on the way down.
    a=np.pad(a,[(0,a.shape[0]%2),(0,a.shape[1]%2)]+[(0,0)]*(a.ndim-2),mode='edge')
    return (a[::2,::2]+a[1::2,::2]+a[::2,1::2]+a[1::2,1::2])*.25
def grow(a,shape):
    idx=[(np.arange(n)+.5)/2-.5 for n in shape[:2]]
    for axis,t in enumerate(idx):
        t=np.clip(t,0,a.shape[axis]-1);k=t.astype(int);f=(t-k).astype('f');k2=np.minimum(k+1,a.shape[axis]-1)
        f=f.reshape([-1 if n==axis else 1 for n in range(a.ndim)]);a=np.take(a,k,axis)*(1-f)+np.take(a,k2,axis)*f
    return a
def fill(rgb,good):
    # Push and pull through a pyramid: every hole takes the closest clean colour.
    c=rgb*good[...,None]
    if min(good.shape)<16:return c/np.maximum(good,1e-4)[...,None] if good.min()>0 else np.broadcast_to(c.sum((0,1))/max(good.sum(),1e-4),c.shape).copy()
    w=half(good);full=np.clip(w*2.5,0,1);small=half(c)/np.maximum(w,1e-4)[...,None]
    low=grow(fill(small,full),good.shape)
    return c+low*(1-good)[...,None]
def main():
    rgb=photo().astype('f');canopy=np.load(CACHE/'canopy.npy').astype('f')*.25
    cover=np.load(CACHE/'flaechen.npy').astype('f')/255;asphalt,gravel,field,house=cover.transpose(2,0,1)
    light=rgb.mean(axis=2);valid=light>12
    hard=np.maximum(asphalt,gravel)>.4
    tall=binary_dilation(canopy>.9,iterations=1)|(house>.1)
    # Sun in the south: a dark spot in the open next to something tall is its shadow.
    local=fill(light[...,None],((~tall)&valid).astype('f'))[...,0];q=half(half(half(local)));local=grow(grow(grow(gaussian_filter(q,3.5),(q.shape[0]*2,q.shape[1]*2)),(q.shape[0]*4,q.shape[1]*4)),light.shape)
    shadow=(light<np.minimum(.72*local,70))&~tall
    # The race track has its own mesh. Its colour must not run into the verge.
    P=read();ring=np.zeros_like(tall);q=P['path'][:,:2]/float(P['scale'])+[E-X0,N-Y0]
    ring[q[:,1].astype(int),q[:,0].astype(int)]=True;ring=binary_dilation(ring,iterations=6)
    clean=valid&~tall&~binary_dilation(shadow,iterations=1)&~ring&(light>np.where(hard,84,66))
    soft=(clean&~hard).astype('f');grey=(clean&hard).astype('f')
    green=fill(rgb,soft);stone=fill(rgb,grey)
    # Cars, trailers and white lines vanish in the median of the paved surface.
    busy=(np.maximum(asphalt,gravel)>.2)
    def block(k):
        y,x=k;y0,x0=max(0,y-8),max(0,x-8);p=(slice(y0,y+258),slice(x0,x+258))
        if not busy[y:y+250,x:x+250].any():return
        q=np.stack([median_filter(stone[p][...,c],9) for c in range(3)],axis=2);return y,x,q[y-y0:y-y0+250,x-x0:x-x0+250]
    with ThreadPoolExecutor(8) as pool:parts=[r for r in pool.map(block,[(y,x) for y in range(0,HH,250) for x in range(0,W,250)]) if r]
    for y,x,q in parts:stone[y:y+250,x:x+250]=q
    k=smooth((np.maximum(asphalt,gravel)-.25)/.5)[...,None]
    out=green*(1-k)+stone*k
    # Needles and old leaves lie inside a stand. Under single trees and the overhanging
    # crowns at its edge the meadow goes on; slow noise keeps that line from being round.
    roof=gaussian_filter((canopy>3.5).astype('f'),2.2)>.45
    depth=distance_transform_edt(roof).astype('f')
    wave=gaussian_filter(np.random.default_rng(7).standard_normal((HH//2+1,W//2+1)).astype('f'),2.2);wave=grow(wave/wave.std(),roof.shape)
    wood=smooth((depth+1.3*wave-3.2)/4.)*(1-k[...,0])*(1-smooth(house*3))
    # Outside the photo: the average meadow with slow variation.
    miss=~valid;mean=np.median(green[clean&~hard][::50],axis=0);print('Wiese',mean,'Asphalt',np.median(stone[clean&hard][::20],axis=0))
    far=gaussian_filter(miss.astype('f'),12)[...,None];out=out*(1-far)+mean*far
    Image.fromarray(np.clip(out+.5,0,255).astype('u1')[::-1]).save(OUT/'boden.webp',quality=90,method=4)
    art=np.stack([asphalt,gravel,field,wood],axis=2);Image.fromarray((np.clip(art,0,1)*255+.5).astype('u1')[::-1]).save(OUT/'boden_art.webp',quality=92,method=4,exact=True)
    print('Wald',(wood>.5).mean(),[round((OUT/f).stat().st_size/1e6,1) for f in('boden.webp','boden_art.webp')])
if __name__=='__main__':main()
