extends SceneTree
const Strahlen=preload("res://src/strahlen.gd")
var checks:=0
var failures:=[]
var g
var rt
var signals_ok:={}

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../captures/runde2"))
	call_deferred("run")

func check(v:bool,msg:String):
	checks+=1
	if !v:
		failures.append(msg)
		print("FAIL ",msg)

func step(n:int):
	for j in n:
		await process_frame
		if j%30==29:print("RAYS ",rt.stats()," ms ",rt.gpu_ms())

func run():
	print("RAYS supported ",Strahlen.supported())
	g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.weather.gi=false
	g.weather.fsr=0 # the checks compare with the size of the window
	g.weather.configure()
	g.fade=0.
	g.hud.visible=false
	g._process(.016)
	var w=g.weather
	var cam=g.camera
	var paint=g.cars[0].finish_paint
	var old_shader=paint.shader
	var old_glass=g.cars[0].panes.Scheibe
	var originals=[old_glass.shader,w.asphalt.shader]
	var original=[cam.environment,cam.compositor,w.sun.directional_shadow_mode,w.sun.shadow_enabled,w.env.ssr_enabled,w.env.ssao_enabled,w.env.ssil_enabled]
	rt=Strahlen.new()
	g.add_child(rt)
	rt.add_to_group("strahlen")
	rt.setup(g,w.env,w.sun,w.find_children("*","WorldEnvironment",false,false)[0])
	rt.attach(cam)
	check(!rt.active(),"initial")
	check(rt.gpu_ms().keys().size()==4 and rt.gpu_ms().build==0.,"API")
	rt.configure(true,true,true,2)
	await step(3)
	check(rt.active()==Strahlen.supported(),"activation")
	print("init ",rt.stats())
	if rt.active():
		await stable()
		check(rt.stats().instances>20,"TLAS")
		check(rt.stats().blas>10,"BLAS")
		check(rt.stats().samples>0,"timestamps")
		await RenderingServer.frame_post_draw
		var img=root.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://../captures/runde2/test.png"))
		check(rt.gpu_ms().reflections>0. and rt.gpu_ms().shadows>0. and rt.gpu_ms().light>0.,"GPU time")
		RenderingServer.call_on_render_thread(dump.bind(rt.gpu))
		await step(2)
		for key in ["rr","rl","rs","glass","coat","lit","n0","l0"]:check(signals_ok.get(key,false),"pixels "+key)
		var args=OS.get_cmdline_user_args()
		if args.has("stress"):await damage_stress()
		elif args.has("tracks"):await tracks(int(args[args.find("tracks")+1]))
		elif !args.has("quick"):await switches()
	else:check(!Strahlen.supported(),"fallback")
	rt.configure(false,false,false,0)
	check(!rt.active(),"disabled")
	check(paint.shader==old_shader and old_glass.shader==originals[0] and w.asphalt.shader==originals[1],"shader restore")
	check(original==[cam.environment,cam.compositor,w.sun.directional_shadow_mode,w.sun.shadow_enabled,w.env.ssr_enabled,w.env.ssao_enabled,w.env.ssil_enabled],"restored")
	if Strahlen.supported():
		rt.configure(true,true,true,0)
		await step(8)
	rt.free()
	await step(3)
	check(cam.compositor==original[1] and cam.environment==original[0],"free active")
	print("RAYS CHECKS ",checks," FAILURES ",failures)
	await g.exit_game()

func dump(gpu):
	for key in ["rr","rl","rs","glass","coat","lit","n0","l0"]:
		var data=gpu.rd.texture_get_data(gpu.images[key],0)
		var im=Image.create_from_data(gpu.low.x,gpu.low.y,false,Image.FORMAT_RGBAH,data)
		var minimum=INF
		var maximum=-INF
		var finite=true
		for y in range(0,im.get_height(),4):
			for x in range(0,im.get_width(),4):
				var c=im.get_pixel(x,y)
				finite=finite and is_finite(c.r+c.g+c.b+c.a)
				minimum=minf(minimum,c.r)
				maximum=maxf(maximum,c.r)
		signals_ok[key]=finite and maximum-minimum>.005
		print("buffer ",key," finite=",finite," min/max ",minimum," ",maximum)
		if !OS.get_cmdline_user_args().has("dump"):continue
		im.convert(Image.FORMAT_RGB8)
		im.linear_to_srgb()
		im.save_png(ProjectSettings.globalize_path("res://../captures/runde2/"+key+".png"))

var memory=[]

func sample_memory():
	var tree=rt.gpu.as_tree
	var rd=tree.rd
	var free=0
	for span in tree.holes:free+=span.y-span.x
	var live={}
	for group in tree.groups.values():live[group[1]]=true
	memory=[tree.blas.size(),live.size(),tree.input_bytes,tree.used-free,tree.alloc,tree.max_bytes,tree.released,rd.get_memory_usage(RenderingDevice.MEMORY_BUFFERS),rd.get_memory_usage(RenderingDevice.MEMORY_TOTAL)]

func report_memory(label:String):
	memory=[]
	RenderingServer.call_on_render_thread(sample_memory)
	while memory.is_empty():await process_frame
	print("MEM ",label," liveBLAS,referenced,input,attributes,capacity,materials,released,RD_buffers,RD_total ",memory," t=",Time.get_ticks_msec())
	check(memory[0]==memory[1] and memory[0]>0,"all referenced "+label)
	return memory.duplicate()

func damage_stress():
	g.mode=0
	g.start_grid(false)
	g.countdown=0.
	g._process(.016)
	rt.rebuild()
	await stable()
	var base=await report_memory("start")
	var runs=rt.scene.damage_batches
	var first=[]
	var rounds=25 if OS.get_cmdline_user_args().has("half") else 50
	for i in rounds:
		for j in 4:
			var d=g.race.drivers[j]
			d.damage.clear()
			d.damage.strike(d.spec,Vector3(-.69,.55,-1.98),Vector2(-.35,.937),14.+(i%8)*.5,6.,true)
			g.cars[j].sync_damage(d.damage)
		await applied()
		if i%10==9 or i==rounds-1:
			var now=await report_memory(str(4*(i+1)))
			if first.is_empty():first=now
			check(now[4]<=first[4] and now[2]<=first[2]+1000000,"bounded pool "+str(i))
			check(now[7]<=first[7]+16777216,"bounded RD buffers "+str(i))
	check(rt.scene.damage_batches-runs==4*rounds,"damage batches")
	for car in g.cars:car.sync_damage(null)
	await applied()
	await step(12)
	var end=await report_memory("repaired")
	check(end[6]-base[6]>=rounds*4,"retired damage BLAS")
	check(end[0]<=base[0]+5 and end[2]<=base[2]+1048576,"recovered")

func tracks(count:int):
	var start=await report_memory("track0")
	for i in count:
		g.reset_menu()
		g.change_course(1-g.track_choice)
		g.reset_menu()
		rt.rebuild()
		await stable()
		var now=await report_memory("swap"+str(i+1))
		check(rt.stats().instances>20,"scene loaded")
		if g.track_choice==0:
			check(now[2]<=start[2]+2097152 and now[7]<=start[7]+16777216,"no previous track buffers")

func applied():
	for i in 200:
		await process_frame
		if rt.scene.damage.is_empty() and rt.scene.pending.is_empty():break
	await step(5)

var readback=PackedVector3Array()
func read_vertices(key:int):
	var tree=rt.gpu.as_tree
	var vertex=tree.blas[key][2][0]
	readback=tree.rd.buffer_get_data(vertex).to_vector3_array()

func dents():
	var car=g.cars[0]
	var part=car.pieces["Haube"]
	var key=part.get_instance_id()
	var other=MeshInstance3D.new()
	other.mesh=part.mesh
	other.layers=part.layers
	g.add_child(other)
	other.global_transform=part.global_transform.translated(Vector3.RIGHT*4.)
	var id=other.get_instance_id()
	await step(8)
	var before=rt.scene.near[key].key
	check(rt.scene.near[id].key==before,"shared BLAS")
	var runs=rt.scene.damage_batches
	var shapes=part.get_blend_shape_count()
	check(shapes>0,"hood has shapes")
	for i in 20:
		for j in shapes:part.set_blend_shape_value(j,(i+1)*.025)
		rt.refresh(part)
	await applied()
	check(rt.scene.damage_batches==runs+1,"20 notifications coalesced")
	check(rt.scene.deformed.has(key) and rt.scene.near[key].key!=before,"instance bake")
	check(rt.scene.near[id].key==before and !rt.scene.deformed.has(id),"other hood unchanged")
	var raw=part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var expected=part.bake_mesh_from_current_blend_shape_mix().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	RenderingServer.call_on_render_thread(read_vertices.bind(rt.scene.near[key].key))
	await step(4)
	var bent=readback
	check(bent.size()==raw.size(),"GPU vertex count")
	if bent.size()!=raw.size():return
	var diff=.0
	for i in raw.size():diff=maxf(diff,expected[i].distance_to(bent[i]))
	print("DENT GPU versus Godot ",diff)
	check(diff<.001,"GPU versus Godot")
	var delta=.0
	for i in raw.size():delta=maxf(delta,raw[i].distance_to(bent[i]))
	print("DENT shared mesh max displacement ",delta)
	check(delta>.001 and delta<1.,"baked vertices")
	for j in shapes:part.set_blend_shape_value(j,0.)
	rt.refresh(part)
	await applied()
	check(rt.scene.near[key].key==before and !rt.scene.deformed.has(key),"restore shared BLAS")
	other.free()
	var d=g.race.player
	d.damage.strike(d.spec,Vector3(-.69,.55,-1.98),Vector2(-.35,.937),19.,6.,true)
	car.sync_damage(d.damage)
	await applied()
	print("DENT folds ",rt.gpu.as_tree.folds," deformed ",rt.scene.deformed.size())
	check(rt.gpu.as_tree.folds>0 and !rt.scene.deformed.is_empty(),"finish_fold")
	d.damage.clear()
	car.sync_damage(null)
	await applied()
	check(!rt.scene.deformed.has(key),"repair")

func figures(tag:String):
	var count=0
	var included=0
	var casters=0
	for rig in g.find_children("*","Skeleton3D",true,false):
		for o in rig.find_children("*","MeshInstance3D",true,false):
			if !o.is_visible_in_tree() or o.skin==null:continue
			count+=1
			if rt.scene.near.has(o.get_instance_id()) or rt.gpu.as_tree.groups.has(o.get_instance_id()):included+=1
			if o.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:casters+=1
	print("RIG ",tag," visible ",count," in RT ",included," raster casters ",casters)
	check(count>0 and included==0,"exclude rest poses "+tag)
	if tag=="grid":check(casters>0 and g.weather.sun.shadow_enabled,"raster shadows")

func switches():
	for i in range(1,8):
		print("switch ",i)
		rt.configure(bool(i&1),bool(i&2),bool(i&4),i%3)
		await step(6)
		check(rt.active() and rt.stats().instances>0,"switch "+str(i))
	await dents()
	var cube=MeshInstance3D.new()
	cube.mesh=BoxMesh.new()
	g.add_child(cube)
	cube.position=g.cars[0].position+Vector3.UP*2.
	var id=cube.get_instance_id()
	await step(5)
	check(rt.scene.near.has(id),"insert")
	cube.layers=16
	await step(2)
	check(!rt.scene.near.has(id),"layer")
	cube.layers=1
	cube.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	await step(14)
	check(rt.scene.near.has(id) and rt.scene.near[id].flags==2,"shadows only")
	cube.visible=false
	await step(3)
	check(!rt.scene.near.has(id),"hidden")
	cube.free()
	await step(2)
	check(!rt.gpu.as_tree.groups.has(id),"remove")
	var batch=MultiMeshInstance3D.new()
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=BoxMesh.new()
	mm.instance_count=2
	var tf=g.cars[0].global_transform
	mm.set_instance_transform(0,tf)
	mm.set_instance_transform(1,tf.translated(Vector3.UP))
	batch.multimesh=mm
	g.add_child(batch)
	var bid=batch.get_instance_id()
	await step(5)
	check(rt.scene.near.has(bid) and rt.scene.near[bid].local.size()==2,"multimesh")
	var target=tf.translated(Vector3.UP*2.)
	mm.set_instance_transform(1,target)
	await step(3)
	check(rt.scene.near.has(bid) and rt.scene.near[bid].local[1].is_equal_approx(target),"move")
	batch.free()
	if OS.get_cmdline_user_args().has("short"):return
	g.select_model(1)
	rt.rebuild()
	await stable()
	check(g.cars[0].model==1 and rt.stats().instances>0,"swap car")
	g.mode=0
	g.start_grid(false)
	g.countdown=0.
	g._process(.016)
	await stable()
	check(g.race.drivers.size()==6 and rt.stats().instances>10,"traffic")
	figures("grid")
	g.camera.preset=4
	g._process(.016)
	await step(12)
	check(g.cars[0].cockpit.active,"cockpit")
	check(g.cars[0].cockpit.mirror_cam.compositor==null,"mirror")
	figures("cockpit")
	check(!rt.scene.near.has(g.cars[0].pieces["Heckglas"].get_instance_id()),"hidden glass")
	g.do_pause()
	await step(4)
	root.msaa_3d=Viewport.MSAA_DISABLED
	root.use_taa=true
	root.size=Vector2i(1056,594)
	await step(8)
	check(rt.stats().size==root.size,"resize")
	root.use_taa=false
	root.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	root.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR
	root.scaling_3d_scale=.75
	await step(8)
	check(rt.stats().size.x<root.size.x,"FSR")
	root.scaling_3d_scale=1.
	g.reset_menu()
	g.change_course(1)
	g.reset_menu()
	rt.rebuild()
	await stable()
	check(rt.stats().instances>10,"ring")

func stable():
	var prior=rt.scene.rounds
	var last=0
	var steady=0
	for i in 800:
		await process_frame
		var count=rt.stats().instances
		steady=steady+1 if count==last else 0
		last=count
		if steady>=14 and rt.scene.rounds>prior and rt.scene.pending.is_empty() and rt.stats().samples>=12:break
		if i%120==119:print("building ",rt.stats())
	await step(16)
	print("stable ",rt.stats()," ms ",rt.gpu_ms())
