import bpy
sc=bpy.context.scene
front=sc.objects["Karosserie"].data.shape_keys
txt=sc.objects['Nummer06'].data.shape_keys
print("ID",front,txt,"ANIM",txt.animation_data)
print("LINK",list(bpy.data.shape_keys))
if txt.animation_data:
    for curve in txt.animation_data.drivers:
        print("DRV",curve.driver.type,curve.data_path,curve.driver.is_valid,[(p.name,p.targets[0].id,p.targets[0].data_path) for p in curve.driver.variables])
front.key_blocks['Seite_L'].value=.7
bpy.context.view_layer.update()
for i in [1,2,12]:
    sc.frame_set(i)
    print("VALUE",front.key_blocks['Seite_L'].value,txt.key_blocks['Seite_L'].value)
    print("EVAL",sc.objects['Nummer06'].evaluated_get(bpy.context.evaluated_depsgraph_get()).data.shape_keys.key_blocks['Seite_L'].value)

