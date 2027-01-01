extends SceneTree
var g
var dir
var prefix
var size_hint
func _initialize():call_deferred("run")
func step(n:int,ctrl:Array=[]):
	for i in n:
		if ctrl.size() and g.sim_active():
			g.play_frame(1./60.,ctrl)
			g.timer+=1./60.
			g.weather.tick(1./60.,g.camera,g.race.player.speed,g.course.shelter(g.race.player.s),true)
			g.weather.track_reflections(g.cars[0].global_position,g.race.player.velocity)
			if g.cars[0].cockpit.active:g.weather.lens.visible=false
		else:g._process(1./60.)
		await process_frame
func snap(name:String):
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	var fname=dir.path_join(prefix+name+".png")
	print("CAP ",name," error=",im.save_png(fname)," fps ",Engine.get_frames_per_second()," draw ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
func run():
	var params=OS.get_cmdline_user_args()
	dir=params[0] if params.size()>0 else ProjectSettings.globalize_path("res://../captures")
	prefix=params[1] if params.size()>1 else "dev_"
	g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	print("PROBE ",g.weather.probe.get("reflection_mask"))
	g.select_model(3)
	g.weather.quality=1
	g.weather.configure()
	await step(43)
	await snap("mixar")
	g.camera.menu_orbit=-2.816
	await step(17)
	await snap("rear")
	g.set_paint(1)
	g.camera.menu_orbit=0.876
	await step(16)
	await snap("side")
	g.set_paint(0)
	g.camera.menu_orbit=0.
	g.start_grid()
	g.countdown=.0
	await step(32)
	await snap("grid")
	var p=g.race.player
	p.s=53.
	p.v=25.
	p.heading=.15
	p.x=1.
	g.race.dynamics.place(p)
	await step(18,[0.,0.,.0,false,false])
	await snap("drive")
	g.action("cockpit")
	await step(12)
	await snap("cockpit")
	g.weather.set_instant(2)
	await step(36,[.34,.0,.63,false,false])
	await snap("wet")
	g.weather.set_instant(0)
	g.action("cockpit")
	g.mode=1
	g.start_grid()
	g.countdown=.0
	await step(2)
	p=g.race.player
	p.s=5.
	p.v=27.
	p.x=-3.66
	p.heading=-.594
	g.race.dynamics.place(p)
	await step(20,[.0,.0,.0,false,false])
	await snap("hit")
	print("IMPACT ",p.damage.last_point," ",p.damage.peak," ",p.damage.count," ",g.debris.loose.size())
	g.do_pause()
	g.inspect_car()
	await step(31)
	await snap("inspect")
	g.exit_game()
