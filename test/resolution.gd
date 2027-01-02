extends SceneTree
# Real window and picture sizes for every choice. Needs a throwaway profile.
# With a folder as argument it also takes pictures.
var g
var checks=0
var fails=[]
func _initialize():call_deferred("begin")
func check(v,msg):
	checks+=1
	if !v:
		print("FAIL ",msg)
		fails.append(msg)
func settle():
	for i in 12:await process_frame
func snap(label):
	var args=OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0].path_join("aufl_"+label+".png"))
func begin():
	var spot=ProjectSettings.globalize_path("user://").replace("\\","/")
	if !spot.contains("/work/test/fresh-profile"):
		print("FAIL Invalid local profile")
		quit(1)
		return
	var visual=DisplayServer.get_name()!="headless"
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	Engine.max_fps=30
	# The plain sizes. FSR has its own test.
	g.weather.fsr=0
	g.weather.scale_view()
	await settle()
	var list=g.resolutions()
	var native=g.display_size()
	print("MONITOR ",native," LIST ",list)
	check(list[0]==0 and list[-2]==native.y and list[-1]==int(native.y*1.5) and list.size()>2,"offers")
	for h in list.slice(1):
		var area=g.picture_size(h)
		check(absf(float(area.x)/area.y-float(native.x)/native.y)<.003,"proportions "+str(area))
	g.action("settings")
	g.hud.keyboard=true
	g.hud.selected="resolution"
	check(g.hud.available()[0]=="resolution","first entry for keyboard and gamepad")
	for mode in ([false,true] if visual else [false]):
		g.set_fullscreen(mode)
		await settle()
		for h in list:
			g.set_resolution(h)
			await settle()
			var shown=g.rendered_size()
			var win=root.size
			var want=mini(h,int(win.y*1.5)) if h>0 else win.y
			check(absi(shown.y-want)<=1,"%s %d renders %s in %s"%["full" if mode else "window",h,shown,win])
			if visual and mode:check(win==native,"fullscreen keeps the monitor size")
			if visual and !mode and h>0:
				var free=DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
				var outer=Rect2i(DisplayServer.window_get_position_with_decorations(),DisplayServer.window_get_size_with_decorations())
				check(win.y==h or win.y<h and (outer.size.y>=free.size.y-3 or outer.size.x>=free.size.x-3),"window size %s for %d"%[win,h])
				check(free.grow(12).encloses(outer),"window on the desktop %s in %s"%[outer,free])
			print("  ",mode," ",h," window ",win," picture ",shown," filter ",root.scaling_3d_mode)
			if h in [0,720,1080]:await snap(("voll" if mode else "fenster")+str(h))
	g.weather.quality=0
	g.weather.configure()
	g.set_resolution(0)
	check(is_equal_approx(root.scaling_3d_scale,.82),"automatic uses the low quality saving")
	g.set_resolution(720)
	g.turn_selected(1)
	check(g.resolution==810,"right arrow selects the next size")
	g.turn_selected(-1)
	g.turn_selected(-1)
	check(g.resolution==0,"left arrow goes back to automatic")
	g.set_resolution(list[1])
	g.save_options()
	var file=ConfigFile.new()
	file.load("user://rotkamm.cfg")
	check(file.get_value("spiel","aufloesung",-1)==list[1],"saved choice")
	print("RESOLUTION TESTS ",checks," FAILURES ",fails)
	await g.exit_game()
