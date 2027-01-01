"""Body surface of the saloon as one smooth implicit function, with the tools to
mesh it and to cut shut lines, lamps and windows into it exactly.
Metres, +X right, +Y forward, +Z up, origin on the ground between the axles.
Only numpy, so it runs inside and outside of Blender."""
import numpy as np
from concurrent.futures import ThreadPoolExecutor
POOL=ThreadPoolExecutor(6)
A=1.4805                                   # half wheelbase
HUB_F=(A,.345);HUB_R=(-A,.345)
def step(a,b,x):
    t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def smax(a,b,k):
    """Maximum with a rounded transition of width k, smooth up to curvature."""
    h=np.maximum(k-np.abs(a-b),0)/k
    return np.maximum(a,b)+h*h*h*k/6
def smin(a,b,k):return -smax(-a,-b,k)
class Curve:
    """Smoothing spline through measured points, fair enough for reflections."""
    def __init__(s,pts,lam=1e-5,n=240,weight=None):
        p=np.array(sorted(pts),float);x,y=p.T;s.a,s.b=x[0],x[-1];s.h=(s.b-s.a)/(n-1)
        u=(x-s.a)/s.h;i=np.minimum(u.astype(int),n-2);f=u-i
        M=np.zeros((n,n));r=np.zeros(n)
        for k in range(len(x)):
            v=np.zeros(n);v[i[k]]=1-f[k];v[i[k]+1]=f[k];M+=np.outer(v,v);r+=v*y[k]
        D=(np.eye(n,k=1)-2*np.eye(n)+np.eye(n,k=-1))[1:-1]/s.h**2
        s.v=np.linalg.solve(M+lam*s.h*D.T@D+1e-12*np.eye(n),r)
        s.v=np.r_[3*s.v[0]-3*s.v[1]+s.v[2] if 0 else 2*s.v[0]-s.v[1],s.v,2*s.v[-1]-s.v[-2]]
    def __call__(s,x):
        x=np.asarray(x,float);u=np.clip((x-s.a)/s.h,0,len(s.v)-3-1e-9);i=u.astype(int);f=u-i
        p0,p1,p2,p3=(s.v[i+k] for k in range(4))
        r=p1+.5*f*(p2-p0+f*(2*p0-5*p1+4*p2-p3+f*(3*(p1-p2)+p3-p0)))
        end=(s.v[2]-s.v[1])/s.h;tail=(s.v[-2]-s.v[-3])/s.h
        return r+np.minimum(x-s.a,0)*end+np.maximum(x-s.b,0)*tail
# ---- measured on the photographs -----------------------------------------
TOP=Curve([(2.40,.60),(2.32,.685),(2.224,.748),(2.183,.784),(2.141,.812),(2.059,.852),(1.976,.882),(1.893,.902),(1.811,.920),(1.645,.949),(1.397,.985),(1.067,1.012),(.955,1.018),(.75,1.030),(.3,1.080),(-.09,1.105),(-.67,1.125),(-1.44,1.137),(-2.0,1.119),(-2.158,1.088),(-2.323,1.058),(-2.447,1.041),(-2.55,1.030)],2e-7)
ROOF=Curve([(1.15,.835),(.95,.953),(.806,1.040),(.736,1.081),(.653,1.129),(.570,1.179),(.488,1.227),(.405,1.273),(.322,1.316),(.240,1.354),(.157,1.387),(.074,1.413),(-.008,1.433),(-.091,1.446),(-.174,1.455),(-.339,1.465),(-.504,1.469),(-.649,1.470),(-.752,1.468),(-.918,1.460),(-1.083,1.445),(-1.207,1.427),(-1.331,1.400),(-1.496,1.350),(-1.662,1.287),(-1.827,1.216),(-1.993,1.139),(-2.055,1.110),(-2.3,.995)],4e-7)
NOSE=Curve([(.17,2.245),(.20,2.27),(.25,2.290),(.353,2.297),(.469,2.303),(.498,2.299),(.581,2.286),(.68,2.262),(.735,2.243),(.775,2.215),(.85,2.15),(1.0,2.02)],1e-6)
TAIL=Curve([(.26,-2.53),(.292,-2.580),(.312,-2.612),(.354,-2.633),(.45,-2.622),(.54,-2.621),(.581,-2.612),(.664,-2.592),(.788,-2.563),(.85,-2.552),(.94,-2.530),(.99,-2.509),(1.04,-2.480),(1.12,-2.44)],1e-6)
PLAN=Curve([(2.5,.7514),(2.1,.8167),(1.85,.863),(1.7,.8790),(1.48,.9075),(1.1,.9233),(.5,.9295),(0,.935),(-.7,.9366),(-1.48,.9353),(-1.8,.9324),(-2.08,.9075),(-2.3,.8676),(-2.5,.8079),(-2.75,.7116)],3e-5)
SECT=Curve([(.10,.075),(.17,.052),(.20,.044),(.25,.046),(.30,.046),(.40,.032),(.55,.0085),(.66,.0),(.75,.0015),(.86,.0452),(.95,.1059),(1.03,.1399),(1.15,.2236)],4e-6)
BELLY=Curve([(2.5,.290),(2.3,.278),(2.1,.252),(1.95,.215),(1.8,.184),(1.,.172),(-1.,.175),(-1.85,.212),(-2.3,.262),(-2.6,.30),(-2.8,.33)],1e-5)
BELT=Curve([(.95,.925),(.748,.938),(.302,.969),(-.085,.993),(-.667,1.012),(-1.442,1.020),(-1.9,1.02)],1e-5)
# Crown of bonnet and boot lid across the car: CA with x squared, CB with the eighth power.
CY=(2.5,2.2,1.9,1.6,1.3,1.0,.75,.3,-1.4,-1.9,-2.2,-2.6)
CA=(.1345,.1345,.1601,.1461,.1126,.0865,.0400,.03,.03,.07,.0480,.045)
CB=(.13,.1741,.2205,.2503,.2580,.2267,.1900,.31,.33,.90,.68,.70)
# coefficients that the fit on the outlines of the photographs has found
K=dict(tf=-.0100,tr=.0561,n0=.1407,n1=.3249,n2=.8187,n3=.3506,t0=.2735,t1=.2846,g0=.8466,g1=.4984,g2=.3986,g3=.12,g4=.2127,r0=.0176,r1=.0343,r2=.02,r3=.0079,k0=.0600,k1=.045,ks=.1553)
def curves():
    global CROWN_A,CROWN_B
    CROWN_A=Curve(list(zip(CY,CA)),1e-4);CROWN_B=Curve(list(zip(CY,CB)),1e-4)
curves()
def top(x,y):
    x2=x*x;return TOP(y)-CROWN_A(y)*x2-CROWN_B(y)*x2**4
def side(y,z):
    w=PLAN(y)-SECT(z)
    w-=K['tr']*step(-1.55,-2.15,y)*step(.66,.98,z)          # the tail draws in above the waist
    w-=K['tf']*step(1.35,1.85,y)*step(.62,.86,z)
    for hy,hz in (HUB_F,HUB_R):
        r=np.hypot(y-hy,z-hz);k=step(.12,.30,z)
        w+=k*(.006*np.exp(-((r-.420)/.045)**2)+.010*step(.74,.44,r))
    # fine shoulder line from the rear door into the tail lamp
    w+=.0045*np.exp(-((z-.940-.004*y)/.032)**2)*step(-.55,-1.1,y)*step(-2.3,-1.9,y)
    return w
def nose(x,z):
    t=step(.36,.74,z);x2=np.minimum(x*x,1.2)
    return NOSE(z)-(K['n0']+K['n1']*t)*x2-(K['n2']-K['n3']*t)*x2**3
def tail(x,z):
    x2=np.minimum(x*x,1.2);return TAIL(z)+K['t0']*x2+K['t1']*x2**4
def glass_side(y,z):
    d=z-1.03
    w=K['g0']-K['g1']*d-K['g2']*np.maximum(d,0)**2
    w-=K['g3']*step(.15,1.05,y)+K['g4']*step(-.55,-2.35,y)
    return w
def roof(x,y):
    return roof_(x,y)-.005
def roof_(x,y):
    x2=x*x
    front=step(.0,.5,y);back=step(-1.3,-1.8,y)
    return ROOF(y+x2*(.19*front-.17*back))-x2*(K['r0']-K['r1']*front-K['r2']*back)-K['r3']*x2**3
def lower(p):
    x=np.sqrt(p[...,0]**2+1e-8);y,z=p[...,1],p[...,2]
    t=(z-top(x,y))/np.sqrt(1+(2*CROWN_A(y)*x+8*CROWN_B(y)*x**7)**2)
    s=x-side(y,z)
    n=(y-nose(x,z))/np.sqrt(1+(1.0*x)**2+.02)
    r=(tail(x,z)-y)/np.sqrt(1+(.44*x+2.7*x**7)**2)
    k=.10-.045*step(1.0,.7,np.abs(y-.1)/1.3)
    f=smax(t,s,K['ks']-(K['ks']-.045)*step(1.25,.75,y)*step(-2.05,-1.5,y))
    f=smax(f,n,.10);f=smax(f,r,.075)
    return smax(f,BELLY(y)-z,.05)
def cabin(p):
    x=np.sqrt(p[...,0]**2+1e-8);y,z=p[...,1],p[...,2]
    e=1e-3;sl=(ROOF(y+e)-ROOF(y-e))/(2*e)
    t=(z-roof(x,y))/np.sqrt(1+sl*sl+.01)
    s=(x-glass_side(y,z))/1.10
    f=smax(t,s,K['k0']+K['k1']*step(-1.2,-1.9,y))
    return smax(f,.90-z,.02)
def spread(f,p,size=12000):
    """f in pieces on several threads. The result is the same as in one go."""
    if p.ndim!=2 or len(p)<2*size:return f(p)
    return np.concatenate(list(POOL.map(f,np.array_split(p,len(p)//size))))
def body(p):return spread(body_,p)
def body_(p):
    y=p[...,1]
    return smin(lower(p),cabin(p),.012+.13*step(-1.5,-1.95,y)+.03*step(.55,.9,y)+.085*step(.60,.76,np.abs(p[...,0]))*step(-1.95,-1.5,y)*step(.80,.45,y))
def grad(f,p,e=4e-4):
    g=np.empty(p.shape)
    for k in range(3):
        d=np.zeros(3);d[k]=e;g[...,k]=(f(p+d)-f(p-d))/(2*e)
    return g
def settle(f,p,n=4):
    """Moves points onto the surface, returns points and unit normals."""
    for _ in range(n):
        g=grad(f,p);p=p-(f(p)/np.maximum((g*g).sum(-1),1e-6))[...,None]*g
    g=grad(f,p);return p,g/np.linalg.norm(g,axis=-1,keepdims=True)
def nets(f,lo,hi,h):
    """Surface nets. The first x plane pair straddles the middle of the car."""
    n=np.ceil((np.array(hi)-lo)/h-1e-6).astype(int)+1
    ax=[lo[k]+h*np.arange(n[k]) for k in range(3)]
    v=np.empty(n)
    for i in range(0,n[0],8):
        g=np.stack(np.meshgrid(ax[0][i:i+8],ax[1],ax[2],indexing='ij'),-1);v[i:i+8]=f(g)
    inside=v<0;c=np.zeros(n-1,int)
    for a in (0,1):
        for b in (0,1):
            for d in (0,1):c+=inside[a:n[0]-1+a,b:n[1]-1+b,d:n[2]-1+d]
    cell=(c>0)&(c<8);idx=np.full(n-1,-1);idx[cell]=np.arange(cell.sum())
    ijk=np.argwhere(cell);s=np.zeros((len(ijk),3));w=np.zeros(len(ijk))
    for axis in range(3):
        o=[k for k in range(3) if k!=axis]
        for a in (0,1):
            for b in (0,1):
                q=ijk.copy();q[:,o[0]]+=a;q[:,o[1]]+=b;r=q.copy();r[:,axis]+=1
                va,vb=v[tuple(q.T)],v[tuple(r.T)];hit=(va<0)!=(vb<0)
                t=np.where(hit,va/np.where(hit,va-vb,1),0);pt=q.astype(float);pt[:,axis]+=t
                s+=pt*hit[:,None];w+=hit
    V=np.array(lo)+h*s/w[:,None];Q=[]
    for axis in range(3):
        b,c_=(axis+1)%3,(axis+2)%3
        a0=np.take(inside,range(n[axis]-1),axis);a1=np.take(inside,range(1,n[axis]),axis)
        e=np.argwhere(a0!=a1);ok=(e[:,b]>0)&(e[:,c_]>0)&(e[:,b]<n[b]-1)&(e[:,c_]<n[c_]-1);e=e[ok]
        def at(db,dc):
            q=e.copy();q[:,b]-=db;q[:,c_]-=dc;return idx[tuple(q.T)]
        q=np.stack([at(1,1),at(0,1),at(0,0),at(1,0)],1);flip=~a0[tuple(e.T)];q[flip]=q[flip][:,::-1];Q.append(q)
    return V,np.concatenate(Q)
def relax(f,V,Q,rounds=6,pin=None):
    e=np.concatenate([Q[:,[i,(i+1)%4]] for i in range(4)]);cnt=np.zeros(len(V));np.add.at(cnt,e[:,0],1);np.add.at(cnt,e[:,1],1)
    mid=np.abs(V[:,0])<1e-9
    for _ in range(rounds):
        s=np.zeros_like(V);np.add.at(s,e[:,0],V[e[:,1]]);np.add.at(s,e[:,1],V[e[:,0]])
        V=V+.5*(s/cnt[:,None]-V);V[mid,0]=0;V,N=settle(f,V,2);V[mid,0]=0
    return V,N
def triangles(V,Q):
    a=np.linalg.norm(V[Q[:,0]]-V[Q[:,2]],axis=1)<np.linalg.norm(V[Q[:,1]]-V[Q[:,3]],axis=1)
    return np.concatenate([np.where(a[:,None],Q[:,[0,1,2]],Q[:,[0,1,3]]),np.where(a[:,None],Q[:,[0,2,3]],Q[:,[1,2,3]])])
class Skin:
    """Triangles on the surface with a label per face. Cuts follow zero lines."""
    def __init__(s,f,V,N,F):s.f,s.V,s.N,s.F=f,V,N,F;s.tag=np.zeros(len(F),int)
    def mid(s):return s.V[s.F].mean(1)
    def split(s,mark,where):
        """New vertices on marked edges (face corner i to i+1) at parameter where."""
        F=s.F;E=np.stack([F,np.roll(F,-1,1)],2);hit=E[mark];k=np.sort(hit,1)
        u,first,inv=np.unique(k[:,0]*(len(s.V)+1)+k[:,1],return_index=True,return_inverse=True)
        t=where[mark][first];a,b=hit[first].T;p=s.V[a]*(1-t[:,None])+s.V[b]*t[:,None]
        mid=(np.abs(s.V[a][:,0])<1e-9)&(np.abs(s.V[b][:,0])<1e-9);p,n=settle(s.f,p,3);p[mid,0]=0
        new=np.full(F.shape,-1);new[mark]=len(s.V)+inv.reshape(-1)
        s.V=np.concatenate([s.V,p]);s.N=np.concatenate([s.N,n]);out=[];tag=[]
        c=mark.sum(1)
        for n_ in range(4):
            f=c==n_
            if not f.any():continue
            G,M=F[f],new[f];T=s.tag[f]
            if n_==0:out.append(G);tag.append(T);continue
            if n_==3:
                for t_ in ((G[:,0],M[:,0],M[:,2]),(G[:,1],M[:,1],M[:,0]),(G[:,2],M[:,2],M[:,1]),(M[:,0],M[:,1],M[:,2])):out.append(np.stack(t_,1));tag.append(T)
                continue
            # rotate so that the marked edges come first
            m=mark[f];r=np.argmax(m,1) if n_==1 else np.where(m[:,0]&m[:,1],0,np.where(m[:,1]&m[:,2],1,2))
            o=(np.arange(3)[None]+r[:,None])%3;G=np.take_along_axis(G,o,1);M=np.take_along_axis(M,o,1)
            if n_==1:
                for t_ in ((G[:,0],M[:,0],G[:,2]),(M[:,0],G[:,1],G[:,2])):out.append(np.stack(t_,1));tag.append(T)
            else:
                out.append(np.stack((M[:,0],G[:,1],M[:,1]),1));tag.append(T)
                d=np.linalg.norm(s.V[G[:,0]]-s.V[M[:,1]],axis=1)<np.linalg.norm(s.V[M[:,0]]-s.V[G[:,2]],axis=1)
                q1=np.where(d[:,None],np.stack((G[:,0],M[:,0],M[:,1]),1),np.stack((G[:,0],M[:,0],G[:,2]),1))
                q2=np.where(d[:,None],np.stack((G[:,0],M[:,1],G[:,2]),1),np.stack((M[:,0],M[:,1],G[:,2]),1));out+=[q1,q2];tag+=[T,T]
        s.F=np.concatenate(out);s.tag=np.concatenate(tag)
    def value(s,g,area):
        """g at all vertices of the chosen faces, elsewhere far away."""
        v=np.full(len(s.V),9.);i=np.unique(s.F[area]);v[i]=g(s.V[i]);return v
    def refine(s,g,area,size,near=1.):
        """Halves long edges close to the line g=0 until they are shorter than size."""
        for _ in range(6):
            a=area(s);v=s.value(g,a);f=s.F;L=np.linalg.norm(s.V[f]-s.V[np.roll(f,-1,1)],axis=2)
            d=np.abs(v[f]).min(1)[:,None]<near*np.maximum(L.max(1)[:,None],size)
            m=(L>size)&d&a[:,None]
            if not m.any():return
            # the neighbour on the other side of the edge gets the same point
            e=np.sort(np.stack([f,np.roll(f,-1,1)],2),2);k=e[...,0]*(len(s.V)+1)+e[...,1];m=np.isin(k,k[m])
            s.split(m,np.full(m.shape,.5))
    def cut(s,g,area,size=None):
        """Cuts along g=0. Returns a mask of the faces with g<0 inside the area."""
        if size:s.refine(g,area,size)
        a=area(s);v=s.value(g,a);i=np.unique(s.F[a]);L=np.linalg.norm(s.V[s.F]-s.V[np.roll(s.F,-1,1)],axis=2).min()
        snap=np.zeros(len(v),bool);snap[i]=np.abs(v[i])<4e-5;v[snap]=0
        f=s.F;va,vb=v[f],v[np.roll(f,-1,1)];m=(va*vb<0)&(np.abs(va)<5)&(np.abs(vb)<5)
        e=np.sort(np.stack([f,np.roll(f,-1,1)],2),2);k=e[...,0]*(len(s.V)+1)+e[...,1]
        good=np.isin(k,k[m&a[:,None]])&m
        s.split(good,np.where(good,va/np.where(good,va-vb,1),.5))
        return s.inside(g,area)
    def inside(s,g,area):
        a=area(s);r=np.zeros(len(s.F),bool);r[a]=g(s.mid()[a])<0;return r
def base(h=.021):
    V,Q=nets(body,np.array([-h*64.5,-2.72,.10]),np.array([h*.5,2.40,1.56]),h)
    V[np.abs(V[:,0])<h*.49,0]=0
    V,N=settle(body,V,5);V[np.abs(V[:,0])<h*.3,0]=0
    V,N=relax(body,V,Q);return Skin(body,V,N,triangles(V,Q))
