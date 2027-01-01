import bpy
import sys
import math
from mathutils import Vector
s=bpy.context.scene
for o in sorted(s.objects,key=lambda o:o.name):
    if o.type!='MESH':continue
    print(o.name," ".join(str(tuple(round(x,3) for x in o.bound_box[j])) for j in [0,6]))
    affected=[v for v in o.data.vertices if abs(v.co.x)<.45 and v.co.y>1.92 and v.co.z>.539 and o.name!='Haube']
    if affected:print('outside',o.name,len(affected),affected[0].co)
    long=max((o.data.vertices[e.vertices[0]].co-o.data.vertices[e.vertices[1]].co).length for e in o.data.edges)
    if long>3:print('large',o.name, long)

