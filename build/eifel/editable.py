"""Translate the distributable binary game assets for Blender's embedded Python.
Does not depend on the offline survey tiles. Rebuild with an ordinary Python
installation plus NumPy, scipy and zstandard before running scene.py in Blender.
"""
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation
import struct
import zstandard as zstd
root=Path(__file__).resolve().parents[2]
src=root/'game'/'assets'/'eifel'
dst=root/'geo'/'editable'
dst.mkdir(parents=True,exist_ok=True)
decomp=zstd.ZstdDecompressor()
def pair(f):return struct.unpack('<II',f.read(8))
def load(f,dtype='<f4'):
    size,encoded=pair(f)
    return np.frombuffer(decomp.decompress(f.read(encoded),max_output_size=size),dtype)
def xyz(v):return (v[:,[0,2,1]]*np.array([1.,-1.,1.],dtype='f')).copy()
def merge(name):
    parts={}
    counts={}
    with (src/(name+'.dat')).open('rb') as f:
        n,version=pair(f)
        assert version==1
        for i in range(n):
            key,mask=pair(f)
            surface=parts.setdefault(key,{})
            def push(k,a):surface.setdefault(k,[]).append(a)
            verts=xyz(load(f).reshape(-1,3))
            push('p',verts)
            push('n',xyz(load(f).reshape(-1,3)))
            push('f',load(f,'<i4').reshape(-1,3)[:,::-1]+counts.get(key,0))
            counts[key]=counts.get(key,0)+len(verts)
            if mask&1:push('uv',load(f).reshape(-1,2))
            if mask&2:push('uv2',load(f).reshape(-1,2))
            if mask&4:load(f)
            if mask&8:push('colors',load(f).reshape(-1,4))
    for k,data in parts.items():
        pack={a:np.vstack(m) for a,m in data.items()}
        np.savez(dst/('layer%d.npz'%k),**pack)
        print(name,k,len(pack['f']))
def plants():
    parts={}
    J=np.asarray([[1,0,0],[0,0,1],[0,-1,0]],'f')
    with (src/'stands.dat').open('rb') as f:
        n,version=pair(f)
        assert version==1
        for i in range(n):
            kind,zone=pair(f)
            data=load(f).reshape(-1,16 if kind<4 else 12)
            matrix=data[:,:12].reshape(-1,3,4)
            position=xyz(matrix[:,:,3])
            rot=J.T@matrix[:,:,:3]@J
            scale=np.linalg.norm(rot,axis=1)
            angles=Rotation.from_matrix(rot/scale[:,None,:]).as_euler('xyz')
            code=kind*10+zone
            parts.setdefault(code,[]).append(np.c_[position,angles,scale])
    rows={str(k):np.asarray(np.vstack(v),dtype='f') for k,v in parts.items()}
    np.savez(dst/'points.npz',**rows)
    print("Instances",sum(map(len,rows.values())))
for key in ('terrain','surface','buildings'):merge(key)
plants()
