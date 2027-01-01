extends SceneTree
# Diagnostic only. Runs against an exported copy. Settings and input are isolated.
var g
var args
var out
var sections=[]
var dt:=1./72.
var frames=810
var last:int
var opts=[]
var camera
var weather
var engine
var main_rid
var mirror_rid
var header="case,i,s,ms,step,render_cpu,render_gpu,mirror_cpu,mirror_gpu,dc,tris,mem_mb,probe,mirror,compile_draw,compile_spec,speed,cam_travel,expected,clock"
func _initialize():call_deferred("start")
func tick(u:Vector3):
	var p=g.race.player
	g.timer+=dt
	g.toast_time=maxf(.0,g.toast_time-dt)
	g.play_frame(dt,[u.x,u.y,u.z,false,false])
	var cover=g.course.shelter(p.s)
	g.world.tick(dt)
	g.weather.tick(dt,g.camera,p.speed,cover,true)
	if !opts.has("probe"):g.weather.track_reflections(g.cars[0].global_position,p.velocity)
	if g.cars[0].cockpit.active:g.weather.lens.visible=false
	g.sfx.mix_car(dt,g.race,g.cars,g.weather.rain,g.screen=="drive",g.screen=="countdown",false,cover)
	g.fade=maxf(.0,g.fade-2.7*dt)
func info(id):return RenderingServer.get_rendering_info(id)
func start():
	args=OS.get_cmdline_user_args()
	print("PACE ",args)
	out=FileAccess.open(args[0],FileAccess.WRITE)
	out.store_line(header)
	frames=int(args[1])
	opts=args[2].split(",")
	var t0=Time.get_ticks_usec()
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=0 if opts.has("alps") else 1
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.select_model(3)
	g.mode=0 if opts.has("grid") else 1
	g.skill=0
	g.race.brake_help=true
	g.lap_count=1
	g.weather.fog_level=3
	g.weather.quality=2
	g.weather.configure()
	g.camera.preset=4
	main_rid=root.get_viewport_rid()
	mirror_rid=g.cars[0].cockpit.mirror.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(main_rid,true)
	RenderingServer.viewport_set_measure_render_time(mirror_rid,true)
	Engine.max_fps=0
	print("BOOT ",(Time.get_ticks_usec()-t0)/1000.," ms ",root.size," ",RenderingServer.get_video_adapter_name())
	for i in 41:
		g._process(dt)
		await process_frame
	dt=1./30.
	g.start_grid()
	var p=g.race.player
	for i in 94:
		tick(Vector3(1.,.0,.0))
		await process_frame
	if g.screen!="drive":
		print("FAIL start ",g.screen)
		quit(1)
		return
	print("ROLLING ",root.size)
	var cab=g.cars[0].cockpit
	var section=0
	var old=g.camera.global_position
	last=Time.get_ticks_usec()
	for i in frames:
		if i%2==0:g.race.plan_ai(p)
		var u=g.race.pilot(p,p.target,p.plan*(.963 if g.mode==0 else 1.))
		if opts.has("weather"):
			g.weather.weather=0 if p.s<4400. or p.s>=16000. else (1 if p.s<10300. else 2)
		if opts.has("change"):
			if i==840:g.camera.preset=0
			if i==1860:g.camera.preset=2
			if i==2640:g.camera.preset=4
		var t=g.weather.probe_time
		var m=(cab.interval<=dt and g.camera.preset==4)
		var start=Time.get_ticks_usec()
		tick(u)
		var work=Time.get_ticks_usec()-start
		var diff=old.distance_to(g.camera.global_position)
		old=g.camera.global_position
		await process_frame
		var now=Time.get_ticks_usec()
		var wall=(now-last)*.001
		last=now
		var values=["lap",i,p.s,wall,work*.001,RenderingServer.viewport_get_measured_render_time_cpu(main_rid),RenderingServer.viewport_get_measured_render_time_gpu(main_rid),RenderingServer.viewport_get_measured_render_time_cpu(mirror_rid),RenderingServer.viewport_get_measured_render_time_gpu(mirror_rid),info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,int(t!=g.weather.probe_time),int(m),info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION),p.speed,diff,p.speed*dt,now*.001]
		out.store_csv_line(PackedStringArray(values))
		if p.s>section+1000:
			section+=1000
			out.flush()
			print("Km ",section/1000," i ",i," wet ",g.weather.weather," t ",snappedf(g.race.race_time,.1)," damage ",p.damage.total)
		if g.race.finished or g.screen!="drive":break
	out.close()
	print("LAP END ",g.screen," ",g.race.race_time," ",g.race.finished)
	g.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)

