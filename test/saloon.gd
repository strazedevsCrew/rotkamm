extends SceneTree
# Pictures of the E-Klasse: menu, seat view, cockpit in rain with the wipers at
# several points, and the paints. Arguments: PNG prefix, parts "menu,seat,rain,paint"
var g
func _initialize():call_deferred("run")
func shot(name_:String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s_%s.png"%[OS.get_cmdline_user_args()[0],name_])
	print("SHOT ",name_)
func run():
	var parts=OS.get_cmdline_user_args()[1].split(",")
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=0
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.weather.quality=2
	g.weather.configure()
	g.select_model(5)
	if "menu" in parts:
		for i in 60:
			g._process(1./60.)
			await process_frame
		await shot("menu")
	if "paint" in parts:
		for c in [1,2,3,4,5,6]:
			g.set_paint(c)
			for i in 14:
				g._process(1./60.)
				await process_frame
			await shot("paint%d"%c)
	if "seat" in parts:
		g.action("cabin")
		for i in 60:
			g._process(1./60.)
			await process_frame
		await shot("seat")
		g.action("back")
	if "rain" in parts:
		g.weather.set_instant(2)
		g.weather.view_wet=1.
		g.start_grid()
		g.countdown=0.
		g.screen="drive"
		g.fade=0.
		g.toast_time=0.
		var p=g.race.player
		p.s=300.
		p.x=0.
		p.v=24.
		g.race.dynamics.place(p)
		g.camera.preset=g.ChaseCam.COCKPIT
		for i in 30:
			g.play_frame(1./60.,[.35,0.,0.,false,false])
			await process_frame
		var c=g.cars[0].cockpit
		g.hud.visible=false
		for w in [.12,.3,.5]:
			for i in 150:
				g.play_frame(1./60.,[.1,0.,0.,false,false])
				g.weather.view_wet=1.
				await process_frame
				if absf(c.sweep-w)<.012:break
			print("SWEEP ",c.sweep," rain ",g.weather.view_wet)
			await shot("rain%d"%int(w*100))
	await g.exit_game()
