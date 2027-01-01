import bpy
import sys
from pathlib import Path
from mathutils import Vector
sc=bpy.data.scenes.get("03    Vanta 63") or bpy.context.scene
bpy.context.window.scene=sc
bpy.context.view_layer.update()
print("libs",list(bpy.data.libraries))
for name in dir(bpy.data):
    try:
        for obj in getattr(bpy.data,name):
            r=getattr(obj,'library_weak_reference',None)
            if r:print('WEAK',name,obj.name,r.filepath)
    except: pass
print("unpacked paths",set(bpy.utils.blend_paths(absolute=True,packed=False)))
print('SC',sc.name,'collections',[c.name for c in sc.collection.children])
for ob in bpy.data.objects:
    if ob.name.startswith(('Lenkrad','HandL','ArmL','Raddisplay','Fahrersitz','Cockpit','06  Vanta','Vanta •','01  Pilot','Bildschirm')):
        world=ob.matrix_basis.translation
        pos=sc.camera.matrix_world.inverted() @ world
        print('OBJ',ob.name,'parent',ob.parent.name if ob.parent else '-', 'sub', [c.name for c in ob.users_collection], 'in',ob.name in sc.objects,'world',list(round(c,3) for c in world),'rel',list(round(c,3) for c in pos),'hide',ob.hide_render)

