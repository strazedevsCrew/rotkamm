extends SceneTree
# Validation of the custom cockpit, the inertial head model and volumetric
# weather, including cross-checks at several simulation and rendering rates.
var checks=0
var failures=[]
var full=false
var g
var dir
func _initialize():call_deferred("run")
func check(v:bool,n:String):
	checks+=1
	print(("OK " if v else "FAIL ")+n)
	if !v:failures.append(n)
func steps(n,ctrl:Array=[]):
	for j in n:
		if ctrl.is_empty():g._process(1./60.)
		else:
			g.play_frame(1./60.,ctrl)
			g.timer+=1./60.
			g.weather.tick(1./60.,g.camera,g.race.player.speed,g.course.shelter(g.race.player.s),true)
			g.weather.track_reflections(g.cars[0].global_position,g.race.player.velocity)
			if g.cars[0].cockpit.active:g.weather.lens.visible=false
		await process_frame
func snap(n):
	if !full:return
	await RenderingServer.frame_post_draw
	var path=dir.path_join("pilot_"+n+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"snapshot "+n)
func head_test():
	var driver=g.race.player
	driver.speed=28.
	driver.rpm=5000.
	driver.accel=.0
	driver.lateral=9.81
	driver.steer=.48
	driver.yaw_rate=.36
	var results=[]
	for fps in [30,60,144]:
		var head=load("res://src/head.gd").new()
		for i in fps:head.advance(driver,1./fps,1.)
		results.append(head.eye)
		check(head.eye.x<-.018 and head.angles.z<-.015 and head.angles.y>.007,"head moves outwards and looks into right turn at %d Hz"%fps)
		driver.accel=-11.
		for i in fps:head.advance(driver,1./fps,1.)
		check(head.eye.z<-.017 and head.angles.x<-.009,"head nods forwards under braking at %d Hz"%fps)
		driver.accel=.0
		driver.lateral=-9.81
		driver.steer=-.46
		driver.yaw_rate=-.36
		for i in fps:head.advance(driver,1./fps,1.)
		check(head.eye.x>.018 and head.angles.z>.014 and head.angles.y<-.01,"motion reverses on left bend at %d Hz"%fps)
		driver.lateral=9.81
		driver.steer=.48
		driver.yaw_rate=.36
		head.advance(driver,1./fps,.0)
		check(head.eye==Vector3.ZERO and head.angles==Vector3.ZERO,"off position removes all relative motion")
	check(results[0].distance_to(results[2])<.001,"30 and 144 Hz match to 1 mm")
func run():
	full=DisplayServer.get_name()!="headless"
	var args=OS.get_cmdline_user_args()
	dir=args[0] if args.size() else ProjectSettings.globalize_path("res://../captures")
	DirAccess.make_dir_recursive_absolute(dir)
	g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	# This road fixture expects normal steering immediately after lights-out.
	g.box_start=false
	g.set_process(false)
	g.set_process_input(false)
	g.select_model(3)
	g.mode=0
	g.camera.preset=4
	g.weather.quality=1
	g.weather.configure()
	g.weather.set_instant(0)
	await steps(21)
	var car=g.cars[0]
	var cab=car.cockpit
	check(cab.prototype and car.pilot!=null and !("Fahrer" in car.pieces) and cab.legs!=null and cab.cabin.has_node("Raddisplay"),"prototype driver, cell and second telemetry display")
	check(car.wheel_base[0].distance_to(Vector3(-.85,.355,-1.35))<.001,"front contact location")
	check(car.wheel_base[2].distance_to(Vector3(-.83,.355,1.6))<.001,"rear contact location")
	check(g.weather.fog_level==1 and !g.weather.env.volumetric_fog_enabled and !g.weather.banks[0].visible,"sunshine is clear, no fog at all")
	g.action("fog")
	check(g.weather.banks.size()==13 and g.weather.env.volumetric_fog_enabled and g.weather.banks[0].visible,"local fog banks and light volume")
	var l=g.weather.env.volumetric_fog_density
	g.action("fog")
	check(g.weather.env.volumetric_fog_density>l,"dense fog increases extinction")
	g.action("fog")
	check(!g.weather.env.volumetric_fog_enabled and !g.weather.banks[0].visible,"off skips volume and patches")
	g.action("fog")
	g.start_grid()
	g.countdown=.0
	await steps(5)
	head_test()
	g.start_grid()
	g.countdown=.0
	await steps(8)
	var p=g.race.player
	check(g.camera.preset==4 and cab.active and car.pieces.Haube.visible and !car.pilot.visible,"visible bonnet, hidden exterior driver")
	check(cab.wiper.get_blend_shape_count()==8 and is_equal_approx(cab.sweep,.0),"curved wiper parked")
	check(!cab.curved_glass.visible and !cab.glass.visible,"dry cockpit is clear")
	await snap("grid")
	for d in g.race.drivers:
		d.s+=291.
		d.v=28.
		d.gear=2
		d.lap_start=0.
		g.race.dynamics.place(d)
	g.race.race_time=9.17
	g.toast_time=.0
	await steps(16,[.48,.0,-.17,false,false])
	if full:
		check(cab.tft_face.gear==p.gear and cab.lcd_face.speed>90,"both instrument screens carry live data")
		check(cab.mirror_cam.current and cab.mirror_cam.global_position.distance_to(car.global_position)>2.35,"live digital rear mirror")
	check(cab.wheel_panel.transform==cab.steering.transform and cab.leds.transform==cab.steering.transform,"telemetry and shift lights follow steering")
	var old=cab.driver.hand_position(0)
	check(old.distance_to(cab.driver.hand_position(1))>.29,"hands on opposing grips")
	await snap("dry")
	g.action("fog")
	g.weather.set_instant(2)
	p.s=412.
	p.x=.0
	p.heading=.0
	p.v=21.
	g.race.dynamics.place(p)
	await steps(20,[.76,.0,.93,false,false])
	check(cab.curved_glass.visible and !cab.glass.visible and cab.sweep>.015,"rain reaches the curved window and sweeps")
	check(cab.driver.hand_position(0).distance_to(old)>.069 and absf(cab.angle)<1.9,"gloves follow wheel without winding up")
	check(g.camera.head.eye.length()>.002 and g.camera.head.eye.length()<.09,"live cornering displacement above 2 mm within bounds")
	await snap("rain")
	g.camera.movement=0
	await steps(3,[.33,.81,-.43,false,false])
	check(g.camera.head.eye==Vector3.ZERO and g.camera.head.angles==Vector3.ZERO,"fixed head option on live vehicle")
	g.camera.movement=2
	p.damage.strike(p.spec,Vector3(-.807,.519,-2.36),Vector2(.0,1.),24.,.0,true)
	await steps(3,[0.,.75,.0,false,false])
	check(cab.material_glass.get_shader_parameter("damage").x>.37,"left laminated glass has impact damage")
	check(car.finish_paint.get_shader_parameter("dent_count")>=1,"impact-local paint deformation")
	check(!car.pieces.LichtVL.visible and car.pieces.LichtVR.visible,"the Vanta light strip can fail on just the left")
	await snap("glass")
	g.race.repair()
	for i in 168:g.play_frame(1./60.,[.0,.0,.0,false,false])
	check(p.damage.total==.0 and car.finish_paint.get_shader_parameter("dent_count")==0,"service resets local folds")
	g.weather.set_instant(0)
	g.weather.view_wet=.0
	g.reset_menu()
	for k in [1,2,0,3]:
		g.select_model(k)
		g.camera.preset=4
		g.mode=1
		g.start_grid()
		g.countdown=.0
		await steps(6)
		check(cab.active and cab.prototype==(k==3) and is_instance_valid(cab.steering) and cab.driver.is_visible_in_tree(),"interior switch "+str(k))
		g.race.player.wheel_angle=.493
		for j in 17:cab.animate_car(g,1./60.)
		check(cab.angle>=-1.855 and cab.angle<-1.22 and absf(cab.driver.sides[0].twist)<2.2 and cab.driver.sides[0].stretch<.1,"extreme lock and valid forearm pose "+str(k))
		if k==3 or k==0:await snap("lock"+str(k))
		g.reset_menu()
	print("TESTS ",checks," FAILURES ",failures)
	g.exit_game()

