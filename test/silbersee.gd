extends SceneTree

var g
var errors:=[]
const VIEWS=[
	["fahrer",369.,0.,1.16,0.,1.35,26.,57.],
	["berg",790.,-2.,1.4,1.,2.,32.,43.],
	["galerie",1171.,1.,1.36,0.,1.65,29.,48.],
	["abfahrt",1648.,-2.,1.28,0.,1.65,30.,47.],
	["ufer",2172.,1.5,2.,0.,2.6,32.,42.],
	["tafel",2510.,5.,1.4,9.,2.,5.,40.]
]

func _initialize():call_deferred("run")

func run():
	var images=OS.get_cmdline_user_args().has("bilder")
	if images:
		root.borderless=true
		root.size=Vector2i(2560,1440)
		root.position=Vector2i(9000,100)
		for i in 3:await process_frame
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=0
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	await process_frame
	g.weather.quality=2
	if images:
		await pictures()
	else:
		verify()
		print("SILBERSEE ",errors)
	quit(errors.size())

func pictures():
	var out=ProjectSettings.globalize_path("res://../captures/silbersee")
	DirAccess.make_dir_recursive_absolute(out)
	var w=g.weather
	w.gi=true
	w.rays=0
	w.render_height=0
	w.configure()
	g.start_grid(false)
	g.fade=0.
	g.hud.visible=false
	g.world.paddock.clear()
	w.lens.visible=false
	w.set_instant(0)
	for car in g.cars:car.visible=false
	var cam=g.camera
	var vp=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	print("GPU ",RenderingServer.get_video_adapter_name()," ",root.size," scale ",root.scaling_3d_scale," GI ",w.gi," SSR ",w.ssr)
	for v in VIEWS:
		var s=v[1]
		var tf=g.course.frame(s)
		cam.look_at_from_position(g.course.pos(s,v[2],v[3]),g.course.pos(s+v[6],v[4],v[5]),tf.basis.y)
		cam.fov=v[7]
		cam.near=.065
		if v[0]=="fahrer":
			var d=g.race.player
			d.s=s
			d.x=0.
			d.heading=0.
			d.v=32.
			g.race.dynamics.place(d)
			g.cars[0].visible=true
			g.cars[0].follow(d,g.course,w.rain,0.,0.)
			g.cars[0].set_interior(true,g,.016)
			cam.preset=4
			cam.previous=-1
			cam.chase(g.course,d,.0,false)
		else:
			g.cars[0].set_interior(false)
			g.cars[0].visible=false
		var samples=[]
		for i in 78:
			g.world.tick(1./60.)
			g.world.grass.look(cam,s,.016)
			w.tick(.0,cam,.0,g.course.shelter(s),false)
			await RenderingServer.frame_post_draw
			if i>=38:samples.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		samples.sort()
		var im=root.get_texture().get_image()
		print(v[0]," ",im.get_size()," GPU ms median/p95 ",samples[20]," ",samples[37]," cam ",cam.position)
		if im.get_size()!=Vector2i(2560,1440) or im.save_jpg(out.path_join(v[0]+".jpg"),.96)!=OK:errors.append(v[0])

func check(ok:bool,what:String):
	if !ok:
		errors.append(what)
		print("FAIL ",what)

func verify():
	var w=g.world
	# Trees: enough of them, every species, none over the road.
	var count=0
	var kinds={}
	var hanging=0
	var facts=JSON.parse_string(FileAccess.get_file_as_string("res://assets/eifel/wald.json"))
	var road=[]
	for i in int(g.course.length_m/4.):road.append(g.course.pos(i*4.))
	for spot in w.wood_cells:
		for entry in w.wood_cells[spot]:
			var radius=facts[w.WOOD[entry[0]]].radius
			kinds[entry[0]]=1
			var d=entry[1]
			for i in range(0,d.size(),20 if d.size()%16 else 16):
				count+=1
				var at=Vector2(d[i+3],d[i+11])
				var size=Vector3(d[i],d[i+4],d[i+8]).length()
				for p in road:
					if absf(p.x-at.x)<9. and absf(p.z-at.y)<9. and at.distance_to(Vector2(p.x,p.z))<minf(9.2,6.4+radius*size*.5):hanging+=1
	check(count>4000,"trees in the valley: "+str(count))
	check(kinds.size()>=9,"species "+str(kinds.keys()))
	check(hanging==0,"trees over the road: "+str(hanging))
	# Boulders and rails carry the new surfaces.
	for k in ["SteinA0","SteinA3","SteinB1"]:
		check(w.meshes.has(k) and w.meshes[k].surface_get_material(0) is ShaderMaterial,k+" rock material")
	for o in w.get_children():check(!str(o.name).begins_with("FichteFern") and !str(o.name).begins_with("LarchDetail"),"old tree "+str(o.name))
	# Ten photo scans of 4096 pixels, compressed with mipmaps, colour and relief.
	var scans=g.weather.load_scans()
	for t in scans:check(t is Texture2DArray and t.get_layers()==10 and t.get_width()==4096 and t.has_mipmaps() and t.get_format()==Image.FORMAT_BPTC_RGBA,"scan set")
	# All cars share the large surfaces.
	for f in ["eklasse","eklasse_cockpit","vanta","kiro","orsa","vela","cockpit"]:
		var s=load("res://assets/models/"+f+".glb").instantiate()
		var seen=0
		for o in s.find_children("*","MeshInstance3D",true,false):
			for i in o.mesh.get_surface_count():
				var m=o.mesh.surface_get_material(i)
				if m is BaseMaterial3D and m.normal_texture:
					var path=m.normal_texture.resource_path
					if path.ends_with("himmel_n.png"):continue
					seen+=1
					check(path.begins_with("res://assets/surface/") and m.normal_texture.get_width()>=2048,f+" "+path)
		s.free()
		check(seen>0,f+" has relief")
	print("SILBERSEE trees ",count," species ",kinds.size())
