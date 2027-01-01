"""Shared numeric operations for the Eifel data pipeline.
Authoring space uses +X east, +Y north and +Z up, in metres.
"""
from pathlib import Path
import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter1d as gf
from scipy.interpolate import CubicSpline
from pyproj import Transformer
import json
SRC=Path(__file__).parent
ROOT=SRC.parents[1]
GEO=ROOT/'geo'
CACHE=GEO/'cache'
OUT=ROOT/'game'/'assets'/'eifel'
OUT.mkdir(exist_ok=True,parents=True)
E,N,H=355000,5580500,450
TARGET=20832.
def norm(x):return np.linalg.norm(x,axis=-1)
def unit(x):return x/np.maximum(1e-10,norm(x)[...,None])
def smooth(x):
    y=np.clip(x,0,1)
    return y*y*(3-2*y)
def roll(a,d):return np.roll(a,d,axis=0)
def filt(a,sig):return gf(a,sig,axis=0,mode='wrap')
def ground_at(x,y,key='ground',order=1):
    a=grid(key)
    return map_coordinates(a,[y+3499.5,x+3999.5],order=order,mode='nearest').astype('f')*(.25 if key=='canopy' else 1.)
def grid(key):
    if key not in tables:tables[key]=np.load(CACHE/(key+'.npy'),mmap_mode='r')
    return tables[key]
tables={}
def sample_rgb(x,y):
    # Bilinear sampling of the 20 cm land cover survey at requested coordinates.
    xy=x.shape
    x=x.ravel();y=y.ravel()
    tx=np.floor((x+E)/2000).astype(int)*2
    ty=np.floor((y+N)/2000).astype(int)*2
    idx=tx*10000+ty
    rgb=np.zeros((len(idx),3),np.uint8)
    for k in np.unique(idx):
        i,j=divmod(k,10000)
        file=CACHE/'layers'/('%d_%d.npy'%(i,j))
        if not file.exists():continue
        tile=grid('layers/'+file.stem)
        sel=np.flatnonzero(idx==k)
        col=(x[sel]+E-1000*i)*5-.5
        row=(y[sel]+N-1000*j)*5-.5
        for c in range(3):rgb[sel,c]=map_coordinates(tile[:,:,c],[row,col],order=1,mode='nearest')
    return rgb.reshape((*xy,3))
def godot(v):
    return v[...,[0,2,1]]*np.array([1.,1.,-1.],np.float32)
def loadline():
    d=json.loads((SRC/'route.json').read_text('utf8'))
    tf=Transformer.from_crs(4326,25832,always_xy=True).transform
    knots=[];segments=[]
    for w in d['ways']:
        segments.append((len(knots),w))
        knots.extend([tf(x,y) for x,y in w['points'][:-1]])
    pts=np.asarray(knots+[knots[0]])-[E,N]
    arc=np.r_[0,np.cumsum(norm(np.diff(pts,axis=0)))]
    line=CubicSpline(arc,pts,bc_type='periodic')
    length=arc[-1]
    n=int(round(length*2.))
    u=np.arange(n)*length/n
    xy=line(u)
    at_start=np.argmin(norm(xy-np.array(tf(*d['timing']))+[E,N]))
    centers=np.asarray([arc[i] for i,w in segments])
    idx=np.searchsorted(centers,u,side="right")-1
    w=np.array([way["width"] for i,way in segments])[idx]
    bridge=np.array([way["bridge"] for i,way in segments])[idx]
    return xy,u,length,at_start,w,bridge,idx,segments
def forward(v):
    return unit(roll(v,-1)-roll(v,1))
def lateral(dir):
    return dir[:,[1,0]]*[1,-1]
def read():
    return dict(np.load(CACHE/'profile.npz'))

