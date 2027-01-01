extends SceneTree
func _initialize():
	for klass in ["RenderingServer","RenderingDevice","Viewport","SubViewport","VisualInstance3D","Camera3D","World3D","GeometryInstance3D"]:
		for item in ClassDB.class_get_method_list(klass,true):
			if ("time" in item.name or "profile" in item.name or "pipeline" in item.name or "scale" in item.name or "sdfgi" in item.name or "occlusion" in item.name or "range" in item.name):
				print(klass," ",item.name," ",item.args.map(func(a):return a.name))
		for key in ClassDB.class_get_integer_constant_list(klass,true):
			if "RENDERING_INFO" in key or "SCALING_3D" in key:print(klass," ",key)
	quit()
