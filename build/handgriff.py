"""Grip of the driver's right hand. Starts from the CC0 hand in source/mensch,
finds its joints and closes the fingers around the real steering wheel meshes.
Result: build/source/mensch/griff_a.npz, griff_b.npz and griff_c.npz, read by lenkhand.py.
Hand frame in metres: +X thumb side, +Y back of the hand, +Z along the fingers."""
import bpy,sys,heapq,time
import numpy as np
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
HERE=Path(__file__).resolve().parent
SRC=HERE/'source'/'mensch';MODELS=HERE.parent/'game/assets/models'
def unit(v):return v/np.linalg.norm(v)
D=np.load(SRC/'hand.npz');raw=D['v'].astype(float);F=D['f']
# source: fingers -Z, back of the hand -Y, thumb +X
V=np.stack([raw[:,0],-raw[:,1],-raw[:,2]],1)
FING=('Zeige','Mittel','Ring','Klein')
# ---------- joints ----------
adj=[[] for _ in V]
for q in F:
    for a,b in zip(q,np.roll(q,-1)):
        l=float(np.linalg.norm(V[a]-V[b]));adj[a].append((b,l));adj[b].append((a,l))
start=np.flatnonzero(V[:,2]<V[:,2].min()+.06)
dist=np.full(len(V),1e9);dist[start]=0;heap=[(0.,int(i)) for i in start]
while heap:
    x,i=heapq.heappop(heap)
    if x>dist[i]:continue
    for j,l in adj[i]:
        if x+l<dist[j]:dist[j]=x+l;heapq.heappush(heap,(x+l,int(j)))
def islands(mask):
    left=set(np.flatnonzero(mask).tolist());r=[]
    while left:
        st=[left.pop()];c=[st[0]]
        while st:
            for j,_ in adj[st.pop()]:
                if j in left:left.remove(j);st.append(j);c.append(j)
        if len(c)>25:r.append(np.array(c))
    return r
thumb=four=None
for t in np.arange(.03,.2,.0015):
    c=islands(dist>t)
    if len(c)==2 and thumb is None:thumb=max(c,key=lambda s:V[s,0].mean())
    if thumb is not None:
        c=[s for s in c if not np.intersect1d(s,thumb).size]
        if len(c)==4:four=sorted(c,key=lambda s:-V[s,0].mean());break
assert four is not None,'fingers not separated'
def line(s,n=14):
    """Centre line and radius of one finger, root to tip."""
    p=V[s];c=p.mean(0);d=np.linalg.svd(p-c)[2][0];d=d*np.sign(d[2])
    for _ in range(2):
        u=(p-c)@d;e=np.linspace(u.min(),u.max(),n+1);m=[];r=[]
        for a,b in zip(e[:-1],e[1:]):
            q=p[(u>=a-.002)&(u<=b+.002)];k=(q.max(0)+q.min(0))/2;m.append(k);r.append(np.median(np.linalg.norm((q-k)-np.outer((q-k)@d,d),axis=1)))
        m=np.array(m)
    tip=p[np.argmax(u)];return m,np.array(r),tip,d
joints={};radius={}
wrist_z=None
for name,s in zip(FING,four):
    m,r,tip,d=line(s);web=m[0];L=np.linalg.norm(tip-web)
    # the knuckle lies well behind the web between the fingers
    k=web-d*L*.40;k[1]+=.0015
    full=np.linalg.norm(tip-k)
    path=np.vstack([k,m,tip]);a=np.r_[0,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
    def at(x):return np.array([np.interp(x*a[-1],a,path[:,i]) for i in range(3)])
    joints[name]=np.array([k,at(.485),at(.77),tip]);radius[name]=r
    print(name,'length %.1f mm radius %.1f-%.1f'%(full*1e3,r.max()*1e3,r[:-2].min()*1e3))
m,r,tip,d=line(thumb);L=np.linalg.norm(tip-m[0])
ip=m[0]+(tip-m[0])*.50;mcp=m[0]-d*L*.10
palm_z=min(j[0][2] for j in joints.values())
WR=np.array([V[(abs(V[:,2]-(palm_z-.085))<.004)][:,i].mean() for i in range(3)])
cmc=WR+np.array([.021,-.006,.016])
joints['Daumen']=np.array([cmc,mcp,ip,tip])
print('WRIST',WR.round(3),'thumb',joints['Daumen'].round(3).tolist())
NAMES=['Hand']+[f+str(i) for f in ('Daumen',)+FING for i in range(3)]
HEAD=np.vstack([WR]+[joints[f][:3] for f in ('Daumen',)+FING]);TAIL=np.vstack([joints['Mittel'][0]]+[joints[f][1:] for f in ('Daumen',)+FING])
PARENT=np.array([-1]+[0 if i==0 else 1+3*k+i-1 for k in range(5) for i in range(3)])
# bending axis of each joint: curls towards the palm
AXIS=np.zeros((16,3))
AXIS[0]=(1,0,0)
for k,f in enumerate(('Daumen',)+FING):
    for i in range(3):
        b=1+3*k+i;d=unit(TAIL[b]-HEAD[b])
        if f=='Daumen':
            # the thumb nail looks sideways, it bends towards the fingers
            n=unit(np.array((.62,.62,.0)));AXIS[b]=unit(np.cross(n,d))
        else:AXIS[b]=unit(np.cross(np.array((0.,1,0)),d))
# ---------- skin ----------
def seg(p,a,b):
    d=b-a;t=np.clip((p-a)@d/(d@d),0,1);return np.linalg.norm(p-(a+t[:,None]*d),axis=1),t
W=np.zeros((len(V),16));own=np.full(len(V),-1)
own[thumb]=0
for k,s in enumerate(four):own[s]=k+1
def sstep(a,b,x):t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
for k,f in enumerate(('Daumen',)+FING):
    j=joints[f]
    near=np.min([seg(V,j[i],j[i+1])[0] for i in range(3)],0)
    for i in range(3):pass
    # weight of everything beyond joint i, blended across the joint
    beyond=[]
    for i in range(3):
        d=unit((j[i+1]-j[i])+(0 if i==0 else (j[i]-j[i-1])));u=(V-j[i])@d;w=(.011,.0065,.005)[i] if k else (.018,.009,.006)[i];beyond.append(sstep(-w,w,u))
    reach=np.where(own==k,1.,0.)
    # the knuckle region belongs to the nearest finger with a soft border
    side=np.exp(-(np.maximum(0,near-.010)/.0075)**2)
    root=np.where(own==k,1.,np.where(own>=0,0.,side*(.9 if k else .85)))
    b0=beyond[0]*root;tipward=np.where(own==k,1,root if k==0 else 0);b1=np.minimum(b0,beyond[1]*tipward);b2=np.minimum(b1,beyond[2]*np.where(own==k,1,0))
    W[:,1+3*k]=b0-b1;W[:,2+3*k]=b1-b2;W[:,3+3*k]=b2
tot=W[:,1:].sum(1);over=np.maximum(1,tot);W[:,1:]/=over[:,None];W[:,0]=1-W[:,1:].sum(1)
A=np.zeros((len(V),len(V)),np.float32) if len(V)<4000 else None
for i,l in enumerate(adj):
    for j,_ in l:A[i,j]=1
A/=A.sum(1)[:,None]
for _ in range(3):W=.5*W+.5*(A@W)
# the ball of the thumb moves as one soft mass
soft=np.exp(-(np.linalg.norm(V-joints['Daumen'][1],axis=1)/.036)**2)[:,None]
for _ in range(26):W=W+soft*.6*((A@W)-W)
W/=W.sum(1)[:,None]
# ---------- kinematics ----------
def rot(ax,an):
    ax=np.asarray(ax);an=np.asarray(an)[...,None,None];K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]);return np.eye(3)+np.sin(an)*K+(1-np.cos(an))*(K@K)
def euler(r):return rot((0,1,0),r[...,1])@rot((1,0,0),r[...,0])@rot((0,0,1),r[...,2])
# parameters: 0-2 position, 3-5 rotation, then per finger flex0, spread, flex1, flex2 (thumb adds a twist)
N=6+5+16
def fk(P,base):
    """Batch of parameter rows to 16 world matrices (rotation, translation)."""
    n=len(P);R=np.empty((n,16,3,3));T=np.empty((n,16,3))
    R[:,0]=base[0]@euler(P[:,3:6]);T[:,0]=base[1]+P[:,:3]
    for k in range(5):
        q=P[:,6:11] if k==0 else P[:,11+4*(k-1):15+4*(k-1)]
        for i in range(3):
            b=1+3*k+i;p=PARENT[b];L=rot(AXIS[b],q[:,(0,2,3)[i]])
            if i==0:
                L=rot((0,1,0),q[:,1])@L
                if k==0:L=L@rot(unit(TAIL[b]-HEAD[b]),q[:,4])
            R[:,b]=R[:,p]@L;T[:,b]=T[:,p]+np.einsum('nij,j->ni',R[:,p],HEAD[b]-HEAD[p])
    return R,T
def skin(P,base,idx):
    R,T=fk(P,base);v=V[idx][:,None]-HEAD[None]            # points relative to every joint
    x=np.einsum('nbij,vbj->nvbi',R,v)+T[:,None];return np.einsum('nvbi,vb->nvi',x,W[idx])
# ---------- steering wheels ----------
def wheel(name,key):
    bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(MODELS/(name+'.glb')))
    o=bpy.data.objects['Lenkrad'];bpy.context.view_layer.update();c=o.matrix_world.translation
    v=[o.matrix_world@p.co-c for p in o.data.vertices];f=[list(p.vertices) for p in o.data.polygons]
    tree=BVHTree.FromPolygons(v,f)
    lo=np.array((.045,-.075,-.13));st=.003;n=np.array((62,64,88));g=np.empty(n)
    for i in range(n[0]):
        for j in range(n[1]):
            for k in range(n[2]):
                p=Vector(lo+st*np.array((i,j,k)));q,m,_,d=tree.find_nearest(p);g[i,j,k]=d
    # inside or outside by ray parity from three directions
    ins=np.zeros(n,np.int8)
    def cast(p,d):
        hits=0;o_=p.copy()
        while hits<40:
            q=tree.ray_cast(o_,d)
            if q[0] is None:break
            hits+=1;o_=q[0]+d*1e-5
        return hits&1
    dirs=[Vector((.013,.017,1)).normalized(),Vector((.011,1,.019)).normalized(),Vector((1,.012,.021)).normalized()]
    near=np.argwhere(g<.02)
    for i,j,k in near:
        p=Vector(lo+st*np.array((i,j,k)));ins[i,j,k]=sum(cast(p,d) for d in dirs)>=2
    return lo,st,np.where(ins,-g,g)
def field(w,x):
    lo,st,g=w;u=np.clip((x-lo)/st,0,np.array(g.shape)-1.001);i=u.astype(int);f=u-i;r=0
    for a in (0,1):
        for b in (0,1):
            for c in (0,1):r=r+g[i[...,0]+a,i[...,1]+b,i[...,2]+c]*np.abs(1-a-f[...,0])*np.abs(1-b-f[...,1])*np.abs(1-c-f[...,2])
    return r
LOW=np.array([-.05]*3+[-.7]*3+[-.35,-.5,-.1,-.1,-.22]+[-.25,-.22,.0,.0]*4)
HIGH=np.array([.05]*3+[.7]*3+[.9,.36,.75,.62,.30]+[1.55,.22,1.75,1.15]*4)
nrm=np.zeros_like(V)
for q in F:
    c=np.cross(V[q[1]]-V[q[0]],V[q[2]]-V[q[0]]);nrm[q]+=c
nrm/=np.linalg.norm(nrm,axis=1)[:,None]
if (nrm*(V-V.mean(0))).sum()<0:nrm=-nrm
def pad(bones,test):
    b=W.argmax(1);return np.flatnonzero(np.isin(b,bones)&test)
inner=nrm[:,1]<-.55
PADS=[pad([1+3*k+1],inner) for k in (2,3,4)]+[pad([1+3*k+2],inner) for k in (2,3,4)]
PALM=pad([0],inner&(V[:,2]>WR[2]+.055)&(V[:,0]<joints['Zeige'][0][0]+.006))
THUMB=pad([3],(nrm@unit(np.array((-.62,-.62,0))))>.55)
INDEX=pad([6],inner)
def solve(w,base,start,paddle,tip,rest,steps=330):
    P=start.copy();m=np.zeros(N);s=np.zeros(N);rng=np.random.default_rng(1)
    body=np.flatnonzero(V[:,2]>WR[2]-.01);scale=np.array([.0012]*3+[.012]*3+[.02]*21)
    SK=.0012   # room for the fabric
    def cost(Q,idx,parts):
        x=skin(Q,base,idx);d=field(w,x)-SK
        c=(np.minimum(d,0)**2).sum(1)*9e4*(900/len(idx))
        o=0
        for k,n in enumerate(parts):
            dd=d[:,o:o+n];xx=x[:,o:o+n];o+=n
            if k==0:c+=6e3*np.maximum(0,np.sort(dd,1)[:,:n//3].mean(1))**2*26
            elif k<7:c+=6e3*np.maximum(0,np.sort(dd,1)[:,:max(3,n//4)].mean(1))**2*(8 if k<4 else 6)
            elif k==7:c+=6e3*np.maximum(0,np.sort(dd,1)[:,:max(3,n//4)].mean(1))**2*5+6e3*((xx.mean(1)-tip)**2).sum(1)
            else:c+=2.5e3*((xx.mean(1)-paddle)**2).sum(1)*14
        c+=(((Q-rest)/(HIGH-LOW))**2*np.array([1.5]*3+[1.2]*3+[.25]*21)).sum(1)*.35
        flex=Q[:,[12-1,15,19,23]];c+=.25*((flex[:,2:]-flex[:,1:-1])**2).sum(1)
        for a in (11,15,19,23):c+=.3*(Q[:,a+3]-.62*Q[:,a+2])**2   # the last joint follows the middle one
        return c
    sets=[PALM]+PADS+[THUMB,INDEX];fixed=np.concatenate(sets);parts=[len(x) for x in sets]
    for it in range(steps):
        idx=np.r_[fixed,rng.choice(body,520,False)]
        Q=np.repeat(P[None],2*N,0);h=scale*.25
        Q[np.arange(N),np.arange(N)]+=h;Q[N+np.arange(N),np.arange(N)]-=h
        c=cost(Q,idx,parts);g=(c[:N]-c[N:])/(2*h)*scale
        m=.85*m+.15*g;s=.97*s+.03*g*g;k=it+1
        lr=.9*(.5+.5*np.cos(np.pi*it/steps))+.03
        P=P-lr*scale*(m/(1-.85**k))/(np.sqrt(s/(1-.97**k))+1e-9);P=np.clip(P,LOW,HIGH)
    x=skin(P[None],base,body)[0];d=field(w,x);print('   deepest %.1f mm, touching %d of %d'%(d.min()*1e3,(d<.002).sum(),len(d)),'paddle miss %.1f mm'%(1e3*np.linalg.norm(skin(P[None],base,INDEX)[0].mean(0)-paddle)))
    return P
def frame(f,up,pos):
    """Hand on the wheel: fingers along f, thumb side towards up, palm crease at pos."""
    z=unit(np.array(f,float));x=unit(np.array(up,float)-z*(np.array(up)@z));y=np.cross(z,x);R=np.stack([x,y,z],1)
    crease=V[PALM].mean(0);return R,np.array(pos)-R@(crease-WR)
if __name__=='__main__':
    out=dict(v=V,f=F,uv=D['uv'],w=W,head=HEAD,tail=TAIL,axis=AXIS,parent=PARENT,names=NAMES,own=own,nrm=nrm)
    jobs={'a':('cockpit',(.176,-.008,.0),(.119,.0378,.030),(.150,-.033,.050)),'b':('lcgt3_cockpit',(.151,.008,.004),(.100,.0395,.024),(.129,-.022,.048)),'c':('eklasse_cockpit',(.173,-.004,.006),(.126,.0345,.030),(.151,-.026,.050))}
    todo=[k for k in sys.argv if k in jobs] or list(jobs)
    for key in todo:
        name,pos,paddle,tip=jobs[key]
        t=time.time();w=wheel(name,key);print(key,'field %.1f s'%(time.time()-t))
        base=frame((.30,.92,.16),(-.10,-.22,1),pos)
        rest=np.zeros(N);rest[6:11]=(.2,.0,.25,.30,.0)
        for a,(x,y) in zip((11,15,19,23),((.62,.95),(.85,1.15),(.9,1.15),(.95,1.1))):rest[a],rest[a+2],rest[a+3]=x,y,y*.62
        begin=rest.copy();begin[[11,13,14]]=(.62,.55,.30)   # the index finger passes behind the paddle
        P=solve(w,base,begin,np.array(paddle),np.array(tip),rest);R,T=fk(P[None],base)
        out.update({'p_'+key:P,'R_'+key:R[0],'T_'+key:T[0],'skin_'+key:skin(P[None],base,np.arange(len(V)))[0]})
        print(key,'%.1f s'%(time.time()-t),np.round(P,2).tolist())
        np.savez_compressed(SRC/('griff_%s.npz'%key),**{k:v for k,v in out.items() if k.endswith('_'+key) or '_' not in k})
