"""Bake the real 8.6-second service in Blender from the game's 30 Hz poses."""
from pathlib import Path
import math, json, bpy, re
from mathutils import Matrix, Vector

root=Path(__file__).resolve().parents[1]
folder=root/"game"/"assets"/"models"
data=json.loads((root/"build"/"box_moves.json").read_text(encoding="utf-8"))
poses=data["frames"]
assert len(poses)==258 and len(poses[0]["parts"])==84
bpy.ops.wm.read_factory_settings(use_empty=True)
ctx=bpy.context
ctx.preferences.filepaths.save_version=0
ctx.preferences.edit.keyframe_new_interpolation_type='LINEAR'
scene=ctx.scene
scene.name="ROTKAMM   /   Box 06"
scene.unit_settings.system="METRIC"
scene.render.fps=data["fps"]
scene.render.fps_base=1.
scene.frame_start=1
scene.frame_end=len(poses)
scene.render.resolution_x=1600
scene.render.resolution_y=900
scene.render.resolution_percentage=100
scene.render.engine='CYCLES'
scene.cycles.device='CPU'
scene.cycles.samples=36
scene.cycles.use_denoising=True
scene.render.threads_mode='FIXED'
scene.render.threads=2
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
scene.render.film_transparent=False
scene.render.fps=data["fps"]

def group(name):
    c=bpy.data.collections.new(name)
    scene.collection.children.link(c)
    return c
def new(c,name,mesh):
    obj=bpy.data.objects.new(name,mesh)
    c.objects.link(obj)
    return obj
def glb(key):
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(folder/(key+".glb")),import_pack_images=True,import_shading='NORMALS')
    return {o.name:o for o in bpy.data.objects if o not in before and o.type=='MESH'}

body=group("01   MIXAR Vanta 63")
parts={s:group("%02d   "%(i+2)+n) for i,(s,n) in enumerate(zip(("VL","VR","HL","HR"),("Vorne links","Vorne rechts","Hinten links","Hinten rechts")))}
shop=group("06   Boxengasse")
light=group("07   Licht und Kameras")
rig=new(body,"Fahrzeughöhe",None)
rig.empty_display_size=.18
car=glb("vanta")
car_materials={mat.name:mat for o in car.values() for mat in o.data.materials}
for name,o in car.items():
    if name in ("RadVL","RadVR","RadHL","RadHR"):
        bpy.data.objects.remove(o,do_unlink=True)
        continue
    for c in list(o.users_collection):c.objects.unlink(o)
    body.objects.link(o)
    o.parent=rig
# Give the windshield a tinted but optically clear single layer in Cycles.
glass=car_materials["Glas"]
nodes=glass.node_tree.nodes
nodes.clear()
out=nodes.new("ShaderNodeOutputMaterial")
clear=nodes.new("ShaderNodeBsdfTransparent")
clear.inputs[0].default_value=(.82,.908,.96,1)
shiny=nodes.new("ShaderNodeBsdfPrincipled")
shiny.inputs['Roughness'].default_value=.092
shiny.inputs['Metallic'].default_value=.31
shiny.inputs['Base Color'].default_value=(.03,.095,.15,1.)
blend=nodes.new("ShaderNodeMixShader")
blend.inputs[0].default_value=.16
for a,b in [(clear.outputs[0],blend.inputs[1]),(shiny.outputs[0],blend.inputs[2]),(blend.outputs[0],out.inputs[0])]:
    glass.node_tree.links.new(a,b)

crew=glb("boxenteam")
bpy.ops.import_scene.gltf(filepath=str(folder/"mechaniker.glb"),import_pack_images=True,import_shading='NORMALS')
figure=next(o for o in bpy.data.objects if o.type=='ARMATURE')
skin=next(o for o in figure.children_recursive if o.type=='MESH')
bones=set(data["rest"])
assert bones=={b.name for b in figure.data.bones}
wheels=glb("wechsel")
for key,o in wheels.items():
    if not key.startswith(("Rad3","Rotor3")):continue
    for i,mat in enumerate(o.data.materials):
        nm=re.sub(r'\.\d{3}$','',mat.name)
        o.data.materials[i]=car_materials[nm]
animated={}
for key in poses[0]["parts"]:
    corner,label=key.split("_")
    if label in bones:
        node=new(parts[corner],corner+"  Gelenk "+label,None)
        node.empty_display_size=.05;node.hide_render=True
        node.rotation_mode="QUATERNION"
        animated[key]=node
        continue
    geom=label.rstrip("01")
    name={"used":"Altes Rad","new":"Neues Rad","hub":"Radnabe","rotor":"Bremsscheibe"}.get(geom,geom)
    if geom in ("used","new"):source=wheels["Rad3"+corner]
    elif geom=="rotor":source=wheels["Rotor3"+corner]
    elif geom=="hub":source=crew["Nabe"]
    else:source=crew[geom]
    node=new(parts[corner],corner+"  "+name+(" "+label[-1] if label!=geom else ""),source.data)
    node.rotation_mode="QUATERNION"
    animated[key]=node
new(shop,"Werkbank und Diagnose",crew["Werkstatt"].data)
new(shop,"Werkzeug und Ausstattung",crew["Requisiten"].data)
for old in list(crew.values())+list(wheels.values()):bpy.data.objects.remove(old,do_unlink=True)
def camera(name,pos=None,target=(.0,.0,.58),lens=48):
    obj=new(light,name,bpy.data.cameras.new(name))
    obj.data.lens=lens
    obj.data.display_size=.32
    obj.data.clip_start=.035
    if pos:
        obj.location=pos
        obj.rotation_euler=(Vector(target)-Vector(pos)).to_track_quat("-Z","Y").to_euler()
    return obj
cam=camera("01   Boxenstopp im Spiel")
cam.data.sensor_fit="VERTICAL"
cam.data.sensor_height=24.
cam.rotation_mode="QUATERNION"
camera("02   Gesamtansicht",(-6.54,5.92,2.51),(.15,.16,.75),45)
camera("03   Radnabe",(-3.16,-.71,1.08),(-.91,-1.56,.54),52)
scene.camera=cam

# Keys are collected first and written as whole curves. Inserting them one by
# one makes Blender evaluate all four mechanics for every single key.
tracks={}
def key(block,path,value,idx):
    for i,x in enumerate(value if hasattr(value,"__len__") else [value]):
        tracks.setdefault(block,{}).setdefault((path,i if hasattr(value,"__len__") else 0),[]).append((idx,float(x)))
def write_keys():
    for block,channels in tracks.items():
        action=bpy.data.actions.new(block.name)
        block.animation_data_create().action=action
        slot=action.slots.new(block.id_type,block.name)
        block.animation_data.action_slot=slot
        curves=action.layers.new("Aufnahme").strips.new(type="KEYFRAME").channelbag(slot,ensure=True).fcurves
        for (path,i),keys in channels.items():
            c=curves.new(path,index=i)
            c.keyframe_points.add(len(keys))
            c.keyframe_points.foreach_set("co",[x for k in keys for x in k])
            c.keyframe_points.foreach_set("interpolation",[0 if path.startswith("hide") else 1]*len(keys))
            c.update()
# Camera axes are already -Z, Y. Mesh axes have been converted on GLB import.
axis=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
back=axis.inverted()
def motion(o,a,idx,is_cam=False):
    m=axis @ Matrix((a[:4],a[4:8],a[8:12],(0.,0.,0.,1.)))
    if not is_cam:m=m@back
    loc,rot,scale=m.decompose()
    if o.rotation_quaternion.dot(rot)<0:rot.negate()
    o.location=loc
    o.rotation_quaternion=rot
    o.scale=scale
    for path in ("location","rotation_quaternion","scale"):key(o,path,tuple(getattr(o,path)),idx)
# One armature per mechanic. Every bone copies its recorded joint, corrected by
# the fixed difference between the two ways of describing a bone at rest.
fix={}
for b in figure.data.bones:
    a=data["rest"][b.name]
    fix[b.name]=(axis@Matrix((a[:4],a[4:8],a[8:12],(0.,0.,0.,1.)))).inverted()@b.matrix_local
dressed=[]
for corner in parts:
    who=new(parts[corner],corner+"  Mechaniker",figure.data.copy())
    body_=new(parts[corner],corner+"  Anzug",skin.data)
    body_.parent=who
    dressed.append((body_,who))
    who.hide_render=True
    ctx.view_layer.update()
    for b in who.pose.bones:
        k=b.constraints.new("COPY_TRANSFORMS")
        k.target=animated[corner+"_"+b.name]
for o,who in dressed:o.modifiers.new("Gelenke","ARMATURE").object=who
bpy.data.objects.remove(skin,do_unlink=True)
bpy.data.objects.remove(figure,do_unlink=True)
hoses=[]
hose_data=[]
rubber=bpy.data.materials.new("Druckluftschlauch")
rubber.use_nodes=True
rubber.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.48,.022,.003,1)
rubber.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value=.46
for corner in parts:
    cu=bpy.data.curves.new("Schlauch "+corner,"CURVE")
    cu.dimensions="3D"
    cu.bevel_depth=.0105
    cu.resolution_u=40
    cu.materials.append(rubber)
    sp=cu.splines.new("BEZIER")
    sp.bezier_points.add(1)
    for p in sp.bezier_points:p.handle_left_type=p.handle_right_type="FREE"
    new(parts[corner],corner+"  Schlauch",cu)
    hoses.append(sp.bezier_points)
    hose_data.append(cu)
def joint(o,a,name,idx):
    m=axis@Matrix((a[:4],a[4:8],a[8:12],(0.,0.,0.,1.)))@fix[name]
    loc,rot,scale=m.decompose()
    if o.rotation_quaternion.dot(rot)<0:rot.negate()
    o.location=loc
    o.rotation_quaternion=rot
    o.scale=scale
    for path in ("location","rotation_quaternion","scale"):key(o,path,tuple(getattr(o,path)),idx)
for idx,sample in enumerate(poses,1):
    for n,pts in enumerate(hoses):
        q=[Vector((x,-z,y)) for x,y,z in sample["hoses"][n*4:n*4+4]]
        pts[0].co,pts[0].handle_right,pts[1].handle_left,pts[1].co=q
        pts[0].handle_left=q[0]*2-q[1];pts[1].handle_right=q[3]*2-q[2]
        for w,p in enumerate(pts):
            for path in ("co","handle_left","handle_right"):key(hose_data[n],"splines[0].bezier_points[%d].%s"%(w,path),tuple(getattr(p,path)),idx)
    rig.location.z=sample["height"]
    key(rig,"location",tuple(rig.location),idx)
    motion(cam,sample["camera"],idx,True)
    cam.data.lens=12./math.tan(math.radians(sample["fov"])*.5)
    key(cam.data,"lens",cam.data.lens,idx)
    for label,mat in sample["parts"].items():
        obj=animated[label]
        name=label.split("_")[1]
        if name in bones:
            joint(obj,mat,name,idx)
            continue
        motion(obj,mat,idx)
        if label.endswith("Luftheber") and (idx==1 or sample["jack"]!=poses[idx-2]["jack"]):
            obj.hide_render=not sample["jack"]
            obj.hide_viewport=not sample["jack"]
            for path in ["hide_render","hide_viewport"]:key(obj,path,not sample["jack"],idx)

write_keys()

for t,title in [(0,"Anheben"),(1.1,"Lösen"),(2.27,"Abnehmen"),(3.86,"Aufstecken"),(5.64,"Festziehen"),(7.16,"Absenken"),(8.03,"Freigabe")]:
    scene.timeline_markers.new(title,frame=1+int(t*data["fps"]))

# Concrete apron, painted stopping box and lighting rig for an editable render.
def material(name,rgb,rough=.52,metal=.0,glow=0.):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*rgb,1)
    m.use_nodes=True
    shader=m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value=(*rgb,1)
    shader.inputs["Metallic"].default_value=metal
    shader.inputs["Roughness"].default_value=rough
    if glow:
        shader.inputs["Emission Color"].default_value=(*rgb,1)
        shader.inputs["Emission Strength"].default_value=glow
    return m
def cuboid(name,pos,dims,mat):
    # Built directly: an operator call would update all skinned figures each time.
    me=bpy.data.meshes.new(name)
    v=[(x*dims[0]/2,y*dims[1]/2,z*dims[2]/2) for x in (-1,1) for y in (-1,1) for z in (-1,1)]
    me.from_pydata(v,[],[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)])
    me.materials.append(mat)
    o=new(shop,name,me)
    o.location=pos
    return o
def caption(value,pos,sz,mat):
    d=bpy.data.curves.new("Schrift","FONT")
    d.body=value
    d.align_x='CENTER'
    d.align_y='CENTER'
    d.size=sz
    d.extrude=.002
    o=new(shop,value,d)
    o.location=pos
    o.rotation_euler.x=math.pi/2
    o.data.materials.append(mat)
    return o
pavement=material("Feinbeton",(.061,.074,.096),.72)
tree=pavement.node_tree
grain=tree.nodes.new("ShaderNodeTexNoise")
grain.inputs["Scale"].default_value=1750.
grain.inputs["Detail"].default_value=3.
bump=tree.nodes.new("ShaderNodeBump")
bump.inputs["Strength"].default_value=.31
bump.inputs["Distance"].default_value=.001
tree.links.new(grain.outputs["Fac"],bump.inputs["Height"])
tree.links.new(bump.outputs["Normal"],tree.nodes["Principled BSDF"].inputs["Normal"])
mark=material("Kalkweiss",(.78,.82,.83),.54)
yellow=material("Markierung",(.74,.884,.036),.42,0,.27)
steel=material("Blech",(.036,.054,.072),.43,.39)
led=material("Lichtstreifen",(.85,.936,1.),.3,0.,4.)
cuboid("Asphalt",(0,0,-.077),(56.,42.,.15),pavement)
cuboid("Verkleidung",(4.96,0,1.88),(.175,30.,4.36),steel)
cuboid("Träger",(0,3.39,3.153),(3.86,.13,.461),steel)
caption("BOX    06",(-1.138,3.308,3.153),.274,mark)
for side in [-1,1]:
    cuboid("Stellplatz",(side*1.584,0,.001),(.081,5.63,.004),mark)
    cuboid("Haltelinie",(0,side*2.813,.001),(3.237,.082,.004),yellow)
    cuboid("Spur",(-5.327+side*1.975,0,.001),(.097,33.,.004),mark)
    cuboid("Aufhängung",(side*1.69,3.39,3.72),(.055,.058,1.),steel)
    cuboid("Stütze",(3.111,side*4.85,2.1),(.172,.171,4.2),steel)
    cuboid("Lichtleiste",(.12,side*3.59,4.032),(7.7,.093,.05),led)
    for n in ("Werkbank und Diagnose","Werkzeug und Ausstattung"):
        w=new(shop,"Nachbarbox",bpy.data.objects[n].data)
        w.location=(0,side*9.93,0.)
for y in range(-10,11,3):cuboid("Leitlinie",(-5.312,y,.001),(.064,1.16,.004),yellow)
cuboid("Decke",(.714,0,4.27),(8.44,32.,.27),steel)
# Roller shutters, columns and fascia at the two ends of the pit building.
rib=material("Lamellen",(.09,.134,.171),.36,.5)
for side in [-1,1]:
    y=side*14.77
    cuboid("Stirnwand",(1.23,y,1.94),(8.42,.18,4.21),steel)
    for n in range(25):
        cuboid("Rolltor",(1.18,y-.115*side,.066+.124*n),(5.09,.075,.118),rib)
    for x in [-1.486,3.825]:
        cuboid("Laufschiene",(x,y-.144*side,1.624),(.177,.133,3.334),mark)
        for k in range(5):cuboid("Warnmarke",(x,y-.214*side,.23+k*.275),(.191,.021,.118),yellow)
    cuboid("Leuchtband",(1.18,y-.177*side,3.93),(5.63,.18,.06),led)
    w=caption("ROTKAMM     /     SERVICE",(1.18,y-.153*side,3.57),.385,mark)
    if side<0:w.rotation_euler.z=math.pi
    cuboid("Fassade",(-3.23,side*9.85,3.729),(.257,9.73,.918),steel)
    cuboid("Kennung",(-3.369,side*9.85,3.29),(.024,9.73,.058),yellow)
    for j in range(4):
        cuboid("Rollwagen",(-.67+(j%2)*1.39,side*(11.84+(j//2)*1.247),.474),(1.281,1.074,.89),steel)
        cuboid("Werkzeugdeckel",(-.67+(j%2)*1.39,side*(11.84+(j//2)*1.247),.916),(1.296,1.089,.061),rib)
        cuboid("Nummernband",(-.67+(j%2)*1.39,side*(11.29+(j//2)*1.247),.669),(1.206,.032,.069),yellow)
scene.world=bpy.data.worlds.new("Tageslicht")
scene.world.use_nodes=True
bg=scene.world.node_tree.nodes.get("Background")
bg.inputs[0].default_value=(.51,.648,.828,1.)
bg.inputs[1].default_value=.488

def area(title,point,at,power,size,depth,hue):
    d=bpy.data.lights.new(title,'AREA')
    d.energy=power*.72
    d.shape='RECTANGLE'
    d.size=size
    d.size_y=depth
    d.color=hue
    src=new(light,title,d)
    src.location=point
    src.rotation_euler=(Vector(at)-Vector(point)).to_track_quat("-Z","Y").to_euler()
area("Tageslicht",(-6.54,2.483,4.61),(.0,0.,.61),1075,4.1,5.5,(1.,.921,.798))
area("Reflex",(-3.23,-4.47,2.91),(-.63,0.,.39),725,3.,.81,(.704,.834,1.))
area("Werkstatt",(2.992,1.381,3.367),(0.,0.,.4),593,2.8,1.62,(.714,.853,1.))
area("Dachleuchte",(-.52,0.,3.92),(0.,0.,0.),725,1.118,5.101,(.98,.988,1.))
area("Aufhellung",(1.184,-2.523,3.41),(4.1,.318,1.6),264,2.4,.932,(.808,.919,1.))
scene.frame_set(39)
for a in ctx.screen.areas:
    if a.type=='VIEW_3D':
        sp=a.spaces.active
        sp.region_3d.view_distance=7.12
        sp.region_3d.view_rotation=Vector((6,-5.7,-2.425)).to_track_quat('-Z','Y')
        sp.region_3d.view_location=(0,0,.757)
        sp.shading.color_type='MATERIAL'
        sp.shading.light='STUDIO'
        sp.shading.show_cavity=True
        sp.overlay.show_extras=False
        sp.overlay.show_relationship_lines=False
bpy.ops.object.select_all(action="DESELECT")
bpy.ops.file.pack_all()
dest=root/"blender"/"Szenen"/"Boxenteam.blend"
dest.parent.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.save_as_mainfile(filepath=str(dest),compress=True)
print("CREW",len(poses),"frames",len(animated),"animated parts",len(bpy.data.actions),"actions",dest.stat().st_size,"bytes")

