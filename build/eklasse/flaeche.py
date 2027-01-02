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
TOP=Curve([(-2.55,1.0133),(-2.5,1.0114),(-2.447,1.0137),(-2.4,1.0209),(-2.323,1.0416),(-2.3,1.0489),(-2.2,1.0774),(-2.158,1.0843),(-2.1,1.0908),(-2,1.1040),(-1.9,1.1159),(-1.44,1.1222),(-1.4,1.1215),(-0.7,1.1195),(-0.67,1.1192),(-0.09,1.1032),(0,1.0995),(0.3,1.0796),(0.6,1.0428),(0.75,1.0254),(0.95,1.0107),(0.955,1.0104),(1.067,1.0034),(1.1,1.0010),(1.3,0.9841),(1.397,0.9766),(1.5,0.9658),(1.645,0.9430),(1.7,0.9340),(1.811,0.9150),(1.893,0.8973),(1.9,0.8957),(1.976,0.8759),(2.059,0.8488),(2.1,0.8359),(2.141,0.8221),(2.183,0.8013),(2.2,0.7901),(2.224,0.7730),(2.28,0.7369),(2.32,0.7092),(2.4,0.6279)],6e-06)
ROOF=Curve([(1.15,.835),(.95,.953),(.806,1.040),(.736,1.081),(.653,1.129),(.570,1.179),(.488,1.227),(.405,1.273),(.322,1.316),(.240,1.354),(.157,1.387),(.074,1.413),(-.008,1.433),(-.091,1.446),(-.174,1.455),(-.339,1.465),(-.504,1.469),(-.649,1.470),(-.752,1.468),(-.918,1.460),(-1.083,1.445),(-1.207,1.427),(-1.331,1.400),(-1.496,1.350),(-1.662,1.287),(-1.827,1.216),(-1.993,1.139),(-2.055,1.110),(-2.3,.995)],4e-7)
NOSE=Curve([(0.13,2.2743),(0.2,2.2919),(0.25,2.3012),(0.35,2.3093),(0.353,2.3095),(0.45,2.3121),(0.469,2.3117),(0.498,2.3103),(0.55,2.3063),(0.581,2.3029),(0.62,2.2984),(0.68,2.2920),(0.72,2.2862),(0.735,2.2827),(0.76,2.2741),(0.775,2.2672),(0.8,2.2531),(0.85,2.2184),(0.92,2.1648),(1,2.1036)],3e-05)
TAIL=Curve([(0.26,-2.5488),(0.292,-2.5965),(0.312,-2.6188),(0.32,-2.6245),(0.354,-2.6307),(0.38,-2.6284),(0.45,-2.6345),(0.52,-2.6307),(0.54,-2.6313),(0.57,-2.6265),(0.581,-2.6204),(0.6,-2.6043),(0.64,-2.5676),(0.664,-2.5615),(0.7,-2.5684),(0.76,-2.5692),(0.788,-2.5711),(0.82,-2.5770),(0.85,-2.5846),(0.87,-2.5913),(0.9,-2.5960),(0.94,-2.5763),(0.98,-2.5568),(0.99,-2.5532),(1.02,-2.5427),(1.04,-2.5349),(1.12,-2.4993)],2e-06)
PLAN=Curve([(-2.75,0.6392),(-2.5,0.7499),(-2.4,0.7898),(-2.3,0.8257),(-2.2,0.8575),(-2.08,0.8903),(-2,0.9080),(-1.8,0.9352),(-1.5,0.9445),(-1.48,0.9445),(-1.1,0.9431),(-0.7,0.9397),(-0.5,0.9385),(0,0.9369),(0.5,0.9353),(1.1,0.9433),(1.4,0.9474),(1.48,0.9462),(1.6,0.9425),(1.7,0.9381),(1.8,0.9303),(1.85,0.9238),(1.95,0.9031),(2,0.8893),(2.1,0.8592),(2.2,0.8333),(2.5,0.7898)],0.0002)
SECT=Curve([(0.1,0.0670),(0.17,0.0423),(0.2,0.0355),(0.25,0.0302),(0.3,0.0267),(0.4,0.0118),(0.5,-0.0048),(0.55,-0.0097),(0.6,-0.0109),(0.66,-0.0068),(0.75,0.0098),(0.86,0.0423),(0.95,0.0643),(1.03,0.0608),(1.15,0.0030)],3e-05)
BELLY=Curve([(2.5,.232),(2.3,.220),(2.18,.208),(2.108,.196),(2.03,.183),(1.915,.168),(1.8,.163),(1.,.168),(-1.,.175),(-1.85,.212),(-2.3,.262),(-2.6,.30),(-2.8,.33)],1e-5)
BELT=Curve([(.95,.925),(.748,.938),(.302,.969),(-.085,.993),(-.667,1.012),(-1.442,1.020),(-1.9,1.02)],1e-5)
# Crown of bonnet and boot lid across the car: CA with x squared, CB with the eighth power.
CY=(2.5000,2.2000,1.9000,1.6000,1.3000,1.0000,0.7500,0.5000,-0.5000,-1.4000,-1.9000,-2.2000,-2.6000)
CA=(0.1174,0.1118,0.1178,0.0984,0.0661,0.0374,0.0073,-0.0025,0.0235,0.0602,0.0956,0.1042,0.1166)
CB=(0.1075,0.1454,0.1832,0.2085,0.2105,0.1789,0.1611,0.2085,0.3403,0.3278,0.3323,0.2192,0.1552)
# coefficients that the fit on the outlines of the photographs has found
K=dict(tf=-0.0102,tr=0.0565,n0=0.2171,n1=0.2225,n2=0.3382,n3=-0.0400,t0=0.1744,t1=0.2714,g0=0.8466,g1=0.4984,g2=0.3986,g3=0.1200,g4=0.2127,r0=0.0176,r1=0.0343,r2=0.0200,r3=0.0079,k0=0.0600,k1=0.0450,ks=0.1553)
def curves():
    global CROWN_A,CROWN_B
    CROWN_A=Curve(list(zip(CY,CA)),1e-4);CROWN_B=Curve(list(zip(CY,CB)),1e-4)
curves()
# The folds of the bonnet in plan, carried over from two photographs taken at an angle.
FOLD_I=Curve([(.86,.345),(1.05,.320),(1.24,.304),(1.55,.297),(1.77,.287),(1.93,.281),(2.04,.274),(2.2,.268)],1e-5)
FOLD_O=Curve([(.80,.752),(1.0,.740),(1.2,.720),(1.4,.700),(1.6,.680),(1.7,.655),(1.8,.630),(1.9,.600),(2.0,.570),(2.11,.520),(2.2,.47)],2e-5)
def ridge(u,a,inner,outer,r=.010):
    """A crest at u=0 that falls off with two different lengths, rounded with radius r."""
    return a*np.exp(-.5*((1/outer-1/inner)*u+(1/outer+1/inner)*np.sqrt(u*u+r*r)))
def crease(x,y):
    """Two folds on each side run over the bonnet. The middle lies a little lower."""
    return -step(.70,.84,y)*step(2.17,1.95,y)*(ridge(x-FOLD_I(y),.0145,.085,.25)+ridge(x-FOLD_O(y),.0125,.20,.10))
WING=.84                                   # from here on the wings fall straight into the edge
def top(x,y):
    u=np.minimum(np.abs(x),WING);x2=u*u;a,b=CROWN_A(y),CROWN_B(y);return TOP(y)-a*x2-b*x2**4-(2*a*u+8*b*u*x2**3)*(np.abs(x)-u)-crease(x,y)+.010*step(-2.22,-2.47,y)*step(.80,.55,np.abs(x))
# One crisp line runs over both wheels and the doors. Below it stands the wall, above it leans
# the shoulder with the same angle everywhere. Every term is a calm curve along the car, so a
# reflection runs through without waves.
LINE=Curve([(2.5,.715),(1.9,.728),(1.48,.742),(.8,.764),(0,.783),(-.5,.786),(-1.06,.782),(-1.48,.776),(-2.0,.768),(-2.6,.755)],1e-3)
LEAN=.36
# Height of the edge that runs around the rear bumper and falls towards the wheel.
CREST=Curve([(-2.70,.632),(-2.62,.636),(-2.56,.643),(-2.5,.643),(-2.4,.634),(-2.3,.618),(-2.2,.601),(-2.0,.566),(-1.9,.548),(-1.7,.515)],1e-5)
# The upper of the two character lines, from the headlamp over the door handles to the rear lamp.
UPPER=Curve([(1.81,.782),(1.48,.834),(1.17,.869),(.80,.890),(.417,.908),(.02,.925),(-.45,.934),(-.93,.940),(-1.41,.944),(-1.89,.937),(-2.07,.926)],1e-3)
def side(y,z):
    """The wall below the line."""
    # Between the wheels a fold runs over the doors: above it the wall stands, below it turns in to the sill.
    c=.4165-.0425*np.clip(y,-1.2,1.2);low=.016*np.log1p(np.exp(np.clip((c-z)/.016,-40,40)))
    flat=smin(z,np.full_like(z,.66),.10);fold=.05*(.66-flat)+.215*low;fold=smin(fold,np.full_like(fold,.050),.012)
    between=step(1.16,.98,y)*step(-1.16,-.98,y)
    w=PLAN(y)-SECT(flat)*(1-between)-fold*between
    # the lip of the wheel arches
    for hy,hz in (HUB_F,HUB_R):w+=step(.12,.30,z)*.0065*(1-fl_quint((np.hypot((y-hy)*.94,z-hz)-.384)/.085))
    return w+.027*step(-1.88,-2.42,y)*shelf(z,CREST(y))
def shelf(z,c):
    """The edge that runs around the rear bumper: hollow above, upright below."""
    return ridge(z-c,1.,.20,.070,.0045)
def shoulder(y,z):
    """From the line up to the roof: the glasshouse, and in front and behind the wings that grow out of it."""
    c=LINE(y);d=z-1.03;q=np.maximum(d+.03,0)
    g=K['g0']-LEAN*d-(K['g1']-LEAN)*q*q/(q+.06)-1.15*K['g2']*np.maximum(d,0)**3/(np.maximum(d,0)+.06)-taper(y)
    e=PLAN(y)-(K['g0']+LEAN*(1.03-c)-taper(y));top_=1.17+.24*step(.5,1.6,y)+.16*step(-.7,-1.7,y)
    return g+(e-drawn(y,z))*(1-step(c-.02,top_,z))
def drawn(y,z):
    """The tail draws in above the line."""
    return K['tr']*step(-1.2,-2.25,y)*1.7*(1-np.exp(-(np.maximum(z-.66,0)/.32)**2/1.7))
def fl_quint(t):
    t=np.clip(t,0,1);return t*t*t*(10+t*(6*t-15))
def nose(x,z):
    t=step(.36,.74,z);x2=np.minimum(x*x,1.2)
    return NOSE(z)-(K['n0']+K['n1']*t)*x2-(K['n2']-K['n3']*t)*x2**5
def tail(x,y,z):
    x2=np.minimum(x*x,1.2);r=TAIL(z)+K['t0']*x2+K['t1']*x2**4
    r=r-.030*shelf(z,CREST(y))
    return r
def glass_side(y,z):
    d=z-1.03
    q=np.maximum(d,0);w=K['g0']-K['g1']*d-1.15*K['g2']*q**3/(q+.06)   # bends in gradually
    return w-taper(y)
def taper(y):
    """The glasshouse narrows towards windscreen and rear window."""
    return K['g3']*step(.12,1.08,y)+.3*step(1.0,2.3,y)+K['g4']*step(-.55,-2.35,y)
def roof(x,y):
    return roof_(x,y)-.002
def roof_(x,y):
    x2=x*x
    front=step(.0,.5,y);back=step(-1.3,-1.8,y)
    return ROOF(y+x2*(.19*front-.17*back))-x2*(K['r0']+.085*step(.35,-.35,y)*(1-.4*step(-1.2,-1.8,y))-K['r1']*front-K['r2']*back)-K['r3']*x2**3
# The cabin comes from the factory drawing. Front and side view together give every edge in space:
# CABIN is the half width over the height where the cabin is widest, TUCK how much narrower it is
# towards the two screens, PILLAR the edge of the windscreen in plan.
def cabin(z):d=z-1.2;return .7235-.462*d-.26*d*d
TUCK=Curve([(1.1,.066),(.85,.058),(.72,.054),(.585,.049),(.49,.0455),(.38,.0425),(.27,.038),(.12,.032),(0,.027),(-.2,.015),(-.4,.006),(-.6,.001),(-.9,.001),(-1.2,.006),(-1.42,.018),(-1.6,.043),(-1.76,.067),(-1.91,.090),(-2.1,.125),(-2.35,.17)],2e-5)
PILLAR=Curve([(.86,.712),(.722,.699),(.664,.688),(.613,.679),(.560,.670),(.508,.659),(.455,.648),(.400,.636),(.341,.623),(.282,.611),(.222,.597),(.150,.580)],1e-5)
def cabin_side(y,z,w):
    """Puts the cabin on the doors. Under the windows runs a narrow ledge that fades out behind them."""
    b=BELT(y);back=step(-1.42,-2.0,y);front=step(.50,.92,y);low=step(b+.012+.25*back+.050*front,b-.026-.03*back-.030*front,z);w=w-.016*step(.90,.97,z)*step(1.0,.8,y)*step(-1.9,-1.5,y)
    t=step(1.06,.64,y)*(1-low);return w*(1-t)+(cabin(z)-TUCK(y))/SLIM*t
# Radius of the long edge between top and side: bonnet, windscreen pillar, roof, rear pillar, boot.
EDGE=Curve([(2.5,.11),(1.9,.10),(1.6,.085),(1.35,.07),(1.1,.055),(.8,.040),(.5,.038),(.1,.038),(-.5,.045),(-1.2,.075),(-1.8,.085),(-2.6,.09)],2e-5)
def width(y,z):
    """One side from the sill to the roof."""
    w=smin(side(y,z)-drawn(y,z),shoulder(y,z),.045+.03*step(1.65,2.15,y)+.03*step(-1.95,-2.45,y))
    w=cabin_side(y,z,w)
    u=z-UPPER(y);w=w+ridge(u,.0095,.050,.120,.0025)*step(1.95,1.70,y)*step(-2.16,-1.95,y)
    return w-K['tf']*step(1.35,1.85,y)*step(.62,.86,z)
def deck(x,y,z):
    """Everything seen from above: bonnet and boot lid, out of which windscreen, roof and rear window rise."""
    t=(z-top(x,y))/np.sqrt(1+(2*CROWN_A(y)*np.minimum(x,WING)+8*CROWN_B(y)*np.minimum(x,WING)**7)**2)
    e=1e-3;sl=(ROOF(y+e)-ROOF(y-e))/(2*e);r=(z-roof(x,y))/np.sqrt(1+sl*sl+.01)
    return smin(t,r,.02+.02*step(-.9,-1.9,y))
def spread(f,p,size=12000):
    """f in pieces on several threads. The result is the same as in one go."""
    if p.ndim!=2 or len(p)<2*size:return f(p)
    return np.concatenate(list(POOL.map(f,np.array_split(p,len(p)//size))))
# The shape was read from photographs. The factory gives the size: 4949 long, 1880 wide, 1468 high,
# 2961 between the axles, 848 in front of them and 1140 behind.
SLIM=.9926
def ends(y):
    """Shift of the two ends, so that the overhangs are those of the real car."""
    f=lambda a,b:(lambda t:t*t*t*(10+t*(6*t-15)))(np.clip((y-a)/(b-a),0,1));return .0215*f(-1.95,-2.58)+.0075*f(1.85,2.28)
def body(p):return spread(body_,p)
def body_(p):
    x=np.sqrt(p[...,0]**2+1e-8)/SLIM;y,z=p[...,1]-ends(p[...,1]),p[...,2]
    f=smax(deck(x,y,z),(x-width(y,z))/1.06,EDGE(y))
    n=(y-nose(x,z))/np.sqrt(1+(1.0*x)**2+.02)
    r=(tail(x,y,z)-y)/np.sqrt(1+(.44*x+2.7*x**7)**2)
    f=smax(f,n,.05+.05*step(.30,.62,x));f=smax(f,r,.030+.045*step(.35,.80,x))
    return smax(f,BELLY(y)-z,.05-.018*step(1.9,2.15,y))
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
