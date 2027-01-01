extends SceneTree
var g
var start_time:int
var last:int
var driver
var laps=0
var count=0
var idx=0
var speeds=[]
var frames=[]
var total=0.
var cases=[]
var state=0
var observation=""
func _initialize():
	call_deferred("begin")
func begin():
	g=load("res://main.tscn").instantiate()
	g.testing=true
	var ring=OS.get_cmdline_user_args().has("ring")
	if ring:g.track_choice=1
	root.add_child(g)
	# This road fixture expects normal steering immediately after lights-out.
	g.box_start=false
	g.set_process(false)
	g.set_process_input(false)
	print("DISPLAY ",DisplayServer.screen_get_size()," renders ",root.size)
	print("AA ",root.msaa_3d," 3D ",root.scaling_3d_scale)
	g.select_model(3)
	var precision=1
	cases=[[-44.,0,precision,0],[308.,0,precision,4],[1008.,2,precision,0],[1215.,2,precision,4],[2464.,2,precision,4],[835.,2,2,4],[835.,2,0,4]]
	if ring:
		cases=[[-44.,0,1,0],[831.,0,1,4],[2147.,0,1,0],[4007.,0,1,0],[7647.,2,1,4],[12044.,0,1,0],[16634.,2,1,0],[18028.,2,1,4],[12044.,2,0,4],[12044.,2,2,4]]
	for c in cases:await measure(c)
	g.exit_game()
func measure(c):
	var s=c[0]
	var w=c[1]
	var q=c[2]
	g.camera.preset=c[3]
	print("CAMERA ",g.camera.MODES[c[3]])
	g.weather.quality=q
	g.weather.configure()
	g.weather.set_instant(w)
	g.start_grid()
	g.countdown=.0
	g.play_frame(1./60.,[1.,0.,0.,false,false])
	for d in g.race.drivers:
		d.s+=s+44.
		d.v=minf(41.,g.race.sample(g.race.dry_plan,d.s)*.788*sqrt(1.-w*.15))
		g.race.dynamics.place(d)
		d.gear=3
		d.lap_start=0.
	g.race.race_time=6.
	var one=1000000.0
	frames.clear()
	for i in 152:
		var dt=1./72.
		g.timer+=dt
		var p=g.race.player
		g.race.plan_ai(p)
		var u=g.race.pilot(p,p.target,p.plan*.969)
		g.play_frame(dt,[u.x,u.y,u.z,false,false])
		g.weather.track_reflections(g.cars[0].global_position,p.velocity)
		g.weather.tick(dt,g.camera,p.speed,g.course.shelter(p.s),true)
		g.world.tick(dt)
		g.sfx.mix_car(dt,g.race,g.cars,g.weather.rain,true,false,false,.0)
		g.fade=0.
		await process_frame
		var now=Time.get_ticks_usec()
		if i>=32:frames.append(now-last)
		last=now
	frames.sort()
	var avg=frames.reduce(func(a,b):return a+b,0.)/frames.size()
	print("BENCH ",s,"m wet ",w," Q",q," fps ",snappedf(one/avg,.1)," med/p95/max ms ",snappedf(frames[60]*.001,.01)," ",snappedf(frames[114]*.001,.01)," ",snappedf(frames[-1]*.001,.01)," tris ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)," dc ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
