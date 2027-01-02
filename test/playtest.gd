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
# Click the middle of the field the interface offers for this action.
func press(name_,dir:=1):
	g.hud.queue_redraw()
	await process_frame
	await process_frame
	for hit in g.hud.hits:
		if hit[1]==name_ and hit[2]==dir:
			var c=hit[0].get_center()
			point(c.x,c.y)
			return
	verify(false,"no field for "+name_)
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
	# This road fixture expects normal steering immediately after lights-out.
	g.box_start=false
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
	verify(!g.race.brake_help and g.race.aids==g.race.Dynamics.ALL_AIDS,"no automatic corner braking by default")
	key(KEY_TAB)
	await frames(9)
	verify(g.model_choice==1 and g.cars[0].model==1 and g.cars[0].wheels[0].position.z< -1.42,"Tab changes to the long wheelbase car")
	await snap("orsa")
	if full:await press("model")
	else:key(KEY_TAB)
	g.camera.menu_orbit=1.914
	await frames(8)
	verify(g.model_choice==2 and g.cars[0].model==2,"three distinct playable models")
	await snap("kiro")
	g.camera.menu_orbit=.0
	key(KEY_TAB)
	await frames(9)
	verify(g.model_choice==3 and g.cars[0].model==3 and g.cars[0].cockpit.prototype,"fourth car loads the Vanta 63 and its driver cell")
	await snap("mixar")
	key(KEY_TAB)
	await frames(9)
	verify(g.model_choice==4 and g.cars[0].model==4 and g.cars[0].cockpit.lc,"fifth car loads the LC-GT3 and its own cockpit")
	await snap("lcgt3")
	key(KEY_TAB)
	await frames(9)
	verify(g.model_choice==5 and g.cars[0].model==5,"sixth car loads the saloon")
	await snap("eklasse")
	key(KEY_TAB)
	await frames()
	verify(g.model_choice==0 and g.cars[0].model==0,"vehicle selector wraps")
	# Layer 1 is the world. Layer 16 supplies distant forest proxies on the
	# Nordschleife. Neither probe should include the body or cockpit.
	verify(g.weather.probe.cull_mask==(1|16) and g.world.probe.cull_mask==(1|16) and g.world.probe.reflection_mask==2,"probes capture surroundings, excluding vehicle and cockpit")
	if full:
		await press("weather")
		await frames()
		verify(g.weather.weather==1,"mouse enables rain")
		await press("weather",-1)
		verify(g.weather.weather==0,"mouse decreases rain")
		await press("paint_2")
		verify(g.paint_choice==2,"yellow paint swatch")
		await press("paint_0")
		await press("laps",-1)
		verify(g.lap_count==1 and g.paint_choice==0,"one lap and red paint")
		await press("settings")
		await frames()
		verify(g.screen=="graphics","mouse opens settings")
		for index in range(1,6):
			var k=["", "gi","ssr","shadows","clouds","bloom"][index]
			await press(k)
			await frames(2)
			verify(!g.weather.get(k),"disable "+k)
			await press(k)
			await frames(3)
			verify(g.weather.get(k),"enable "+k)
		await press("page_1")
		await frames(2)
		await press("brake_help")
		verify(g.race.brake_help,"optional corner braking")
		await press("brake_help")
		await press("esc")
		verify(!g.race.aid_enabled("esc") and g.race.aid_enabled("tc") and g.race.aid_enabled("abs") and !g.race.brake_help,"ESC can be switched independently")
		await press("tc")
		verify(g.race.aids==g.race.Dynamics.ABS,"only ABS on")
		await press("abs")
		verify(g.race.aids==0,"all driver aids off")
		for k in ["abs","tc","esc"]:await press(k)
		verify(g.race.aids==g.race.Dynamics.ALL_AIDS,"independent controls restored")
		await press("manual")
		verify(g.manual_gears,"gearbox can be set to manual by mouse")
		await press("manual",-1)
		verify(!g.manual_gears,"automatic gearbox restored")
		await press("page_0")
		await press("fog")
		verify(g.weather.fog_level==2 and g.weather.env.volumetric_fog_enabled,"mouse changes volumetric fog density")
		await press("fog",-1)
		await press("page_1")
		await press("motion")
		verify(g.camera.movement==3,"mouse changes inertial camera strength")
		await press("motion",-1)
		verify(g.weather.fog_level==1 and g.camera.movement==2,"restore driver and fog defaults")
		await press("page_2")
		await press("show_rate")
		verify(g.show_rate and g.hud.page==2,"third page with the frame rate display")
		await press("show_rate")
		await press("page_0")
		await press("fsr")
		verify(g.weather.fsr_level()==4 and root.scaling_3d_mode==(g.weather.FSR4 if g.weather.fsr4() else Viewport.SCALING_3D_MODE_FSR2) and root.msaa_3d==Viewport.MSAA_DISABLED,"mouse changes the FSR level")
		for i in 4:await press("fsr",-1)
		verify(g.weather.fsr_level()==0 and !root.scaling_3d_mode in [Viewport.SCALING_3D_MODE_FSR2,g.weather.FSR4],"FSR can be switched off")
		# Every offered size leads to that number of picture lines, never more than one and a half times the window.
		var offers=g.resolutions()
		verify(offers.size()>=4 and offers[0]==0 and offers[-2]==g.display_size().y and offers[-1]==int(g.display_size().y*1.5) and g.resolution==0,"resolution list ends with the monitor")
		for height in offers.slice(1):
			await press("resolution")
			await frames(2)
			verify(g.resolution==height and absi(g.rendered_size().y-mini(height,int(root.size.y*1.5)))<=1,"resolution %d"%height)
		await snap("graphics_resolution")
		await press("resolution")
		verify(g.resolution==0 and g.resolution_name()=="Automatisch","automatic resolution again")
		await press("resolution",-1)
		verify(g.resolution==offers[-1],"left arrow goes back")
		g.set_resolution(0)
		g.set_resolution(777)
		verify(g.resolution==0,"unknown size falls back to automatic")
		await snap("graphics")
		key(KEY_ESCAPE)
		await frames(3)
		verify(g.screen=="race","return from settings")
		await press("help")
		await frames()
		verify(g.screen=="help","mouse opens help")
		key(KEY_ESCAPE)
		await frames()
		await press("start")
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
	key(KEY_C)
	verify(g.camera.preset==1,"camera switches")
	key(KEY_C)
	key(KEY_C)
	key(KEY_C)
	verify(g.camera.preset==4,"fifth view is the cockpit")
	key(KEY_C)
	verify(g.camera.preset==0,"five camera views")
	key(KEY_V)
	await frames(9)
	verify(g.camera.preset==4 and g.cars[0].cockpit.visible and !g.cars[0].pieces['Dach'].visible and g.cars[0].pieces['Haube'].visible,"direct cockpit key and interior mesh")
	g.play_frame(.016,[.0,.0,.0,false,true])
	verify(g.camera.rear_view and !g.cars[0].cockpit.visible and g.cars[0].car.visible,"rear view from cockpit")
	key(KEY_V)
	await frames(2)
	verify(g.camera.preset==0 and g.cars[0].car.visible,"return to previous view")
	key(KEY_ESCAPE)
	var frozen=g.race.race_time
	await frames()
	verify(g.screen=="pause" and g.race.race_time==frozen,"pause freezes competition")
	if full:await press("weather")
	else:g.action("weather")
	await frames(58)
	verify(g.weather.rain>.52 and g.weather.spray.emitting and g.weather.wet>.31,"changing weather in pause")
	await snap("pause")
	key(KEY_T)
	await frames()
	verify(g.weather.weather==2,"heavy rain")
	key(KEY_ESCAPE)
	verify(g.screen=="drive" and !g.paused,"resume")
	var pilot=g.race.player
	var throttle=1.
	var kmh=.0
	var max_side=.0
	var steering=0.
	var wet_shot=false
	var dry_shot=false
	var pass_shot=false
	var t=0
	var hit_fence=false
	var slip=false
	var across=false
	var turned=false
	var ts=Time.get_ticks_msec()
	while g.screen=="drive" and t<12200:
		var dt=1./60.
		if t%4==0:g.race.plan_ai(pilot)
		var u=g.race.pilot(pilot,pilot.target,pilot.plan*.972)
		g.timer+=dt
		g.play_frame(dt,[u.x,u.y,u.z,false,false])
		g.weather.track_reflections(g.cars[0].global_position,pilot.velocity)
		g.weather.tick(dt,g.camera,pilot.v,g.course.shelter(pilot.s),true)
		g.world.tick(dt)
		g.sfx.mix_car(dt,g.race,g.cars,g.weather.rain,true,false,false,.0)
		g.toast_time=maxf(.0,g.toast_time-dt)
		g.fade=maxf(.0,g.fade-dt*3.)
		t+=1
		max_side=maxf(max_side,absf(pilot.x))
		kmh=maxf(kmh,pilot.v*3.6)
		if pilot.s>0:across=true
		if absf(pilot.heading)>.01:turned=true
		if full and t%5==0:await process_frame
		if pilot.s> -17. and !wet_shot:
			await snap("regen")
			wet_shot=true
		if pilot.s>114. and g.weather.weather!=0:
			key(KEY_T)
		if pilot.s>284. and !dry_shot:
			await snap("rennen")
			dry_shot=true
		if pilot.s>1240. and !pass_shot:
			await snap("galerie")
			pass_shot=true
	print("LAP ",t," game frames in ",Time.get_ticks_msec()-ts," ms. v_max ",kmh," km/h. max lateral offset ",max_side)
	verify(across and turned and kmh>150.,"steering, speed and start line")
	verify(g.screen=="finish" and pilot.laps==1 and pilot.finished,"whole race completed with alternating weather")
	verify(g.race.lap_times.size()==1 and g.record<250. and g.race.race_time>=g.record,"lap time, personal record and race time")
	verify(g.weather.weather==0 and g.weather.wet<.14 and !g.weather.spray.emitting,"rain stops and track dries")
	await frames(34)
	await snap("ziel")
	key(KEY_ENTER)
	verify(g.screen=="countdown" and g.race.player.s<0.,"restart")
	g.do_pause()
	g.action("home")
	g.action("mode")
	g.start_grid()
	verify(g.race.drivers.size()==1 and !g.cars[1].visible,"time trial has no opponents")
	g.countdown=.01
	await frames()
	for i in 83:g.play_frame(.033,[1.,0.,0.,false,false])
	var start_pos=g.race.player.pos
	var start_right=g.race.player.right
	var start_yaw=g.race.player.yaw
	for i in 19:g.play_frame(.033,[1.,0.,.54,false,false])
	print("STEER delta ",(g.race.player.pos-start_pos).dot(start_right)," yaw ",angle_difference(start_yaw,g.race.player.yaw)," X ",g.race.player.x," H ",g.race.player.heading," V ",g.race.player.v," Slip ",g.race.player.slip)
	verify(g.race.player.x<7.1 and (g.race.player.pos-start_pos).dot(start_right)>.35 and angle_difference(start_yaw,g.race.player.yaw)>.061 and g.race.player.heading>.061,"steering changes the actual heading")
	for i in 8:g.play_frame(.033,[0.,0.,-.23,true,false])
	verify(g.race.player.skid>.15 and g.cars[0].smoke[2].emitting and g.skids.pieces.size()>0,"handbrake initiates slip, smoke and tyre marks")
	for i in 18:g.play_frame(.033,[.0,.38,.87,false,false])
	verify(absf(g.race.player.x)<7.3,"guardrail limits after a slide")
	key(KEY_R)
	verify(g.race.player.v==0. and g.race.player.invuln>0.,"recover")
	g.do_pause()
	g.action("home")
	key(KEY_ESCAPE)
	verify(g.screen=="quit","quit confirmation")
	key(KEY_ESCAPE)
	verify(g.screen=="race","cancel quit")
	print("TESTS ",report_lines," FAILURES ",failures)
	g.exit_game()
