extends SceneTree
var g
var capdir=""
func _initialize():call_deferred("start")
func snap(tag,n=9):
	for i in n:
		g._process(.016667)
		await process_frame
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	im.save_png(capdir+"/v2_"+tag+".png")
	print(tag," ",im.get_size())
func start():
	capdir=ProjectSettings.globalize_path("res://../captures")
	var param=OS.get_cmdline_user_args()
	if param.size()>0:capdir=param[0]
	g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	g.set_process(false)
	await snap("menu",41)
	g.camera.preset=4
	g.start_grid()
	await snap("grid",50)
	g.countdown=.0
	await snap("launch",4)
	var p=g.race.player
	p.s=174.
	p.v=34.
	g.race.race_time=6.4
	p.lap_start=1.6
	for i in range(1,6):
		var bot=g.race.drivers[i]
		bot.s=174.+[0.,71.,48.,29.,-16.,-34.][i]
		bot.v=33.
	await snap("dry",31)
	g.weather.set_instant(2)
	g.weather.view_wet=1.
	await snap("storm",19)
	await snap("wiper",12)
	p.damage.scrape(-1.,46.,26.)
	p.damage.cooldown=.0
	p.damage.hit_car(false,-.5,-4.5,26.,.3)
	await snap("broken",8)
	g.weather.view_wet=0.
	g.weather.set_instant(0)
	await snap("drycrack",16)
	g.action("cockpit")
	g.camera.preset=0
	await snap("tail",29)
	g.do_pause()
	await snap("pause")
	g.inspect_car()
	g.camera.menu_orbit=.023
	await snap("frontdamage",23)
	g.camera.menu_orbit=.867
	await snap("sidedamage")
	g.camera.menu_orbit=1.88
	await snap("backdamage")
	g.close_inspection()
	g.action("repair")
	await snap("repair",27)
	await snap("fixed",137)
	g.action("settings")
	await snap("options")
	g.back()
	g.action("help")
	await snap("help")
	g.exit_game()
