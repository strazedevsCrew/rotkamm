extends SceneTree
# From the project root, Godot 4.8 --path game --position 9000,100 --script ../test/wald.gd
# Optional user arguments after -- : backen (offline atlas), or an absolute build directory.
const STUFEN = ["nah","mittel","fern","schatten"]
const NAMEN = ["Fichte0","Fichte1","Fichte2","Kiefer0","Buche0","Buche1","Buche2","Eiche0","Strauch0","Strauch1"]
var meshes := {}
var meta: Dictionary
var mats := {}
var bau: String
var scene := Node3D.new()
var gruppe := Node3D.new()
var cam := Camera3D.new()
var sun: DirectionalLight3D
var env := Environment.new()
var fehler := 0

func _initialize():
	call_deferred("start")

func check(ok: bool, msg: String):
	if not ok:
		push_error(msg)
		fehler += 1

func material(shader: Shader, textures: Array) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for tex in textures:
		var img = load("res://assets/surface/wald_"+tex+".png")
		var size := 4096 if tex.begins_with("fern") else 2048
		check(img != null and img.get_size() == Vector2(size,size),tex)
		mat.set_shader_parameter(tex,img)
	return mat

func start():
	var args := OS.get_cmdline_user_args()
	bau = ProjectSettings.globalize_path("res://../geo/wald/bau").simplify_path()
	for arg in args:
		if arg.is_absolute_path(): bau = arg
	DirAccess.make_dir_recursive_absolute(bau+"/bilder")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.mesh_lod_threshold = 0.0
	root.content_scale_size = Vector2i.ZERO
	root.add_child(scene)
	scene.add_child(gruppe)
	scene.add_child(cam)
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://assets/eifel/wald.json"))
	var path = "res://assets/models/wald.glb"
	if not ResourceLoader.exists(path):
		push_error("Projekt zuerst mit Godot 4.8 --import importieren")
		quit(1)
		return
	var source = load(path).instantiate()
	for obj in source.find_children("*","MeshInstance3D",true,false):
		meshes[str(obj.name)] = obj.mesh
	source.free()
	check(meshes.size()==40 and meta.size()==10,"Anzahl Modelle")
	for i in NAMEN.size():
		var typ = NAMEN[i]
		var limits = [900,200,2,60] if i>=8 else [4500,700,2,60]
		check(meta[typ].atlas==i,typ+" Atlas")
		var counts = []
		for j in 4:
			var key = typ+"_"+STUFEN[j]
			check(meshes.has(key),key)
			if not meshes.has(key): continue
			var mesh: Mesh = meshes[key]
			var arrays = mesh.surface_get_arrays(0)
			var triangles = (arrays[Mesh.ARRAY_VERTEX].size() if arrays[Mesh.ARRAY_INDEX]==null else arrays[Mesh.ARRAY_INDEX].size())/3
			counts.append(triangles)
			check(mesh.get_surface_count()==1 and triangles==meta[typ].dreiecke[STUFEN[j]] and triangles<=limits[j],key+" Dreiecke")
			check(arrays[Mesh.ARRAY_TEX_UV2]!=null,key+" UV2")
			if j==0:
				var box = mesh.get_aabb()
				check(absf(box.position.y+1.)<.01 and absf(box.end.y-meta[typ].hoehe)<.01,key+" Maßstab")
			if j==2:
				check(triangles==2 and absf(arrays[Mesh.ARRAY_TEX_UV2][0].x-i)<.01,key+" Impostor")
		print(typ," ",counts)
	if fehler:
		quit(1)
		return
	mats.nah = material(load("res://shaders/wald.gdshader"),["zweig_c","zweig_n"])
	mats.mittel = mats.nah
	if "backen" in args:
		await backen()
		quit(fehler)
		return
	var bytes := 0
	for tex in ["zweig_c","zweig_n","fern_c","fern_n"]:
		var file: String = "res://assets/surface/wald_"+tex+".png"
		bytes += FileAccess.open(file,FileAccess.READ).get_length()
		var cfg := ConfigFile.new()
		check(cfg.load(file+".import")==OK,file)
		check(cfg.get_value("params","mipmaps/generate",false) and cfg.get_value("params","compress/mode")==2,file+" Import")
		if tex.ends_with("_c"):
			check(cfg.get_value("params","mipmaps/preserve_alpha_test_coverage",false),file+" Deckung")
	print("PNG gesamt ",bytes," Bytes")
	check(bytes<45000000,"Texturgröße")
	mats.fern = material(load("res://shaders/wald_fern.gdshader"),["fern_c","fern_n"])
	mats.schatten = material(load("res://shaders/wald_schatten.gdshader"),["fern_c"])
	await pruefen()
	quit(fehler)

func einzel(key: String, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = meshes[key]
	node.material_override = mat
	gruppe.add_child(node)
	return node

func backen():
	# Sample the very same fragment function before lighting. The normal basis is
	# view space so the angular blend can rotate continuously with the billboard.
	var shader := Shader.new()
	var text: String = mats.nah.shader.code
	text = text.replace("diffuse_lambert, alpha_to_coverage","unshaded")
	text = text.replace("void fragment()", "uniform bool normals;\nvoid fragment()")
	text = text.replace("ALBEDO = farbe;", """
	vec3 enc = clamp(NORMAL*.5+.5, vec3(0.),vec3(1.));
	ALBEDO = normals ? mix(enc/12.92,pow((enc+.055)/1.055,vec3(2.4)),step(vec3(.04045),enc)) : farbe;""")
	shader.code = text
	var mat = material(shader,["zweig_c","zweig_n"])
	root.size = Vector2i(800,800)
	root.transparent_bg = true
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.TRANSPARENT
	for typ in NAMEN:
		var node := einzel(typ+"_nah",mat)
		var center := Vector3.UP*float(meta[typ].hoehe)*.5
		cam.size = meshes[typ+"_fern"].get_aabb().size.x
		for i in 9:
			var a = TAU*i/8.
			var dir = Vector3(sin(a),0,cos(a)) if i<8 else Vector3(0,sin(.96),cos(.96))
			cam.look_at_from_position(center+dir*60.,center)
			for ch in ["c","n"]:
				mat.set_shader_parameter("normals",ch=="n")
				await process_frame
				await RenderingServer.frame_post_draw
				var img := root.get_texture().get_image()
				check(img.get_size()==Vector2i(800,800),"Bake-Auflösung")
				check(img.save_png(bau+"/bake%d_%s.png"%[int(meta[typ].atlas)*9+i,ch])==OK,"Bake")
		node.free()
		print("Atlas ",typ)

func licht():
	sun = DirectionalLight3D.new()
	scene.add_child(sun)
	sun.light_energy = 2.08
	sun.light_color = Color("fff0d6")
	sun.look_at(Vector3(-.78,-1.28,-.43))
	sun.directional_shadow_max_distance = 145.
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = .046
	sun.shadow_normal_bias = .92
	sun.shadow_opacity = .94
	sun.shadow_blur = 1.2
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("537fb7")
	sky.sky_horizon_color = Color("d4e4ed")
	sky.sky_energy_multiplier = 1.33
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("656143")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color("abbfd9")
	env.ambient_light_sky_contribution = .64
	env.ambient_light_energy = .78
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.2
	env.tonemap_exposure = .985
	env.fog_light_color = Color("c2d5ee")
	env.fog_density = .00094
	env.fog_sky_affect = .03
	cam.environment = env
	cam.far = 1000.
	root.msaa_3d = Viewport.MSAA_4X

func bild(titel: String, wait := 4) -> Image:
	for i in wait: await process_frame
	await RenderingServer.frame_post_draw
	var img = root.get_texture().get_image()
	if titel!="":
		check(img.save_png(bau+"/bilder/"+titel+".png")==OK,titel)
	return img

func leeren():
	for n in gruppe.get_children(): n.free()

func reihe():
	for typ in NAMEN:
		var h = float(meta[typ].hoehe)
		var r = float(meta[typ].radius)
		var extent = maxf(h*1.21,r*2.15)
		var p = Vector3.UP*h*.48
		cam.fov = 6.
		cam.look_at_from_position(p+Vector3.BACK*extent*9.56,p)
		var out: Image
		for j in 4:
			var lod = STUFEN[j]
			var node = einzel(typ+"_"+lod,mats[lod])
			var img: Image = await bild("")
			var size := img.get_height()
			if j==0: out = Image.create_empty(size*2,size*2,false,img.get_format())
			out.blit_rect(img,Rect2i((img.get_width()-size)/2,0,size,size),Vector2i(j%2,j/2)*size)
			node.free()
		check(out.save_png(bau+"/bilder/"+typ+".png")==OK,typ)
		print("Vergleich ",typ)

func belag(farbe:String, tex := "") -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(farbe)
	m.roughness = .91
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tex!="":
		m.albedo_texture = load("res://assets/surface/"+tex+".png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func kurve(z: float) -> float:
	return 14.*(1.-cos(z*.021))

func hang(x: float,z: float) -> float:
	return maxf(0.,absf(x)-6.) * (.23+.065*sin(z*.13+x*.14))-.035

func streifen(x1:float,x2:float,h1:float,h2:float,m:Material,repeat_size := 4.):
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	for k in range(-12,190):
		for a in [0,2,1,1,2,3]:
			var x = x1 if a%2==0 else x2
			var z = -2.*(k+int(a/2))
			st.set_uv(Vector2(x,z)/repeat_size)
			st.add_vertex(Vector3(kurve(z)+x,hang(x,z)+(h1 if a%2==0 else h2),z))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	gruppe.add_child(mi)

func strasse():
	streifen(-4.2,4.2,.035,.035,belag("deddd8","asphalt_c"),5.)
	var m = belag("8a8b8b")
	m.metallic = .38
	m.roughness = .53
	var seam = belag("454842")
	var gras = belag("9ba37d","meadow_c")
	var linie = belag("cacbc5")
	for side in [-1,1]:
		var s = float(side)
		for j in 20:
			var x = 4.2+j*2.
			streifen(x*s,(x+2)*s,.0,.0,gras,4.2)
		streifen(3.82*s,3.98*s,.041,.041,linie)
		for j in 2:
			var y = .37+.29*j
			streifen(5.58*s,5.47*s,y,y+.09,m)
			streifen(5.47*s,5.47*s,y+.09,y+.19,m)
			streifen(5.47*s,5.58*s,y+.19,y+.28,m)
			streifen(5.58*s,5.58*s,y+.28,y+.29,seam)
		for j in range(-2,40):
			var bolt := SphereMesh.new()
			bolt.radius = .024
			bolt.height = .048
			bolt.radial_segments = 6
			bolt.rings = 2
			bolt.material = seam
			for y in [.47,.76]:
				var pin := MeshInstance3D.new()
				pin.mesh = bolt
				pin.position = Vector3(kurve(-j*4.)+s*5.47,y,-j*4.)
				gruppe.add_child(pin)
		var post := BoxMesh.new()
		post.size = Vector3(.13,1.04,.1)
		post.material = m
		for j in range(-3,75):
			var node := MeshInstance3D.new()
			node.mesh = post
			node.position = Vector3(kurve(-j*4.)+s*5.64,.45,-j*4.)
			gruppe.add_child(node)

func grasrand():
	# A fixed verge in the test scene supplies scale cues at the foot of the trees.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grass = belag("ffffff")
	grass.vertex_color_use_as_albedo = true
	grass.vertex_color_is_srgb = true
	st.set_material(grass)
	seed(5431)
	for i in 14500:
		var s = -1. if i%2 else 1.
		var z = randf_range(-39.,3.)
		var x = s*randf_range(4.21,11.)
		var pos = Vector3(x+kurve(z),hang(x,z)-.028,z)
		var height = clampf((absf(x)-4.1)*.09,.048,.29)*randf_range(.48,1.26)
		var shade = Color("596229").lerp(Color("a1a559"),randf()*.82)
		for j in 4:
			var p = pos + Vector3(randf_range(-.11,.11),0,randf_range(-.11,.11))
			var tip = p+height*Vector3(randf_range(-.68,.68),randf_range(.74,1.3),randf_range(-.6,.6))
			var width = Vector3(.005,0,.006).rotated(Vector3.UP,randf()*TAU)
			st.set_normal(Vector3.UP)
			st.set_color(shade.darkened(.55))
			st.add_vertex(p-width)
			st.add_vertex(p+width)
			st.set_color(shade)
			st.add_vertex(tip)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	gruppe.add_child(node)

func waldrand():
	seed(12815)
	strasse()
	var batches := {}
	var anzahl = [0,0,0]
	for i in 400:
		var s = 1. if i%2 else -1.
		var z = randf_range(-73.,5.) if i<244 else randf_range(-319.,-73.)
		var ab = randf_range(3.,6.5) if i<70 else randf_range(5.5,30.)
		var x = s*(ab+4.2)
		var pos = Vector3(x+kurve(z),hang(x,z),z)
		var idx = [0,0,1,1,2,3,4,4,5,6,6,7].pick_random()
		if ab<7. and randf()<.86: idx = randi_range(8,9)
		var typ = NAMEN[idx]
		var d = pos.distance_to(cam.position)
		var level = 0 if d<79. else (1 if d<220. else 2)
		anzahl[level]+=1
		var h = randf_range(.63,1.17)
		var w = h*randf_range(.72,1.12)
		var tf := Transform3D(Basis(Vector3.UP,randf()*TAU).scaled(Vector3(w,h,w)),pos)
		var tint = Color(randf_range(.77,1.1),randf_range(.82,1.04),randf_range(.82,1.13))
		for lod in [STUFEN[level],"schatten"]:
			if lod=="schatten" and d>153.: continue
			var key = typ+"_"+lod
			if not batches.has(key): batches[key]=[]
			batches[key].append([tf,tint])
	for key in batches:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[key]
		mm.instance_count = batches[key].size()
		for j in mm.instance_count:
			mm.set_instance_transform(j,batches[key][j][0])
			mm.set_instance_color(j,batches[key][j][1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		var lod = key.get_slice("_",1)
		node.material_override = mats[lod]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if lod=="schatten" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gruppe.add_child(node)
	grasrand()
	print("400 Instanzen ",anzahl," Batches inkl. Schatten ",batches.size())

func messung():
	for i in 25: await process_frame
	var times := []
	var startzeit := Time.get_ticks_usec()
	for i in 100:
		for lod in ["nah","fern","schatten"]: mats[lod].set_shader_parameter("wind_time",i*.016)
		await RenderingServer.frame_post_draw
		var jetzt := Time.get_ticks_usec()
		times.append((jetzt-startzeit)*.001)
		startzeit = jetzt
	times.sort()
	print("Bildzeit ",root.size," MSAA 4x, 100 Frames, Median %.2f ms, p95 %.2f ms"%[times[50],times[94]])

func wechsel():
	cam.fov = 30.
	for dist in [75.,220.]:
		cam.look_at_from_position(Vector3(0,1.3,dist),Vector3(0,10,0))
		var lods = ["nah","mittel"] if dist<100 else ["mittel","fern"]
		for k in 3:
			for j in 5:
				for l in 2:
					if k!=1 and k!=l*2: continue
					var x = (j-2)*12.
					var typ = ["Fichte0","Buche2","Eiche0","Kiefer0","Fichte1"][j]
					var lod = lods[l]
					var mat = mats[lod].duplicate()
					var d = cam.position.distance_to(Vector3(x,0,0))
					if k==1:
						mat.set_shader_parameter("weich_von",d-5.+l*10.)
						mat.set_shader_parameter("weich_bis",d+5.-l*10.)
					var node = einzel(typ+"_"+lod,mat)
					node.position.x = x
			await bild("wechsel_%d_%d"%[dist,k])
			leeren()

func winkel():
	for i in 6:
		var node = einzel(NAMEN[i]+"_fern",mats.fern)
		node.position = Vector3(15.*(i-2.5),0,0)
		node.rotation.y = i*PI*.29
	cam.fov = 34.
	cam.look_at_from_position(Vector3(0,8,90),Vector3.UP*9.)
	await bild("zwischenwinkel")
	cam.look_at_from_position(Vector3(0,87,52),Vector3.UP*9.)
	await bild("schraeg")
	leeren()

func pruefen():
	licht()
	await reihe()
	await wechsel()
	await winkel()
	env.ssao_enabled = true
	env.ssao_radius = 1.36
	env.ssao_intensity = 1.44
	env.fog_enabled = true
	sun.shadow_enabled = true
	cam.fov = 59.
	cam.look_at_from_position(Vector3(1.3,1.3,0.),Vector3(6.,3.2,-26.))
	waldrand()
	await bild("fahrer",12)
	await messung()
	cam.look_at(Vector3(10.,4.7,-8.))
	await bild("saum")
	cam.look_at(Vector3(-9.,4.7,-9.))
	await bild("laub")
	sun.shadow_enabled = false
	await bild("ohne_schatten")
	for lod in ["nah","fern","schatten"]: mats[lod].set_shader_parameter("wet",1.)
	await bild("nass")
	for lod in ["nah","fern","schatten"]: mats[lod].set_shader_parameter("wet",0.)
	cam.look_at_from_position(Vector3(kurve(-32.)-1.6,1.3,-32.),Vector3(kurve(-52.),4.6,-52.))
	sun.shadow_enabled = true
	await bild("kurve")
	root.msaa_3d = Viewport.MSAA_DISABLED
	await bild("ohne_msaa",10)
	print("Prüffehler ",fehler)
