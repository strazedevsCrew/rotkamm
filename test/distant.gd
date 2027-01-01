extends SceneTree
# The detailed body and the distance model of one car side by side.
# Arguments: PNG path, model
func _initialize():call_deferred("run")
func run():
	var a=OS.get_cmdline_user_args()
	var V=load("res://src/vehicle.gd")
	var world=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.background_color=Color("8fa3b5")
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color("c9d6e4")
	root.add_child(world)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-48,-140,0)
	root.add_child(sun)
	var camera=Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(-5.6,2.1,-5.2),Vector3(.2,.55,.6))
	camera.fov=42.
	for i in 2:
		var o=[V.BODIES,V.DISTANT][i][int(a[1])].instantiate()
		o.position=Vector3(-1.4,0,1.2) if i==0 else Vector3(1.9,0,-1.5)
		root.add_child(o)
		var tris=0
		for m in o.get_children():
			for s in m.mesh.get_surface_count():tris+=m.mesh.surface_get_array_index_len(s)/3
		print("TRIANGLES ",["near","far"][i]," ",tris)
	for i in 8:await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(a[0])
	quit()
