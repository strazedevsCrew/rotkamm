"""Adaptive terrain for the Nürburgring. Survey colours are classification inputs,
not projected textures. The game uses tiled PBR albedo, normals and ground cover."""
from streams import *
from flaechen import photo,X0,Y0,W,HH
from scipy.spatial import Delaunay
from scipy.ndimage import gaussian_filter
t=Track()
rng=np.random.default_rng(128374)
def gridpoints(step,low,high,x0=-4000,x1=4000,y0=-3500,y1=3500):
    x,y=np.meshgrid(np.arange(x0,x1+.01,step),np.arange(y0,y1+.01,step))
    xy=np.c_[x.ravel(),y.ravel()]
    xy+=rng.uniform(-.135,.135,xy.shape)*step
    d=t.tree.query(xy,k=1,workers=4,distance_upper_bound=high+.01)[0]
    return xy[(d>=low)&(d<high)]
def vertices():
    # A progressively sparser triangulation away from the roadside. Add rings
    # either side of the barriers to carry the grass smoothly into the banks.
    parts=[gridpoints(23.,390.,1e8),gridpoints(10.,125.,390.),gridpoints(5.,39.,125.,-3400,3400,-2640,2700)]
    for sign in [-1,1]:
        rail=t.ex[:,1 if sign<0 else 2]
        for offset,spacing in [(t.ex[:,0]-.37,2),(rail+.16,2),(rail+1.9,3),(rail+3.9,4),(rail+6.6,4),(rail+10.1,5),(rail+14.2,5),(rail+19.2,6),(rail+25.6,6),(rail+32.,6),(rail+36.,6)]:
            parts.append((t.path[:,:2]+t.path[:,6:8]*(sign*offset[:,None]))[::spacing])
    # Hide the horizon beyond the cropped survey with rolling, game-only hills.
    for side in (-1,1):
        for i in np.arange(0,2180,85.):
            a=np.arange(-4000-i,4000+i+10.,82.)
            parts.append(np.c_[a,np.full_like(a,(3500+i)*side)])
            a=np.arange(-3500-i,3500+i+10.,82.)
            parts.append(np.c_[np.full_like(a,(4000+i)*side),a])
    p=np.vstack(parts)
    p=p[np.unique(np.round(p*9.).astype('i'),axis=0,return_index=True)[1]]
    print('Terrain vertices',len(p))
    return p
def classify(xy,near):
    d,j,deck,road,rail=near
    coords=xy/t.scale
    col=np.clip(coords+[E-X0,N-Y0],0,[W-1,HH-1]).astype(int);rgb=photo()[col[:,1],col[:,0]].astype('f')
    red,green,blue=rgb.T
    valid=red+green+blue>20.
    trees=ground_at(*coords.T,'canopy')
    forest=smooth((trees-1.6)/9.)
    grass=smooth((green-blue+2.)/23.)*smooth((green-red+27.)/33.)
    urban=(1.-grass)*smooth((red+green+blue-145.)/129.)*(1.-forest)*valid
    # Use gravel just outside selected braking zones.
    area=t.s[j]
    hard=smooth((d-rail+.1)/2.5)*urban
    c=np.stack([forest,hard,np.where(valid,np.clip((red+green+blue)/320.,.22,1.),.7),np.ones(len(xy))],axis=1)
    c[:,0]*=smooth((d-rail)/4.)
    c[:,2]=c[:,2]*smooth((d-rail)/7.)+.64*(1.-smooth((d-rail)/7.))
    return c.astype('f')
def generate():
    xy=vertices()
    near=t.proximity(xy)
    z=t.land(xy,near)
    x,y=xy.T
    mask=smooth(np.maximum(abs(x)-3930.,abs(y)-3430.)/610.)
    z+=(97.+37*np.sin(x*.006)+22*np.sin(y*.011)+44*np.cos(x*.0041+y*.005))*mask
    xyz=np.c_[xy,z].astype('f')
    colors=classify(xy,near)
    print("Triangulate",xyz.shape)
    tri=Delaunay(xy).simplices.copy()
    # Do not let a long diagonal on the inside of a tight bend bridge a valley.
    centers=xyz[tri,:2].mean(axis=1)
    dist,k=t.tree.query(centers,workers=4)
    keep=(dist>t.ex[k,0]-.82)&(norm(xy[tri[:,0]]-xy[tri[:,1]])<220.)
    tri=tri[keep]
    normal=normals(xyz,tri)
    normal[norm(normal)<.1]=[0,0,1]
    out=Writer('terrain')
    for ids,index in chunks(tri,xyz,332.):
        out.add(0,xyz[ids],index,normal[ids],colors=colors[ids])
    out.finish()
if __name__=='__main__':generate()

