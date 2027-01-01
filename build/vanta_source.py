"""Generate the supplied VANTA 63, retaining original authoring units and collection assignments."""
import sys
from pathlib import Path
import bpy
import numpy as np
from collections import Counter
build=Path(__file__).resolve().parent
sys.path.insert(0,str(build))
from source import car as v

def build_source(theme='works'):
    v.PASTE=False
    v.LIVERY=v.LIVERIES[theme]
    v.PAINT=v.LIVERY['finish']
    v.initialize()
    v.finish_materials()
    for s in [-1,1]:
        for f in (v.deck,v.fender_panels,v.flanks,v.canopy,v.skirt,v.engine_extractors,v.wiper_mirrors,v.surface_details,v.service_hardware,v.liveries):
            f(s)
        for front in [True,False]:v.wheel(s,front)
    for f in (v.nose_structure,v.scoop_fin,v.rear,v.wing,v.cockpit_tub,v.instrumentation): f()
    bpy.context.view_layer.update()
    if v.FAILURES:raise RuntimeError(str(v.FAILURES))
    return v

def inspect_car():
    file=build.parent/'test'/'vanta-parts.tsv'
    graph=bpy.context.evaluated_depsgraph_get()
    rows=[]
    stats=Counter()
    for c in v.GROUPS:
        for obj in v.COL[c].objects:
            q=obj.evaluated_get(graph)
            m=q.data
            if q.type!='MESH':print('Skipping',q.type,obj.name);continue
            co=np.empty((len(m.vertices),3),np.float32)
            m.vertices.foreach_get('co',co.ravel())
            co=co@np.asarray(q.matrix_world.to_3x3()).T+q.matrix_world.translation[:]
            if not len(co):continue
            bb=','.join(f'{x:.3f}' for x in (*co.min(0),*co.max(0)))
            n=len(m.loop_triangles)
            ma=','.join(x.name for x in m.materials if x)
            rows.append((c,obj.name,ma,n,len(obj.data.loop_triangles),bb,','.join(d.type for d in obj.modifiers)))
            stats[c]+=n
    print(stats,len(rows),sum(stats.values()))
    file.write_text(''.join('\t'.join(map(str,row))+'\n' for row in rows),encoding='utf8')
    for key,m in v.MAT.items():print('MAT',key,m.name,tuple(round(x,3) for x in m.diffuse_color))
    for im in bpy.data.images:print('IMG',im.name,im.size[:])
    bpy.ops.wm.save_as_mainfile(filepath=str(build.parent/'test'/'vanta_full.blend'),compress=True)
if __name__=='__main__':
    build_source()
    inspect_car()

