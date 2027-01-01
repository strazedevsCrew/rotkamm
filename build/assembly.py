"""Assemble the portable Blender sources. Call with -- car, -- kit or -- track."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
from meshlib import *
from damage import NAMES as DAMAGE_KEYS
import numpy as np
SCENE=BLEND/'Szenen'
SCENE.mkdir(parents=True,exist_ok=True)
def add_collection(label):
    coll=bpy.data.collections.new(label)
    scn.collection.children.link(coll)
    return coll
def load_file(id,coll):
    with bpy.data.libraries.load(str(BLEND/(id+'.blend')),link=False) as (src,dst):
        dst.objects=src.objects
    result={}
    for obj in dst.objects:
        if obj:
            coll.objects.link(obj)
            result[obj.name]=obj
    return result
def set_view(center,dist,towards,view='PERSP',focal=46,ortho=False):
    for a in bpy.context.screen.areas:
        if a.type=='VIEW_3D':
            sp=a.spaces.active
            sp.clip_end=16000
            sp.clip_start=.035
            sp.region_3d.view_distance=dist
            sp.region_3d.view_rotation=Vector(towards).to_track_quat('-Z','Y')
            sp.region_3d.view_location=Vector(center)
            sp.region_3d.view_perspective=view
            sp.lens=focal
            sp.shading.color_type='MATERIAL'
            sp.shading.light='STUDIO'
            sp.shading.show_cavity=True
            sp.shading.cavity_type='BOTH'
            sp.shading.show_specular_highlight=True
            sp.shading.show_object_outline=False
            sp.shading.background_type='WORLD'
            sp.overlay.show_extras=False
            sp.overlay.show_floor=False
            sp.overlay.show_axis_x=False
            sp.overlay.show_axis_y=False
            sp.overlay.show_cursor=False
            sp.overlay.show_relationship_lines=False
def camera(name,pos,point,focal,ortho=None):
    data=bpy.data.cameras.new(name)
    cam=bpy.data.objects.new(name,data)
    lights.objects.link(cam);cam.location=pos
    cam.rotation_euler=(Vector(point)-Vector(pos)).to_track_quat('-Z','Y').to_euler()
    data.lens=focal;data.clip_start=.05;data.clip_end=13000
    if ortho:data.type='ORTHO';data.ortho_scale=ortho
    return cam
def light(name,kind,loc,power,color,size,target=(0,0,.68),narrow=.0):
    data=bpy.data.lights.new(name,kind);data.energy=power;data.color=color
    if kind=='AREA':
        data.shape='RECTANGLE';data.size=size;data.size_y=narrow or size
    if kind=='SUN':data.angle=radians(size)
    o=bpy.data.objects.new(name,data)
    lights.objects.link(o);o.location=loc
    o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    return o
def sky(c,hdr=False):
    world=bpy.data.worlds.new('Umgebung')
    scn.world=world
    world.color=(.048,.059,.073)
    world.use_nodes=True
    nd=world.node_tree.nodes
    bg=nd.get("Background")
    bg.inputs[0].default_value=lin(c)
    bg.inputs[1].default_value=.57
    if hdr:
        s=nd.new('ShaderNodeTexSky')
        s.sky_type='NISHITA';s.sun_disc=False
        s.sun_elevation=.449;s.sun_rotation=.665
        s.air_density=1.28;s.dust_density=1.65
        s.location=(-520,0)
        world.node_tree.links.new(s.outputs[0],bg.inputs[0])
        bg.inputs[1].default_value=.283
def finish(id):
    bpy.ops.object.select_all(action="DESELECT")
    # Strip append-only library history and leave the artist a portable local file.
    for collection in (bpy.data.meshes,bpy.data.materials,bpy.data.images,bpy.data.collections):
        for data in list(collection):
            if not data.library_weak_reference:continue
            name=data.name
            if isinstance(data,bpy.types.Image) and data.packed_file and not Path(data.filepath).suffix:
                # The supplied decal atlas was generated entirely in memory.
                # Preserve its pixels without asking Blender to open an empty path.
                w,h=data.size
                buf=np.empty(w*h*4,dtype=np.float32)
                data.pixels.foreach_get(buf)
                clone=bpy.data.images.new("Druckatlas",width=w,height=h,alpha=True)
                clone.colorspace_settings.name=data.colorspace_settings.name
                clone.pixels.foreach_set(buf)
                clone.update()
                clone.pack()
            else:clone=data.copy()
            data.user_remap(clone)
            collection.remove(data)
            clone.name=name
    if "Karosserie" in scn.objects:sync_panels(scn.objects)
    if "Motorhaube" in bpy.data.objects:
        for suffix in ['','R']:
            follow_side(bpy.data.objects["Spiegelrahmen"+suffix],bpy.data.objects["Spiegelflaeche"+suffix])
    scn.render.engine='CYCLES'
    scn.cycles.samples=48
    scn.cycles.use_denoising=True
    scn.cycles.max_bounces=5
    scn.cycles.transparent_max_bounces=8
    scn.render.resolution_x=1920;scn.render.resolution_y=1080;scn.render.resolution_percentage=100
    scn.render.image_settings.file_format='PNG'
    scn.render.filepath="//"+id+"_Render.png"
    scn.view_settings.view_transform="AgX"
    scn.view_settings.look="AgX - Medium High Contrast"
    for m in bpy.data.images:
        if m.source=='FILE' and m.size[0]>0:
            if not m.filepath and m.packed_file:continue
            if not m.packed_file:m.pack()
            m.filepath="//Texturen/"+Path(m.filepath).name
    # Textures and fonts already stored in the packed scene stay intact.
    for font in bpy.data.fonts:
        if font.filepath and font.filepath!='<builtin>' and not font.packed_file:font.pack()
    bpy.ops.wm.save_as_mainfile(filepath=str(SCENE/(id+'.blend')),compress=True)
    print('SAVED',id,len(scn.objects),'objects')
def move(o,coll):
    for c in list(o.users_collection):c.objects.unlink(o)
    coll.objects.link(o)
def sync_panels(car):
    # All drivers use built-in property references. Opening a file never requires Auto Run.
    anchor=car['Karosserie'].parent
    controls=bpy.data.objects.new('Schadensregler',None)
    controls.empty_display_size=.165
    controls.empty_display_type='SPHERE'
    car['Karosserie'].users_collection[0].objects.link(controls)
    controls.parent=anchor
    controls.location=(0,.0,1.682) if anchor else car['Karosserie'].matrix_world @ Vector((0,0,1.682))
    for name in DAMAGE_KEYS:
        controls[name]=0.
        controls.id_properties_ui(name).update(min=0.,max=1.,soft_min=0.,soft_max=1.,precision=2,description='0 = unbeschädigt, 1 = stärkste Verformung')
    for o in car:
        if o.type!='MESH' or not o.data.shape_keys or o.name in ['Motorhaube','Spiegelrahmen','Spiegelflaeche']:continue
        if o.get('Fahrzeug')=='MIXAR':continue
        for knob in o.data.shape_keys.key_blocks[1:]:
            if knob.name not in DAMAGE_KEYS:continue
            driver=knob.driver_add('value').driver
            driver.type='AVERAGE'
            src=driver.variables.new()
            src.name='Schaden';src.type='SINGLE_PROP'
            src.targets[0].id_type='OBJECT'
            src.targets[0].id=controls
            src.targets[0].data_path='["'+knob.name+'"]'
    controls['Bedienung']='Eigenschaften › Objekt › Benutzerdefinierte Eigenschaften'
def follow_side(shell,part):
    source=shell.data.shape_keys
    for zone in ['Spiegel_L','Spiegel_R']:
        if zone not in source.key_blocks:continue
        knob=part.data.shape_keys.key_blocks[zone]
        driver=knob.driver_add('value').driver
        driver.type='AVERAGE'
        src=driver.variables.new()
        src.name='Tuer';src.type='SINGLE_PROP'
        src.targets[0].id_type='KEY'
        src.targets[0].id=source
        src.targets[0].data_path='key_blocks["'+zone+'"].value'
def credit():
    scn['Quelle']='LC-GT3 by LibreCorsa, https://librecorsa.org. © 2026 Alp Yalay, AGPL-3.0-or-later with additional terms'
    scn['Anpassung']='Für ROTKAMM verändert. Details in game/licenses/LC-GT3.txt'
def car():
    title,id={'car':('Vela GT','Vela_GT_06'),'orsa':('Orsa 8','Orsa_8'),'kiro':('Kiro RS','Kiro_RS'),'vanta':('MIXAR Vanta 63','Mixar_Vanta_63'),'lcgt3':('LC-GT3','LC_GT3')}[sys.argv[-1]]
    coll=add_collection('01    '+title.upper())
    car=load_file(id,coll)
    anchor=bpy.data.objects.new(title+' • Fahrzeugursprung',None)
    coll.objects.link(anchor)
    anchor.empty_display_size=.36
    buckets=[]
    for label in ['Karosserie und Anbauteile','Radsätze und Bremsen','Innenraum und Glas','Optik und Beleuchtung']:
        sub=bpy.data.collections.new(label)
        coll.children.link(sub)
        buckets.append(sub)
    for o in car.values():
        o.parent=anchor
        k=0
        if o.name.startswith(('Sattel','Rad')):k=1
        if o.name.startswith(('Fahrer','Innenraum','Spiegel','Scheibe','Heckglas','Fenster','Wischer')):k=2
        if o.name.startswith(('Licht','Blende','Emblem')):k=3
        move(o,buckets[k])
    car['Karosserie']['Lack']='Material „Lack“ → Basisfarbe am Principled BSDF'
    for k in ['RadHL','RadHR','RadVL','RadVR']:
        car[k]['Achse']='X  •  Radius '+('331' if id=='Kiro_RS' else ({'Mixar_Vanta_63':'355','LC_GT3':'340 vorne, 352,5 hinten'}.get(id,'353')))+' mm'
    if id=='LC_GT3':credit()
    stage=add_collection('02    Studio')
    mat=material('Studioboden','343c45',.18,.32,norm='metal',ns=.23)
    floor=geo("Studioboden",[(-100,-100,-.008),(100,-100,-.008),(100,100,-.008),(-100,100,-.008)],[(0,1,2,3)],mat,uv=[(-8,-8),(8,-8),(8,8),(-8,8)])
    move(floor,stage)
    sky('a6b0bd')
    light('Softbox links','AREA',(-3,4,5.2),813,(.91,.956,1.),5,narrow=2.6)
    light('Softbox rechts','AREA',(4.2,-2.8,4.14),1124,(.79,.88,1.),5,narrow=1.16)
    light('Kante','AREA',(-2.,-3.85,2.38),711,(1.,.72,.536),4.77,narrow=.36)
    light('Reflexstreifen','AREA',(-4.3,.25,1.66),198,(.83,.945,1.),3.71,narrow=.23)
    scn.camera=camera("01  Front",(-6.436,7.63,2.872),(.102,.079,.55),65)
    if id=='Mixar_Vanta_63':
        bpy.data.objects['Softbox rechts'].location=(3.63,2.94,4.84)
        bpy.data.objects['Softbox rechts'].data.energy=698
        bpy.data.objects['Softbox links'].data.energy=606
        scn.camera.location=(-6.66,7.67,2.544)
        scn.camera.rotation_euler=(Vector((.126,.04,.554))-scn.camera.location).to_track_quat('-Z','Y').to_euler()
    camera("02  Heck",(5.98,-8.1,2.771),(0.,0.,.603),70)
    camera("03  Seitenansicht",(-9.46,.0,1.374),(0.,0.,.58),65,5.76)
    set_view((0,0,.56),6.37,(6,-7.3,-2.85),'PERSP',56)
    finish(id)
def show_picture(obj,name,flip=False,strength=1.15):
    # Recorded game telemetry on the real screen faces. Replace the image node to change it.
    mat=bpy.data.materials.new('Anzeige • '+name)
    mat.use_nodes=True
    nd=mat.node_tree.nodes;nd.clear()
    tx=nd.new('ShaderNodeTexImage')
    tx.image=bpy.data.images.load(str(ROOT/'build'/'anzeigen'/(name+'.png')),check_existing=True)
    tx.extension='EXTEND'
    em=nd.new('ShaderNodeEmission');em.inputs[1].default_value=strength
    out=nd.new('ShaderNodeOutputMaterial')
    link=mat.node_tree.links.new
    link(tx.outputs[0],em.inputs[0]);link(em.outputs[0],out.inputs[0])
    if flip:
        # The rear camera is a mirror picture, as in the game.
        uv=nd.new('ShaderNodeTexCoord');mp=nd.new('ShaderNodeMapping')
        mp.inputs['Location'].default_value=(1,0,0);mp.inputs['Scale'].default_value=(-1,1,1)
        link(uv.outputs['UV'],mp.inputs[0]);link(mp.outputs[0],tx.inputs[0])
    obj.data.materials.clear();obj.data.materials.append(mat)
def follow_hub(cab,names):
    hub=cab['Lenkrad']
    for name in names:
        cab[name].parent=hub
        cab[name].location=(0,0,0)
def cockpit_set(layer):
    cab=load_file('Vela_Cockpit',layer)
    for ident in ['Cockpit','Spiegelrahmen','SpiegelrahmenR']:
        for slot in cab[ident].material_slots:
            if slot.material.name.startswith('Zelle'):
                slot.material=next(sl.material for sl in cab['Motorhaube'].material_slots if sl.material.name.startswith('Lack'))
    cab['Lenkrad'].rotation_euler.x=-.149
    cab['Lenkrad']['Lenkung']='Lokale Y-Achse am Nabenmittelpunkt'
    cab['Einarmwischer'].rotation_mode='AXIS_ANGLE'
    cab['Einarmwischer'].rotation_axis_angle=(.052,0.,-.47414,-.88045)
    cab['Einarmwischer']['Wischwinkel']='0,052 bis 2,885 rad um die Normale der Scheibe'
    cab['Bildschirm']['Anzeige']='Laufende Telemetrie wird im Spiel auf diese Fläche gezeichnet.'
    cab['Spiegelglas']['Anzeige']='Spiegelfläche der Heckkamera im Spiel.'
    follow_hub(cab,['Schaltleuchten','Emblem0','Emblem1','Emblem2'])
    for k in (1,2):
        cab['Emblem%d'%k].hide_viewport=True;cab['Emblem%d'%k].hide_render=True
    cab['Lenkrad']['Schriftzug']='Emblem0 = Vela GT, Emblem1 = Orsa 8, Emblem2 = Kiro RS. Sichtbarkeit umschalten.'
    show_picture(cab['Bildschirm'],'vela_lcd')
    show_picture(cab['Spiegelglas'],'vela_rear',True)
    return cab
def driver_cam(offset):
    eye=Vector((-.34,-.375,1.106))
    return camera('01  Fahrersitz',offset @ eye,offset @ (eye+Vector((0.,1.,-.124))),15.3)
def cockpit_studio():
    layer=add_collection("01    VELA GT   /   Cockpit")
    cab=cockpit_set(layer)
    sky('bbcedb',True)
    light('Morgensonne','SUN',(-4.,2.,3.),2.14,(1.,.86,.703),2.5)
    light('Displaylicht','AREA',(-.34,-.25,1.11),4.6,(.79,.904,1.),.43,(-.34,.26,.735),.126)
    light('Streiflicht','AREA',(1.2,.19,1.78),35.,(1.,.876,.729),1.26,(0.,0.,.67),.4)
    scn.camera=driver_cam(Matrix.Identity(4))
    camera('02  Lenkrad',(-.52,-.609,.985),(-.32,.2,.757),51.)
    camera('03  Cockpit komplett',(.023,-1.58,1.239),(0.,.24,.748),33.)
    set_view((0.,.354,.72),2.43,(.133,1.,-.218),'PERSP',44.)
    finish('Vela_Cockpit')
def vanta_cockpit():
    layer=add_collection("01    MIXAR VANTA 63   /   Cockpit")
    cab=load_file("Vanta_Cockpit",layer)
    # Clear single-ply preview material for Cycles. The running game uses
    # a deformable wet glass shader on this same surface.
    pane=cab["Frontglas"].data.materials[0]
    pane.node_tree.nodes.clear()
    glass=pane.node_tree.nodes.new('ShaderNodeBsdfTransparent')
    glass.inputs['Color'].default_value=(.955,.974,.989,1.)
    out=pane.node_tree.nodes.new('ShaderNodeOutputMaterial')
    pane.node_tree.links.new(glass.outputs[0],out.inputs[0])
    glass.location=(-241,0)
    # The front of the actual game model is visible through this windscreen.
    exterior=add_collection("02    Frontpartie")
    names=['Haube','FlankeVL','FlankeVR','LichtVL','LichtVR','SchuerzeV','Splitter','RadVL','RadVR','SattelVL','SattelVR','TraegerV']
    with bpy.data.libraries.load(str(BLEND/'Mixar_Vanta_63.blend'),link=False) as (src,dst):
        dst.objects=[x for x in src.objects if x in names]
    for o in dst.objects:
        exterior.objects.link(o)
    gear=add_collection("03    Fahrer")
    arms=load_file('Rennanzug',gear)
    hub=cab['Lenkrad']
    follow_hub(cab,['Raddisplay','Schaltleuchten','Emblem3'])
    hub['Lenkung']='Lokale Y-Achse durch das Lenkrad. Raddisplay und Schaltleuchten folgen der Nabe.'
    cab['Einarmwischer']['Wischfeld']='Formschlüssel Bogen_-4 bis Bogen_4. Die Basis ist die Mitte.'
    cab['Einarmwischer'].data.shape_keys.key_blocks['Bogen_-4'].value=1.
    cab['Bildschirm']['Anzeige']='Beispielbild aus dem Spiel im Material der Anzeige.'
    cab['Spiegelglas']['Anzeige']='Digitales Bild der Heckkamera im Spiel.'
    for letter,s in [('L',-1),('R',1)]:
        glove=arms['Hand'+letter]
        glove.parent=hub
        glove.location=(.15*s,.01,-.004)
        arm=arms['Arm'+letter]
        wrist=hub.location+glove.location+Vector((.034*s,-.109,-.022))
        elbow=hub.location+Vector((.231*s,-.338,-.184))
        arm.location=elbow
        arm.rotation_euler=(wrist-elbow).to_track_quat('Y','Z').to_euler()
        arm.scale.y=((wrist-elbow).length+.017)/.275
    hub.rotation_euler.x=-.093
    for suffix in ['','R']:follow_side(cab['Spiegelrahmen'+suffix],cab['Spiegelflaeche'+suffix])
    show_picture(cab['Bildschirm'],'vanta_lcd')
    show_picture(cab['Spiegelglas'],'vanta_rear',True)
    show_picture(cab['Raddisplay'],'vanta_wheel')
    sky('bdd2e2',True)
    light('Morgensonne','SUN',(-3.,4.,5.),1.79,(1.,.876,.776),2.6)
    light('Diffusor','AREA',(-.13,-.126,.942),3.12,(.812,.902,1.),.447,(-.13,.224,.512),.191)
    light('Seitenlicht','AREA',(.71,.146,1.277),29.8,(1.,.829,.672),1.004,(0.,0.,.557),.413)
    eye=Vector((-.125,-.278,.833))
    scn.camera=camera("01  Pilot",eye,eye+Vector((0.,1.,-.152)),14.621)
    camera('02  Lenkrad',(-.205,-.222,.699),(-.125,.227,.494),35.)
    camera('03  Instrumente',(.252,-.311,.81),(-.103,.297,.602),30.)
    set_view((0.,.017,.643),2.34,(.133,1.,-.218),'CAMERA',44.)
    finish('Vanta_Cockpit')

def lc_cockpit():
    layer=add_collection("01    LC-GT3   /   Cockpit")
    cab=load_file('LC_GT3_Cockpit',layer)
    credit()
    exterior=add_collection("02    Frontpartie")
    with bpy.data.libraries.load(str(BLEND/'LC_GT3.blend'),link=False) as (src,dst):
        dst.objects=[x for x in src.objects if x in ('Haube','SchuerzeV','BrueckeV','Haubenrand','Scheibenrahmen','LichtVL','LichtVR')]
    for o in dst.objects:exterior.objects.link(o)
    follow_hub(cab,['Raddisplay','Schaltleuchten'])
    cab['Lenkrad'].rotation_euler.x=-pi/12
    cab['Lenkrad']['Lenkung']='Lokale Y-Achse am Nabenmittelpunkt'
    cab['Einarmwischer']['Wischfeld']='Formschlüssel Hub_1 bis Hub_12. Die Basis ist die Ruhelage.'
    sky('bbcedb',True)
    light('Morgensonne','SUN',(-3.,4.,5.),1.9,(1.,.876,.776),2.6)
    light('Diffusor','AREA',(-.36,-.45,1.2),4.2,(.812,.902,1.),.5,(-.36,.2,.75),.2)
    eye=Vector((-.362,-.39,.965))
    scn.camera=camera('01  Fahrersitz',eye,eye+Vector((0.,1.,-.124)),15.3)
    camera('02  Lenkrad',(-.47,-.62,1.02),(-.35,.0,.77),40.)
    set_view((0.,.2,.75),2.4,(.133,1.,-.218),'CAMERA',44.)
    finish('LC_GT3_Cockpit')
def kit():
    coll=add_collection("00    Module")
    parts=load_file("Silbersee_Module",coll)
    categories=[
      ('01    Natur',['FichteDetail','LarchDetail','Fichte','Larch','FichteFern','LarchFern','Bueschel','SteinA','SteinB']),
      ('02    Rennstrecke',['Bruecke','Ampel','Boxen','Tribune','Pfeiler','Fahne','Kegel','Leitpfahl','Pfosten','Lampe']),
      ('03    Alpen',['Chalet','Mast','Seilbahn','Ballon'])]
    coords=[(-43,-14),(-34,-14),(-25,-14),(-16,-14),(-7,-14),(2,-14),(8,-14),(14,-14),(22,-14),(-34,3),(-16,3),(-3,3),(20,3),(28,3),(-41,-27),(-33,-27),(-25,-27),(-17,-27),(-10,-27),(-32,26),(-10,26),(5,26),(27,27)]
    for label,items in categories:
        layer=add_collection(label)
        for k in items:
            obj=parts[k]
            pos=coords.pop(0)
            obj.location=(pos[0],pos[1],0)
            if k=='Boxen':obj.rotation_euler.z=pi/2
            if k=='Tribune':obj.rotation_euler.z=-pi/2
            move(obj,layer)
    bpy.data.collections.remove(coll)
    floor_mat=material('Grundfläche','485461',.14,.65,norm='metal',ns=.11)
    floor=geo("Studio",[(-270,-270,-.092),(270,-270,-.092),(270,270,-.092),(-270,270,-.092)],[(0,1,2,3)],floor_mat,uv=[(-8,-8),(8,-8),(8,8),(-8,8)])
    move(floor,lights)
    sky('c2d4eb',True)
    light("Sonne","SUN",(-45,-81,120),2.16,(1.,.92,.8),3.)
    scn.camera=camera('Übersicht',(31,-191,124),(-6,1,11.3),41,133)
    set_view((-6,1,10.6),103,(-.229,.94,-.581),'ORTHO',51)
    finish("Silbersee_Module")
lights=add_collection("90    Licht und Kameras")
if __name__=='__main__' and sys.argv[-1] in ['car','orsa','kiro','kit','cockpit','vanta','vanta_cockpit','lcgt3','lc_cockpit']:
    {'car':car,'orsa':car,'kiro':car,'kit':kit,'cockpit':cockpit_studio,'vanta':car,'vanta_cockpit':vanta_cockpit,'lcgt3':car,'lc_cockpit':lc_cockpit}[sys.argv[-1]]()
