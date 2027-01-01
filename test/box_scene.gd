extends SceneTree
# Telemetry and reference pictures from the game scene, at actual animation times.
var g
var args
var full:=false
var fails=[]
var checks=0
var folder
var prefix
func _initialize():call_deferred("begin")
func check(v,msg):
	checks+=1
	if !v:
		print("FAIL ",msg)
		fails.append(msg)
func capture(label):
	if !full:return
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	var result=img.save_png(folder+"/"+prefix+"_"+label+".png")
	check(result==OK,"picture "+label)
	print("CAP ",label)
func begin():
	args=OS.get_cmdline_user_args()
	full=DisplayServer.get_name()!="headless"
	folder=args[0] if full else ""
	prefix=args[1] if full else ""
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=0 if args.has("alps") else 1
	root.add_child(g)
	Engine.max_fps=17 if full else 160
	g.set_process(false)
	g.set_process_input(false)
	if !g.world.get("paddock"):
		check(false,"Garage and pit crew missing")
		await g.exit_game()
		return
	g.select_model(3)
	g.lap_count=3
	g.gamepad_id=-1
	g.camera.preset=0
	g.mode=0
	g.fade=.0
	for i in 8:g._process(1./60.)
	await capture("menu")
	g.action("online")
	await capture("net")
	g.net.loopback=true
	g.action("room_host")
	g._process(.02)
	await capture("lobby")
	g.action("room_leave")
	g.back()
	check(g.box_start,"defaults to boxes")
	g.action("pit")
	g.start_grid()
	check(g.race.player.x<5. and !g.race.player.pit.in_lane(),"optional grid")
	g.reset_menu()
	g.action("pit")
	g.start_grid()
	check(g.race.player.pit.in_lane() and g.race.player.pit.slot==5,"assigned pits")
	var lights=g.world.paddock
	check(lights.lamps[5][0].material_override==lights.red,"red signal before countdown ends")
	for i in 32:g._process(.0333)
	await capture("count")
	g.countdown=.0
	g.play_frame(1./60.,[1.,0.,0.,false,false])
	check(lights.lamps[5][0].material_override==lights.green,"green signal on release")
	for i in 110:
		g.timer+=1./30.
		g.play_frame(1./30.,[1.,0.,0.,false,false])
		if i==23:await capture("leaving")
	await capture("lane")
	g.reset_menu()
	g.mode=1
	for model in [3,0,1,2,4]:
		g.select_model(model)
		g.camera.preset=4
		g.start_grid(false)
		g.screen="drive"
		var p=g.race.player
		var b=p.pit
		p.s=g.course.length_m-205.
		p.lap_start=.0
		p.x=-1.
		p.v=24.
		p.gear=2
		g.race.dynamics.place(p)
		g.race.race_time=465.
		g.fade=.0
		g.action("pit")
		check(b.requested,"queue with B")
		b.wear.fill(.71)
		for j in 470:
			g.timer+=1./30.
			g.play_frame(1./30.,[.66,.0,.0,false,false])
			g.toast_time=maxf(.0,g.toast_time-1./30.)
			if model==3 and j==85:await capture("entry")
			if b.working():break
		check(b.working(),"reached box "+str(model))
		var snapshots=[.1,1.8,2.85,3.83,4.87,6.18,7.88,8.52]
		var at=0
		var raised=.0
		var wheel_out=.0
		var holder_move=.0
		var camera_off=false
		var car=g.cars[0]
		var crew=g.world.paddock
		for i in 315:
			g.timer+=1./30.
			g.play_frame(1./30.,[.65,.0,.0,false,false])
			if !b.working():break
			camera_off=camera_off or !car.in_cabin
			check(g.camera.position.is_finite() and !car.in_cabin,"exterior service film")
			check(crew.crews.has(0) and crew.crews[0].visible,"visible mechanics")
			raised=maxf(raised,(car.position-g.course.pos(p.s,p.x)).length())
			for j in 4:
				wheel_out=maxf(wheel_out,car.wheels[j].position.distance_to(car.wheel_base[j]))
				holder_move=maxf(holder_move,car.carriers[j].position.distance_to(car.wheel_base[j]))
			if at<snapshots.size() and b.clock>=snapshots[at]:
				if model==3 or at==3:await capture("service%d_%d"%[model,at])
				if at==3:
					var held=b.clock
					g.do_pause()
					g.action("inspect")
					check(g.screen=="pause","no inspection during work")
					g._process(.05)
					check(b.clock==held,"freeze service when paused offline")
					g.back()
					check(g.screen=="drive","resume service")
				at+=1
		check(camera_off and car.in_cabin and g.camera.preset==4,"restore cockpit")
		check(raised>.16 and wheel_out>.72 and holder_move<.04,"lift car and detach wheels only")
		var team=crew.crews[0]
		for j in 4:
			var member=team.mechanics[j]
			check(member.has("rotor") and member.has("used") and member.rotor.mesh!=member.used.mesh,"separate brake disc")
			if member.has("rotor"):
				check(member.rotor.mesh.get_aabb().size.y>.35 and member.rotor.mesh.get_aabb().size.y<.46,"disc size")
				check(member.rotor.position.distance_to(car.wheel_base[j])<.05,"disc remains at hub")
				check(member.used.mesh.get_aabb().size.y>.63,"removable tyre")
			check(car.wheels[j].visible==(model==3 and j<2),"cockpit wheel visibility after service")
		check(b.stops==1 and b.mask==15 and crew.crews[0].visible,"release after four wheels, the team looks after the car")
		for i in 4:check(car.wheels[i].position.distance_to(car.wheel_base[i])<.044,"wheel back on hub")
		if model==3:await capture("return")
		g.reset_menu()
		check(!crew.crews[0].visible,"no stray crew after reset")
	print("BOX SCENE ",checks," FAILURES ",fails.slice(0,6))
	await g.exit_game()

