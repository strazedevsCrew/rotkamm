extends SceneTree
# --script .../test/strahlen_bild.gd -- OUTDIR [bench] [view names...]
const Strahlen=preload("res://src/strahlen.gd")
const VIEWS=["garage","front","heck","abend","verkehr","cockpit","galerie","see"]
var g
var w
var rt
var out:String
var args:PackedStringArray
var standard:Vector3

func _initialize():call_deferred("run")

func frames(n:int):
	for i in n:await process_frame

func settled():
	var prev=-1
	var stable=0
	var pass_start=rt.scene.rounds
	for i in 900:
		await process_frame
		var now=rt.stats()
		stable=stable+1 if prev==now.instances and !now.pending else 0
		prev=now.instances
		if stable>=16 and now.passes>pass_start and now.samples>0:break
		if i%150==149:print("warm ",now)

func lineup(s:float,cars:int,v:float=.0,side:float=0.):
	for i in g.race.drivers.size():
		var car=g.cars[i]
		car.visible=i<cars
		if !car.visible:continue
		var d=g.race.drivers[i]
		d.s=s+[0.,6.,11.,17.,23.,31.][i]
		d.x=side if !i else [-.2,2.4,-1.7,2.2,-2.7,.1][i]
		d.v=v
		d.gear=5 if v>30. else 1
		d.heading=0.
		d.brake=.92 if i==1 else .0
		g.race.dynamics.place(d)
		car.follow(d,g.course,w.rain,absf(d.s-s),.0)
		car.set_lighting(d.brake,w.rain,g.course.shelter(s))
		if v==.0:car.still()

func look(offset:Vector3,target:Vector3,fov:float):
	var tf=g.cars[0].global_transform
	g.camera.global_position=tf*offset
	g.camera.look_at(tf*target,tf.basis.y)
	g.camera.fov=fov

func pose(view:String):
	var cam=g.camera
	cam.previous=-1
	cam.preset=0
	cam.near=.072
	g.cars[0].set_interior(false)
	w.sun_dir=(g.course.frame(136.).basis*Vector3(-.84,.193,-.48)).normalized() if view=="abend" else standard
	w.sun.look_at(-w.sun_dir,Vector3.UP)
	for m in w.cloud_mats:m.set_shader_parameter("sun_dir",w.sun_dir)
	w.set_instant(2 if view in ["verkehr","eregen"] else 0)
	match view:
		"garage":
			lineup(-68.5,1,0.,16.48)
			look(Vector3(-5.4,1.39,-5.5),Vector3(0.,.78,.0),27.)
		"eklasse","eregen","delle":
			lineup(46.,1)
			if view=="delle":
				var d=g.race.player
				d.damage.clear()
				d.damage.strike(d.spec,Vector3(-.69,.55,-1.98),Vector2(-.35,-.937),19.,6.,true)
				g.cars[0].sync_damage(d.damage)
			look(Vector3(-4.3,1.22,-6.2),Vector3(0.,.69,.0),26.)
		"front":
			lineup(46.,1)
			look(Vector3(-4.3,1.22,-6.2),Vector3(0.,.69,.0),24.)
		"heck":
			lineup(146.,1)
			look(Vector3(4.5,1.23,6.1),Vector3(0.,.74,.0),24.)
		"abend":
			lineup(136.,3)
			look(Vector3(5.8,3.54,8.35),Vector3(.65,.46,-2.1),34.)
		"ring":
			lineup(g.course.show_at,1)
			look(Vector3(-2.87,1.27,6.1),Vector3(.0,.68,-.46),26.)
		"verkehr":
			lineup(17.,6)
			look(Vector3(-3.45,1.34,6.3),Vector3(.5,.53,-2.5),36.)
		"cockpit":
			lineup(17.,4,35.)
			cam.preset=4
			g.cars[0].set_interior(true,g,.016)
			cam.chase(g.course,g.race.player,.0,false)
		"galerie":
			lineup(1304.,2)
			look(Vector3(3.21,1.26,6.28),Vector3(.0,.55,-2.61),34.)
		"see":
			lineup(163.,1)
			cam.global_position=Vector3(-102.,3.7,-110.)
			cam.look_at(Vector3(3.,7.,-153.))
			cam.fov=39.
	var s=g.race.player.s
	g.world.grass.look(cam,s,.016)
	w.tick(.0,cam,.0,g.course.shelter(s),false)
	w.track_reflections(g.cars[0].global_position,Vector2.ZERO)
	w.lens.visible=false

func snap(view:String,on:bool):
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	var file=view+("_an" if on else "_aus")
	var error=im.save_png(out.path_join(file+".png"))
	print("SHOT ",file," ",im.get_size()," err=",error," ",rt.stats()," ms ",rt.gpu_ms())

func timings(level:int,moving:bool):
	rt.configure(true,true,true,level)
	await settled()
	var values=[[],[],[],[],[]]
	var last=rt.stats().samples
	for i in 90:
		if moving:
			lineup(17.+i*(250./3.6/60.),6,250./3.6)
			look(Vector3(-3.45,1.34,6.3),Vector3(.5,.53,-2.5),36.)
		await process_frame
		var sample=rt.stats().samples
		if sample==last:continue
		last=sample
		if i<10:continue
		var t=rt.gpu_ms()
		var v=[t.reflections,t.shadows,t.light,t.build,t.reflections+t.shadows+t.light+t.build]
		for k in 5:values[k].append(v[k])
	var summary=[]
	for series in values:
		series.sort()
		if series.size():summary.append([snappedf(series[series.size()/2],.001),snappedf(series[int(series.size()*.95)],.001),snappedf(series.max(),.001)])
	print("TIMING ",rt.stats().size," q",level," moving=",moving," N=",values[0].size()," p50/p95/max refl sun light build total ",summary)
	if moving and level==2:
		for i in 3:
			lineup(17.+(90.+i)*(250./3.6/60.),6,250./3.6)
			look(Vector3(-3.45,1.34,6.3),Vector3(.5,.53,-2.5),36.)
			await process_frame
			await snap("fahrt"+str(i),true)

func run():
	args=OS.get_cmdline_user_args()
	if args.has("bench") or args.has("full"):
		root.borderless=true
		root.size=Vector2i(2560,1440)
		root.position=Vector2i(9000,100)
		await frames(3)
		print("BENCH window ",root.size)
	out=args[0] if args.size() else ProjectSettings.globalize_path("res://../captures")
	DirAccess.make_dir_recursive_absolute(out)
	if !Strahlen.supported():
		push_error("Vulkan ray query required")
		quit(1)
		return
	g=load("res://main.tscn").instantiate()
	g.testing=true
	if args.has("ring"):g.track_choice=1
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	w=g.weather
	standard=w.sun_dir
	w.quality=2
	w.gi=!args.has("nogi")
	w.fog_level=0
	w.configure()
	g.select_model(5 if args.has("eklasse") or args.has("eregen") else 0)
	g.set_paint(0)
	g.mode=0
	g.start_grid(false)
	g.fade=.0
	g.countdown=.0
	g.hud.visible=false
	g.world.paddock.clear()
	w.lens.visible=false
	rt=Strahlen.new()
	g.add_child(rt)
	rt.add_to_group("strahlen")
	rt.setup(g,w.env,w.sun,w.find_children("*","WorldEnvironment",false,false)[0])
	rt.attach(g.camera)
	var views=(VIEWS+["eklasse","eregen","delle"]).filter(func(k):return args.has(k))
	if args.has("ring"):views=["ring"]
	if views.is_empty():views=VIEWS
	for on in ([true] if args.has("only") else [false,true]):
		rt.configure(on,on,on,2)
		for view in views:
			pose(view)
			if on:await settled()
			await frames(24)
			await snap(view,on)
			if on and args.has("bench") and view in ["front","verkehr","ring"]:
				for level in [2,1]:
					await timings(level,false)
				if view=="verkehr":
					for level in [2,1]:await timings(level,true)
				rt.configure(true,true,true,2)
	rt.free()
	print("SHOTS DONE")
	await g.exit_game()
