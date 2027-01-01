"""Editable track. Run editable.py in host Python, then this script in Blender."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from assembly import *
DIR=ROOT/'geo'/'editable'
DAT=ASSET/'eifel'
scn.name="01    Nürburgring • Nordschleife"
land=add_collection("01    Eifel und Ortskerne")
track=add_collection("02    Nordschleife • 20,832 km")
safety=add_collection("03    Leitplanken und Fangzäune")
pit=add_collection("04    T13, Überführungen und Streckenposten")
markers=add_collection("05    Streckenschilder")
trees=add_collection("06    Vegetation • Geometry Nodes")
library=add_collection("80    Instanzvorlagen")
parts=load_file("Silbersee_Module",library)
parts.update(load_file("Eifel_Module",library))
for o in parts.values():o.location=(0,0,0)
library.hide_render=True
library.hide_viewport=True
library.hide_select=True
def mtl(name,*args,**kwargs):
    key=material(name,*args,**kwargs)
    return materials[key]
def matrix(v):return np.ascontiguousarray(v,dtype='f').ravel()
def construct(name,p,tri,coll,mats,uv=None,ids=None,smooth=False,colors=None):
    me=bpy.data.meshes.new(name)
    me.vertices.add(len(p));me.vertices.foreach_set('co',matrix(p))
    me.loops.add(len(tri)*3);me.loops.foreach_set('vertex_index',np.ascontiguousarray(tri,dtype='i').ravel())
    me.polygons.add(len(tri))
    me.polygons.foreach_set('loop_start',np.arange(0,len(tri)*3,3,dtype='i'))
    me.polygons.foreach_set('use_smooth',np.full(len(tri),smooth,dtype=bool))
    for m in mats:me.materials.append(m)
    if ids is not None:me.polygons.foreach_set('material_index',np.ascontiguousarray(ids,dtype='i').ravel())
    me.update(calc_edges=True)
    if uv is not None:
        layer=me.uv_layers.new(name='UVMap')
        layer.data.foreach_set('uv',matrix(uv[tri.ravel()]))
    if colors is not None:
        layer=me.color_attributes.new(name="Landschaft",type='FLOAT_COLOR',domain='POINT')
        layer.data.foreach_set('color',matrix(colors))
    obj=bpy.data.objects.new(name,me);coll.objects.link(obj)
    print("MESH",name,len(me.polygons))
    return obj
def painted(m):
    nd=m.node_tree.nodes
    c=nd.new('ShaderNodeVertexColor');c.layer_name='Landschaft';c.location=(-630,200)
    m.node_tree.links.new(c.outputs['Color'],nd.get('Principled BSDF').inputs['Base Color'])
def layer(i):
    with np.load(DIR/('layer%d.npz'%i)) as f:return dict(f)
def scenery():
    m=mtl("Eifel • Wiesen, Wald und Schiefer","6f8848",.02,.92,norm='meadow',ns=.52)
    painted(m)
    d=layer(0)
    forest,urban,reflect,_=d['colors'].T
    c=np.array([.137,.19,.053])+reflect[:,None]*[.094,.126,.041]
    c=c*(1-forest[:,None])+forest[:,None]*[.038,.052,.022]
    c=c*(1-urban[:,None])+urban[:,None]*[.131,.125,.11]
    shades=np.c_[c,np.ones(len(c))].astype('f')
    construct("Geländemodell • 56 km²",d['p'],d['f'],land,[m],d['p'][:,:2]*.243,smooth=True,colors=shades)
    d=layer(4)
    fac=mtl("Dächer und Fassaden","b5ad9b",.025,.824)
    painted(fac)
    o=construct("3.243 Gebäude • LoD2",d['p'],d['f'],land,[fac],d['uv'],colors=d['colors'])
    o["Daten"]="© GeoBasis-DE / LVermGeoRP 2026, dl-de/by-2-0, www.lvermgeo.rlp.de [Daten bearbeitet]"
scenery()
asphalt=mtl("Asphalt","56575a",.01,.71,norm="asphalt",texture="asphalt_c",ns=.67)
grass=mtl("Bankett","7a8637",.0,.95,norm="meadow",texture="meadow_c",ns=.73)
red=mtl("Randstein • Rot","c32817",.06,.76,norm='asphalt',ns=.58)
white=mtl("Randstein • Weiss","e0ded2",.04,.72,norm='asphalt',ns=.55)
slab=mtl("Beton • Karussell","959286",.02,.82,norm='asphalt',ns=.41)
lane=mtl("Fahrbahnmarkierung","d8d6ca",.02,.74)
tar=mtl("Gummi","1c1c1b",.012,.81)
steel=mtl("Leitplanke","8e979d",.58,.388,norm='metal',ns=.67)
def pavement():
    d=layer(1)
    f=d['f']
    x,s=d['uv'][f].mean(axis=1).T
    width=d['uv2'][f,0].mean(axis=1)
    rim=d['colors'][f,0].mean(axis=1)
    bowl=d['colors'][f,1].mean(axis=1)
    m=np.where(abs(x)>width,1,0)
    m=np.where((rim>.42)&(abs(x)>width)&(abs(x)<width+.86),np.where(np.sin(s*1.77)>0,2,3),m)
    m=np.where((bowl>.24)&(x>-4.12)&(x<.02),4,m)
    road=construct("Fahrbahn • Betonrinnen und Verbreiterungen",d['p'],f,track,[asphalt,grass,red,white,slab],d['uv']*.237,m,True)
    road["Streckenlänge (m)"]=20832.
    road["Quellen"]="© OpenStreetMap-Mitwirkende, ODbL 1.0, www.openstreetmap.org/copyright"
    d=layer(2)
    s=d['uv'][d['f'],1].mean(axis=1)
    paint=np.zeros(len(s),dtype=bool)
    for pos,radius in [(0,97),(240,45),(7748,96),(12096,84),(14268,81),(16910,55),(20549,73)]:paint|=abs(s-pos)<radius
    m=np.where(paint,np.where(s*.129%1.>.5,1,2),0)
    construct("Dreifachprofil",d['p'],d['f'],safety,[steel,red,white],d['uv']*.31,m)
    d=layer(3)
    fence=mtl("Schutzgeflecht","424c50",.42,.55)
    nd=fence.node_tree.nodes;L=fence.node_tree.links
    uv_node=nd.new('ShaderNodeTexCoord');uv_node.location=(-930,0)
    split=nd.new('ShaderNodeSeparateXYZ');split.location=(-738,0);L.new(uv_node.outputs['UV'],split.inputs[0])
    def math_node(op,a,b,x,y):
        n=nd.new("ShaderNodeMath");n.operation=op;n.location=(x,y)
        L.new(a,n.inputs[0])
        if isinstance(b,float):n.inputs[1].default_value=b
        else:L.new(b,n.inputs[1])
        return n.outputs[0]
    wires=[]
    for i,op in enumerate(('ADD','SUBTRACT')):
        q=math_node(op,split.outputs[0],split.outputs[1],-538,520*i)
        t=math_node('FRACT',q,.0,-348,520*i)
        wires.append(math_node('LESS_THAN',t,.033,-140,520*i))
    final=math_node("MAXIMUM",*wires,70,201)
    bs=nd.get("Principled BSDF");bs.location=(335,10);nd.get("Material Output").location=(666,0)
    L.new(final,bs.inputs['Alpha'])
    construct("Maschendraht",d['p'],d['f'],safety,[fence],d['uv']*[5.,6.5])
pavement()
def local(v):return v[:,[0,2,1]]*np.array([1.,-1.,1.],dtype='f')
with (DAT/'course.dat').open('rb') as f:
    count=int.from_bytes(f.read(4),"little")
    length=np.fromfile(f,'<f4',count=1)[0]
    values=np.fromfile(f,'<f4',count=count*10).reshape(count,10)
    path=local(values[:,:3]);fwd=local(values[:,3:6]);right=local(values[:,6:9])
    up=np.cross(right,fwd)
    extra=np.fromfile(f,'<f4').reshape(count,7)
def transform(s,x=.0,h=.0,angle=.0):
    u=s/.75
    i=int(np.floor(u))%count
    k=(i+1)%count
    def interp(data):return data[i]+(data[k]-data[i])*(u%1.)
    r=interp(right);f=interp(fwd);n=interp(up)
    tf=Matrix(np.stack([r,f,n],axis=1).tolist()).to_4x4().normalized()
    p=interp(path)+x*r+h*n
    p[2]+=np.clip(x,-3.8,.0)*.162*interp(extra)[5]
    tf.translation=Vector(p.tolist())
    return tf @ Matrix.Rotation(angle,4,'Z')
def stripe(name,x,width,height,mat,coll=track):
    p=path+x[:,None]*right+height*up
    p[:,2]+=.162*extra[:,5]*np.clip(x,-3.8,.0)
    pair=np.stack([p-right*(width/2),p+right*(width/2)],axis=1).reshape(-1,3)
    j=np.arange(0,count*2,2,dtype='i')
    tri=np.vstack([np.c_[j,j+1,j+2],np.c_[j+1,j+3,j+2]])%(count*2)
    construct(name,pair,tri,coll,[mat])
for sig in [-1,1]:stripe("Randlinie",sig*(extra[:,0]-.154),.146,.006,lane)
def patch(name,s,x,h,width,depth,mat):
    obj=construct(name,np.array([[-width/2,-depth/2,0],[width/2,-depth/2,0],[width/2,depth/2,0],[-width/2,depth/2,0]]),np.array([[0,1,2],[0,2,3]]),track,[mat])
    obj.matrix_world=transform(s,x,h)
for i in range(-9,9):
    for j in range(2):patch("Start und Ziel • T13",-.25+.5*j,(i+.5)*.51,.013,.51,.51,[lane,tar][(i+j)%2])
def instance_nodes(label,source,coords,rots,sizes,coll=trees):
    me=bpy.data.meshes.new(label)
    me.vertices.add(len(coords))
    me.vertices.foreach_set('co',np.ascontiguousarray(coords,dtype='f').ravel())
    me.update()
    angles=me.attributes.new("Drehung","FLOAT_VECTOR","POINT")
    angles.data.foreach_set("vector",np.ascontiguousarray(rots,dtype='f').ravel())
    scale=me.attributes.new("Maßstab","FLOAT_VECTOR","POINT")
    scale.data.foreach_set("vector",np.ascontiguousarray(sizes,dtype='f').ravel())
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
    for name,target,kind,coords in [('Drehung','Rotation','FLOAT_VECTOR',(-392,-190)),('Maßstab','Scale','FLOAT_VECTOR',(-385,-427))]:
        node=nodes.new("GeometryNodeInputNamedAttribute");node.data_type=kind;node.location=coords
        node.inputs['Name'].default_value=name
        links.new(node.outputs['Attribute'],inst.inputs[target])
    links.new(inst.outputs['Instances'],out.inputs[0])
    mod=obj.modifiers.new(label,"NODES");mod.node_group=group
    obj['Anzahl']=len(sizes)
    return obj

def vegetation():
    with np.load(DIR/'points.npz') as data:
        for index in data.files:
            k,zone=divmod(int(index),10)
            a=data[index]
            col=trees if k<4 else safety
            name=['Fichte','Buche','Bueschel','Buche','Profil','Draht'][k]
            if k in [0,1] and zone==2:name+='Fern'
            if k in [0,1] and zone==0:
                # Fine branches in the vicinity of the road cameras.
                active=np.zeros(len(a),bool)
                for s in [0.,179.,4050.,12060.,14240.,18112.,19850.]:
                    p=transform(s).translation
                    active|=(a[:,0]-p.x)**2+(a[:,1]-p.y)**2 < 158.**2
                near=a[active]
                if len(near):instance_nodes(name+' • Nah',parts[name+'Detail'],near[:,:3],near[:,3:6],near[:,6:9],col)
                a=a[~active]
            inst=instance_nodes(name+' • '+str(zone),parts[name],a[:,:3],a[:,3:6],a[:,6:9],col)
            if zone>0:inst.display_type='BOUNDS'
vegetation()
def asset(name,s,x=0.,h=0.,ang=0.,mult=1.):
    obj=bpy.data.objects.new(name,parts[name].data)
    pit.objects.link(obj)
    obj.matrix_world=transform(s,x,h,ang) @ Matrix.Scale(mult,4)
    return obj
def sign(name,texture,tf,w,h,index=-1):
    key="Motiv "+texture
    if key not in materials:mtl(key,'ffffff',.11,.476,texture=texture)
    a=np.asarray([[-w/2,0,-h/2],[w/2,0,-h/2],[w/2,0,h/2],[-w/2,0,h/2]],'f')
    uv=np.asarray([[0,0],[1,0],[1,1],[0,1]],'f')
    if index>=0:uv=(uv+[index%4,15-index//4])/[4.,16.]
    o=construct(name,a,np.asarray([[0,1,2],[0,2,3]]),markers,[materials[key]],uv)
    o.matrix_world=tf
    return o
def equipment():
    for s,texture in [(0.,'ring_start'),(18120.,'ring_gate')]:
        asset("RingTor",s)
        for sig in [-1,1]:
            sign('Streckentor',texture,transform(s,0.,6.735)@Matrix.Translation((0,.745*sig,0))@Matrix.Rotation(0 if sig<0 else pi,4,'Z'),19.85,1.966)
    asset('Ampel',0.,0.,5.124)
    for s in [4062.,19851.]:
        asset("Talbruecke",s)
        sign("Überführung","ring_green" if s==4062. else "ring_gate",transform(s,.0,5.91)@Matrix.Translation((0,-4.562,0)),14.7,1.416)
    for j in range(-2,10):
        asset('Tribune',j*10.,-11.84,-.23)
        if j%2==0:asset('Fahne',j*10.,10.4)
    for k in [34.,86.,439.,972.,1649.,2120.,2950.,3548.,4101.,4786.,5225.,5826.,6511.,7164.,7611.,8114.,8775.,9401.,10249.,11389.,12208.,13002.,13501.,14179.,14952.,15591.,16358.,17169.,17991.,18847.,19661.,20127.,20587.]:
        j=round(k/.75)%count
        side=-1. if values[j,9]<0. else 1.
        asset('Rettung',k,side*(extra[j,1 if side<0 else 2]+2.53),.04,-side*.27)
    sectors=(DAT/'sectors.dat').read_text('utf8').splitlines()
    for i in [*range(1,len(sectors)-1),*range(len(sectors),len(sectors)+20)]:
        km=i>=len(sectors)
        if km:
            s=(i+1-len(sectors))*1000.
            title='%d km'%(s/1000)
        else:
            raw,title=sectors[i].split('|');s=float(raw)
        width=1.26 if km else 2.76
        h=1.335 if km else 1.82
        side=1. if km or values[round((s+48.)/.75)%count,9]<0. else -1.
        x=side*(extra[round(s/.75)%count,1 if side<0 else 2]+width*.52+.39)
        asset('Bock' if km else 'Signal',s,x,.0,-side*.3)
        tf=transform(s,x,h,-side*.3)@Matrix.Translation((0,-.121,0))
        sign(title,"ring_tafeln",tf,width,width*.25,i)
equipment()
# Two separate driver sets retain all deformation sliders from the car projects.
racing=add_collection('07    Vela GT')
car=load_file('Vela_GT_06',racing)
offset=transform(-27.55,2.4,.016)
for o in car.values():o.matrix_world=offset @ o.matrix_world
with bpy.data.libraries.load(str(SCENE/'Mixar_Vanta_63.blend'),link=False) as (src,dst):
    dst.collections=[n for n in src.collections if n.startswith('01    MIXAR')]
team=dst.collections[0]
scn.collection.children.link(team)
team.name='08    MIXAR Vanta 63'
for ob in team.all_objects:
    ob['Fahrzeug']='MIXAR'
    if ob.name.startswith('Schadensregler'):ob.name='Schadensregler • 63'
    if not ob.parent:ob.matrix_world=transform(-19.42,-.782,.011) @ ob.matrix_world
sky("bfd7e2",True)
light("Tief stehende Sonne","SUN",(424,-512,541),3.42,(1.,.839,.662),2.13,(0,0,0))
def shot(title,s,x,h,angle,look,look_x,look_h):
    lens=camera(title,transform(s,x,h).translation,transform(look,look_x,look_h).translation,angle)
    lens.data.clip_start=.114
    return lens
scn.camera=shot("01  Nordschleife • Startfeld",-28.75,-1.34,2.276,26.6,2.,-.24,-.255)
shot("02  Karussell",12066.,-1.6,1.96,24.,12091.,-1.4,1.45)
shot("03  Döttinger Höhe",18064.,.1,2.58,35.,18123.,.0,2.5)
shot("04  Aremberg",4024.,.1,2.54,33.,4068.,.0,1.69)
shot("05  Vanta 63",-12.4,2.46,1.67,42.,-19.51,-.82,.664)
shot("06  T13 • Luftaufnahme",34.,52.,87.,34.,-12.,-.2,.0)
over=camera("07  Streckenplan",(20.,-150.,5300.),(20.,-149.,0.),47,9736.)
over.data.clip_start=1.5
scn.cursor.location=transform(0.).translation
set_view(transform(-10.,.0,1.).translation,25.,(.9,-.35,-.54),'CAMERA',38)
doc=bpy.data.texts.new("Lies mich • Geodaten")
doc.write("Nordschleife   /   ROTKAMM 3.0\n\n20,832 km ab T13. Kameras 01 bis 07 zeigen markante Abschnitte und das Startfeld.\nBäume und Pfosten verwenden lokale Geometry-Nodes-Instanzen. Die Vorlagen findest du in Sammlung 80.\nDie Karosserien sind über die beiden Objekte Schadensregler und Schadensregler • 63 verformbar.\n\n")
doc.write((ROOT/'game'/'licenses'/'Nordschleife.txt').read_text('utf8'))
doc.write("\n\n"+(ROOT/'game'/'licenses'/'MIXAR-VANTA-63.txt').read_text('utf8'))
finish("Nordschleife")
