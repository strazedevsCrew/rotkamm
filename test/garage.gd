extends SceneTree
# Low frame-rate visual checks. No devices, net traffic, or saved profile.
var g
var dir
var prefix
var flags
func _initialize():
	Engine.max_fps=10
	call_deferred("begin")
func tick(n:int,ctrl:Array=[]):
	for j in n:
		if ctrl.is_empty():g._process(1./30.)
		else:
			g.play_frame(1./60.,ctrl)
			g.timer+=1./60.
			g.weather.tick(1./60.,g.camera,g.race.player.speed,g.course.shelter(g.race.player.s),true)
			g.weather.track_reflections(g.cars[0].global_position,g.race.player.velocity)
			if g.cars[0].cockpit.active:g.weather.lens.visible=false
		await process_frame
func snap(name):
	await RenderingServer.frame_post_draw
	var filename=dir.path_join(prefix+"_"+name+".png")
	var result=root.get_texture().get_image().save_png(filename)
	print("SHOT ",name," error=",result," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func save_displays(k):
	# Snapshot real race telemetry for the standalone Blender workspaces.
	var cab=g.cars[0].cockpit
	for pair in [["lcd",cab.lcd],["rear",cab.mirror],["wheel",cab.tft]]:
		if pair[0]=="wheel" and !cab.prototype:continue
		var filename=dir.path_join(prefix+"_"+k+"_"+pair[0]+".png")
		print("DISPLAY ",k," ",pair[0]," ",pair[1].get_texture().get_image().save_png(filename))
func begin():
	flags=OS.get_cmdline_user_args()
	dir=flags[0]
	prefix=flags[1]
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=0 if flags.has("lake") else 1
	root.add_child(g)
	Engine.max_fps=10
	g.set_process(false)
	g.set_process_input(false)
	g.mode=0
	g.box_start=false
	g.weather.quality=2 if flags.has("ultra") else 1
	g.weather.configure()
	g.weather.set_instant(0)
	g.camera.preset=4
	g.weather.fog_level=0
	g.weather.configure_fog()
	g.fade=.0
	await tick(4)
	for m in g.Spec.NAMES.size():
		if !flags.has(str(m)):continue
		g.select_model(m)
		g.set_paint(0)
		var k=str(m)
		if flags.has("menu"):
			g.camera.menu_orbit=.1
			await tick(10)
			await snap(k+"menu")
		if flags.has("body"):
			g.hud.visible=false
			g.camera.menu_orbit=.0
			await tick(9)
			await snap(k+"front")
			g.camera.menu_orbit=-2.816
			await tick(4)
			await snap(k+"rear")
			g.set_paint(6)
			g.camera.menu_orbit=.856
			await tick(6)
			await snap(k+"side")
			g.set_paint(0)
			g.hud.visible=true
		g.action("cabin")
		g.fade=.0
		await tick(8)
		if !flags.has("clean"):await snap(k+"show")
		g.hud.visible=false
		if flags.has("clean"):
			await tick(3)
			await snap(k+"cabin")
		if flags.has("zoom"):
			g.camera.seat_fov=26.
			g.camera.fov=26.
			await tick(3)
			await snap(k+"detail")
		g.hud.visible=true
		g.action("seat_start")
		g.countdown=.0
		g.fade=.0
		await tick(3)
		var p=g.race.player
		for i in g.race.drivers.size():
			var d=g.race.drivers[i]
			d.s=18511.-i*16. if g.course.ring else 53.-i*16.
			d.v=44.
			d.gear=4
			d.lap_start=.0
			d.x=0.
			g.race.dynamics.place(d)
		g.race.race_time=469.55
		g.toast_time=.0
		await tick(12,[.73,.0,.0,false,false])
		await snap(k+"race")
		if flags.has("displays"):save_displays(k)
		if flags.has("hid"):
			p.direct_wheel=true
			for i in 3:
				g.cars[0].cockpit.animate_car(g,1./60.)
				await process_frame
			await snap(k+"rig")
			p.direct_wheel=false
		if flags.has("wet"):
			g.weather.set_instant(2)
			await tick(17,[.31,.0,.45,false,false])
			await snap(k+"wet")
			g.weather.set_instant(0)
			g.weather.view_wet=0.
		g.reset_menu()
		await tick(2)
	print("GARAGE DONE")
	await g.exit_game()
