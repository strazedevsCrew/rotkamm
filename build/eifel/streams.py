"""Chunked triangle meshes, Zstd-compressed raw little-endian arrays.
Every layer consists of indexed triangles. Store Godot arrays in Godot coordinates,
clockwise front faces. The editable Blender scene reads the same meshes.
"""
from base import *
from scipy.spatial import cKDTree
import struct,zstandard as zstd
def normals(xyz,tri):
    n=np.zeros_like(xyz)
    a,b,c=xyz[tri[:,0]],xyz[tri[:,1]],xyz[tri[:,2]]
    fn=np.cross(b-a,c-a)
    for k in range(3):np.add.at(n,tri[:,k],fn)
    return unit(n)
def chunks(tri,xyz,span=232.):
    # All triangles sharing an edge read the same positions and normals.
    p=(xyz[tri[:,0],:2]+xyz[tri[:,1],:2]+xyz[tri[:,2],:2])*(1/3.)
    x,y=np.floor(p/span).astype('i').T
    key=x*2048+y
    order=np.argsort(key,kind='stable')
    for indices in np.split(order,np.flatnonzero(np.diff(key[order]))+1):
        ids,idx=np.unique(tri[indices],return_inverse=True)
        yield ids,idx.reshape(-1,3)
class Writer:
    def __init__(self,name):
        self.path=OUT/(name+'.dat')
        self.f=self.path.open("wb")
        self.z=zstd.ZstdCompressor(level=7)
        self.wrote=0
        self.faces=0
        self.f.write(struct.pack('<II',0,1))
    def block(self,a,dtype='<f4'):
        buf=np.asarray(a,dtype=dtype,order='C').tobytes()
        data=self.z.compress(buf)
        self.f.write(struct.pack('<II',len(buf),len(data)))
        self.f.write(data)
    def add(self,kind,xyz,tri,norms=None,uv=None,uv2=None,tan=None,colors=None):
        if len(tri)==0:return
        if norms is None:norms=normals(xyz,tri)
        assert np.isfinite(xyz).all() and (tri>=0).all() and tri.max()<len(xyz)
        mask=int(uv is not None)+2*int(uv2 is not None)+4*int(tan is not None)+8*int(colors is not None)
        self.f.write(struct.pack('<II',kind,mask))
        self.block(godot(xyz))
        self.block(godot(norms))
        self.block(tri[:,::-1],'<i4')
        if uv is not None:self.block(uv)
        if uv2 is not None:self.block(uv2)
        if tan is not None:self.block(np.c_[godot(tan),np.ones(len(tan))])
        if colors is not None:self.block(colors)
        self.wrote+=1;self.faces+=len(tri)
    def finish(self):
        self.f.seek(0)
        self.f.write(struct.pack('<I',self.wrote))
        self.f.close()
        print(self.path.name,self.wrote,'chunks',self.faces,'triangles',round(self.path.stat().st_size/1e6,2),'MB')
class Track:
    def __init__(self):
        d=read()
        self.path=d["path"]
        self.ex=d["extra"]
        self.step=.75
        self.n=len(self.path)
        self.scale=float(d['scale'])
        self.s=d['s']
        self.tree=cKDTree(self.path[:,:2])
    def proximity(self,xy):
        dist,j=self.tree.query(xy,k=1,workers=4)
        rel=xy-self.path[j,:2]
        side=(rel*self.path[j,6:8]).sum(axis=1)
        side/=np.maximum(.8,(self.path[j,6:8]**2).sum(axis=1))
        along=(rel*self.path[j,3:5]).sum(axis=1)
        deck=self.path[j,2]+side*self.path[j,8]+along*self.path[j,5]+.162*self.ex[j,5]*np.clip(side,-3.8,0.)
        road=self.ex[j,0]
        rail=self.ex[j,1+(side>=0).astype('i')]
        return dist,j,deck,road,rail
    def land(self,xy,proximity=None):
        dist,j,deck,road,rail=self.proximity(xy) if proximity is None else proximity
        raw=ground_at(*(xy/self.scale).T)-H
        delta=dist-rail
        z=deck-.055-.022*np.maximum(0.,dist-road)-.24*smooth((road-dist)*.75)
        z=z+np.clip(raw-z,-.82*np.maximum(delta,0.),.79*np.maximum(delta,0.))*smooth((delta+.22)/2.)
        z=z+(raw-z)*smooth((delta-3.)/10.)
        return z
    def at(self,ids,x,h):
        xyz=self.path[ids,:3]+np.asarray(x)[...,None]*self.path[ids,6:9]
        xyz[...,2]+=h+np.clip(x,-3.8,0)*.162*self.ex[ids,5]
        return xyz

