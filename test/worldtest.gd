extends SceneTree
var scene=Node3D.new()
var weather
var course
var world
var camera
var car
func _initialize():
	call_deferred("start")
func start():
	var ticks=Time.get_ticks_msec()
	root.add_child(scene)
	course=load("res://src/course.gd").new()
	weather=load("res://src/weather.gd").new()
	scene.add_child(weather)
	weather.init()
	world=load("res://src/world.gd").new()
	scene.add_child(world)
	world.init(course,weather)
	car=load("res://assets/models/vela.glb").instantiate()
	scene.add_child(car)
	for item in car.get_children():item.layers=2
	camera=Camera3D.new()
	camera.near=.08
	camera.far=5400.
	scene.add_child(camera)
	var holder=CanvasLayer.new()
	scene.add_child(holder)
	weather.attach_lens(holder)
	print("Loading time ",Time.get_ticks_msec()-ticks)
	if DisplayServer.get_name()=="headless":
		quit()
		return
	var cases=[[-15.,0],[163.,0],[163.,2],[318.,0],[1222.,0],[2586.,0],[920.,0],[-15.,2],[4000.,0],[4001.,0]]
	for c in cases:
		ticks=Time.get_ticks_msec()
		var s=c[0]
		var tf=course.frame(s)
		car.transform=tf
		var title=s==163.
		if title:
			car.rotate_y(PI)
			camera.fov=34.
			camera.position=car.transform*Vector3(-5.45,1.19,-5.51)
			camera.look_at(car.transform*Vector3(1.53,1.21,-.864))
		else:
			camera.position=tf*Vector3(0.,2.43,6.92)
			camera.fov=62.
			camera.look_at(course.pos(s+10.,0.,.53))
		if s>=4000.:
			camera.position=Vector3(0.,120.,0.)
			camera.fov=75.
			camera.look_at(camera.position+Vector3(-.86 if s==4000. else .66,.36,-.6))
		weather.set_instant(c[1])
		for j in 35:
			world.tick(1./60.)
			weather.tick(1./60.,camera,0.,0.,!title)
			await process_frame
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image()
		im.save_png(ProjectSettings.globalize_path("res://../captures/light%d_%d.png"%c))
		print("CASE ",s," mode ",c[1],"  ",Time.get_ticks_msec()-ticks," ms.  Triangles ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," DC ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
