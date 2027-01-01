extends SceneTree
# --resolution 2560x1440 --borderless --script ../test/schaerfe.gd -- DIR bench|cockpit|road|live STATION variants...
var g
var w
var out:String
var mode:String
var station:float
var view:RID
var cabin
var preset:int
var leaves=[]
var limit_grass:int=-1
var crowns:Shader
var scissor:String
var blade_code:String
var original={}
var filtered={}
const DT=.01

func _initialize():call_deferred("begin")

func begin():
	var a=OS.get_cmdline_user_args()
	out=a[0]
	mode=a[1]
	station=float(a[2])
	root.borderless=true
	root.size=Vector2i(2560,1440)
	root.position=Vector2i(9000,100)
	await process_frame
	seed(417)
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=1
	root.add_child(g)
	print("READY ",Time.get_ticks_msec())
	g.set_process(false)
	g.set_process_input(false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	view=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	g.select_model(3)
	g.mode=0
	g.box_start=false
	w=g.weather
	w.render_height=1440
	cabin=g.cars[0].cockpit
	preset=4 if mode!="road" else 3
	if root.size!=Vector2i(2560,1440):
		push_error("Expected 2560x1440")
		quit(1)
		return
	print("DISPLAY ",DisplayServer.screen_get_size()," window ",root.size," at ",root.position," settings ",OS.get_user_data_dir())
	for key in ["meadow","meadow_n","normal_map","wave"]:
		var im=w.asphalt.get_shader_parameter(key).get_image()
		print(key," ",im.get_size()," mips ",im.get_mipmap_count()," format ",im.get_format())
	for key in ["meadow","meadow_n"]:
		original[key]=w.landscape.get_shader_parameter(key)
	for key in ["FichteDetail","BucheDetail","Bueschel"]:
		var mesh=g.world.meshes[key]
		for i in mesh.get_surface_count():
			var m=mesh.surface_get_material(i)
			if m.resource_name.ends_with("Nadeln") and !m in leaves:
				leaves.append(m)
				print("LEAF ",m.resource_name," mips ",m.albedo_texture.get_image().get_mipmap_count())
	crowns=load("res://shaders/forst.gdshader")
	scissor=crowns.code
	blade_code=g.world.grass.material.shader.code
	for prop in ProjectSettings.get_property_list():
		if prop.name.begins_with("rendering/") and ("/ssao/" in prop.name or "/ssil/" in prop.name or "/ssr/" in prop.name or "roughness_limiter" in prop.name or "/volumetric_fog/" in prop.name):
			print(prop.name," ",ProjectSettings.get_setting(prop.name))
	if mode in ["bench","live"]:
		for opt in a.slice(3):
			if Time.get_ticks_msec()>50200:break
			configure(opt)
			for s in ([-44.,7647.,12044.] if station==-1 else [station]):
				if Time.get_ticks_msec()>50200:break
				await drive(opt,s)
	else:
		w.quality=2
		w.configure()
		grid(station)
		for i in 12:
			step()
			await process_frame
		g.hud.visible=false
		Engine.time_scale=0.
		w.spray.visible=false
		w.lens.visible=false
		for car in g.cars:
			for trail in car.rear_spray:trail.visible=false
		if mode=="road":
			var tf=g.course.frame(station)
			g.camera.global_position=tf*Vector3(0.,1.4,0.)
			g.camera.look_at(tf*Vector3(0.,.5,-25.),Vector3.UP)
			g.camera.fov=52.
		for i in 25:await process_frame
		print("FROZEN ",Time.get_ticks_msec()," ",g.camera.global_transform," fov ",g.camera.fov," wet ",w.rain," time ",w.time," sweep ",cabin.sweep," drivers ",g.race.drivers.size())
		for opt in a.slice(3):
			if Time.get_ticks_msec()>50200:break
			configure(opt)
			await capture(opt)
		Engine.time_scale=1.
	await g.exit_game()

func grid(s):
	g.camera.preset=preset
	w.set_instant(2)
	w.view_wet=1.
	g.start_grid(false)
	g.set_screen("drive")
	g.countdown=0.
	g.fade=0.
	g.timer=0.
	cabin.clock=0.
	cabin.sweep=0.
	w.time=0.
	g.world.grass.clock=0.
	for d in g.race.drivers:
		d.s+=s+44.15
		d.v=32.
		d.gear=3
		d.lap_start=0.
		g.race.dynamics.place(d)
	g.race.race_time=6.
	g.camera.previous=-1
	g.camera.chase(g.course,g.race.player,0.,false)

func step():
	var p=g.race.player
	g.timer+=DT
	g.race.plan_ai(p)
	var u=g.race.pilot(p,p.target,p.plan*.969)
	g.play_frame(DT,[u.x,u.y,u.z,false,false])
	var cover=g.course.shelter(p.s)
	g.world.tick(DT)
	g.world.grass.look(g.camera,p.s,DT)
	if limit_grass>0:g.world.grass.blades.visible_instance_count=limit_grass
	w.tick(DT,g.camera,p.speed,cover,true)
	w.track_reflections(g.cars[0].global_position,p.velocity)
	if cabin.active:w.lens.visible=false
	g.sfx.mix_car(DT,g.race,g.cars,w.rain,true,false,false,cover)

func coverage(active:bool):
	for m in leaves:
		m.alpha_scissor_threshold=.3 if active else .4
		m.alpha_antialiasing_edge=.1
		m.alpha_antialiasing_mode=BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE if active else BaseMaterial3D.ALPHA_ANTIALIASING_OFF
	var code=scissor.replace("diffuse_lambert;","diffuse_lambert, alpha_to_coverage;").replace("THRESHOLD=.33;","THRESHOLD=.23; ALPHA_ANTIALIASING_EDGE=.1; ALPHA_TEXTURE_COORDINATE=UV*vec2(textureSize(crown,0));") if active else scissor
	if crowns.code!=code:crowns.code=code

func mips(active:bool):
	for key in original:
		if active and !filtered.has(key):
			var im=original[key].get_image()
			im.generate_mipmaps(key=="meadow_n")
			filtered[key]=ImageTexture.create_from_image(im)
		var tex=filtered[key] if active else original[key]
		for m in [w.asphalt,w.apron,w.landscape]:m.set_shader_parameter(key,tex)
		if key=="meadow":g.world.grass.material.set_shader_parameter(key,tex)

func configure(opt):
	if "lanc" in opt:
		root.size=Vector2i(3200,1800) if "125" in opt else Vector2i(3840,2160)
		w.render_height=root.size.y
	else:
		root.size=Vector2i(2560,1440)
		w.render_height=1440
	w.quality=0 if "q0" in opt else (1 if "q1" in opt else 2)
	w.configure()
	limit_grass=4300 if "thin" in opt else -1
	g.world.grass.blades.visible_instance_count=-1
	coverage("atoc" in opt)
	var blade=g.world.grass.material.shader
	var code=blade_code.replace("specular_disabled;","specular_disabled, alpha_to_coverage;").replace("BACKLIGHT=","ALPHA=1.-.8*smoothstep(.72,1.,tip); ALPHA_SCISSOR_THRESHOLD=.01; BACKLIGHT=") if "blade" in opt else blade_code
	if blade.code!=code:blade.code=code
	mips("mips" in opt)
	RenderingServer.environment_set_ssao_quality(2,!("fullao" in opt),.5,2,50.,300.)
	RenderingServer.environment_set_ssil_quality(2,!("fullil" in opt),.5,4,50.,300.)
	RenderingServer.environment_set_volumetric_fog_volume_size(128 if "fog128" in opt else 64,64)
	RenderingServer.gi_set_use_half_resolution("halfgi" in opt)
	w.sun.directional_shadow_split_1=.065
	g.world.grass.visible=w.quality>0
	RenderingServer.screen_space_roughness_limiter_set_active(true,.25,.18)
	for flag in opt.split("+"):
		match flag:
			"bias0":root.texture_mipmap_bias=0.
			"biasalt":root.texture_mipmap_bias=-.6
			"bias3":root.texture_mipmap_bias=-.3
			"noaa":root.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
			"ms0":root.msaa_3d=Viewport.MSAA_DISABLED
			"ms2":root.msaa_3d=Viewport.MSAA_2X
			"grass":g.world.grass.visible=false
			"fxaa":root.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
			"near":w.sun.directional_shadow_split_1=.03
			"rough":RenderingServer.screen_space_roughness_limiter_set_active(false,.25,.18)
			"strong":RenderingServer.screen_space_roughness_limiter_set_active(true,.65,.1)
			"mirror":
				cabin.mirror.size=Vector2i(896,384)
				cabin.mirror.render_target_update_mode=SubViewport.UPDATE_ONCE
			"glass":(cabin.curved_glass if cabin.curved_glass else cabin.glass).visible=false
			"cheap":
				RenderingServer.environment_set_ssil_quality(1,true,.5,2,50.,300.)
				w.env.ssr_max_steps=72
			"ssr":w.env.ssr_enabled=false
			"ssao":w.env.ssao_enabled=false
			"ssil":w.env.ssil_enabled=false
			"gi":w.env.sdfgi_enabled=false
			"fog":w.env.volumetric_fog_enabled=false
			"shadow":w.sun.shadow_enabled=false
			"glow":w.env.glow_enabled=false
			"sky":w.sky_mat.set_shader_parameter("clouds",false)
			"taa":root.use_taa=true
			"fsr2":root.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR2
			"125":root.scaling_3d_scale=1.25
			"150":root.scaling_3d_scale=1.5
	if "lanc" in opt:root.scaling_3d_scale=1.
	print("CONFIG ",opt," q",w.quality," ",g.rendered_size()," msaa ",root.msaa_3d," screen ",root.screen_space_aa," taa ",root.use_taa," filter ",root.scaling_3d_mode," bias ",root.texture_mipmap_bias)

func drive(opt,s):
	grid(s)
	var durations=[]
	var gpu=[]
	var last=0
	var warm=85 if station==-1 else 48
	if mode=="live":
		g.hud.visible=false
		warm=90
	var count=240 if station==-1 else 130
	for i in warm+count:
		step()
		await process_frame
		var now=Time.get_ticks_usec()
		if mode=="live":
			if i in [warm,warm+1,warm+2]:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("%s_%s_%d.png"%[mode,opt,i-warm]))
			if i==warm+2:
				Engine.time_scale=0.
				for j in 28:await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("live_%s_hold.png"%opt))
				print("LIVE ",opt," ",g.camera.global_transform," sweep ",cabin.sweep)
				Engine.time_scale=1.
				return
		if i>=warm:
			durations.append((now-last)*.001)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		last=now
	var avg=durations.reduce(func(a,b):return a+b,0.)/durations.size()
	durations.sort()
	gpu.sort()
	print("BENCH %s s %.0f drivers %d rain %.1f cockpit %s fps %.2f mean %.3f med %.2f p95 %.2f gpu %.2f"%[opt,s,g.race.drivers.size(),w.rain,cabin.active,1000./avg,avg,durations[count/2],durations[int(count*.95)],gpu[count/2]])

func capture(opt):
	var pose=g.camera.global_transform
	for i in (27 if root.use_taa or root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR2 else 11):await process_frame
	for i in 3:
		if i==2:g.camera.rotate_object_local(Vector3.UP,.5*tan(deg_to_rad(g.camera.fov*.5))/720.)
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image()
		if "lanc" in opt:im.resize(2560,1440,Image.INTERPOLATE_LANCZOS)
		if mode=="cockpit":im=im.get_region(Rect2i(0,0,2560,880))
		im.save_png(out.path_join("%s_%d_%s_%d.png"%[mode,station,opt,i]))
		await process_frame
	g.camera.global_transform=pose
	print("SHOT ",opt," ",Time.get_ticks_msec())
