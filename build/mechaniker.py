"""One pit mechanic as a single skinned mesh: suit, gloves, boots and helmet.
Reads the sewn parts of schneiderei.py, paints one 2K atlas in rest pose and
exports game/assets/models/mechaniker.glb. crew.gd moves the bones."""
import sys,math
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from meshlib import *
import numpy as np
from mathutils.bvhtree import BVHTree
SRC=Path(__file__).resolve().parent/'source'/'mensch'
SIZE=2048
D=np.load(SRC/'anzug.npz');RAW=np.load(SRC/'koerper.npz')
J={k:D['j_'+k] for k in ('hip','knee','ankle','shoulder','elbow','wrist')}
HEAD=np.array((0,.062,1.668))
def step(a,b,x):
    t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def sd(a,s):return np.array(a)*(s,1,1)
def raw_obj(name,v,f):
    me=bpy.data.meshes.new(name);me.from_pydata([tuple(map(float,p)) for p in v],[],[[i for i in q if i>=0] for q in np.asarray(f).tolist()]);me.update()
    o=bpy.data.objects.new(name,me);scn.collection.objects.link(o)
    me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    return o
def solo(o):
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
def mod(o,kind,**kw):
    solo(o);m=o.modifiers.new('x',kind)
    for k,v in kw.items():setattr(m,k,v)
    bpy.ops.object.modifier_apply(modifier=m.name);return o
def co(o):
    a=np.empty(len(o.data.vertices)*3);o.data.vertices.foreach_get('co',a);return a.reshape(-1,3)
def put(o,a):o.data.vertices.foreach_set('co',np.asarray(a).ravel());o.data.update()
def normals(o):
    a=np.empty(len(o.data.vertices)*3);o.data.vertex_normals.foreach_get('vector',a);return a.reshape(-1,3)
def mirrored(o,name):
    v=co(o)*(-1,1,1);f=[list(p.vertices)[::-1] for p in o.data.polygons]
    return raw_obj(name,v,[x+[-1]*(4-len(x)) for x in f])

# ---------- helmet ----------
def radius(d):
    """Shell radius along unit directions d (x right, y front, z up)."""
    x,y,z=np.abs(d[...,0]),d[...,1],d[...,2]
    a,b,c=.129,np.where(y>0,.152,.163),np.where(z>0,.146,.158)
    n=2.28
    r=((x/a)**n+(np.abs(y)/b)**n+(np.abs(z)/c)**n)**(-1/n)
    e=np.degrees(np.arcsin(np.clip(z,-1,1)));t=np.degrees(np.arctan2(x,y))
    r+=.026*np.exp(-((e+36)/17)**2-(t/42)**2)       # chin bar
    r+=.0055*np.exp(-((e-33)/6)**2-(t/58)**2)        # brow above the visor
    r+=.011*np.exp(-((e-16)/13)**2-((t-180)/30)**2)   # spoiler at the back
    return r
def port(psi):
    """Half opening angle of the eye port for a roll angle around the nose."""
    w=np.radians(77.);up,dn=np.radians(25.),np.radians(15.)
    c,s=np.cos(psi),np.sin(psi);h=np.where(s>0,up,dn);n=3.4
    return ((np.abs(c)/w)**n+(np.abs(s)/h)**n)**(-1/n)
def direction(alpha,psi):
    return np.stack([np.sin(alpha)*np.cos(psi),np.cos(alpha),np.sin(alpha)*np.sin(psi)],-1)
CUT=-.128
def helmet():
    N=96;psi=np.linspace(0,2*pi,N+1)[:-1];edge=port(psi)
    rows=[]
    for k,(grow,depth) in enumerate([(-.012,-.022),(-.006,-.006),(.0,.0),(.011,.0024)]):
        d=direction(edge+grow,psi);rows.append(d*(radius(d)+depth)[:,None])
    for t in np.linspace(0,1,34)[1:]:
        a=edge+.011+(pi-edge-.011)*t**.92
        d=direction(a,psi);rows.append(d*(radius(d)+.0024*max(0,1-t*9))[:,None])
    P=np.array(rows)
    low=CUT+.10*np.minimum(0,P[...,1]+.02)*-.22
    P[...,2]=np.maximum(P[...,2],low)
    shell=grid('Helm',[[tuple(HEAD+p) for p in r] for r in P],'Stoff',True,True)
    rows=[]
    for t in np.linspace(0.,1.,15)[1:]:
        a=edge*(t*1.045);d=direction(a,psi);rows.append(d*(radius(d)*(1)+.0052)[:,None])
    d=direction(edge*1.045,psi);rows.append(d*(radius(d)+.0006)[:,None])
    V=np.array(rows)
    visor=grid('Visier',[[tuple(HEAD+p) for p in r] for r in V],'Visier',True,True)
    bm=bmesh.new();bm.from_mesh(visor.data);bm.verts.ensure_lookup_table()
    bm.faces.new([bm.verts[i] for i in range(N)]).smooth=True
    bm.to_mesh(visor.data);bm.free()
    for o in (shell,visor):
        bm=bmesh.new();bm.from_mesh(o.data);bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.0004);bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
        up=sum((f.calc_center_median()-Vector(HEAD)).dot(f.normal)*f.calc_area() for f in bm.faces)
        if up<0:bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
        bm.to_mesh(o.data);bm.free()
    extra=[]
    def at(tdeg,edeg,off=0.):
        t,e=radians(tdeg),radians(edeg);d=np.array((sin(t)*cos(e),cos(t)*cos(e),sin(e)));return Vector(HEAD+d*(float(radius(d))+off)),Vector(d)
    for s in (-1,1):
        p,d=at(s*84,4);extra.append(beam(p-d*.004,p+d*.0085,.021,'Kunststoff',24,.018));extra.append(beam(p+d*.008,p+d*.011,.009,'Metall',16))
        p,d=at(s*17,-37);extra.append(rod(p-d*.006,p+d*.0035,(.036,.013),'Kunststoff',.003))
        p,d=at(s*13,56);extra.append(rod(p-d*.008,p+d*.0045,(.022,.03),'Kunststoff',.005))
    p,d=at(0,-41);extra.append(rod(p-d*.006,p+d*.003,(.026,.016),'Kunststoff',.003))
    # rubber lip around the lower edge
    ring=[]
    for a in np.linspace(0,2*pi,73)[:-1]:
        d=np.array((sin(a),cos(a),0.));best=None
        for e in np.linspace(-75,-20,111):
            q=np.array((sin(a)*cos(radians(e)),cos(a)*cos(radians(e)),sin(radians(e))));q=q*float(radius(q))
            if q[2]<=CUT+.0015 or best is None:best=q
        ring.append(tuple(HEAD+(best[0],best[1],max(best[2],CUT))))
    extra.append(pipe(ring,.0055,'Gummi',8,True))
    return shell,visor,extra

# ---------- parts ----------
material('Stoff','223047',.0,.8)
material('Visier','10222c',.55,.06,.0,1.)
material('Kunststoff','14181d',.05,.42)
material('Gummi','0b0d10',.0,.62)
material('Metall','a9b2b9',.9,.27)
group('roh')
suit=mod(raw_obj('Anzug',D['suit_v'],D['suit_f']),'DECIMATE',ratio=.56)
glove=raw_obj('HandR',D['glove_v'],D['glove_f'])
boot=mod(raw_obj('SchuhR',D['boot_v'],D['boot_f']),'DECIMATE',ratio=.36)
sole=mod(raw_obj('SohleR',D['sole_v'],D['sole_f']),'TRIANGULATE')
def patch(src,name,test,lift,thick):
    """A hard pad cut out of the fabric underneath it."""
    o=src.copy();o.data=src.data.copy();o.name=name;scn.collection.objects.link(o)
    bm=bmesh.new();bm.from_mesh(o.data)
    bmesh.ops.delete(bm,geom=[f for f in bm.faces if not test(f.calc_center_median(),f.normal)],context='FACES')
    bm.to_mesh(o.data);bm.free()
    mod(o,'DECIMATE',ratio=.4);mod(o,'SMOOTH',iterations=9,factor=.5);put(o,co(o)+normals(o)*lift)
    mod(o,'SOLIDIFY',thickness=thick,offset=1.,use_rim=True)
    mod(o,'BEVEL',width=.0022,segments=1,limit_method='ANGLE',angle_limit=.9)
    return o
K=J['knee']
src=raw_obj('fein',D['suit_v'],D['suit_f'])
pads=[patch(src,'Knie',lambda c,n,s=s:((c.x*s-K[0])/.056)**4+((c.z-K[2]+.008)/.083)**4<1 and n.y>.12 and c.x*s>0,.0035,.008) for s in (-1,1)]
bpy.data.objects.remove(src)
neckv=RAW['v'].astype(float)
neck=raw_obj('Hals',neckv,RAW['f'])
bm=bmesh.new();bm.from_mesh(neck.data);bmesh.ops.delete(bm,geom=[v for v in bm.verts if not(1.462<v.co.z<1.66 and abs(v.co.x)<.11)],context='VERTS');bm.to_mesh(neck.data);bm.free()
mod(neck,'DECIMATE',ratio=.3);put(neck,co(neck)+normals(neck)*.005);mod(neck,'SMOOTH',iterations=8,factor=.5)
shell,visor,extras=helmet()
radio=[box((-.062,-.148,1.085),(.072,.034,.118),'Kunststoff',.007),box((-.062,-.168,1.10),(.05,.006,.05),'Gummi',.002),
    beam((-.088,-.148,1.14),(-.088,-.148,1.215),.0042,'Gummi',10),beam((-.045,-.148,1.143),(-.045,-.148,1.157),.0075,'Metall',14)]
cable=[]
for q in points(0,1,26):
    a=Vector((-.045,-.15,1.157));b=Vector((-.07,-.158,1.33));c=Vector((-.078,-.05,1.565));r=(1-q)**2*a+2*q*(1-q)*b+q*q*c
    cable.append(r)
radio.append(pipe(cable,.0036,'Gummi',8))
buckle=[box((0,.158,1.046),(.056,.013,.04),'Metall',.004),box((0,.166,1.046),(.036,.005,.022),'Kunststoff',.002)]
# sit the buckle on the belt
tree=BVHTree.FromPolygons([Vector(v) for v in co(suit)],[list(p.vertices) for p in suit.data.polygons])
hit=tree.ray_cast(Vector((0,.5,1.046)),Vector((0,-1,0)))[0]
for o in buckle:o.location.y+=hit.y+.004-.158
hit=tree.ray_cast(Vector((-.062,-.5,1.085)),Vector((0,1,0)))[0]
for o in radio:o.location.y+=hit.y-.011+.148
gloveL,bootL,soleL=mirrored(glove,'HandL'),mirrored(boot,'SchuhL'),mirrored(sole,'SohleL')
painted={'suit':suit,'glove':glove,'boot':boot,'sole':sole,'neck':neck,'helmet':shell}

# ---------- atlas ----------
bpy.ops.object.select_all(action='DESELECT')
for o in painted.values():
    while o.data.uv_layers:o.data.uv_layers.remove(o.data.uv_layers[0])
    o.data.uv_layers.new(name='UVMap');o.select_set(True)
bpy.context.view_layer.objects.active=suit
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=radians(58),island_margin=.0,area_weight=.6,correct_aspect=True,scale_to_bounds=False)
bpy.ops.uv.select_all(action='SELECT');bpy.ops.uv.average_islands_scale()
bpy.ops.uv.pack_islands(margin_method='ADD',margin=.0016,rotate=True)
bpy.ops.object.mode_set(mode='OBJECT')
pos=np.zeros((SIZE,SIZE,3),np.float32);nor=np.zeros_like(pos);occ=np.ones((SIZE,SIZE),np.float32);part=np.zeros((SIZE,SIZE),np.int8)
texel=[]
# ambient occlusion per vertex against the whole figure in rest pose
allv=[];allf=[];n0=0
for o in list(painted.values())+[gloveL,bootL,soleL,visor]:
    v=co(o);allv+=[Vector(p) for p in v];allf+=[[i+n0 for i in p.vertices] for p in o.data.polygons];n0+=len(v)
tree=BVHTree.FromPolygons(allv,allf)
rng=np.random.default_rng(5);S0=rng.normal(size=(20,3));S0/=np.linalg.norm(S0,axis=1)[:,None]
def occlusion(v,n):
    r=np.empty(len(v))
    for i,(p,m) in enumerate(zip(v,n)):
        p0=Vector(p+m*.0025);h=0.;w=0.
        for s in S0:
            d=s+m*1.02;d=d/np.linalg.norm(d)
            loc,_,_,dist=tree.ray_cast(p0,Vector(d),.16)
            w+=1
            if loc:h+=1-dist/.16
        r[i]=1-h/w
    return r
ids={k:i+1 for i,k in enumerate(painted)}
for key,o in painted.items():
    me=o.data;me.calc_loop_triangles();v=co(o);n=normals(o);ao=occlusion(v,n)
    uv=np.empty(len(me.loops)*2);me.uv_layers[0].data.foreach_get('uv',uv);uv=uv.reshape(-1,2)
    for t in me.loop_triangles:
        q=uv[list(t.loops)]*SIZE-.5;vi=list(t.vertices)
        x0,y0=np.floor(q.min(0)-1.).astype(int);x1,y1=np.ceil(q.max(0)+1.).astype(int)
        x0,y0=max(x0,0),max(y0,0);x1,y1=min(x1,SIZE-1),min(y1,SIZE-1)
        gx,gy=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1))
        a,b,c=q;den=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(den)<1e-9:continue
        w1=((gx-a[0])*(c[1]-a[1])-(c[0]-a[0])*(gy-a[1]))/den;w2=((b[0]-a[0])*(gy-a[1])-(gx-a[0])*(b[1]-a[1]))/den;w0=1-w1-w2
        ins=(w0>=-.02)&(w1>=-.02)&(w2>=-.02)
        # a one texel border avoids dark seams
        near=(np.minimum(np.minimum(w0,w1),w2)>=-1.2/max(1e-3,abs(den)**.5))&(part[gy,gx]==0)
        m=ins|near
        if not m.any():continue
        yy,xx=gy[m],gx[m];W=np.stack([w0[m],w1[m],w2[m]],1)
        pos[yy,xx]=W@v[vi];nor[yy,xx]=W@n[vi];occ[yy,xx]=W@ao[vi];part[yy,xx]=ids[key]
    area=sum(p.area for p in me.polygons)
    texel.append((key,len(v),round(area,3)))
print('PAINTED',texel,'filled %.2f'%(part>0).mean())
np.savez(SRC/'atlas.npz',pos=pos,nor=nor,occ=occ,part=part,**{'id_'+k:i for k,i in ids.items()})
import runpy
paint=runpy.run_path(str(Path(__file__).resolve().parent/'bemalung.py'))['paint']
paint(SRC/'atlas.npz',SRC)
(SRC/'atlas.npz').unlink()
m=materials['Stoff'];nd=m.node_tree.nodes;bs=nd.get('Principled BSDF');ln=m.node_tree.links
def image(name,data):
    t=nd.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(SRC/name));t.image.pack()
    if data:t.image.colorspace_settings.name='Non-Color'
    return t
ln.new(image('crew_farbe.jpg',False).outputs[0],bs.inputs['Base Color'])
orm=image('crew_orm.jpg',True);sep=nd.new('ShaderNodeSeparateColor');ln.new(orm.outputs[0],sep.inputs[0])
ln.new(sep.outputs[1],bs.inputs['Roughness']);ln.new(sep.outputs[2],bs.inputs['Metallic'])
nm=nd.new('ShaderNodeNormalMap');ln.new(image('crew_normal.jpg',True).outputs[0],nm.inputs[1]);ln.new(nm.outputs[0],bs.inputs['Normal'])
for o in (gloveL,bootL,soleL):
    ref={'HandL':glove,'SchuhL':boot,'SohleL':sole}[o.name]
    o.data.uv_layers.new(name='UVMap')
    # mirrored faces run backwards
    for p,q in zip(o.data.polygons,ref.data.polygons):
        for a,b in zip(p.loop_indices,reversed(q.loop_indices)):o.data.uv_layers[0].data[a].uv=ref.data.uv_layers[0].data[b].uv
for o in list(painted.values())+[gloveL,bootL,soleL]:
    o.data.materials.clear();o.data.materials.append(m)
for o in pads:o.data.materials.clear();o.data.materials.append(materials['Kunststoff'])

# ---------- skeleton ----------
arm=bpy.data.armatures.new('Gelenke');rig=bpy.data.objects.new('Gelenke',arm);scn.collection.objects.link(rig);solo(rig)
bpy.ops.object.mode_set(mode='EDIT')
def bone(n,a,b,front=(0,1,0)):
    e=arm.edit_bones.new(n);e.head=tuple(a);e.tail=tuple(b);e.align_roll(Vector(front))
bone('Becken',(0,-.012,.905),(0,-.012,1.035));bone('Anzug',(0,-.012,1.035),(0,.018,1.47));bone('Kopf',(0,.028,1.515),(0,.05,1.74))
fore=D['fore']
for j,s in enumerate((-1,1)):
    bone('Oberarm%d'%j,sd(J['shoulder'],s),sd(J['elbow'],s));bone('Unterarm%d'%j,sd(J['elbow'],s),sd(J['wrist'],s))
    bone('Hand%d'%j,sd(J['wrist'],s),sd(J['wrist']+fore*.1,s))
    bone('Schenkel%d'%j,sd(J['hip'],s),sd(J['knee'],s));bone('Wade%d'%j,sd(J['knee'],s),sd(J['ankle'],s))
    bone('Schuh%d'%j,sd(J['ankle'],s),sd(J['ankle']+(.02,.14,-.05),s))
bpy.ops.object.mode_set(mode='OBJECT')
soft=[b.name for b in arm.bones if not b.name.startswith(('Kopf','Hand','Schuh'))]
for b in arm.bones:b.use_deform=b.name in soft
bpy.ops.object.select_all(action='DESELECT');suit.select_set(True);rig.select_set(True);bpy.context.view_layer.objects.active=rig
bpy.ops.object.parent_set(type='ARMATURE_AUTO')
for b in arm.bones:b.use_deform=True
solo(suit)
bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
bpy.ops.object.vertex_group_smooth(group_select_mode='ALL',factor=.5,repeat=5,expand=0.)
bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL',limit=4);bpy.ops.object.vertex_group_normalize_all(group_select_mode='ALL',lock_active=False)
bpy.ops.object.mode_set(mode='OBJECT')
# The collar belongs to the chest. Raised arms must not pull it open.
chest_group=suit.vertex_groups['Anzug'];pts=co(suit)
for j in (0,1):
    g=suit.vertex_groups['Oberarm%d'%j]
    for v in suit.data.vertices:
        for e in v.groups:
            if e.group==g.index and e.weight>0:
                p=pts[v.index];k=float(step(.085,.185,abs(p[0]))) if p[2]>1.33 else 1.
                if k<1:
                    chest_group.add([v.index],e.weight*(1-k),'ADD');g.add([v.index],e.weight*k,'REPLACE')
                break
bare=[v.index for v in suit.data.vertices if sum(g.weight for g in v.groups)<.99]
print('UNWEIGHTED',len(bare));assert not bare
def weigh(o,table):
    for name,w in table.items():
        g=o.vertex_groups.new(name=name);w=np.broadcast_to(w,(len(o.data.vertices),))
        for i,x in enumerate(w):
            if x>.001:g.add([i],float(x),'REPLACE')
def along(p,a,b):d=b-a;return (p-a)@d/(d@d)
for o,j,s in ((gloveL,0,-1),(glove,1,1)):
    w=step(.95,1.02,along(co(o)*(s,1,1),J['elbow'],J['wrist']));weigh(o,{'Hand%d'%j:w,'Unterarm%d'%j:1-w})
for o,j in ((bootL,0),(boot,1)):
    w=step(.165,.105,co(o)[:,2]);weigh(o,{'Schuh%d'%j:w,'Wade%d'%j:1-w})
for o,j in ((soleL,0),(sole,1)):weigh(o,{'Schuh%d'%j:1.})
w=step(1.50,1.56,co(neck)[:,2]);weigh(neck,{'Kopf':w,'Anzug':1-w})
for o in [shell,visor]+extras:weigh(o,{'Kopf':1.})
for o,j in zip(pads,(0,1)):
    # follow the trousers underneath, mostly with the shin
    w=step(J['knee'][2]+.07,J['knee'][2]-.02,co(o)[:,2]);weigh(o,{'Wade%d'%j:.25+.6*w,'Schenkel%d'%j:.75-.6*w})
bpy.context.view_layer.update()
for o in radio[:-1]:weigh(o,{'Anzug':1.})
z=np.array([(radio[-1].matrix_world@v.co).z for v in radio[-1].data.vertices]);w=step(1.42,1.55,z);weigh(radio[-1],{'Kopf':w,'Anzug':1-w})
for o in buckle:weigh(o,{'Becken':.5,'Anzug':.5})
parts=list(painted.values())+[gloveL,bootL,soleL,visor]+extras+radio+buckle+pads
deps=bpy.context.evaluated_depsgraph_get()
for o in parts:
    for md in list(o.modifiers):
        if md.type=='ARMATURE':o.modifiers.remove(md)
        else:solo(o);bpy.ops.object.modifier_apply(modifier=md.name)
    mw=o.matrix_world.copy();o.parent=None;o.data.transform(mw);o.matrix_world=Matrix.Identity(4)
    if not o.data.uv_layers:o.data.uv_layers.new(name='UVMap')
bpy.ops.object.select_all(action='DESELECT')
for o in parts:o.select_set(True)
bpy.context.view_layer.objects.active=suit;bpy.ops.object.join()
mod(suit,'TRIANGULATE',min_vertices=5)
suit.name=suit.data.name='Mechaniker';suit.parent=rig;suit.modifiers.new('Gelenke','ARMATURE').object=rig
print('CREW',len(suit.data.vertices),'vertices',len(suit.data.polygons),'faces',[x.name for x in suit.data.materials])
for o in list(scn.objects):
    if o not in (suit,rig):print('EXTRA',o.name);bpy.data.objects.remove(o)
bpy.ops.export_scene.gltf(filepath=str(OUT/'mechaniker.glb'),export_format='GLB',export_yup=True,export_apply=False,export_skins=True,export_def_bones=False,export_animations=False,export_tangents=True,export_cameras=False,export_lights=False,export_image_format='AUTO',export_rest_position_armature=True)
save('Mechaniker')
