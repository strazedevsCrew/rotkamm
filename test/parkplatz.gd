extends SceneTree
# Godot 4.8 --path geo/parkplatz --position 9000,100 --script ../../test/parkplatz.gd
# Alternativ --path game --position 9000,100 --script ../test/parkplatz.gd
const AUTOS = ["Kompakt","Kombi","Limousine","SUV","Kleinwagen","Sportwagen",
	"Transporter","Wohnmobil","Wohnwagen","Anhaenger","Lastwagen","Motorrad"]
const LAENGEN = [4.3,4.8,4.8,4.6,3.7,4.4,5.5,7.0,6.0,5.5,12.0,2.1]
const OBJEKTE = ["Strassenlampe","Holzmast","Gittermast","Bank","Picknicktisch","Muelleimer",
	"Mobilklo","Schranke","Infotafel","Pavillonzelt","Campingzelt","Holzzaun","Maschendraht",
	"Leitplanke_Strasse","Leitpfosten","Ortsschild","Streckenposten","Hecke","Heuballen"]
const LACKE = ["a82321","386587","acb4b8","e4e6e2","3d938b","e47823","e9e9e6","45525a",
	"aaacac","575b65","254678","ac211c","262932","6a7074","131920","83898b"]
var basis: String
var ziel: String
var meshes := {}
var meta: Dictionary
var mat := ShaderMaterial.new()
var gruppe := Node3D.new()
var szene := Node3D.new()
var cam := Camera3D.new()
var sonne := DirectionalLight3D.new()
var fehler := 0

func _initialize():
	call_deferred("start")

func check(ok: bool, msg: String):
	if not ok:
		push_error(msg)
		fehler += 1

func pruefen():
	var datei := basis+"/assets/models/parkplatz.glb"
	meta = JSON.parse_string(FileAccess.get_file_as_string(basis+"/assets/eifel/parkplatz.json"))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	check(doc.append_from_file(datei,state)==OK,"GLB laden")
	if fehler: return
	check(state.materials.size()==1,"Gemeinsames Material")
	var inst := doc.generate_scene(state)
	for obj in inst.find_children("*","MeshInstance3D",true,false):
		check(obj.transform.is_equal_approx(Transform3D.IDENTITY),obj.name)
		meshes[str(obj.name)] = obj.mesh
	inst.free()
	check(meshes.size()==74 and meta.size()==31,"Anzahl Modelle")
	var total := 0
	for typ in AUTOS+OBJEKTE:
		check(meta.has(typ),typ)
		if not meta.has(typ): continue
		var fahrzeug = typ in AUTOS
		var limit := 6000 if fahrzeug else 1200
		if typ in ["Wohnmobil","Lastwagen"]: limit = 5000
		if typ=="Motorrad": limit = 3500
		var limits = {"nah":limit,"mittel":900,"fern":90} if fahrzeug else {"nah":1200,"fern":60}
		for lod in limits:
			var key: String = typ+"_"+lod
			check(meshes.has(key),key)
			if not meshes.has(key): continue
			var mesh: Mesh = meshes[key]
			check(mesh.get_surface_count()==1,key+" Surface")
			var a = mesh.surface_get_arrays(0)
			var n = (a[Mesh.ARRAY_VERTEX].size() if a[Mesh.ARRAY_INDEX]==null else a[Mesh.ARRAY_INDEX].size())/3
			total += n
			check(n>0 and n<=limits[lod] and n==meta[typ].dreiecke[lod],key+" Dreiecke %d"%n)
			check(a[Mesh.ARRAY_TEX_UV2]!=null and a[Mesh.ARRAY_COLOR]==null,key+" UV2/COLOR")
			var box := mesh.get_aabb()
			check(absf(box.position.y)<.003 and Vector2(box.get_center().x,box.get_center().z).length()<.004,key+" Ursprung")
			var l := box.size.z if fahrzeug else box.size.x
			var w := box.size.x if fahrzeug else box.size.z
			check(absf(l-meta[typ].laenge)<.005 and absf(box.size.y-meta[typ].hoehe)<.005,key+" Abmessungen")
			if lod=="nah": check(absf(w-meta[typ].breite)<.005,key+" Breite")
			if fahrzeug: check(absf(l-LAENGEN[AUTOS.find(typ)])<.005,key+" Länge")
		if typ in ["Gittermast","Holzmast","Hecke","Maschendraht"]:
			check(absf(meta[typ].hoehe-{"Gittermast":26.,"Holzmast":9.,"Hecke":1.6,"Maschendraht":1.8}[typ])<.003,typ+" Höhe")
		if typ in ["Holzzaun","Maschendraht","Leitplanke_Strasse","Hecke","Pavillonzelt"]:
			check(absf(meta[typ].laenge-{"Holzzaun":2.5,"Maschendraht":2.5,"Leitplanke_Strasse":4.,"Hecke":3.,"Pavillonzelt":3.}[typ])<.003,typ+" Feldlänge")
		if typ=="Pavillonzelt": check(absf(meta[typ].breite-3.)<.003,"Pavillonbreite")
		print(typ," ",meta[typ].dreiecke)
	print(meshes.size()," Meshes, ",total," Dreiecke, ",fehler," Fehler")

func licht():
	root.content_scale_size = Vector2i.ZERO
	root.mesh_lod_threshold = 0.
	root.msaa_3d = Viewport.MSAA_4X
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.add_child(szene)
	szene.add_child(cam)
	szene.add_child(sonne)
	szene.add_child(gruppe)
	sonne.light_color = Color("fff3df")
	sonne.light_energy = 2.12
	sonne.shadow_enabled = true
	sonne.directional_shadow_max_distance = 60.
	sonne.shadow_bias = .028
	sonne.shadow_normal_bias = .52
	sonne.shadow_blur = 1.65
	sonne.directional_shadow_blend_splits = true
	var env := Environment.new()
	cam.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("5379ac")
	sky.sky_horizon_color = Color("d9e3ea")
	sky.ground_horizon_color = Color("908f85")
	sky.ground_bottom_color = Color("484b4f")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = .76
	env.ambient_light_color = Color("afbcd4")
	env.ambient_light_energy = .83
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.2
	env.ssao_enabled = true
	env.ssao_radius = .67
	env.ssao_intensity = 3.2
	env.ssao_power = 1.74
	env.ssao_light_affect = .34
	var boden := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(260.,260.)
	boden.mesh = plane
	var b := ShaderMaterial.new()
	b.shader = Shader.new()
	b.shader.code = """
shader_type spatial;
varying vec2 p;
void vertex(){ p = VERTEX.xz; }
float grain(vec2 xy){
    vec3 a = fract(xy.xyx * vec3(.1031,.103,.0973));
    a += dot(a,a.yzx+33.33);
    return fract((a.x+a.y)*a.z);
}
float noise2(vec2 xy){
    vec2 g = floor(xy);
    vec2 f = smoothstep(vec2(0.),vec2(1.),fract(xy));
    return mix(mix(grain(g),grain(g+vec2(1.,0.)),f.x),mix(grain(g+vec2(0.,1.)),grain(g+vec2(1.)),f.x),f.y);
}
void fragment(){
    float asphalt = .76+.28*noise2(p*.39)+.13*noise2(p*4.);
    asphalt += .51*(noise2(p*92.)-.5)*(1.-smoothstep(.006,.039,length(fwidth(p))));
    ALBEDO = vec3(.098,.102,.107)*asphalt;
    ROUGHNESS = .92;
    SPECULAR = .155;
}
"""
	boden.material_override = b
	szene.add_child(boden)
	cam.far = 180.

func material():
	var shader := Shader.new()
	shader.code = FileAccess.get_file_as_string(basis+"/shaders/parkauto.gdshader").trim_prefix("\ufeff")
	mat.shader = shader
	var params := []
	for param in shader.get_shader_uniform_list():
		params.append(param.name)
	for param in ["wet","zweig_c","zweig_n"]:
		check(param in params,"Shaderparameter "+param)
	for tex in ["zweig_c","zweig_n"]:
		var img := Image.load_from_file(basis+"/assets/surface/wald_"+tex+".png")
		img.generate_mipmaps()
		mat.set_shader_parameter(tex,ImageTexture.create_from_image(img))
	mat.set_shader_parameter("wet",0.)

func gruppe_erzeugen(key: String, daten: Array):
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = meshes[key]
	mm.instance_count = daten.size()
	for i in daten.size():
		var d = daten[i]
		mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,d[1]),d[0]))
		mm.set_instance_color(i,Color(LACKE[d[2]]).srgb_to_linear())
	node.multimesh = mm
	node.material_override = mat
	gruppe.add_child(node)

func foto(datei: String) -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	check(img.get_size()==root.size,"Auflösung")
	img.convert(Image.FORMAT_RGB8)
	check(img.save_png(ziel+"/"+datei+".png")==OK,datei)
	return img

func leeren():
	for c in gruppe.get_children(): c.free()

func galerie():
	root.size = Vector2i(1280,800)
	cam.fov = 27.
	var tafeln := [Image.create_empty(1920,1600,false,Image.FORMAT_RGB8),Image.create_empty(1920,1600,false,Image.FORMAT_RGB8)]
	for i in AUTOS.size():
		var typ = AUTOS[i]
		gruppe_erzeugen(typ+"_nah",[[Vector3.ZERO,0.,i]])
		var h = meta[typ].hoehe
		var l = meta[typ].laenge
		var fokus = Vector3.UP*h*.48
		var dist = maxf(l*1.68,h*3.1)
		for s in [-1,1]:
			var pos = fokus+Vector3(.748,.171,s*.69).normalized()*dist
			cam.look_at_from_position(pos,fokus)
			sonne.look_at(Vector3(-.72,-1.13,-s*.55))
			var ausschnitt: Image = await foto(typ+("_vorn" if s<0 else "_hinten"))
			ausschnitt.resize(640,400,Image.INTERPOLATE_LANCZOS)
			tafeln[0 if s<0 else 1].blit_rect(ausschnitt,Rect2i(0,0,640,400),Vector2i(i%3*640,i/3*400))
		leeren()
	check(tafeln[0].save_png(ziel+"/Galerie_vorn.png")==OK,"Galerie vorn")
	check(tafeln[1].save_png(ziel+"/Galerie_hinten.png")==OK,"Galerie hinten")

func start():
	basis = ProjectSettings.globalize_path("res://").simplify_path()
	if not FileAccess.file_exists(basis+"/assets/eifel/parkplatz.json"):
		basis = (basis+"/../../game").simplify_path()
	ziel = (basis+"/../geo/parkplatz/bilder").simplify_path()
	DirAccess.make_dir_recursive_absolute(ziel)
	pruefen()
	if fehler:
		quit(1)
		return
	material()
	licht()
	await galerie()
	await uebersicht(OBJEKTE,"nah",5,"Ausstattung")
	await uebersicht(OBJEKTE,"fern",5,"Ausstattung_fern")
	await uebersicht(AUTOS,"mittel",4,"Fahrzeuge_mittel")
	await uebersicht(AUTOS,"fern",4,"Fahrzeuge_fern")
	await parkplatz()
	quit(fehler)


func uebersicht(namen: Array, lod: String, spalten: int, datei: String):
	root.size = Vector2i(440,300)
	cam.fov = 34.
	sonne.look_at(Vector3(-.72,-1.13,.55))
	var bild := Image.create_empty(spalten*440,ceili(namen.size()/float(spalten))*300,false,Image.FORMAT_RGB8)
	for i in namen.size():
		var typ = namen[i]
		var key: String = typ+"_"+lod
		gruppe_erzeugen(key,[[Vector3.ZERO,0.,i%12]])
		var size: Vector3 = meshes[key].get_aabb().size
		var dist = maxf(size.y*2.37,maxf(size.x,size.z)*1.93)
		var fokus = Vector3.UP*size.y*.48
		var richtung := Vector3(.81,.248,-.62) if typ in AUTOS else Vector3(.45,.32,-1.)
		cam.look_at_from_position(fokus+richtung.normalized()*dist,fokus)
		for frame in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		bild.blit_rect(img,Rect2i(Vector2i.ZERO,root.size),Vector2i(i%spalten,i/spalten)*root.size)
		leeren()
	check(bild.save_png(ziel+"/"+datei+".png")==OK,datei)

func markierung(p: Vector3, groesse: Vector3):
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = groesse
	node.mesh = box
	node.position = p
	var farbe := StandardMaterial3D.new()
	farbe.albedo_color = Color("c9c7bc")
	node.material_override = farbe
	gruppe.add_child(node)

func parkplatz():
	root.size = Vector2i(1920,1080)
	cam.fov = 43.
	cam.position = Vector3(0,1.22,0)
	cam.look_at(Vector3(12.,1.26,-16.))
	sonne.look_at(Vector3(-.86,-1.28,-.35))
	var rng := RandomNumberGenerator.new()
	rng.seed = 19027
	var reihen := {}
	var anzahl := 0
	var min_dist := INF
	var max_dist := 0.
	for row in 8:
		for s in [-1,1]:
			for i in 5:
				var p := Vector3(s*(4.44+2.724*i)+rng.randf_range(-.084,.084),0.,-9.78-row*5.247+rng.randf_range(-.088,.088))
				var d := p.distance_to(cam.position)
				min_dist = minf(min_dist,d)
				max_dist = maxf(max_dist,d)
				check(d>=10. and d<=50.,"Fahrzeugabstand")
				var idx: int = [0,1,2,3,4,0,1,2,0,4,3,5][rng.randi_range(0,11)]
				if row==0: idx = ([2,1,0,3,2] if s<0 else [0,3,1,4,2])[i]
				if row==7 and i==1: idx = 6
				var lod := "_nah" if d<25. else ("_mittel" if d<44. else "_fern")
				var key: String = AUTOS[idx]+lod
				if not reihen.has(key): reihen[key] = []
				var winkel := rng.randf_range(-.051,.051)+(PI if rng.randf()>.44 else 0.)
				var lack: int = [0,1,2,3,3,4,6,6,7,10,12,13,14,15][rng.randi_range(0,13)]
				if row==0:
					lack = ([1,2,0,3,7] if s<0 else [0,6,1,4,13])[i]
					winkel = (.053 if i%2==0 else -.029)+(PI if i in [0,2,3] else 0.)
				reihen[key].append([p,winkel,lack])
				anzahl += 1
			for i in 6:
				markierung(Vector3(s*(3.078+2.724*i),.002,-9.78-row*5.247),Vector3(.082,.004,4.91))
	for key in reihen:
		gruppe_erzeugen(key,reihen[key])
	check(anzahl==80,"Parkplatz")
	print("Parkplatz %d Fahrzeuge, %.2f bis %.2f m"%[anzahl,min_dist,max_dist])
	var hecken := []
	for i in range(-9,10):
		hecken.append([Vector3(i*2.72,0.,-50.),0.,3])
	for s in [-1,1]:
		for i in 17:
			hecken.append([Vector3(s*18.,0.,-5.-i*2.72),PI/2.,3])
	gruppe_erzeugen("Hecke_nah",hecken)
	gruppe_erzeugen("Strassenlampe_nah",[[Vector3(-3.,0.,-17.5),PI*.5,3],[Vector3(3.,0.,-34.),-PI*.5,3],[Vector3(16.,0.,-6.),0.,3]])
	await foto("Parkplatz")
	mat.set_shader_parameter("wet",1.)
	cam.look_at(Vector3(-9.,1.19,-10.))
	await foto("Parkplatz_nass")
	leeren()

