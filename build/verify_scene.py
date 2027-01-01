import bpy
import sys
from pathlib import Path
sce=bpy.context.scene
path=Path(__file__).resolve().parents[1]
print("EXTERNAL",set(bpy.utils.blend_paths(absolute=True,packed=False)))
assert not list(bpy.data.libraries)
assert not set(bpy.utils.blend_paths(absolute=True,packed=False))
print("OBJECTS",len(sce.objects),"PACKED",len([i for i in bpy.data.images if i.packed_file]))
print("SCENES",[(s.name,len(s.objects),s.camera.name) for s in bpy.data.scenes])
if 'Karosserie' in sce.objects:
    knobs=sce.objects['Schadensregler']
    used={}
    for o in sce.objects:
        if o.type!='MESH' or not o.data.shape_keys or o.get('Fahrzeug')=='MIXAR':continue
        for k in o.data.shape_keys.key_blocks[1:]:used.setdefault(k.name,[]).append(k)
    print("ZONES",len(used),sum(len(x) for x in used.values()))
    assert len(used)==32, sorted(used)
    for name in used:knobs[name]=.67
    knobs.update_tag()
    bpy.context.view_layer.update()
    assert all(abs(k.value-.67)<.001 for keys in used.values() for k in keys)
    for name in used:knobs[name]=0.
    knobs.update_tag()
    bpy.context.view_layer.update()
    if sys.argv[-1]=='rear':sce.camera=sce.objects["02  Heck"]
    if sys.argv[-1]=='side':sce.camera=sce.objects["03  Seitenansicht"]
    if sys.argv[-1]=='crash':
        for name,val in [('Front_L',.91),('LichtVL',1.),('Kotfluegel_L',.83),('Bug',.525),('Haube',.53),('RadVL',.383),('Spiegel_L',.216)]:
            knobs[name]=val
        knobs.update_tag()
        bpy.context.view_layer.update()
if 'Schadensregler • 63' in sce.objects:
    second=sce.objects['Schadensregler • 63']
    assert all(n in second for n in used)
    alternate=[o for o in sce.objects if o.type=='MESH' and o.get('Fahrzeug')=='MIXAR' and o.data.shape_keys]
    assert len(alternate)>=32
    second['Front_L']=.82
    second.update_tag()
    bpy.context.view_layer.update()
    local=[o.data.shape_keys.key_blocks['Front_L'] for o in alternate if 'Front_L' in o.data.shape_keys.key_blocks]
    assert len(local)>3 and all(abs(k.value-.82)<.001 for k in local)
    assert all(k.value<.001 for k in used['Front_L'])
    second['Front_L']=0.
    second.update_tag()
    bpy.context.view_layer.update()
    print('VANTA INDEPENDENT',len(local))
if 'Lenkrad' in sce.objects:
    assert 'Einarmwischer' in sce.objects and 'Bildschirm' in sce.objects
for o in sce.objects:
    if o.type=='MESH' and (not len(o.data.polygons) and not len(o.modifiers)):raise ValueError(o.name)
for im in bpy.data.images:
    if im.source=='FILE' and im.name!='Render Result':
        print(im.name,im.size[0],bool(im.packed_file))
        assert im.packed_file, im.name
if '--' in sys.argv and sys.argv[-1] in ('render','rear','side','crash'):
    sce.render.engine='CYCLES'
    sce.cycles.samples=6
    sce.cycles.max_bounces=3
    sce.cycles.transparent_max_bounces=5
    sce.cycles.use_denoising=True
    sce.render.resolution_percentage=52
    sce.render.filepath=str(path/'captures'/(Path(bpy.data.filepath).stem+('' if sys.argv[-1]=='render' else '_'+sys.argv[-1])+'.png'))
    bpy.ops.render.render(write_still=True)
    if len(bpy.data.scenes)>1:
        scene=bpy.data.scenes.get("02    Cockpit")
        assert scene and 'Lenkrad' in scene.objects and not 'Karosserie' in scene.objects
        scene.cycles.samples=6
        scene.cycles.max_bounces=3
        scene.cycles.use_denoising=True
        scene.render.resolution_percentage=52
        scene.render.filepath=str(path/'captures'/'Cockpit_Rennstrecke.png')
        bpy.ops.render.render(write_still=True,scene=scene.name)
        if len(bpy.data.scenes)>2:
            scene=bpy.data.scenes.get("03    Vanta 63")
            assert scene and any(k.name.startswith('Raddisplay') for k in scene.objects)
            hub=next(o for o in scene.objects if o.name.startswith('Lenkrad'))
            assert .52<(hub.location-scene.camera.location).length<.69
            scene.cycles.samples=6
            scene.cycles.max_bounces=3
            scene.cycles.use_denoising=True
            scene.render.resolution_percentage=52
            scene.render.filepath=str(path/'captures'/'Cockpit_Vanta_Startfeld.png')
            bpy.ops.render.render(write_still=True,scene=scene.name)
            sce.camera=sce.objects['05  Vanta 63']
            sce.render.filepath=str(path/'captures'/'Mixar_Strecke.png')
            bpy.ops.render.render(write_still=True,scene=sce.name)
