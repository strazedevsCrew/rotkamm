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
	for flag in opts:
		match flag:
			"silshadow","solidshadow","reuse":
				for pair in (g.world.local_lod if "local_lod" in g.world else []):
					pair[0].cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					if flag!="reuse":
						var m=MultiMeshInstance3D.new()
						if flag=="silshadow":m.multimesh=pair[1].multimesh
						else:
							m.multimesh=pair[0].multimesh.duplicate(false)
							m.multimesh.mesh=g.world.meshes["FichteFern" if pair[0].name.begins_with("Fichte") else "Buche"]
						m.layers=8
						m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
						m.visibility_range_end=186.
						m.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
						g.world.add_child(m)
				if flag=="reuse":
					for nm in g.world.get_children():
						if nm.name.begins_with("Reflexion"):nm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			"shrub":
				for nm in g.world.get_children():
					if nm.name.begins_with("BucheDetail") and nm.visibility_range_end<106.:
						nm.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						var m=MultiMeshInstance3D.new()
						m.multimesh=nm.multimesh.duplicate(false)
						m.multimesh.mesh=g.world.meshes["Buche"]
						m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
						m.visibility_range_end=108.
						g.world.add_child(m)
			"mid":
				for pair in (g.world.local_lod if "local_lod" in g.world else []):
					pair[0].visibility_range_end=94.
					pair[1].visibility_range_begin=90.
			"mirror":g.cars[0].cockpit.mirror.disable_3d=true
			"probe":g.weather.probe.visible=false
			"gi":g.weather.env.sdfgi_enabled=false
			"ssil":g.weather.env.ssil_enabled=false
			"ssao":g.weather.env.ssao_enabled=false
			"sky":g.weather.sky_mat.set_shader_parameter("clouds",false)
			"bloom":g.weather.env.glow_enabled=false
			"ssr":g.weather.env.ssr_enabled=false
			"fog":g.weather.fog_level=0;g.weather.configure_fog()
			"autofog":g.weather.fog_level=1;g.weather.configure_fog()
			"sun":g.weather.sun.shadow_enabled=false
			"near":g.camera.far=284.
			"shadow":g.weather.sun.directional_shadow_max_distance=93.
			"forest":g.camera.cull_mask=7
			"aa":root.msaa_3d=Viewport.MSAA_DISABLED
			"aa2":root.msaa_3d=Viewport.MSAA_2X
			"scale":root.scaling_3d_scale=.75
			"memory":g.weather.env.sdfgi_use_occlusion=false
			"lower":
				if g.course.ring:
					for pair in (g.world.local_lod if "local_lod" in g.world else []):
						pair[0].visibility_range_end=57.
						pair[1].visibility_range_begin=53.
			"high":g.weather.quality=1;g.weather.configure()
			"low":g.weather.quality=0;g.weather.configure()
			"chase":g.camera.preset=0
	for tag in args.slice(3):
		await measure(tag)
	out.close()
	print("DONE PACING")
	await g.exit_game()
func measure(tag):
	var a=tag.split("/")
	var station=float(a[0])
	g.weather.set_instant(int(a[1]) if a.size()>1 else 0)
	if a.size()>2:g.camera.preset=int(a[2])
	var before=Time.get_ticks_usec()
	g.start_grid()
	var grid_ms=(Time.get_ticks_usec()-before)*.001
	g.screen="drive"
	g.countdown=.0
	var p=g.race.player
	g.race.race_time=6.
	g.race.grip=1.-.306*g.weather.wet
	g.world.set_lights(0)
	for car in g.race.drivers:
		car.s+=station+(44.15 if g.mode==0 else 5.)
		car.v=minf(54.,g.race.sample(g.race.dry_plan,car.s)*.736*sqrt(g.race.grip)) if station>0. else .0
		car.gear=1
		while car.gear<6 and car.spec.gears[car.gear]*.951<car.v:car.gear+=1
		car.lap_start=0.
		g.race.dynamics.place(car)
	g.camera.previous=-1
	g.camera.head.reset()
	g.weather.probe_valid=false
	var times=[]
	var total=0.
	var old=g.camera.global_position
	var cab=g.cars[0].cockpit
	last=Time.get_ticks_usec()
	for i in frames:
		if i%2==0:g.race.plan_ai(p)
		var u=g.race.pilot(p,p.target,p.plan*(.963 if g.mode==0 else 1.))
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
		var values=[tag,i,p.s,wall,work*.001,RenderingServer.viewport_get_measured_render_time_cpu(main_rid),RenderingServer.viewport_get_measured_render_time_gpu(main_rid),RenderingServer.viewport_get_measured_render_time_cpu(mirror_rid),RenderingServer.viewport_get_measured_render_time_gpu(mirror_rid),info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.,int(t!=g.weather.probe_time),int(m),info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION),p.speed,diff,p.speed*dt,now*.001]
		out.store_csv_line(PackedStringArray(values))
		if i>=32:
			times.append(wall)
			total+=wall
		if opts.has("photo") and i in [31,128,305]:
			root.get_texture().get_image().save_png(args[0].get_base_dir()+"/../captures/"+args[0].get_file().get_basename()+"_"+tag.replace("/","_")+"_"+str(i)+".png")
		if opts.has("realtime"):dt=minf(.05,wall*.001)
	times.sort()
	print("PACE ",tag," grid ",snappedf(grid_ms,.1)," avg ",snappedf(1000.*times.size()/total,.1)," p50 ",times[times.size()/2]," p95 ",times[floori(times.size()*.95)]," p99 ",times[floori(times.size()*.99)]," worst ",times[-1]," end ",roundi(p.s))
	out.flush()
