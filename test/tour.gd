extends SceneTree
var g
var output="ui"
func _initialize():
	call_deferred("tour")
func capture(n:String,frames=12):
	for i in frames:await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	im.save_png(ProjectSettings.globalize_path("res://../captures/"+output+"_"+n+".png"))
	print(n,"  ",g.screen," ",Engine.get_frames_per_second()," FPS. ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," DC")
func tour():
	g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	await capture("start",66)
	g.set_paint(2)
	g.action("help")
	await capture("hilfe")
	g.back()
	g.action("settings")
	await capture("einstellungen")
	g.back()
	g.set_paint(0)
	g.start_grid()
	g.countdown=2.46
	await capture("grid",26)
	g.countdown=.005
	for i in 12:await process_frame
	g.race.race_time=6.
	g.race.player.lap_start=3.
	g.race.player.v=2.
	await capture("drive")
	g.action("pause")
	await capture("pause")
	g.action("weather")
	g.weather.set_instant(2)
	g.back()
	g.race.player.v=29.
	await capture("rain",33)
	g.race.player.s=313.
	g.race.player.v=52.3
	g.race.player.x=.265
	g.race.player.gear=4
	g.weather.set_instant(0)
	g.weather.view_wet=.0
	await capture("curve",18)
	g.camera.preset=2
	await capture("hood",8)
	g.camera.preset=0
	g.race.player.s=1206.
	g.race.player.x=-.42
	g.race.player.v=39.3
	await capture("tunnel",13)
	g.race.player.s=g.course.length_m*3-.09
	g.race.player.laps=2
	g.race.player.lap_start=145.044
	g.race.race_time=225.277
	g.race.player.fastest=72.229
	g.race.player.v=43.
	await capture("result",43)
	g.action("home")
	g.action("weather")
	g.weather.set_instant(2)
	await capture("wet",24)
	g.exit_game()

