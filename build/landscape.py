"""Silbersee. Closed, arc-length sampled racing line, tapered banks and alpine terrain."""
from pathlib import Path
import math, struct
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'game'/'assets'
rand=np.random.default_rng(7633)
knots=np.array([
    (0,0,15),(0,128,15),(-4,206,15.4),(-25,282,17.4),(-53,372,20.2),(-34,441,24.3),
    (20,470,27),(107,474,30),(196,512,35),(287,580,40),(360,574,44),(398,502,49),
    (383,436,52.4),(356,366,54),(375,310,51),(460,284,46),(528,255,41),
    (573,193,35),(558,131,31),(499,93,27),(423,38,23),(410,-28,20),(469,-108,19),
    (521,-194,16),(519,-285,12.5),(464,-391,9.5),(386,-421,10),(323,-390,13),
    (304,-334,16),(317,-264,20),(286,-194,23),(221,-174,23),
    (169,-214,20),(140,-313,18),(97,-361,16),(43,-354,15),(6,-302,15),(0,-226,15),(0,-114,15)],dtype='f')
def smooth(t):
    x=np.clip(t,0,1)
    return x*x*(3-2*x)
def spline():
    dense=[]
    for i,b in enumerate(knots):
        a,c,d=knots[i-1],knots[(i+1)%len(knots)],knots[(i+2)%len(knots)]
        l,r,q=[np.linalg.norm(w-v) for v,w in [(a,b),(b,c),(c,d)]]
        u=(c-a)*r/(l+r); v=(d-b)*r/(r+q)
        t=(np.arange(160)/160.)[:,None]
        dense.extend(b+t*(u+t*(3*(c-b)-2*u-v+t*(2*(b-c)+u+v))))
    dense=np.array(dense+[dense[0]])
    arc=np.r_[0,np.cumsum(np.linalg.norm(np.diff(dense,axis=0),axis=1))]
    total=arc[-1];N=round(total/.75)
    s=np.arange(N)*total/N
    data=np.array([np.interp(s,arc,v) for v in dense.T]).T
    fwd=np.roll(data,-1,0)-np.roll(data,1,0)
    fwd/=np.linalg.norm(fwd,axis=1)[:,None]
    right=np.stack([fwd[:,1],-fwd[:,0],fwd[:,0]*0],axis=1)
    right/=np.linalg.norm(right,axis=1)[:,None]
    bend=np.sum(right*(np.roll(fwd,-9,0)-np.roll(fwd,9,0)),axis=1)/(18*total/N)
    for i in [3,6,9,12]:
        bend=(np.roll(bend,-i)+np.roll(bend,i)+bend*2)/4.
    bank=-np.tanh(bend*93)*.056
    bank*=smooth((np.minimum(s,total-s)-164)/110)
    right=right*np.cos(bank)[:,None]+np.cross(right,fwd)*np.sin(bank)[:,None]
    print('arc length',round(total,3),'m, bend radius min',round(1/max(abs(bend)),1),'m')
    for i,k in enumerate(knots):
        print(i,round(arc[i*160]),k)
    return np.concatenate([data,fwd,right,bend[:,None]],axis=1),total
def godot(v):
    return v[:,[0,2,1]]*[1,1,-1]
path,length=spline()
with (OUT/'course.dat').open('wb') as f:
    f.write(struct.pack('<If',len(path),length))
    np.concatenate([godot(path[:,0:3]),godot(path[:,3:6]),godot(path[:,6:9]),path[:,9:10]],axis=1).astype('<f4').tofile(f)
# Fine road shoulders transitioning into a lower resolution mountain landscape.
def axis(start):
    t=np.arange(1,161,dtype='f')
    d=t*2.5+.162*t**2
    return np.r_[start-d[::-1],np.arange(513)*2.5+start,start+1280+d].astype('f')
xx=axis(-350)
yy=axis(-565)
X,Y=np.meshgrid(xx,yy)
table=rand.uniform(-1,1,(512,512)).astype('f')
def noise(x,y,s,k=0):
    a=x/s+101.2*k
    b=y/s-211.8*k
    i,j=np.floor(a).astype('i'),np.floor(b).astype('i')
    ha=smooth(a-i.astype('f'));hb=smooth(b-j.astype('f'))
    return (table[j%512,i%512]*(1-ha)+table[j%512,(i+1)%512]*ha)*(1-hb)+(table[(j+1)%512,i%512]*(1-ha)+table[(j+1)%512,(i+1)%512]*ha)*hb
def fbm(x,y,s,n,rough=.52):
    return sum(noise(x,y,s/(2.021**j),j)*(rough**j) for j in range(n))
def peak(x,y,r):
    return np.exp(-((X-x)**2+(Y-y)**2)/r**2)
# Distant massifs. Domain-warped ridges and cirques, surrounded by closer wooded foothills.
u=X+48*fbm(X,Y,387,5)
v=Y+49*fbm(Y,X,420,5)
def ridged():
    z=X*0;w=1
    for i in range(8):
        ridge=(1-np.abs(noise(u,v,890/2.09**i,i+7)))**2
        ridge*=w
        z+=ridge*.525**i
        w=np.clip(2.18*ridge,.26,1)
    return z
ridge=ridged()
radius=np.sqrt((X-225)**2+(Y-61)**2)
distant=smooth((radius-890)/1400)
mtn=(39+ridge*201+fbm(u,v,1420,4)*69)*distant
for x,y,h,r in [(-2310,1380,1120,1120),(-1180,1990,852,874),(135,2680,821,998),(1780,1260,855,995),
                (2240,-1820,1164,930),(-934,-2171,987,867),(-2796,-847,1320,840),(465,-1628,526,728)]:
    crag=np.clip(1-np.sqrt((u-x)**2+(v-y)**2)/r,0,1)
    mtn+=h*crag**1.39*(.216+.108*ridge)
small=fbm(X,Y,97,6)
medium=fbm(X,Y,240,7)
land=22+small*6+medium*20+ridge*7+smooth((radius-428)/697)*(35+medium*31+ridge*15)
land+=peak(260,244,154)*68+peak(216,63,105)*35+peak(525,390,116)*94+peak(85,713,190)*31+peak(705,-228,107)*68
land+=peak(183,-83,107)*53+peak(75,-454,135)*43+peak(420,-287,77)*38
land+=mtn
lake=np.sqrt(((X+428)/434)**2+((Y-22)/646)**2)+small*.042
basin=-11+30*smooth((lake-.868)/.18)+np.maximum(0,(lake-.981)*130)+small*3
land=land+(np.minimum(land,basin)-land)*(1-smooth((lake-1.10)/.22))
land+=peak(-104,490,93)*36+peak(-135,-266,129)*27
land=np.maximum(land,3.8+1.15*small-15*(1-smooth((lake-.92)/.10)))
dist=np.full_like(X,1e6)
roadz=np.zeros_like(X);dside=np.zeros_like(X);idx=np.zeros_like(X,dtype='i')
for i,p in enumerate(path[::2]):
    x,y,z=p[:3]
    b=np.searchsorted(xx,[x-105,x+105]);a=np.searchsorted(yy,[y-105,y+105])
    sl=np.s_[a[0]:a[1],b[0]:b[1]]
    dx=X[sl]-x;dy=Y[sl]-y
    ds=np.hypot(dx,dy)
    m=ds<dist[sl]
    dist[sl][m]=ds[m]
    side=(dx*p[6]+dy*p[7])
    dside[sl][m]=side[m]
    roadz[sl][m]=z+side[m]*p[8]+(dx[m]*p[3]+dy[m]*p[4])*p[5]
    idx[sl][m]=i*2
s=idx*length/len(path)
s=np.where(s>length-270,s-length,s)
# retaining walls in the mountain gallery, level pit complex and the lake promontory
pit=(X>0)&(s>-187)&(s<125)&(dist<90)
stand=(X<0)&(s>-151)&(s<43)&(dist<60)
smoothwidth=np.where(pit,36,np.where(stand,27,10.6))
smoothwidth=10.6+(smoothwidth-10.6)*smooth((s+190)/35)*(1-smooth((s-50)/75))
limit=np.maximum(dist-smoothwidth,0.)
delta=land-roadz
slope=.42+smooth((np.abs(delta)-15)/40)*.74+small*.068
temp=roadz+np.clip(delta,-limit*.85,limit*slope)*smooth(limit/9)
terrain=temp+(land-temp)*smooth((dist-42)/59)
terrain-=.124*(1-smooth((dist-8.5)/2.2))
terrain-=np.maximum(0,8-dist)*.026
terrain+=np.clip(noise(X,Y,7.3)*.51+noise(X,Y,4.7,3)*.22,-1,1)*smooth((dist-11)/6)
# Keep the granular surface noise outside the garage and under the apron.
apron=(X>5)&(X<26)&(Y>-182)&(Y<98)
terrain[apron]=np.minimum(terrain[apron],roadz[apron]-.176)
# y-up world, physical normals
dy,dx=np.gradient(terrain,yy,xx)
norms=np.stack([-dx,dx*0+1,dy],axis=2)
norms/=np.linalg.norm(norms,axis=2)[:,:,None]
vertices=np.stack([X,terrain,-Y],axis=2)
with (OUT/'terrain.dat').open('wb') as f:
    n=64
    f.write(struct.pack('<II',n,((len(xx)-1)//n)**2))
    for j in range(0,len(yy)-1,n):
        for i in range(0,len(xx)-1,n):
            patch=np.s_[j:j+n+1,i:i+n+1]
            vertices[patch].astype('<f4').tofile(f)
            norms[patch].astype('<f4').tofile(f)
np.savez_compressed(ROOT/'build'/'silbersee.npz',path=path,verts=vertices,dist=dist)
def interp(a,x,y):
    i,j=np.searchsorted(xx,x)-1,np.searchsorted(yy,y)-1
    u=(x-xx[i])/(xx[i+1]-xx[i]);v=(y-yy[j])/(yy[j+1]-yy[j])
    return (a[j,i]*(1-u)+a[j,i+1]*u)*(1-v)+(a[j+1,i]*(1-u)+a[j+1,i+1]*u)*v
# instance stream: world transform + random hue, size and species
scatter=[]
def distribute(n,extent,kind):
    x=rand.uniform(200-extent,200+extent,n).astype('f')
    y=rand.uniform(70-extent,70+extent,n).astype('f')
    z=interp(terrain,x,y)
    slope=interp(norms[:,:,1],x,y)
    d=interp(dist,x,y)
    density=fbm(x,y,95,4)
    pit_area=(x<43)&(x>-32)&(y<142)&(y>-186)
    near_gallery=(x>344)&(x<573)&(y<328)&(y>219)&(d<20)
    keep=(z>1.3)&(~pit_area)&(~near_gallery)
    height=rand.uniform(.67,1.3,n)
    sel=rand.random(n)
    if kind=='forest':
        keep &= (d>13.5)&(z<362)&(slope>.671)&(density+rand.normal(0,.29,n)>-.205)&((x>-12)|(x<-99)|(y<135)|(y>205))
        larch=(noise(x,y,73,4)+rand.normal(0,.33,n)>.46)
        typ=np.where(larch,1,0)
        height*=1+np.clip(d-12,0,23)*.01
    elif kind=='rocks':
        keep &= (d>12.7)&(z<232)&(slope>.68)&((slope<.85)|(sel<.053))&((x>-12)|(y<90)|(y>270))
        height*=np.minimum(2.1,(d-10)*.22)*rand.uniform(.41,1.11,n)
        typ=np.where(sel<.5,2,3)
    elif kind=='grass':
        keep &= (d>7.72)&(d<21)&(slope>.67)
        typ=np.full(n,4)
    for a,b,c,size,ty in zip(x[keep],z[keep],-y[keep],height[keep],typ[keep]):
        scatter.append((ty,a,b,c,size,rand.uniform(-math.pi,math.pi),rand.uniform(.76,1.15)))
    print(kind,int(keep.sum()))
distribute(62300,1130,'forest')
distribute(12000,768,'rocks')
distribute(148000,653,'grass')
np.array(scatter,dtype='<f4').tofile(OUT/'scatter.dat')
print('height',terrain.min(),terrain.max())

