extends SceneTree
# Automated local validation for release and development builds, no external input or screenshots.
var g
var failures=[]
var full=false
var testframes:=0
var report_lines=0
var prefix:="release"
var capdir=""
func _initialize():
	call_deferred("start")
func key(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	g._input(e)
func point(x,y):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.position=Vector2(x,y)*g.hud.s+g.hud.shift
	g._input(e)
	e.pressed=false
	g._input(e)
func frames(n=2):
	for i in n:
		g._process(.016667)
		testframes+=1
		await process_frame
func snap(name):
	if full:
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image()
		im.save_png(capdir+"/%s_%s.png"%[prefix,name])
func verify(test,msg):
	report_lines+=1
	if test:print("OK ",msg)
	else:
		print("FAIL ",msg)
		failures.append(msg)
func start():
	full=DisplayServer.get_name()!="headless"
	var params=OS.get_cmdline_user_args()
	capdir=params[0] if params.size()>0 else ProjectSettings.globalize_path("res://../captures")
	DirAccess.make_dir_recursive_absolute(capdir)
	if params.size()>1:prefix=params[1]
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=1
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.select_model(3)
	g.weather.quality=2
	g.weather.configure()
	AudioServer.set_bus_mute(0,true)
	await frames(24)
	for s in [12068,12075,12083,12098,3998,4002,4009,4014,4026]:
		g.course.show_at=float(s)
		g.parked()
		g.camera.menu_timer=0.
		g.world.probe.position=g.course.pos(s,0.,2.8)
		await frames(19)
		await snap(str(s))
		g.camera.menu_orbit=.85
		await frames(9)
		await snap(str(s)+"_side")
	print("DONE menu selection")
	g.exit_game()

