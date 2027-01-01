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
	# This road fixture expects normal steering immediately after lights-out.
	g.box_start=false
	g.set_process(false)
	g.set_process_input(false)
	AudioServer.set_bus_mute(0,true)
	g.select_model(3)
	await frames(36)
	print("DISPLAY ",root.size," ",g.course.length_m," ",g.world.stand_count)
	verify(g.course.ring and g.world.stand_count>300000,"loaded Eifel geometry")
	await snap("menu")
	g.start_grid()
	await frames(39)
	await snap("grid")
	g.screen="drive"
	g.mode=1
	g.race.reset(0,1,1,true)
	for car in g.cars.slice(1):car.visible=false
	var p=g.race.player
	for s in [-8.,146.,880.,1994.,4023.,5211.,7680.,12068.,14220.,16890.,18041.,19814.]:
		p.s=s;p.x=-1.87 if s==12068. or s==16890. else .0;p.v=12.;p.heading=.0
		g.race.dynamics.place(p)
		g.camera.previous=-1
		g.camera.preset=0 if s!=7680. and s!=19814. else 4
		g.weather.set_instant(1 if s==16890. or s==19814. else 0)
		await frames(29)
		await snap("s"+str(roundi(s)))
		print("VIEW ",s," ",g.course.sector(s)," ",g.camera.global_position," ",Engine.get_frames_per_second())
	g.camera.preset=0
	g.reset_menu()
	key(KEY_K)
	await frames(24)
	verify(!g.course.ring and g.weather.banks.size()==13,"swap back to Silbersee")
	await snap("alp")
	key(KEY_K)
	await frames(24)
	verify(g.course.ring and g.weather.banks.size()==38,"swap back to Nordschleife")
	await snap("again")
	print("RING DISPLAY ",failures)
	await g.exit_game()

