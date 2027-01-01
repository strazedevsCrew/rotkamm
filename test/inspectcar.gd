extends SceneTree
func _initialize():
	for name in ["vela","cockpit"]:
		var x=load("res://assets/models/"+name+".glb").instantiate()
		for o in x.get_children():
			var mats=[]
			for i in o.mesh.get_surface_count():
				mats.append(o.mesh.surface_get_material(i).resource_name)
			print(o.name," ",o.position," ",mats)
			var shapes=[]
			for i in o.get_blend_shape_count():
				shapes.append(o.mesh.get_blend_shape_name(i))
			print("  SHAPES ",shapes," mode ",o.mesh.blend_shape_mode)
		x.free()
	quit()
