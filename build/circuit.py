"""Blender interpretation of the static circuit using the game's numerical course."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from assembly import *
from mathutils import Euler
data=np.load(ROOT/'build'/'silbersee.npz')
path=data['path'].astype('f')
N=len(path)
length=np.fromfile(ASSET/'course.dat',dtype='<f4',count=2)[1]
spacing=length/N
land=add_collection("01    Bergwelt und See")
track=add_collection("02    Silbersee • 3,232 km")
safety=add_collection("03    Leitplanken")
pit=add_collection("04    Boxen • Tribünen")
gallery=add_collection("05    Felsgalerie")
event=add_collection("06    Fahnen • Schilder")
trees=add_collection("07    Natur • Geometry Nodes")
library=add_collection("80    Instanzvorlagen")
parts=load_file("Silbersee_Module",library)
for obj in parts.values():obj.location=(0,0,0)
library.hide_render=True
library.hide_viewport=True
library.hide_select=True
racing=add_collection('08    Vela GT')
car=load_file('Vela_GT_06',racing)
def mtl(name,*args,**kwargs):
    key=material(name,*args,**kwargs)
    return materials[key]
asphalt=mtl('Asphalt','505156',.01,.71,norm='asphalt',texture='asphalt_c',ns=.72)
nd=asphalt.node_tree.nodes
rough=nd.new('ShaderNodeTexImage');rough.location=(-824,88)
rough.image=bpy.data.images.load(str(SURF/'asphalt_r.png'),check_existing=True)
rough.image.colorspace_settings.name='Non-Color'
asphalt.node_tree.links.new(rough.outputs[0],nd.get('Principled BSDF').inputs['Roughness'])
barrier=mtl('Stahlplanke','939b9f',.75,.39,norm='metal',ns=.36)
marking=mtl('Markierung','eeede3',.01,.58)
red=mtl('Kerb rot','ce3319',.04,.52)
teal=mtl('Randstreifen','206651',0,.64)
base=mtl('Mauer','182329',.07,.574)
accent=mtl('Leuchtstreifen','dcfc3e',0,.38,.32)
concrete=mtl('Sichtbeton','828686',0,.74,norm='metal',ns=.69)
water=mtl('Wasser','237384',.34,.16,norm='wave',ns=.23)
lightline=mtl('Leuchtband','ffd4a6',0,.26,2.4)
def meshobj(label,verts,faces,collection,mats,smooth=True,uv=None,ids=None):
    verts=np.ascontiguousarray(verts,dtype=np.float32).reshape(-1,3)
    faces=np.ascontiguousarray(faces,dtype=np.int32).reshape(-1,4)
    me=bpy.data.meshes.new(label)
    me.vertices.add(len(verts));me.vertices.foreach_set('co',verts.ravel())
    me.loops.add(faces.size);me.loops.foreach_set('vertex_index',faces.ravel())
    me.polygons.add(len(faces));me.polygons.foreach_set('loop_start',np.arange(0,faces.size,4,dtype=np.int32))
    me.update(calc_edges=True)
    for m in mats:me.materials.append(m)
    if ids is not None:me.polygons.foreach_set('material_index',np.ascontiguousarray(ids,dtype=np.int32).ravel())
    if smooth:me.polygons.foreach_set('use_smooth',np.ones(len(faces),dtype=bool))
    if uv is not None:
        layer=me.uv_layers.new(name='UVMap')
        uv=np.asarray(uv,dtype=np.float32).reshape(-1,2)
        layer.data.foreach_set('uv',np.ascontiguousarray(uv[faces.ravel()]).ravel())
    obj=bpy.data.objects.new(label,me)
    collection.objects.link(obj)
    return obj
def faces(h,w):
    i=(np.arange(h-1,dtype=np.int32)[:,None]*w+np.arange(w-1)).ravel()
    return np.stack([i,i+1,i+1+w,i+w],axis=-1)
def position_samples(ds):
    d=np.mod(np.asarray(ds,dtype=np.float64),length)/spacing
    i=d.astype('i')%N
    f=(d-np.floor(d)).astype('f')[:,None]
    line=path[i]*(1.-f)+path[(i+1)%N]*f
    fw=line[:,3:6]
    right=line[:,6:9]
    return line[:,:3],fw,right,np.cross(right,fw)
def transform(s,x=0.,h=0.,yaw=0.):
    c,f,r,u=position_samples([s])
    basis=Matrix(np.stack([r[0],f[0],u[0]],axis=1).tolist()).to_4x4()
    basis.translation=Vector((c[0]+x*r[0]+h*u[0]).tolist())
    return basis @ Matrix.Rotation(yaw,4,'Z')
def strip(label,profile,mats,coll=track,lo=0.,hi=length,step=1.41,zig=False):
    a=np.linspace(lo,hi,int((hi-lo)/step)+2,dtype='f')
    c,f,r,u=position_samples(a)
    vs=np.array([c+r*dx+u*dh for dx,dh in profile]).transpose(1,0,2)
    uv=np.array([np.stack([a*0+dx+dh,a],axis=1) for dx,dh in profile]).transpose(1,0,2)/4.21
    fs=faces(len(a),len(profile))
    mat_id=np.repeat((np.arange(len(a)-1)%2).astype('i'),len(profile)-1) if zig else None
    return meshobj(label,vs,fs,coll,mats,True,uv,mat_id)
def asset(name,coll,s,x=0.,h=0.,ang=0.,mult=1.):
    new=bpy.data.objects.new(name,parts[name].data)
    coll.objects.link(new)
    new.matrix_world=transform(s,x,h,ang) @ Matrix.Scale(mult,4)
    return new
def tag(name,file,tf,w,h,coll=event):
    k="Motiv "+file
    if k not in materials:mtl(k,'ffffff',.07,.422,texture=file)
    o=meshobj(name,[(-w/2,0,-h/2),(w/2,0,-h/2),(w/2,0,h/2),(-w/2,0,h/2)],[[0,1,2,3]],coll,[materials[k]],False,[(0,0),(1,0),(1,1),(0,1)])
    o.matrix_world=tf
    return o
def instance_nodes(label,source,coords,rots,sizes,coll=trees):
    me=bpy.data.meshes.new(label)
    me.vertices.add(len(coords))
    me.vertices.foreach_set('co',np.ascontiguousarray(coords,dtype='f').ravel())
    me.update()
    angles=me.attributes.new("Drehung","FLOAT_VECTOR","POINT")
    angles.data.foreach_set("vector",np.ascontiguousarray(rots,dtype='f').ravel())
    scale=me.attributes.new("Maßstab","FLOAT","POINT")
    scale.data.foreach_set("value",np.ascontiguousarray(sizes,dtype='f').ravel())
    obj=bpy.data.objects.new(label,me)
    coll.objects.link(obj)
    group=bpy.data.node_groups.new(label,'GeometryNodeTree')
    group.interface.new_socket(name="Geometrie",in_out='INPUT',socket_type='NodeSocketGeometry')
    group.interface.new_socket(name="Geometrie",in_out='OUTPUT',socket_type='NodeSocketGeometry')
    nodes=group.nodes;links=group.links
    src=nodes.new("NodeGroupInput");src.location=(-650,280)
    lib=nodes.new("GeometryNodeObjectInfo");lib.location=(-610,30)
    lib.inputs['Object'].default_value=source;lib.inputs['As Instance'].default_value=True
    inst=nodes.new("GeometryNodeInstanceOnPoints");inst.location=(-83,186)
    out=nodes.new("NodeGroupOutput");out.location=(220,185)
    links.new(src.outputs[0],inst.inputs['Points'])
    links.new(lib.outputs['Geometry'],inst.inputs['Instance'])
    for name,target,kind,coords in [('Drehung','Rotation','FLOAT_VECTOR',(-392,-190)),('Maßstab','Scale','FLOAT',(-385,-427))]:
        node=nodes.new("GeometryNodeInputNamedAttribute");node.data_type=kind;node.location=coords
        node.inputs['Name'].default_value=name
        links.new(node.outputs['Attribute'],inst.inputs[target])
    links.new(inst.outputs['Instances'],out.inputs[0])
    mod=obj.modifiers.new(label,"NODES");mod.node_group=group
    obj['Anzahl']=len(sizes)
    return obj
terrain=mtl('Bergwiese und Kalkstein','6c7735',0,.836,norm='meadow',texture='meadow_c',ns=.45)
nodes=terrain.node_tree.nodes;edges=terrain.node_tree.links
bs=nodes.get('Principled BSDF');bs.location=(370,0)
for img in nodes:
    if img.type=='TEX_IMAGE':img.projection='BOX';img.projection_blend=.23
grass=next(n for n in nodes if n.type=='TEX_IMAGE' and 'meadow_c' in n.image.name)
grass.location=(-704,537)
stone=nodes.new('ShaderNodeTexImage');stone.image=bpy.data.images.load(str(SURF/'granite_c.png'),check_existing=True)
stone.projection='BOX';stone.projection_blend=.3;stone.location=(-705,208)
tc=nodes.new('ShaderNodeTexCoord');tc.location=(-1465,205)
scale=nodes.new('ShaderNodeVectorMath');scale.operation='SCALE';scale.location=(-1196,180);scale.inputs['Scale'].default_value=.131
edges.new(tc.outputs['Object'],scale.inputs[0])
for tex in nodes:
    if tex.type=='TEX_IMAGE':edges.new(scale.outputs[0],tex.inputs[0])
def zones(src,low,high,x,y):
    sep=nodes.new('ShaderNodeSeparateXYZ');sep.location=(x,y)
    edges.new(src,sep.inputs[0])
    m=nodes.new('ShaderNodeMapRange');m.location=(x+184,y)
    edges.new(sep.outputs[2],m.inputs[0]);m.inputs[1].default_value=low;m.inputs[2].default_value=high
    return m.outputs[0]
geo_node=nodes.new('ShaderNodeNewGeometry');geo_node.location=(-1533,1056)
cliff=zones(geo_node.outputs['Normal'],.87,.70,-1252,1167)
snow=zones(geo_node.outputs['Position'],196.,407.,-1252,865)
mix=nodes.new('ShaderNodeMixRGB');mix.location=(-233,512)
edges.new(cliff,mix.inputs[0]);edges.new(grass.outputs[0],mix.inputs[1]);edges.new(stone.outputs[0],mix.inputs[2])
sm=nodes.new('ShaderNodeMixRGB');sm.location=(66,524)
edges.new(snow,sm.inputs[0]);edges.new(mix.outputs[0],sm.inputs[1]);sm.inputs[2].default_value=(.82,.875,.96,1.)
edges.new(sm.outputs[0],bs.inputs['Base Color'])
grid_v=data['verts'][:,:,[0,2,1]]*[1,-1,1]
h,w=grid_v.shape[:2]
ground=meshobj("Relief",grid_v,faces(h,w),land,[terrain])
meshobj("Silbersee",[(-1075,-741,0),(103,-741,0),(103,779,0),(-1075,779,0)],[[0,1,2,3]],land,[water],False,[(0,0),(81,0),(81,92),(0,92)])
strip('Fahrbahn • PBR',[(-8.37,-.048),(-7.62,0),(-6.68,0),(0,0),(6.68,0),(7.62,0),(8.37,-.048)],[asphalt],step=.946)
strip('Boxengasse',[(7.77,-.064),(21.,-.032)],[asphalt],pit,-149.,95.)
for side in [-1,1]:
    def prof(coords):
        return [(p[0]*side,p[1]) for p in (coords if side==1 else coords[::-1])]
    strip('Randlinie',prof([(6.43,.016),(6.62,.016)]),[marking],step=1.)
    strip('Kerbs',prof([(6.75,.027),(7.47,.072),(7.58,.024)]),[marking,red],step=1.774,zig=True)
    strip('Auslauf',prof([(7.58,.018),(8.35,-.025)]),[teal])
    strip('Leitschiene',prof([(8.38,.208),(8.238,.247),(8.212,.301),(8.372,.397),(8.381,.425),(8.204,.53),(8.201,.609),(8.38,.679),(8.4,.705),(8.219,.779),(8.219,.833),(8.407,.88)]),[barrier],safety,98.,length-148.,2.44)
    strip('Boxenmauer',prof([(8.07,-.04),(8.07,1.14),(8.56,1.14),(8.59,-.04)]),[base],pit,-148.,98.)
    strip('Boxenlinie',prof([(8.048,.687),(8.048,.802)]),[accent],pit,-148.,98.)
    for s in range(-146,96,10):asset('Fahne',event,s,side*9.12,0.,side*.54)
    for s in range(-142,100,31):asset('Lampe',pit,s,side*9.26,0.,pi if side<0 else 0.)
    for name,interval,k in [('Pfosten',4,8.52),('Leitpfahl',24,8.747)]:
        ts=np.arange(98,length-148,interval)
        tfs=[transform(s,k*side) for s in ts]
        instance_nodes(name+(' West' if side<0 else ' Ost'),parts[name],[list(t.translation) for t in tfs],[list(t.to_euler()) for t in tfs],np.ones(len(ts)),safety)
for i in range(-13,8):
    asset('Boxen',pit,i*10.,18.)
    if i%2==0:tag('Boxenschild','title' if i%4 else 'start',transform(i*10.,14.337,7.372,-pi/2),9.2,1.072,pit)
for i in range(-12,4):asset('Tribune',pit,i*10.,-12.31)
for i in range(-143,86,7):asset('Kegel',pit,i,10.)
for s in [0.,738.,1372.,2145.,2964.]:
    asset('Bruecke',event,s)
    tag('Beschriftung','start' if s in [0.,2145.] else 'title',transform(s-.704,0.,6.724),16.6,1.934)
asset('Ampel',event,0.,0.,5.124)
for distance,sign in [(421,1),(851,1),(1160,-1),(1440,1),(1705,-1),(2275,1),(2545,-1),(2822,1)]:
    for j in range(8):
        s=distance-31.+11*j
        tag('Kurve','right' if sign>0 else 'left',transform(s,-sign*8.985,1.79,sign*.49),1.68,1.68)
        asset('Leitpfahl',event,s+.21,-sign*9.15,.42,0.,1.4)
    for d in [50,100]:
        tag('Bremspunkt',str(d),transform(distance-d-22.,-sign*8.668,1.87,sign*.13),1.54,1.54)
        asset('Leitpfahl',event,distance-d-21.81,-sign*8.737,.36,0.,1.45)
    for j in range(7):
        asset('Fahne',event,distance-42.+j*13.9,-sign*10.48,-.21,sign*.43,.87)
for s in [169.,514.,697.,965.,1380.,1552.,1940.,2189.,2477.,2717.,2922.]:
    sign=1 if int(s)%2==1 else -1
    for j in range(5):tag("Werbebande","title" if j%2==0 else "start",transform(s+j*9.1,8.93*sign,1.316,-sign*1.51),8.54,1.041)
for i in range(26):
    for j in range(2):
        a,b=i*.5-6.5,(i+1)*.5-6.5
        strip('Ziellinie',[(a,.021),(b,.021)],[marking if (i+j)%2==0 else base],track,-.5+j*.5,0.+j*.5)
for i in range(6):
    x=2.82*(-1)**i
    ds=-2.-i*8.
    strip("Startfeld",[(x-1.42,.022),(x+1.42,.022)],[marking],track,ds-.12,ds)
    for sg in (-1,1):
        a=x+1.37*sg
        strip("Startfeld",[(a-.05,.022),(a+.05,.022)],[marking],track,ds-1.4,ds)
strip("Felsgalerie",[(-9.87,-.41),(-9.856,6.818),(9.78,6.818),(9.7,7.42),(-10.774,7.45),(-10.946,-.61)],[concrete],gallery,1192.,1357.)
strip("Sockel",[(-9.81,.036),(-9.81,1.432)],[base],gallery,1192.,1357.)
strip("Leuchtband",[(-9.784,1.32),(-9.784,1.594)],[lightline],gallery,1192.,1357.)
for x in [-5.711,5.711]:strip("Deckenlicht",[(x+.091,6.62),(x-.091,6.62)],[lightline],gallery,1192.,1357.)
for s in np.linspace(1192.,1357.,21):asset('Pfeiler',gallery,s,9.13)
for point in [(-197.,327.,101.),(-402.,425.,82.),(434.,14.,157.),(124.,-420.,123.)]:
    o=asset('Ballon',event,0.);o.location=point
a=Vector((114,186,73.2));b=Vector((-115,448,47.4))
ang=atan2((b-a).y,(b-a).x)
for p in (a,b):
    o=asset('Mast',event,0.)
    o.location=p;o.rotation_euler=(0,0,ang)
for sg in (-1,1):
    def cable(t):
        return a.lerp(b,t)+Vector((-sin(ang)*sg*4.8,cos(ang)*sg*4.8,32.78-19*4*t*(1-t)))
    o=pipe([cable(t) for t in points(0,1,39)],.066,base.name)
    move(o,event)
    for t in [.086,.286,.486,.686,.886]:
        o=asset('Seilbahn',event,0.)
        o.location=cable(t)-Vector((0.,0.,5.08));o.rotation_euler=(0,0,ang)
# Share the game township and scattered forest instead of materializing many millions of polygons.
import re
s=(ROOT/'game'/'src'/'world.gd').read_text('utf-8')
village=re.search(r'const VILLAGE=\[(.*?)\]',s).group(1)
sc=np.fromfile(ASSET/'scatter.dat',dtype='<f4').reshape(-1,7)
keep=np.ones(len(sc),bool)
for xyz in re.findall(r'Vector3\((.*?)\)',village):
    x,h,z=map(float,xyz.split(','))
    o=asset('Chalet',land,0.)
    o.location=(x,-z,h-.43);o.rotation_euler=(0,0,(x*41.7%1.-.5)*.62)
    keep&=((sc[:,1]-x)**2+(sc[:,2]-h)**2+(sc[:,3]-z)**2>77.)
sc=sc[keep]
for i,k in enumerate(['Fichte','Larch','SteinA','SteinB','Bueschel']):
    data=sc[sc[:,0]==i]
    x=data[:,1];y=-data[:,3];z=data[:,2]
    near=(x>-180)&(x<755)&(y>-478)&(y<665)&(z<100.)
    variants=[(k+'Detail',near),(k+'Fern',~near)] if i<2 else [(k,np.ones(len(x),bool))]
    for key,sel in variants:
        coords=np.stack([x,y,z],axis=1)[sel]
        rotations=np.stack([x*0,x*0,data[:,5]],axis=1)[sel]
        sizes=data[sel,4]
        instance_nodes(key,parts[key],coords,rotations,sizes)
offset=transform(-44.15,-2.82,.012)
for o in car.values():o.matrix_world=offset @ o.matrix_world
sky('b2cfe7',True)
light("Nachmittagssonne","SUN",(418,724,562),3.22,(1.,.839,.645),2.1,(0.,0.,0.))
scn.camera=camera("01  Seepromenade",transform(301.,.08,2.079).translation,transform(350.,.4,2.3).translation,26)
camera("02  Startfeld",transform(-51.,-3.99,2.2).translation,transform(-28.,1.1,.71).translation,29)
camera("03  Kurvenplan",(263.,71.,1588.),(263.,71.,0.),41,2018.)
camera("04  Silbersee",(-579.,-657.,564.),(183.,155.,27.),33)
# A second scene shares the original track, forest instances and lighting.
# No exterior body obscures the separate camera inside the cockpit.
scn.name="01    Rundkurs"
layer=add_collection("09    Cockpit")
cab=cockpit_set(layer)
mount=transform(179.,-.36,.012)
# Badges, displays and shift lights follow the wheel hub.
for o in cab.values():
    if not o.parent:o.matrix_world=mount @ o.matrix_basis
seat=driver_cam(mount)
move(seat,layer)
scn2=bpy.data.scenes.new("02    Cockpit")
scn2.world=scn.world
for c in scn.collection.children:
    if c!=racing:scn2.collection.children.link(c)
scn.collection.children.unlink(layer)
scn2.camera=seat
scn2.render.engine='CYCLES'
scn2.cycles.samples=48
scn2.cycles.use_denoising=True
scn2.cycles.max_bounces=5
scn2.render.resolution_x=1920;scn2.render.resolution_y=1080;scn2.render.resolution_percentage=100
scn2.render.filepath="//Fahrersicht_Render.png"
scn2.view_settings.view_transform="AgX"
scn2.view_settings.look="AgX - Medium High Contrast"
# Bring the supplied prototype onto the grid as an independent assembly,
# including its original 32-channel damage controller. Both cars coexist.
def studio_parts(name,names):
    with bpy.data.libraries.load(str(SCENE/(name+'.blend')),link=False) as (src,dst):
        dst.collections=[n for n in src.collections if any(n.startswith(a) for a in names)]
    return list(dst.collections)
team=studio_parts('Mixar_Vanta_63',['01    MIXAR'])[0]
scn.collection.children.link(team)
vanta_objects=list(team.all_objects)
assert len(vanta_objects)>40
for ob in vanta_objects:
    ob['Fahrzeug']='MIXAR'
    if ob.name.startswith('Schadensregler'):ob.name='Schadensregler • 63'
    if not ob.parent:ob.matrix_world=transform(-36.8,2.695,.012) @ ob.matrix_world
camera("05  Vanta 63",transform(-30.8,-1.053,1.767).translation,transform(-36.8,2.81,.655).translation,47.5)
# Arrive on the same road, with an unobstructed view past the other car.
scn3=bpy.data.scenes.new("03    Vanta 63")
scn3.world=scn.world
for col in scn.collection.children:
    if col!=team:scn3.collection.children.link(col)
seatplace=transform(-54.06,-.12,.012)
driver_parts=studio_parts('Vanta_Cockpit',['01    MIXAR','02    Frontpartie','03    Fahrer'])
assert len(driver_parts)==3,len(driver_parts)
for col in driver_parts:scn3.collection.children.link(col)
# The secondary scene has not evaluated its object matrices yet. Use
# authored local transforms for the root objects to keep hub and sleeve pivots.
for col in driver_parts:
    for ob in col.all_objects:
        if not ob.parent:ob.matrix_world=seatplace @ ob.matrix_basis
eye=Vector((-.125,-.278,.833))
cam=camera('06  Vanta • Fahrer',seatplace @ eye,seatplace @ (eye+Vector((0.,1.,-.152))),14.621)
fill=light('Vanta • Aufhellung','AREA',seatplace @ Vector((-.131,-.109,.931)),2.51,(.871,.932,1.),.43,seatplace @ Vector((-.11,.28,.596)),.121)
move(fill,next(c for c in driver_parts if c.name.startswith("01 ")))
scn3.camera=cam
scn3.render.engine='CYCLES'
scn3.cycles.samples=48
scn3.cycles.use_denoising=True
scn3.cycles.max_bounces=5
scn3.render.resolution_x=1920;scn3.render.resolution_y=1080;scn3.render.resolution_percentage=100
scn3.render.filepath="//Vanta_Startfeld_Render.png"
scn3.view_settings.view_transform="AgX"
scn3.view_settings.look="AgX - Medium High Contrast"
scn.cursor.location=transform(0.).translation
set_view((224,72,19),1064,(-.133,.827,-.94),'PERSP',37)
finish('Silbersee_Rundkurs')
