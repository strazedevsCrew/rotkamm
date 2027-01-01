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
	await step(48)
	await snap("auto")
	g.action("settings")
	g.hud.selected="fog"
	g.hud.keyboard=true
	await step(6)
	await snap("settings")
	g.action("fog")
	g.action("back")
	await step(16)
	await snap("light")
	g.action("fog")
	await step(24)
	await snap("dense")
	g.start_grid()
	g.countdown=.0
	await step(28)
	await snap("grid")
	g.action("cockpit")
	await step(16)
	await snap("pilot")
	g.weather.set_instant(2)
	await step(45,[1.,0.,0.,false,false])
	await snap("rain")
	g.exit_game()

