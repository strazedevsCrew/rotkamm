extends SceneTree
func _initialize():
	call_deferred("studio")
func studio():
	var scene = Node3D.new()
	root.add_child(scene)
	var car = load("res://assets/models/vela.glb").instantiate()
	scene.add_child(car)
	for mesh in car.get_children():
		print(mesh.name," ", mesh.position)
		for j in mesh.mesh.get_surface_count():
			var m = mesh.mesh.surface_get_material(j)
			print(m.resource_name, "  ",m.albedo_color, " metal ",m.metallic," ",m.normal_enabled)
	var cam=Camera3D.new()
	scene.add_child(cam)
	cam.fov=28.
	var floor_node=MeshInstance3D.new()
	scene.add_child(floor_node)
	floor_node.mesh=PlaneMesh.new()
	floor_node.mesh.size=Vector2(200,200)
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color('828487')
	mat.roughness=.38
	floor_node.material_override=mat
	var li=DirectionalLight3D.new()
	li.rotation_degrees=Vector3(-32,50,0)
	li.shadow_enabled=true
	li.light_energy=2.2
	scene.add_child(li)
	var e=Environment.new()
	e.background_mode=Environment.BG_SKY
	e.sky=Sky.new()
	e.sky.sky_material=ProceduralSkyMaterial.new()
	e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy=.75
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled=true
	e.ssr_enabled=true
	e.glow_enabled=true
	root.msaa_3d=Viewport.MSAA_4X
	cam.environment=e
	var idx=0
	for pos in [Vector3(-5.4,1.66,-4.7),Vector3(-4.2,1.56,5.64),Vector3(0,1.92,6.52),Vector3(6.6,1.24,0)]:
		cam.position=pos
		cam.look_at(Vector3(0,.61,0))
		for g in 10: await process_frame
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image()
		im.save_png(ProjectSettings.globalize_path("res://../captures/studio%d.png"%idx))
		idx+=1
	quit()

