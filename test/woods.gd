extends SceneTree
# Compare real forest shadow coverage at the same fixed camera and time.
var g
var proxy=[]
var canopy=[]
var original=[]
var small=[]
func _initialize():call_deferred("start")
func start():
	var args=OS.get_cmdline_user_args()
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=1
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.select_model(3)
	g.mode=1
	g.skill=0
	g.weather.fog_level=1
	g.weather.quality=2
	g.weather.configure()
	g.weather.set_instant(0)
	g.camera.preset=0
	g.start_grid()
	g.screen="drive"
	g.world.set_lights(0)
	g.hud.visible=false
	g.fade=.0
	var p=g.race.player
	for pair in g.world.local_lod:
		original.append(pair[0])
		var m=MultiMeshInstance3D.new()
		m.multimesh=pair[1].multimesh
		m.layers=8
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		m.visibility_range_end=186.
		m.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		m.visible=false
		g.world.add_child(m)
		proxy.append(m)
	for nm in g.world.get_children():
		if nm.name.begins_with("Reflexion"):canopy.append(nm)
		elif nm.name.begins_with("BucheDetail") and nm.visibility_range_end<106.:small.append(nm)
	print("OBJECTS ",proxy.size()," / ",canopy.size()," / ",small.size())
	for s in [4028.,11845.,12059.,12450.,18200.]:
		p.s=s;p.v=.0;p.heading=.0
		p.x=-1.87 if s==12059. else .0
		g.race.dynamics.place(p)
		g.cars[0].follow(p,g.course,.0,.0,1.3)
		g.camera.previous=-1
		g.camera.chase(g.course,p,1./60.,false)
		g.weather.track_reflections(g.cars[0].global_position,p.velocity)
		for j in 17:await process_frame
		for render in args.slice(2):
			if render!="live":
				for item in original:item.cast_shadow=1 if render=="stock" else 0
				for item in canopy:item.cast_shadow=1 if render=="reuse" else 0
				for item in proxy:item.visible=render=="sil"
				for item in small:item.cast_shadow=1
			for i in 13:await process_frame
			await RenderingServer.frame_post_draw
			var path=args[0]+"/"+args[1]+"_"+render+"_%d.png"%roundi(s)
			root.get_texture().get_image().save_png(path)
			print("WOODS ",s," ",render," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	await g.exit_game()
