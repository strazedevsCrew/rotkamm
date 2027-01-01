"""Source import of LC-GT3 by LibreCorsa, https://librecorsa.org.
The expanded buffers and the generated .blend are intermediates for the adapter.
"""
from pathlib import Path
import bpy
import json
from mathutils import Vector
P=Path(__file__).resolve().parents[2]/'blender'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
assert 'FINISHED' in bpy.ops.import_scene.gltf(filepath=str(P/'lc-gt3-expanded.glb'),merge_vertices=False,import_shading='NORMALS',bone_heuristic='TEMPERANCE')
s=bpy.context.scene
s.frame_set(0)
bpy.context.view_layer.update()
for o in sorted(s.objects,key=lambda ob:ob.name):
    if o.type!='MESH':continue
    a=[o.matrix_world@Vector(v) for v in o.bound_box]
    fmt=lambda f:','.join('%.3f'%f(v[i] for v in a) for i in range(3))
    print(o.name,fmt(min),fmt(max),len(o.data.vertices),' '.join(m.name for m in o.data.materials))
print('Wheel',bpy.data.objects['STEER'].matrix_world)
print('SHAPES',[(o.name,list(o.data.shape_keys.key_blocks.keys()))for o in s.objects if o.type=='MESH' and o.data.shape_keys])
print('Actions',[(a.name,list(a.frame_range))for a in bpy.data.actions])
assert len([o for o in s.objects if o.type=='MESH'])==90
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(P/'lc-source.blend'),compress=True)
