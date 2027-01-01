"""LC-GT3 by LibreCorsa — https://librecorsa.org.
© 2026 Alp Yalay. Model & adaptation under AGPL-3.0-or-later with ADDITIONAL-TERMS.md.
Original cockpit surface positions, maps and steering axis are retained. The Web GLB
faces +Z, while the simulation faces -Z. Convert by a half turn, never a mirror.
"""
from pathlib import Path
import math,sys,struct,json
import bpy,bmesh
import numpy as np
from mathutils import Matrix,Vector
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
import meshlib as m
from damage import install
P=m.BLEND
HUB=Vector((-.37,-.03,.765))
CORNERS=dict(LF='VL',RF='VR',LR='HL',RR='HR')
TO_GAME=Matrix.Diagonal((-1.,-1.,1.,1.))
LOCAL_UP=Matrix.Translation(HUB)@Matrix.Rotation(math.pi/12,4,'X')@Matrix.Translation(-HUB)
CREDIT="LC-GT3 by LibreCorsa, https://librecorsa.org. © 2026 Alp Yalay, AGPL-3.0-or-later with additional terms"
STEERING=('Lenkrad','Raddisplay','Schaltleuchten')
WIPER=('wiper_post','wiper_arm','wiper_blade')
COCKPIT={
    'Cockpit':'interior_cage interior_kit interior_pedals interior_roof interior_shell interior_switches plain_1 seat_belt_nets seat_shell interior_fuel_cell BELTS_LOOSE',
    'Lenkrad':'STEER_wheel ROT_ABS ROT_CUT ROT_MAP ROT_SLIP ROT_TC',
    'Spiegelglas':'MIRROR_0','Spiegelflaeche':'MIRROR_1','SpiegelflaecheR':'MIRROR_2',
    'Bildschirm':'dash_display','Schaltleuchten':'REVLED_WHEEL','Raddisplay':'STEER_screen','Drehzahl':'REVLED_COWL',
}
BODY={
    'Haube':'bonnet','SchuerzeV':'nose front_openings plain_0','Splitter':'chin splitter',
    'BrueckeV':'front_wing arch_louvres','Heckklappe':'deck','SchuerzeH':'plain_4',
    'Blende':'tail_panel plain_3','Diffusor':'diffuser','BrueckeH':'rear_quarter intake_cheek',
    'Fluegel':'rear_wing rear_wing_top rear_wing_under','Dach':'roof roof_hatch side_post side_rear_panel',
    'Karosserie':'floor underbody liners gearbox_bay backing hardware plain_2 wheel_exit_skin side_aero sill',
    'Luftkasten':'bay_air bay_engine bay_frame bay_tub',
    'Haubenrand':'cowl','Scheibenrahmen':'windscreen_banner','Heckglas':'rear_screen',
    'FensterL':'side_glass_L','FensterR':'side_glass_R'
}
origins={}
def prepare():
    bpy.ops.wm.open_mainfile(filepath=str(P/'lc-source.blend'),load_ui=False,use_scripts=False)
    m.scn=bpy.context.scene
    bpy.context.preferences.filepaths.save_version=0
    m.scn.frame_set(6)
    bpy.context.view_layer.update()
    global src
    src={o.name:o for o in m.scn.objects}
    assert len([o for o in src.values() if o.type=='MESH'])==90
    m.groups.clear()
    # Match the existing per-car paint/light code. Do not recolour cabin materials.
    aliases={'body_paint_primary':'Lack','lc_headlight_ring':'LED','lc_brakelight_blocks':'Bremslicht',
             'lc_taillight_ring':'Ruecklicht','lamp_cover_glass':'Optik'}
    for mat in bpy.data.materials:
        if mat.name in aliases:mat.name=aliases[mat.name]
    for tag in CORNERS:
        origins['Rad'+CORNERS[tag]]=TO_GAME@src['WHEEL_'+tag].matrix_world.translation
        origins['Sattel'+CORNERS[tag]]=origins['Rad'+CORNERS[tag]]
    for key in STEERING:origins[key]=HUB

def copy_object(group,name,condition=None):
    original=src[name]
    dg=bpy.context.evaluated_depsgraph_get()
    ev=original.evaluated_get(dg)
    me=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=dg)
    xf=TO_GAME@ev.matrix_world
    if group in STEERING:xf=LOCAL_UP@xf
    me.transform(xf)
    if condition:
        bm=bmesh.new();bm.from_mesh(me)
        remove=[f for f in bm.faces if not condition(f.calc_center_median(),me.materials[f.material_index].name)]
        bmesh.ops.delete(bm,geom=remove,context='FACES')
        bm.to_mesh(me);bm.free()
    if not len(me.polygons):
        bpy.data.meshes.remove(me)
        return
    ob=bpy.data.objects.new('Part',me)
    m.scn.collection.objects.link(ob)
    m.groups.setdefault(group,[]).append(ob)

def include(mapping):
    for group,names in mapping.items():
        for name in names.split():copy_object(group,name)

def doors(cab):
    for side in ['L','R']:
        def housing(v,mat):return abs(v.x)>.836 and v.z>.885
        nm='door_'+side
        copy_object('Spiegelrahmen'+('R' if side=='R' else '') if cab else 'Spiegel'+side,nm,housing)
        if cab:
            copy_object('Seitenverkleidung',nm,lambda v,ma:not housing(v,ma))
        else:
            copy_object('Tuer'+side,nm,lambda v,ma:not housing(v,ma))
            copy_object('Spiegel'+side,'MIRROR_1' if side=='L' else 'MIRROR_2')
    copy_object('Frontglas' if cab else 'Scheibe','windshield',lambda v,ma:ma=='glass_window_tint')
    copy_object('Frontsaum','windshield',lambda v,ma:ma!='glass_window_tint')

def merge():
    for o in list(src.values()):bpy.data.objects.remove(o,do_unlink=True)
    data={}
    for k,objects in m.groups.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in objects:o.select_set(True)
        a=objects[0]
        bpy.context.view_layer.objects.active=a
        if len(objects)>1:bpy.ops.object.join()
        a.name=a.data.name=k
        bpy.ops.object.material_slot_remove_unused()
        origin=Vector(origins.get(k,(0,0,0)))
        a.data.transform(Matrix.Translation(-origin))
        a.location=origin
        a.data.update()
        data[k]=a
        print('GROUP',k,len(a.data.vertices),len(a.data.polygons))
    m.prepare_morphs()
    return data

def fix_order(data):
    # Some packed sRGB JPEGs begin their sole APP2 chunk at zero. libjpeg-turbo
    # requires ICC chunk numbering to start at one. Only the segment number
    # changes, preserving the profile payload and every compressed scan byte.
    old=b'\xff\xe2\x01\xf0ICC_PROFILE\0\0\1'
    new=b'\xff\xe2\x01\xf0ICC_PROFILE\0\1\1'
    return data.replace(old,new)

def write_glb(name):
    m.export(name)
    # The Blender exporter omits the imported copyright field on a fresh export.
    f=m.OUT/(name+'.glb')
    raw=f.read_bytes();size=struct.unpack_from('<I',raw,12)[0]
    doc=json.loads(raw[20:20+size])
    # Joining Blender objects adds the active colour layer to other material
    # slots. Only the two original baked AO surfaces consume vertex colours.
    for me in doc['meshes']:
        for primitive in me['primitives']:
            if doc['materials'][primitive['material']]['name'] not in ('carbon_fibre','interior_bay_details'):
                primitive['attributes'].pop('COLOR_0',None)
    doc['asset']['copyright']=CREDIT
    doc['asset']['extras']={'changes':'ROTKAMM • vehicle axes, game grouping, wheel pivots, collision morphs, distance model and animated display bindings. See LC-GT3.txt.'}
    encoded=json.dumps(doc,separators=(',',':'),ensure_ascii=False).encode()
    encoded+=b' '*(-len(encoded)%4)
    chunk=fix_order(raw[20+size:])
    f.write_bytes(struct.pack('<4sIII4s',b'glTF',2,20+len(encoded)+len(chunk),len(encoded),b'JSON')+encoded+chunk)
    print('GLB',name,len(doc['meshes']),'meshes',sum(doc['accessors'][p['indices']]['count']//3 for part in doc['meshes']for p in part['primitives']),'triangles',f.stat().st_size)

def save_obs(name):
    bpy.ops.object.select_all(action='DESELECT')
    m.scn['Quelle']=CREDIT
    m.scn['Anpassung']='ROTKAMM • Achsen, Baugruppen, Schadenszonen, Animation und Displays'
    for im in bpy.data.images:
        if im.source=='FILE' and im.packed_file and im.filepath:
            im.filepath='//Texturen/'+Path(im.filepath).name
    m.save(name)

def cabin():
    include(COCKPIT)
    doors(True)
    # Bake the real articulated clip. Each time sample contains the blade's
    # deformation as well as both pivots. A whole cycle passes frame 6 and 18.
    for name in WIPER:copy_object('Einarmwischer',name)
    total=0
    for ob in m.groups['Einarmwischer']:
        ids=ob.data.attributes.new('PointIndex','INT','POINT')
        count=len(ob.data.vertices)
        ids.data.foreach_set('value',np.arange(total,total+count,dtype=np.int32))
        total+=count
    poses=[]
    for frame in range(6,19):
        m.scn.frame_set(frame)
        dg=bpy.context.evaluated_depsgraph_get()
        vs=[]
        for name in WIPER:
            ev=src[name].evaluated_get(dg)
            mat=TO_GAME@ev.matrix_world
            vs.extend([mat@p.co for p in ev.data.vertices])
        assert len(vs)==total
        poses.append(np.array(vs,dtype='f'))
    m.scn.frame_set(6)
    parts=merge()
    # The original mirror shader used a camera projection instead of UVs.
    for key in ['Spiegelglas','Spiegelflaeche','SpiegelflaecheR']:
        me=parts[key].data
        vs=np.array([v.co for v in me.vertices])[:,[0,2]]
        st=(vs-vs.min(axis=0))/np.maximum(.00001,vs.max(axis=0)-vs.min(axis=0))
        if key!='Spiegelglas':
            st[:,0]=st[:,0]*.37+(.0 if key.endswith('R') else .63)
        uv=me.uv_layers.new(name='UVMap')
        for l in me.loops:uv.data[l.index].uv=st[l.vertex_index]
    for part in ('Spiegelflaeche','Spiegelrahmen'):
        for i in [0,1]:install(parts[part+('R' if i else '')],[18+i],4)
    w=parts['Einarmwischer']
    att=w.data.attributes['PointIndex']
    ids=np.empty(total,dtype=np.int32);att.data.foreach_get('value',ids)
    w.data.attributes.remove(att)
    verts=np.empty(total*3,dtype='f')
    w.data.vertices.foreach_get('co',verts)
    assert np.max(np.abs(poses[0][ids].ravel()-verts))<.00003
    assert np.max(np.abs(poses[0]-poses[-1]))>.5
    w.shape_key_add(name='Basis',from_mix=False)
    for i,coords in enumerate(poses[1:]):
        w.shape_key_add(name='Hub_'+str(i+1),from_mix=False).data.foreach_set('co',coords[ids].ravel())
    print('WIPER (mm)',[[round(f*1000.)for f in pose[-165:].mean(axis=0)]for pose in poses[::3]])
    for name in ['Bildschirm','Raddisplay','Spiegelglas','Spiegelflaeche','SpiegelflaecheR']:
        me=parts[name].data
        print('UV',name, len(me.uv_layers),[tuple(round(x,4)for x in a.uv)for a in me.uv_layers.active.data[:6]]if me.uv_layers else '-')
    save_obs('LC_GT3_Cockpit')
    write_glb('lcgt3_cockpit')

def reduce(o,ratio):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=o;o.select_set(True)
    d=o.modifiers.new('Entfernung','DECIMATE');d.ratio=ratio
    d.use_collapse_triangulate=True
    bpy.ops.object.modifier_apply(modifier=d.name)
    o.data.update()

def body():
    include(BODY)
    doors(False)
    for k in ('L','R'):
        s=1 if k=='R' else -1
        for lamp,where in [('headlights','V'),('tail_light','H')]:
            copy_object('Licht'+where+k,lamp,lambda p,t:s*p.x>=0 if s>0 else p.x<0)
    for corner,side in CORNERS.items():
        include({'Rad'+side:'WHEEL_'+corner+'_RIM WHEEL_'+corner+'_TYRE',
                 'Sattel'+side:'HUB_'+corner+'_caliper SUSPENSION_'+corner})
    # The full-resolution driver's station lives in lcgt3_cockpit.glb. Only
    # the visible silhouette is needed behind the exterior glazing.
    for name in ('interior_cage interior_roof interior_shell interior_switches seat_belt_nets seat_shell plain_1 STEER_wheel STEER_screen interior_kit BELTS_WORN').split():
        copy_object('Innenraum',name)
    for name in WIPER:copy_object('Wischer',name)
    parts=merge()
    # Solid lenses and the clear windows were untextured in the source.
    # Tangents are needed by Godot for the surface damage pass as well.
    for name,obj in parts.items():
        me=obj.data
        if me.uv_layers:continue
        uv=me.uv_layers.new(name='UVMap')
        for loop in me.loops:
            x,y,z=me.vertices[loop.vertex_index].co
            uv.data[loop.index].uv=(y if name.startswith('Fenster') else x,z+.27*y)
    reduce(parts['Innenraum'],.333)
    from suit import driver
    driver_obj=driver()
    driver_obj.data.transform(Matrix.Translation(Vector((-.245,-.217,.162))))
    parts['Fahrer']=driver_obj
    m.prepare_morphs()
    masks={'Haube':[0,1,6,8,10,11], 'BrueckeV':[0,1,2,3,6,8,10,11],
           'SchuerzeV':[0,1,6,10,11],'Splitter':[0,1,6],'Heckklappe':[4,5,7,9,12,13],
           'SchuerzeH':[4,5,7,9,12,13],'Blende':[4,5,7,9],'Diffusor':[4,5,7],
           'BrueckeH':[2,3,4,5,7,9,12,13],'Fluegel':[20],
           'Karosserie':[0,1,2,3,4,5,6,7,26,27],'Luftkasten':[0,1,6,8],
           'Scheibe':[14,15],'Heckglas':[21],'Dach':[2,3,4,5,12,13],
           'Frontsaum':[14,15]}
    for i,side in enumerate(['L','R']):
        masks['Tuer'+side]=[i,i+2,i+4,10+i,12+i,26+i]
        masks['Fenster'+side]=[i+16]
        masks['Spiegel'+side]=[i+18]
        masks['LichtV'+side]=[i,6,i+10,28+i]
        masks['LichtH'+side]=[i+4,7,i+12,30+i]
    for i,k in enumerate(CORNERS.values()):masks['Rad'+k]=[22+i]
    for name,ids in masks.items():install(parts[name],ids,4)
    seen=set()
    for part in parts.values():
        if part.data.shape_keys:seen.update(part.data.shape_keys.key_blocks.keys()[1:])
    print('DAMAGE ZONES',len(seen))
    assert len(seen)==32
    save_obs('LC_GT3')
    write_glb('lcgt3')
    # One opaque distance shell plus four rolling wheels. Keep glass reflections
    # in the simplified silhouette without drawing the LC cockpit a second time.
    keep=['Rad'+s for s in CORNERS.values()]
    drop=['Luftkasten','Innenraum','Fahrer','Wischer','Frontsaum']
    drop+=['Sattel'+s for s in CORNERS.values()]
    for k in drop:bpy.data.objects.remove(parts.pop(k),do_unlink=True)
    dark=m.material('LC Fernscheiben','192733',.65,.18,coat=.7)
    bodyparts=[]
    for k,o in parts.items():
        if o.data.shape_keys:o.shape_key_clear()
        if k not in keep:bodyparts.append(o)
        for i,mat in enumerate(o.data.materials):
            if mat.name.startswith('glass_window'):o.data.materials[i]=m.materials[dark]
    bpy.ops.object.select_all(action='DESELECT')
    for o in bodyparts:o.select_set(True)
    shell=parts['Karosserie']
    bpy.context.view_layer.objects.active=shell
    bpy.ops.object.join()
    shell.name=shell.data.name='Haut'
    reduce(shell,.089)
    for k in keep:reduce(parts[k],.16)
    install(shell,range(6),4)
    write_glb('lcgt3_lod')

if __name__=='__main__':
    prepare()
    if sys.argv[-1]=='cabin':cabin()
    else:body()
