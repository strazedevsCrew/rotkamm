"""Driver's right arm for the cockpit: fitted race glove on an anatomical hand and
a simulated suit sleeve. The left arm is the mirror image, made in the game.
Needs griff_a.npz and griff_b.npz from handgriff.py. Coordinates are those of the
steering wheel: +X right, +Y away from the driver, +Z up, metres.
Writes game/assets/models/fahrerarm.glb, game/src/griffe.gd, blender/Szenen/Fahrerarm.blend"""
import bpy,sys,time
import numpy as np
from pathlib import Path
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
sys.path.insert(0,str(Path(__file__).resolve().parent))
argv=sys.argv
sys.argv=[argv[0]]
import handgriff as hg
HERE=Path(__file__).resolve().parent;SRC=HERE/'source'/'mensch';GAME=HERE.parent/'game'
SIZE=2048
G={k:np.load(SRC/('griff_%s.npz'%k)) for k in 'abc'}
unit=hg.unit;ss=hg.sstep
def lin(h):return np.array([int(h[i:i+2],16)/255. for i in (0,2,4)],np.float32)
bpy.ops.wm.read_factory_settings(use_empty=True);scn=bpy.context.scene
def obj(name,v,f):
    me=bpy.data.meshes.new(name);me.from_pydata(np.asarray(v).tolist(),[],[list(map(int,q)) for q in f]);me.update()
    o=bpy.data.objects.new(name,me);scn.collection.objects.link(o)
    me.polygons.foreach_set('use_smooth',[True]*len(me.polygons));return o
def solo(o):
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
def co(o):
    a=np.empty(len(o.data.vertices)*3);o.data.vertices.foreach_get('co',a);return a.reshape(-1,3)
def normals(o):
    a=np.empty(len(o.data.vertices)*3,np.float32);o.data.vertex_normals.foreach_get('vector',a);return a.reshape(-1,3).astype(float)
def put(o,v):o.data.vertices.foreach_set('co',np.asarray(v).ravel());o.data.update()
# ---------- arm in the driving position ----------
Ra,Ta=G['a']['R_a'],G['a']['T_a'];WRIST=Ta[0]
SHOULDER=np.array((.192,-.548,.135));UP,LOW=.285,.262
def elbow(s,w,pole):
    d=w-s;L=np.linalg.norm(d);d=d/L;a=(UP**2-LOW**2+L*L)/(2*L);h=np.sqrt(max(1e-6,UP**2-a*a));p=pole-d*(pole@d);return s+d*a+unit(p)*h
ELBOW=elbow(SHOULDER,WRIST,np.array((.42,.0,-1.)))
FORE=unit(WRIST-ELBOW)
def turn(a,b):return np.array(Vector(a).rotation_difference(Vector(b)).to_matrix())
RE=turn(Ra[0][:,2],FORE)@Ra[0]
print('ARM elbow',ELBOW.round(3),'wrist bend %.0f deg'%np.degrees(np.arccos(Ra[0][:,2]@FORE)))
# ---------- glove ----------
V,F,UV,W=hg.V,hg.F,hg.D['uv'],hg.W;WR=hg.WR
CUT=WR[2]-.056
keepf=[i for i,q in enumerate(F) if V[q][:,2].min()>CUT-.006]
used=np.unique(F[keepf]);new=np.full(len(V),-1);new[used]=np.arange(len(used))
fl=V[used];w17=np.hstack([W[used],np.zeros((len(used),1))])
e=ss(.016,-.030,fl[:,2]-WR[2]);w17*=(1-e)[:,None];w17[:,16]+=e
ff=new[F[keepf]];uv=UV.reshape(-1,4,2)[keepf].reshape(-1,2)
def refine(v):
    """Same subdivision for the flat hand, the grip and the weights."""
    o=obj('t',v,ff);l=o.data.uv_layers.new(name='UVMap');l.data.foreach_set('uv',uv.ravel())
    if len(v):
        for b in range(17):
            g=o.vertex_groups.new(name=str(b))
            for i in np.flatnonzero(w17[:,b]>1e-4):g.add([int(i)],float(w17[i,b]),'REPLACE')
    solo(o);m=o.modifiers.new('s','SUBSURF');m.levels=1;m.boundary_smooth='PRESERVE_CORNERS';bpy.ops.object.modifier_apply(modifier='s');return o
flat=refine(fl);P0=co(flat);N0=normals(flat)
# fabric: a little thickness, softer finger tips without nails, a flaring cuff
A=P0-WR;tipness=np.zeros(len(P0))
for f in hg.FING+('Daumen',):tipness=np.maximum(tipness,np.exp(-(np.linalg.norm(P0-hg.joints[f][3],axis=1)/.014)**2))
q=A[:,2];cuff=ss(-.020,-.056,q)
ro=[list(p.vertices) for p in flat.data.edges]
E=np.array(ro);deg=np.bincount(E.ravel(),minlength=len(P0))[:,None]
def relax(x,w,n):
    for _ in range(n):
        s=np.zeros_like(x);np.add.at(s,E[:,0],x[E[:,1]]);np.add.at(s,E[:,1],x[E[:,0]]);x=x+w[:,None]*(s/deg-x)
    return x
inner=ss(CUT+.001,CUT+.010,P0[:,2])
P0=relax(P0,(.5*tipness+.12)*inner,8)+N0*(.0010+.0007*tipness+.0085*cuff)[:,None]
WT=np.zeros((len(P0),17))
for v in flat.data.vertices:
    for g in v.groups:WT[v.index,g.group]=g.weight
WT/=WT.sum(1)[:,None]
HEADS=np.vstack([hg.HEAD,WR])
def worlds(k):
    R,T=G[k]['R_'+k],G[k]['T_'+k];return np.concatenate([R,RE[None]]),np.vstack([T,WRIST])
def skin(x,R,T):return np.einsum('vb,vbi->vi',WT,np.einsum('bij,vbj->vbi',R,x[:,None]-HEADS[None])+T[None])
R17,T17=worlds('a');PG=skin(P0,R17,T17)
glove=flat;glove.name='Handschuh';put(glove,PG)
# folds where the fabric is squeezed between the flat hand and the grip
l0=np.linalg.norm(P0[E[:,0]]-P0[E[:,1]],axis=1);l1=np.linalg.norm(PG[E[:,0]]-PG[E[:,1]],axis=1);sq=np.clip(1-l1/l0,0,.5)
squeeze=np.zeros(len(P0));np.add.at(squeeze,E[:,0],sq);np.add.at(squeeze,E[:,1],sq);squeeze=relax((squeeze/deg[:,0])[:,None],np.full(len(P0),.6),5)[:,0]
# hem: the open edge turns inwards
def hem(o,depth):
    import bmesh
    bm=bmesh.new();bm.from_mesh(o.data);ed=[x for x in bm.edges if x.is_boundary];n0=len(bm.verts)
    for dx,dz in ((-.0018,.0004),(-.0036,-.0040),(-.0050,-depth)):
        r=bmesh.ops.extrude_edge_only(bm,edges=ed);vs=[g for g in r['geom'] if isinstance(g,bmesh.types.BMVert)];ed=[g for g in r['geom'] if isinstance(g,bmesh.types.BMEdge)]
        c=sum((v.co for v in vs),Vector())/len(vs)
        for v in vs:
            k=(v.co-c);k-=k.project(Vector(FORE));v.co+=k.normalized()*dx-Vector(FORE)*dz
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]);bm.to_mesh(o.data);bm.free();return n0
n_skin=len(P0);hem(glove,.007)
# ---------- sleeve ----------
def path(n,a0,a1):
    """Rounded centre line from shoulder (0) to wrist (1)."""
    c=.055;d1=unit(ELBOW-SHOULDER);d2=FORE;p=[SHOULDER+d1*x for x in np.linspace(-.12,UP-c,60)]
    b0,b1=ELBOW-d1*c,ELBOW+d2*c;p+=[(1-t)**2*b0+2*t*(1-t)*ELBOW+t*t*b1 for t in np.linspace(0,1,30)[1:-1]]
    p+=[ELBOW+d2*x for x in np.linspace(c,LOW+.1,60)];p=np.array(p);s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]-.12
    at=np.linspace(a0,a1,n);q=np.stack([np.interp(at,s,p[:,i]) for i in range(3)],1);t=np.gradient(q,axis=0);t/=np.linalg.norm(t,axis=1)[:,None];return at,q,t
L_ALL=path(2,0,1)[0];_,_q,_=path(2000,0,.6);END=.0
s_w=np.linspace(0,.6,2000)[np.argmin(np.linalg.norm(_q-WRIST,axis=1))];s_e=np.linspace(0,.6,2000)[np.argmin(np.linalg.norm(_q-ELBOW,axis=1))]
SIDE=unit(np.cross(unit(ELBOW-SHOULDER),FORE))   # elbow hinge
def tube(a0,a1,rad,na,nu):
    at,q,t=path(na,a0,a1);r=rad(at);th=np.linspace(0,2*np.pi,nu,False)
    b=SIDE-(t@SIDE)[:,None]*t;b/=np.linalg.norm(b,axis=1)[:,None];o=np.cross(t,b)  # o: inside or outside of the bend
    v=q[:,None]+r[:,None,None]*(np.cos(th)[None,:,None]*b[:,None]+np.sin(th)[None,:,None]*o[:,None])
    f=[(i*nu+j,i*nu+(j+1)%nu,(i+1)*nu+(j+1)%nu,(i+1)*nu+j) for i in range(na-1) for j in range(nu)];return at,v.reshape(-1,3),f
body_r=lambda s:np.interp(s,[-.1,.04,.16,s_e-.02,s_e+.06,s_w-.11,s_w-.03,s_w+.1],[.058,.055,.049,.045,.046,.037,.0265,.026])
ease_r=lambda s:body_r(s)+np.interp(s,[0,.2,s_e,s_w-.09,s_w-.045,s_w],[.016,.015,.012,.0105,.0030,.0012])
NU,NA=72,150
_,bv,bf=tube(-.1,s_w+.08,lambda s:body_r(s)-.001,130,40);body=obj('Arm',bv,bf)
S0,S1=.035,s_w-.030
SLACK=(.030,.040)
at,sv,sf=tube(S0-SLACK[0],S1+SLACK[1],lambda s:ease_r(np.clip(s,S0,S1)),NA,NU)
rg=np.random.default_rng(3);wob=rg.normal(size=(NA,NU))   # cloth is never perfectly even, folds need a start
for _ in range(7):wob=(wob+np.roll(wob,1,1)+np.roll(wob,-1,1))/3;wob[1:-1]=(wob[:-2]+wob[1:-1]+wob[2:])/3
wob*=.0022/wob.std();sn=sv.reshape(NA,NU,3);sn=(sn-sn.mean(1,keepdims=True));sn/=np.linalg.norm(sn,axis=2,keepdims=True);edge_=np.clip(np.minimum(np.arange(NA),NA-1-np.arange(NA))/14,0,1)[:,None]
sv=sv+(sn*(np.maximum(-.001,wob)*edge_)[...,None]).reshape(-1,3)
sleeve=obj('Aermel',sv,sf)
# the ends glide inwards, the surplus cloth has to fold
final=tube(S0,S1,ease_r,NA,NU)[1]
sleeve.shape_key_add(name='Basis');k=sleeve.shape_key_add(name='zu');k.data.foreach_set('co',final.ravel())
k.value=0;k.keyframe_insert('value',frame=3);k.value=1;k.keyframe_insert('value',frame=28)
pin=sleeve.vertex_groups.new(name='Halt');row=np.repeat(np.arange(NA),NU)
for r in range(NA):
    x=max(ss(5,1,r),ss(NA-12,NA-7,r))
    if x>0:pin.add([int(i) for i in np.flatnonzero(row==r)],float(x),'REPLACE')
if 'rest' not in argv:
    body.modifiers.new('k','COLLISION');body.collision.thickness_outer=.002;body.collision.cloth_friction=18
    solo(sleeve);m=sleeve.modifiers.new('Stoff','CLOTH');s=m.settings
    s.quality=6;s.mass=.30;s.tension_stiffness=s.compression_stiffness=46;s.shear_stiffness=9;s.bending_stiffness=.28
    s.tension_damping=s.compression_damping=12;s.shear_damping=8;s.bending_damping=.9;s.air_damping=3;s.vertex_group_mass='Halt';s.pin_stiffness=1;s.effector_weights.gravity=.7
    c=m.collision_settings;c.distance_min=.002;c.collision_quality=3;c.use_self_collision=False
    m.point_cache.frame_start=1;m.point_cache.frame_end=42;scn.frame_start=1;scn.frame_end=42
    t=time.time()
    for f in range(1,43):scn.frame_set(f)
    dg=bpy.context.evaluated_depsgraph_get();me=bpy.data.meshes.new_from_object(sleeve.evaluated_get(dg))
    SV=np.empty(NA*NU*3);me.vertices.foreach_get('co',SV);SV=SV.reshape(-1,3)
    print('CLOTH %.1f s'%(time.time()-t),'moved max %.3f'%np.linalg.norm(SV-final,axis=1).max())
    np.savez_compressed(SRC/'aermel.npz',v=SV.astype(np.float32))
else:SV=np.load(SRC/'aermel.npz')['v'].astype(float)
bpy.data.objects.remove(sleeve)
grid=SV.reshape(NA,NU,3);g=grid.copy()
for _ in range(1):
    g[1:-1]+=.25*((g[:-2]+g[2:])/2-g[1:-1]);g+=.25*((np.roll(g,1,1)+np.roll(g,-1,1))/2-g)
# larger folds of the three layer suit: drape along the forearm, creases in the
# crook of the elbow, a gathered end above the glove
s_g=np.linspace(S0,S1,NA)[:,None];th=np.linspace(0,2*np.pi,NU,False)[None];axis_=g.mean(1,keepdims=True)
def smooth_noise(ns,nt,seed):
    q=np.fft.rfft2(np.random.default_rng(seed).normal(size=(NA,NU)));fa,fb=np.fft.fftfreq(NA)[:,None]*ns,np.fft.rfftfreq(NU)[None]*nt;q=np.fft.irfft2(q*np.exp(-(fa**2+fb**2)*2),s=(NA,NU));return q/q.std()
na_,nb_,nc_=smooth_noise(26,22,21),smooth_noise(34,26,22),smooth_noise(14,16,23)
ridge=lambda p,k=1.7:(.5+.5*np.sin(p))**k
inside=.5-.5*np.cos(th-np.pi/2) if (axis_[NA//2,0]-g[NA//2,NU//4])@((SHOULDER+WRIST)/2-ELBOW)<0 else .5+.5*np.cos(th-np.pi/2)
crook=np.exp(-((s_g-s_e)/.055)**2)
fold=.0042*ridge(s_g*2*np.pi/.031+1.0*np.sin(th)+1.5*na_)*np.clip(.55+.5*nb_,0,1.2)*(1-.75*crook)
fold+=.0068*crook*ridge((s_g-s_e)*2*np.pi/.0235*(1.1-.45*inside)+.9*na_,1.3)*(.15+.85*inside**1.5)
low_=np.exp(-((s_g-(s_w-.085))/.030)**2);fold+=.0030*low_*ridge(s_g*2*np.pi/.0165+.8*np.cos(th+.6)+1.1*nc_)
fold*=ss(s_w-.045,s_w-.066,s_g)
fold-=fold.mean(1,keepdims=True)*.6
nr=g-axis_;nr/=np.linalg.norm(nr,axis=2,keepdims=True);g=g+nr*fold[...,None]
# the end stays inside the cuff of the glove
cuff_tree=BVHTree.FromPolygons([Vector(v) for v in PG],[list(p.vertices) for p in glove.data.polygons if max(p.vertices)<n_skin])
for i in range(NA):
    if s_g[i,0]<s_w-.075:continue
    c0=Vector(axis_[i,0])
    for j in range(NU):
        d=Vector(g[i,j])-c0;l_=d.length;h_=cuff_tree.ray_cast(c0,d.normalized(),.08)
        if h_[0] is not None and l_>h_[3]-.0022:g[i,j]=np.array(c0+d.normalized()*max(.012,h_[3]-.0022))
SV=g.reshape(-1,3);sleeve=obj('Aermel',SV,sf)
if (normals(sleeve)*(SV-np.repeat(g.mean(1),NU,0))).sum()<0:
    for p in sleeve.data.polygons:p.flip()
    sleeve.data.update()
bpy.data.objects.remove(body)
# ---------- occlusion ----------
allv=np.vstack([co(glove),co(sleeve)]);allf=[list(p.vertices) for p in glove.data.polygons]+[[i+len(glove.data.vertices) for i in p.vertices] for p in sleeve.data.polygons]
tree=BVHTree.FromPolygons([Vector(v) for v in allv],allf);rng=np.random.default_rng(5);DIR=rng.normal(size=(16,3));DIR/=np.linalg.norm(DIR,axis=1)[:,None]
def occlusion(o,reach):
    v,n=co(o),normals(o);r=np.ones(len(v))
    for i,(p,m_) in enumerate(zip(v,n)):
        p0=Vector(p+m_*.0012);h=0.
        for d in DIR:
            d=d+m_*1.02;hit=tree.ray_cast(p0,Vector(d).normalized(),reach)
            if hit[0] is not None:h+=1-hit[3]/reach
        r[i]=1-h/len(DIR)
    return r
AG,AS=occlusion(glove,.05),occlusion(sleeve,.06)
# ---------- glove texture ----------
NAVY,BLACK,ORANGE,BONE=map(lin,('334156','1b1e23','e8571c','d8d6cd'))
def raster(o,arrays):
    me=o.data;me.calc_loop_triangles();u=np.empty(len(me.loops)*2);me.uv_layers[0].data.foreach_get('uv',u);u=u.reshape(-1,2)
    out=[np.zeros((SIZE,SIZE)+a.shape[1:],np.float32) for a in arrays];mask=np.zeros((SIZE,SIZE),bool)
    for t_ in me.loop_triangles:
        vi=list(t_.vertices)
        if max(vi)>=n_skin:continue
        q=u[list(t_.loops)]*SIZE-.5;lo=np.maximum(np.floor(q.min(0)-1).astype(int),0);hi=np.minimum(np.ceil(q.max(0)+1).astype(int),SIZE-1)
        gx,gy=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1));a,b,c_=q;den=(b[0]-a[0])*(c_[1]-a[1])-(c_[0]-a[0])*(b[1]-a[1])
        if abs(den)<1e-9:continue
        w1=((gx-a[0])*(c_[1]-a[1])-(c_[0]-a[0])*(gy-a[1]))/den;w2=((b[0]-a[0])*(gy-a[1])-(gx-a[0])*(b[1]-a[1]))/den;w0=1-w1-w2
        m_=(np.minimum(np.minimum(w0,w1),w2)>=-.02)|((np.minimum(np.minimum(w0,w1),w2)>=-1.3/abs(den)**.5)&~mask[gy,gx])
        if not m_.any():continue
        yy,xx=gy[m_],gx[m_];w_=np.stack([w0[m_],w1[m_],w2[m_]],1);mask[yy,xx]=True
        for k_,a_ in zip(out,arrays):k_[yy,xx]=w_@a_[vi]
    return out,mask
t=time.time()
NF=hg.nrm;finger=np.zeros((len(P0),6),np.float32)
# per vertex: which finger, how far along it in units of its joints
for k_,f in enumerate(hg.FING+('Daumen',)):
    j=hg.joints[f];b=1+3*((k_+1) if f!='Daumen' else 0);own=WT[:,b:b+3].sum(1)
    d=np.linalg.norm(j[1:]-j[:-1],axis=1);seg=[hg.seg(P0,j[i],j[i+1]) for i in range(3)];near=np.argmin([x[0] for x in seg],0)
    s_=near+np.choose(near,[x[1] for x in seg]);finger[:,k_]=own;finger[:,5]+=own*s_
finger[:,5]/=np.maximum(1e-3,finger[:,:5].sum(1))
flatmesh=obj('flach',P0,[list(p.vertices) for p in glove.data.polygons if max(p.vertices)<n_skin]);NP=normals(flatmesh);bpy.data.objects.remove(flatmesh)
(T_p,T_n,T_f,T_a,T_s),mask=raster(glove,[P0-WR,NP,finger,AG[:n_skin,None],squeeze[:,None]])
T_a,T_s=T_a[...,0],T_s[...,0];T_n/=np.maximum(1e-6,np.linalg.norm(T_n,axis=2))[...,None]
x,y,z=T_p[...,0],T_p[...,1],T_p[...,2];ny=T_n[...,1];nx=T_n[...,0]
fing=T_f[...,:4].sum(2);thumb=T_f[...,4];along=T_f[...,5];print('RASTER %.1f s fill %.2f'%(time.time()-t,mask.mean()))
dx=np.linalg.norm(np.roll(T_p,-1,1)-T_p,axis=2);tex=float(np.median(dx[mask&np.roll(mask,-1,1)&(dx<.004)]));print('TEXEL %.3f mm'%(tex*1e3))
from numpy.fft import rfft2,irfft2,fftfreq,rfftfreq
def noise(mm,S=(SIZE,SIZE),tx=None,seed=0):
    r=rfft2(np.random.default_rng(seed).normal(size=S));f=np.hypot(fftfreq(S[0])[:,None],rfftfreq(S[1])[None]);r*=np.exp(-(f*mm*1e-3/(tx or tex)*1.2)**2);q=irfft2(r,s=S);return (q/q.std()).astype(np.float32)
def band(v,a,b,e=.0005):return ss(a-e,a+e,v)*ss(b+e,b-e,v)
col=np.zeros((SIZE,SIZE,3),np.float32)+NAVY;rough=np.full((SIZE,SIZE),.82,np.float32);H=np.zeros((SIZE,SIZE),np.float32)
def mix(m_,c_):
    global col
    m_=np.clip(m_,0,1)[...,None];col=col*(1-m_)+c_*m_
back=ss(-.10,.02,ny+.16*(thumb>.5)*nx)      # fabric on the back, suede inside
knuckle=palmz=float(np.mean([hg.joints[f][0][2] for f in hg.FING])-WR[2])
cuffz=band(z,-.07,-.018,.0004);tipz=(fing+thumb>.5)*ss(2.35,2.42,along)
suede=np.clip(np.maximum(1-back,tipz),0,1)*(1-cuffz)
# fabric: fine two way stretch knit, suede: short fibres
wx,wy=(np.abs(nx)**4),(np.abs(ny)**4);ws=np.maximum(1e-4,wx+wy);pu=(x*wy+y*wx)/ws
pitch=.00105
knit=np.sin((pu+.35*z)*2*np.pi/pitch)*np.sin((pu-.35*z)*2*np.pi/pitch)*.5+.5*np.sin(z*2*np.pi/(pitch*.62))
H+=.000040*knit*(1-suede);H+=.00005*noise(.35,seed=1)*suede
mix(suede,BLACK);rough=rough*(1-suede)+.93*suede
# silicone print on the palm and the finger pads
a_,b_=.0044,.0044*.866
def dots(u,v):
    r=[]
    for o_ in (0,.5):r.append(np.hypot((u/a_+o_)%1-.5,((v/(2*b_)+o_)%1-.5)*2*b_/a_))
    return np.minimum(*r)
d=dots(x,z);pr=ss(.33,.27,d)*ss(-.45,-.62,ny)*(1-cuffz)*ss(.012,.022,z);H+=.00042*pr;rough=rough*(1-pr)+.42*pr;mix(pr*.75,lin('24282e'))
# outside seams along the fingers and around the hand
line=ny+.16*(thumb>.5)*nx+.04
sw=.00105/np.maximum(.25,np.abs(1))
g_=np.hypot(*np.gradient(line))/tex;dist_=np.abs(line)/np.maximum(40,g_)
seam=np.exp(-(dist_/.0008)**2)*(1-cuffz)*ss(2.9,2.75,along);H+=.00085*seam
stitch=seam*(np.sin((z+.6*x)*2*np.pi/.0024)>.1);mix(stitch*.9,lin('5a626d'));H+=.00018*stitch
# panel lines on the back: two printed ribs running to the knuckles and a knuckle arc
backz=back*(1-np.clip(fing*1.6,0,1))*(thumb<.35)
def rib(xa,xb,w_,c_,h_):
    c0=xa+(xb-xa)*ss(-.01,knuckle,z);m_=band(x-c0,-w_,w_,.0003)*band(z,.012,knuckle-.010,.0015)*backz;mix(m_,c_);return h_*m_
kx={f:hg.joints[f][0][0]-WR[0] for f in hg.FING}
for f,o_ in (('Zeige',.0),('Mittel',.0),('Ring',.0),('Klein',.0)):
    H+=rib(.55*kx[f]+.002,kx[f],.0021,lin('4b5a70'),.00055)
H+=rib(.55*kx['Zeige']+.009,kx['Zeige']+.0085,.0011,ORANGE,.0006)
# fingers: quilted stretch zones over the joints
for c_ in (1.,2.):
    zone=np.clip(fing*1.5-.3,0,1)*back*band(along,c_-.20,c_+.17,.02)*(1-tipz);H+=.00022*np.sin(along*2*np.pi/.085)*zone;mix(zone*.55,lin('1a212c'))
# wrist strap and cuff
strap=band(z,-.020,.001,.0005);mix(strap*(back>.5),lin('242b36'));H+=.0009*strap*(back);tab=strap*band(x,-.016,.012,.0006)*(ny>.3);mix(tab,BONE*.82);H+=.0006*tab
edge=band(z,-.060,-.0475,.0004);mix(cuffz,lin('1d2531'));mix(edge,ORANGE);H+=.0007*edge+.00022*np.sin(z*2*np.pi/.0021)*cuffz*(1-edge)
for zz in (-.0465,-.0212):H-=.0005*np.exp(-((z-zz)/.0006)**2)
# folds: fine creases across the squeezed fabric, palm creases and the web of the thumb
warp=.0011*noise(9,seed=3)
crease=np.zeros_like(H)
for c_ in (.985,1.985):
    for o_ in (-.10,-.035,.035,.10):crease+=np.exp(-((along+warp*60-c_-o_)/.016)**2)*np.clip(fing+thumb,0,1)*(.5+.5*ss(.2,-.5,ny))
H-=.00032*crease*(1-tipz)
def creases(u,len_mm,seed,cover=.35):
    """Soft ridges with sharp valleys that start, fork and end."""
    p_=u+.0022*noise(16,seed=seed)+.0010*noise(7,seed=seed+1);amp=ss(cover,1.5,noise(11,seed=seed+2)+.55)
    return -np.exp(-(((p_/len_mm*1e3)%1-.5)/.16)**2)*amp
fold=creases(z+.25*x,11.,41)*ss(.03,.15,T_s)
H+=.00075*fold*(1-.5*(fing>.4))
wrist=band(z,-.018,.022,.007)*creases(z+.12*x,9.5,51,.1);H+=.00075*wrist*(1-.6*strap)
web=np.exp(-(((x-.030)/.016)**2+((z-.062)/.022)**2));H+=.00080*web*creases(x*.8-z*.6,9.,61,.1)
H+=.00006*noise(5,seed=4)+.00028*noise(16,seed=5)
# wear, dust and lint
n1,n2=noise(22,seed=6),noise(1.6,seed=7);col*=(1+.035*n1+.035*n2*(1-suede)+.10*n2*suede)[...,None]
dust=np.clip(.05+.05*n1+.16*pr*0+.10*crease,0,.25)*(.5+.5*suede);col=col*(1-dust[...,None])+lin('6a6660')*dust[...,None]
hollow=np.clip(-(H-irfft2(rfft2(H)*np.exp(-(np.hypot(fftfreq(SIZE)[:,None],rfftfreq(SIZE)[None])*.003/tex)**2),s=H.shape))/.0006,0,1)
ao=np.clip(T_a,0,1)**1.1*(1-.35*hollow);col*=(.70+.30*ao)[...,None];rough=np.clip(rough+.03*n1,0,1)
def spread(layers,mask):
    full=np.concatenate([l if l.ndim==3 else l[...,None] for l in layers],-1).astype(np.float32);full[~mask]=0;lev=[(full,mask.astype(np.float32))]
    while min(lev[-1][1].shape)>4:
        a,b=lev[-1];h_,w_=b.shape[0]//2,b.shape[1]//2;lev.append((a.reshape(h_,2,w_,2,-1).sum((1,3)),b.reshape(h_,2,w_,2).sum((1,3))))
    fill=lev[-1][0]/np.maximum(1e-6,lev[-1][1])[...,None]
    for a,b in reversed(lev[:-1]):fill=fill.repeat(2,0).repeat(2,1);m_=b>0;fill[m_]=a[m_]/b[m_][:,None]
    return fill
def bump(H,mask,tu,tv,strength=1.):
    def grad(ax,tx):
        ok=np.roll(mask,-1,ax)&np.roll(mask,1,ax)&mask;return np.where(ok,(np.roll(H,-1,ax)-np.roll(H,1,ax))/(2*tx),0)
    n=np.stack([-grad(1,tu)*strength,-grad(0,tv)*strength,np.ones_like(H)],-1);return n/np.linalg.norm(n,axis=2)[...,None]
def image(name,rgb):
    h_,w_=rgb.shape[:2];im=bpy.data.images.new(name,w_,h_,alpha=False);im.colorspace_settings.name='Non-Color';a=np.ones((h_,w_,4),np.float32);a[...,:3]=np.clip(rgb,0,1);im.pixels.foreach_set(a.ravel())
    im.filepath_raw=str(SRC/(name+'.jpg'));im.file_format='JPEG';im.save(quality=93);bpy.data.images.remove(im)
fill=spread([col,ao,rough],mask);image('handschuh_farbe',fill[...,:3]);image('handschuh_orm',np.stack([fill[...,3],fill[...,4],np.zeros((SIZE,SIZE))],-1));image('handschuh_normal',bump(H,mask,tex,tex)*.5+.5)
# ---------- sleeve texture, straight on the grid ----------
SH,SW=2048,1024
length=S1-S0;tv=length/SH;v_=(np.arange(SH)+.5)/SH;u_=(np.arange(SW)+.5)/SW;s_=S0+v_*length;TV,TU=np.meshgrid(s_,u_,indexing='ij');circ=2*np.pi*ease_r(s_)[:,None];tu=circ/SW
def gridmap(a):
    a=a.reshape(NA,NU);r=v_*(NA-1);i=np.minimum(r.astype(int),NA-2);f=(r-i)[:,None];c=u_*NU;j=c.astype(int);g=c-j
    return (a[i][:,j%NU]*(1-g)+a[i][:,(j+1)%NU]*g)*(1-f)+(a[i+1][:,j%NU]*(1-g)+a[i+1][:,(j+1)%NU]*g)*f
ao=np.clip(gridmap(AS),0,1);col=np.zeros((SH,SW,3),np.float32)+lin('1d2736');rough=np.full((SH,SW),.86,np.float32);H=np.zeros((SH,SW),np.float32);full=np.ones((SH,SW),bool)
arc=(TU-.0)*circ;arc=np.where(arc>circ/2,arc-circ,arc)          # 0 at the outside of the arm
warpS=noise(40,(SH,SW),tv,8)*.0012
twill=np.sin((arc+TV)*2*np.pi/.0014)*.6+.4*np.sin((arc-TV*.35)*2*np.pi/.00105);H+=.000045*twill
cuffk=ss(s_w-.088,s_w-.086,TV);H+=(.00028*np.sin(TU*2*np.pi*44)*cuffk);mix(cuffk,lin('161c25'))
stripe=band(arc+warpS*.3,-.0165,.0165,.0005)*(1-cuffk);mix(stripe,BONE*.93);core=band(arc+warpS*.3,-.0105,.0105,.0005)*(1-cuffk);mix(core,ORANGE);H+=.0004*stripe
for d_ in (-.0165,.0165,-.0105,.0105):H-=.0005*np.exp(-((arc+warpS*.3-d_)/.0007)**2)*(1-cuffk)
for d_ in (-.0185,.0185):
    m_=band(arc-d_,-.00035,.00035,.0002)*(np.sin(TV*2*np.pi/.0034)>-.2)*(1-cuffk);mix(m_*.7,lin('7d8794'));H+=.0002*m_
under=np.abs(arc)-circ/2;H-=.0009*np.exp(-(under/.0010)**2)*(1-cuffk)
for zz in (s_w-.089,s_e+.075,s_e-.085):
    H-=.0008*np.exp(-((TV-zz)/.0009)**2)
    m_=band(TV-zz-.0035,-.00035,.00035,.0002)*(np.sin(arc*2*np.pi/.0034)>-.2);mix(m_*.6*(1-stripe),lin('7d8794'))
flexz=band(TV,s_e-.085,s_e+.075,.0004)*(1-stripe);mix(flexz*.6,lin('151b24'));H+=.00055*np.sin(TV*2*np.pi/.0060)*flexz
H+=(.00010*noise(7,(SH,SW),tv,9)+.0005*noise(20,(SH,SW),tv,10))*(1-.85*cuffk)
n1=noise(45,(SH,SW),tv,11);n2=noise(1.5,(SH,SW),tv,12);col*=(1+.045*n1+.035*n2)[...,None];dust=np.clip(.04+.03*n1,0,.15)[...,None];col=col*(1-dust)+lin('6a6660')*dust;col*=(.55+.45*ao**1.2)[...,None]
image('aermel_farbe',col);image('aermel_orm',np.stack([ao,rough,np.zeros_like(ao)],-1));image('aermel_normal',bump(H,full,tu,tv)*.5+.5)
# sleeve coordinates with a seam
me=sleeve.data;l=me.uv_layers.new(name='UVMap')
for p in me.polygons:
    us=[(i%NU) for i in p.vertices];wrap=max(us)-min(us)>1
    for li,i in zip(p.loop_indices,p.vertices):
        j=i%NU;l.data[li].uv=((j+NU if wrap and j==0 else j)/NU,(i//NU)/(NA-1))
# ---------- materials, skeleton, export ----------
def material(name,key):
    m_=bpy.data.materials.new(name);m_.use_nodes=True;nd,ln=m_.node_tree.nodes,m_.node_tree.links;bs=nd['Principled BSDF']
    def im(n,data):
        t_=nd.new('ShaderNodeTexImage');t_.image=bpy.data.images.load(str(SRC/(key+'_'+n+'.jpg')));t_.image.pack()
        if data:t_.image.colorspace_settings.name='Non-Color'
        return t_.outputs[0]
    ln.new(im('farbe',False),bs.inputs['Base Color']);sep=nd.new('ShaderNodeSeparateColor');ln.new(im('orm',True),sep.inputs[0]);ln.new(sep.outputs[1],bs.inputs['Roughness']);ln.new(sep.outputs[2],bs.inputs['Metallic'])
    nm=nd.new('ShaderNodeNormalMap');ln.new(im('normal',True),nm.inputs[1]);ln.new(nm.outputs[0],bs.inputs['Normal']);return m_
glove.data.materials.append(material('Handschuh','handschuh'));sleeve.data.materials.append(material('Rennanzug','aermel'))
arm=bpy.data.armatures.new('Gelenke');rig=bpy.data.objects.new('Gelenke',arm);scn.collection.objects.link(rig);solo(rig);bpy.ops.object.mode_set(mode='EDIT')
def bone(n,a,b,up,parent=None):
    e_=arm.edit_bones.new(n);e_.head=a;e_.tail=b;e_.align_roll(Vector(up))
    if parent:e_.parent=arm.edit_bones[parent]
hinge=SIDE
bone('Oberarm',SHOULDER,ELBOW,hinge);bone('Unterarm',ELBOW,WRIST,hinge);bone('Speiche',ELBOW+FORE*LOW*.45,WRIST,hinge);bone('Elle',WRIST-FORE*.06,WRIST,RE[:,1])
bone('Hand',WRIST,T17[1+3*2],Ra[0][:,1])
for k_,f in enumerate(('Daumen',)+hg.FING):
    for i in range(3):
        b=1+3*k_+i;end=T17[b]+R17[b]@(hg.TAIL[b]-hg.HEAD[b]);bone(f+str(i),T17[b],end,R17[b]@np.array((0,1.,0)),'Hand' if i==0 else f+str(i-1))
bpy.ops.object.mode_set(mode='OBJECT')
glove.vertex_groups.clear()
names=hg.NAMES+['Elle'];allw=np.zeros((len(glove.data.vertices),17));allw[:n_skin]=WT;allw[n_skin:,16]=1
def weigh(o,name,w_):
    g=o.vertex_groups.new(name=name)
    for i in np.flatnonzero(w_>.002):g.add([int(i)],float(w_[i]),'REPLACE')
top=np.sort(allw,1)[:,-4][:,None];allw=np.where(allw>=top,allw,0);allw/=allw.sum(1)[:,None]
for b,n in enumerate(names):weigh(glove,n,allw[:,b])
s_v=np.repeat(np.linspace(S0,S1,NA),NU);fo=ss(s_e-.05,s_e+.05,s_v);a=np.clip((s_v-s_e-.03)/(s_w-.05-s_e-.03),0,1)
sp=np.where(a<.5,a*2,2-2*a);el=np.clip(a*2-1,0,1)
weigh(sleeve,'Oberarm',1-fo);weigh(sleeve,'Unterarm',fo*(1-sp-el));weigh(sleeve,'Speiche',fo*sp);weigh(sleeve,'Elle',fo*el)
for o in (glove,sleeve):o.parent=rig;o.modifiers.new('Gelenke','ARMATURE').object=rig
print('ARM glove',len(glove.data.vertices),'sleeve',len(sleeve.data.vertices))
bpy.ops.export_scene.gltf(filepath=str(GAME/'assets/models/fahrerarm.glb'),export_format='GLB',export_yup=True,export_apply=False,export_skins=True,export_def_bones=False,export_animations=False,export_tangents=True,export_cameras=False,export_lights=False,export_image_format='AUTO',export_rest_position_armature=True)
# ---------- poses for the game ----------
C=np.array(((1.,0,0),(0,0,1),(0,-1,0)));M={b.name:np.array(b.matrix_local.to_3x3()) for b in arm.bones}
def quat(r):q=Matrix(r.tolist()).to_quaternion();return '[%.5f,%.5f,%.5f,%.5f]'%(q.x,q.y,q.z,q.w)
def pose(k,change):
    P=G[k]['p_'+k].copy();change(P)
    job={'a':(.176,-.008,.0),'b':(.151,.008,.004),'c':(.173,-.004,.006)}[k];base=hg.frame((.30,.92,.16),(-.10,-.22,1),job);R,T=hg.fk(P[None],base);R,T=R[0],T[0]
    Rw={n:R[b]@R17[b].T@M[n] for b,n in enumerate(hg.NAMES)};r=[]
    for k_,f in enumerate(('Daumen',)+hg.FING):
        for i in range(3):r.append(quat(Rw['Hand' if i==0 else f+str(i-1)].T@Rw[f+str(i)]))
    return C@T[0],quat(C@Rw['Hand']),r
def grip(P):pass
def pull(P):P[11]+=.10;P[13]+=.16;P[14]+=.05
def firm(P):
    for a_ in (15,19,23):P[a_]+=.035;P[a_+2]+=.05;P[a_+3]+=.03
    P[9]+=.05
def loose(P):
    P[6]-=.18;P[7]+=.30;P[9]*=.5;P[10]*=.4
    for a_,o_ in zip((11,15,19,23),(.35,.42,.45,.5)):P[a_]*=o_;P[a_+2]*=.45;P[a_+3]*=.5
text='extends RefCounted\n\n# Written by build/lenkhand.py. Right hand, rotations as x,y,z,w in bone space.\n# a: wheel of Vela, Orsa, Kiro and Vanta, b: wheel of the LC-GT3, c: wheel of the E-Klasse.\n'
def vec(p):return '[%.5f,%.5f,%.5f]'%tuple(p)
text+='const SHOULDER=%s\nconst ELBOW=%s\nconst WRIST=%s\n'%tuple(vec(C@p) for p in (SHOULDER,ELBOW,WRIST))
text+='const HINGE=%s\n'%vec(C@SIDE)
text+='const ALONG=%s\n'%vec(C@Ra[0][:,2])
for k in 'abc':
    for n,f in (('GRIP',grip),('PULL',pull),('FIRM',firm),('LOOSE',loose)):
        p,q_,r=pose(k,f)
        if n=='GRIP':text+='const HAND_%s=[%s,%s]\n'%(k.upper(),vec(p),q_)
        text+='const %s_%s=[%s]\n'%(n,k.upper(),','.join(r))
(GAME/'src/griffe.gd').write_text(text,encoding='utf8',newline='\n')
# ---------- scene for Blender ----------
before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(GAME/'assets/models/cockpit.glb'));new=[o for o in bpy.data.objects if o not in before]
w=next(o for o in new if o.name.startswith('Lenkrad'));bpy.context.view_layer.update();m_=w.matrix_world.copy();w.parent=None
for o in new:
    if o!=w:bpy.data.objects.remove(o)
m_.translation=(0,0,0);w.matrix_world=m_
bpy.data.orphans_purge(do_recursive=True)
wd=bpy.data.worlds.new('Studio');scn.world=wd;wd.use_nodes=True;bg=wd.node_tree.nodes['Background'];bg.inputs[0].default_value=(.5,.6,.75,1);bg.inputs[1].default_value=.55
su=bpy.data.objects.new('Sonne',bpy.data.lights.new('Sonne','SUN'));su.data.energy=3.4;su.data.angle=.03;su.rotation_euler=(.7,.55,.3);scn.collection.objects.link(su)
cam=bpy.data.objects.new('Kamera',bpy.data.cameras.new('Kamera'));scn.collection.objects.link(cam);scn.camera=cam;cam.data.clip_start=.01;cam.data.lens=46;cam.location=(.05,-.50,.33)
cam.rotation_euler=(Vector((.13,-.08,0))-cam.location).to_track_quat('-Z','Y').to_euler();scn.render.resolution_x,scn.render.resolution_y=1920,1080
scn.render.engine='BLENDER_EEVEE_NEXT';scn.view_settings.view_transform='AgX';bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(HERE.parent/'blender'/'Szenen'/'Fahrerarm.blend'),compress=True)
print('DONE')
