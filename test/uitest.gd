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
	print('click ',x,' ',y,' ',g.screen)
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.position=Vector2(x,y)*g.hud.s+g.hud.shift
	g._input(e)
	print('target ',g.hud.hover,' ',g.screen)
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
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	print("DISPLAY ",root.size," on ",DisplayServer.screen_get_size()," | ",OS.get_executable_path())
	g.sfx.muted=false
	AudioServer.set_bus_mute(0,true)
	await frames(36)
	verify(g.screen=="race" and len(g.cars)==6,"launch, player + five competitors")
	verify(g.weather.env.sdfgi_enabled and g.weather.env.glow_enabled and g.weather.env.ssr_enabled and g.weather.sun.shadow_enabled,"default GI, bloom, reflections, cascaded shadow maps")
	verify(g.cars[0].paint.normal_enabled,"Blender paint normals")
	var inst=0
	for group in g.world.get_children():
		if group is MultiMeshInstance3D:inst+=group.multimesh.instance_count
	verify(inst>20000,"MultiMesh instances "+str(inst))
	await snap("menu")
	verify(!g.race.brake_help and g.assist,"no automatic corner braking by default")
	key(KEY_TAB)
	await frames(9)
	verify(g.model_choice==1 and g.cars[0].model==1 and g.cars[0].wheels[0].position.z< -1.42,"Tab changes to the long wheelbase car")
	await snap("orsa")
	if full:point(1013,727)
	else:key(KEY_TAB)
	g.camera.menu_orbit=1.914
	await frames(8)
	verify(g.model_choice==2 and g.cars[0].model==2,"three distinct playable models")
	await snap("kiro")
	g.camera.menu_orbit=.0
	key(KEY_TAB)
	await frames()
	verify(g.model_choice==0 and g.weather.probe.cull_mask==1,"vehicle selector wraps, environment capture active")
	if full:
		point(536,480)
		await frames()
		verify(g.weather.weather==1,"mouse enables rain")
		point(315,480)
		verify(g.weather.weather==0,"mouse decreases rain")
		point(1152.+50.5*2,755)
		verify(g.paint_choice==2,"yellow paint swatch")
		point(1152.,755)
		point(313,541)
		verify(g.lap_count==1 and g.paint_choice==0,"one lap and red paint")
		point(116,856)
		await frames()
		verify(g.screen=="graphics","mouse opens settings")
		for index in range(1,6):
			var k=["", "gi","ssr","shadows","clouds","bloom"][index]
			point(648,231+51*index)
			await frames(2)
			verify(!g.weather.get(k),"disable "+k)
			point(648,231+51*index)
			await frames(3)
			verify(g.weather.get(k),"enable "+k)
		point(640,590)
		verify(g.race.brake_help,"optional corner braking")
		point(640,590)
		point(640,540)
		verify(!g.assist and !g.race.brake_help,"driver aids can be switched independently")
		point(640,540)
		await snap("graphics")
		key(KEY_ESCAPE)
		await frames(3)
		verify(g.screen=="race","return from settings")
		point(337,848)
		await frames()
		verify(g.screen=="help","mouse opens help")
		key(KEY_ESCAPE)
		await frames()
		point(151,721)
	else:
		g.lap_count=1
		g.start_grid()
	verify(g.screen=="countdown","grid and countdown")
	await frames(27)
	await snap("grid")
	g.countdown=.01
	await frames(3)
	verify(g.screen=="drive","start lights go green")
	var inputs=g.drive_controls()
	g.play_frame(.1,[1.,0.,.0,false,false])
	verify(g.race.player.v>0.,"throttle moves the player")
	g.exit_game()
