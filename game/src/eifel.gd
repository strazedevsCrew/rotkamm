extends "res://src/world.gd"

# Geometry and transforms come directly from the offline survey build.
# No map service, network or filesystem outside the PCK is needed at runtime.
const PATH="res://assets/eifel/"
const LABELS=["Gelände","Asphalt","Leitplanke","Fangzaun","Ortskern"]
const KINDS=["FichteDetail","BucheDetail","Bueschel","BucheDetail","Profil","Draht"]
var surfaces:Array=[]
var plate_material
var stand_count:=0
var triangles:=0
var groups:=0

func source(file:String):
	var f=FileAccess.open(PATH+file+".dat",FileAccess.READ)
	var size=f.get_32()
	var version=f.get_32()
	assert(version==1 and size>0)
	return [f,size]

func unpack(f:FileAccess)->PackedByteArray:
	var raw=f.get_32()
	var compressed=f.get_32()
	return f.get_buffer(compressed).decompress(raw,FileAccess.COMPRESSION_ZSTD)

func vector_array(f:FileAccess,kind:int,stride:int):
	# A packed Variant header permits a single bulk decode even on Godot
	# builds without a byte-array to vector-array conversion method.
	var bytes=unpack(f)
	var header=PackedByteArray()
	header.resize(8)
	header.encode_u32(0,kind)
	header.encode_u32(4,bytes.size()/stride)
	header.append_array(bytes)
	return bytes_to_var(header)

func stream(file:String):
	var input=source(file)
	var f=input[0]
	for section in input[1]:
		var kind=f.get_32()
		var flags=f.get_32()
		var a=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=vector_array(f,TYPE_PACKED_VECTOR3_ARRAY,12)
		a[Mesh.ARRAY_NORMAL]=vector_array(f,TYPE_PACKED_VECTOR3_ARRAY,12)
		a[Mesh.ARRAY_INDEX]=unpack(f).to_int32_array()
		if flags&1:a[Mesh.ARRAY_TEX_UV]=vector_array(f,TYPE_PACKED_VECTOR2_ARRAY,8)
		if flags&2:a[Mesh.ARRAY_TEX_UV2]=vector_array(f,TYPE_PACKED_VECTOR2_ARRAY,8)
		if flags&4:a[Mesh.ARRAY_TANGENT]=unpack(f).to_float32_array()
		if flags&8:a[Mesh.ARRAY_COLOR]=vector_array(f,TYPE_PACKED_COLOR_ARRAY,16)
		triangles+=a[Mesh.ARRAY_INDEX].size()/3
		var m=ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		var node=obj(LABELS[kind]+str(section),m,Transform3D.IDENTITY,surfaces[kind],kind in [0,1,4],kind in [2,4])
		node.visibility_range_end=[3590.,1260.,766.,319.,1910.][kind]
		node.visibility_range_end_margin=23.
	f.close()

func build_terrain():
	var steel=ShaderMaterial.new()
	steel.shader=preload("res://shaders/planke.gdshader")
	steel.set_shader_parameter("dirt",weather.tex("weather"))
	var net=ShaderMaterial.new()
	net.shader=preload("res://shaders/fangnetz.gdshader")
	var house=ShaderMaterial.new()
	house.shader=preload("res://shaders/fassaden.gdshader")
	house.set_shader_parameter("variation",weather.tex("weather"))
	for m in [weather.landscape,weather.asphalt]:
		m.set_shader_parameter("boden",load("res://assets/eifel/boden.webp"))
		m.set_shader_parameter("boden_anteil",.8)
	weather.landscape.set_shader_parameter("boden_art",load("res://assets/eifel/boden_art.webp"))
	surfaces=[weather.landscape,weather.asphalt,steel,net,house]
	stream("terrain")
	stream("buildings")

func build_asphalt():
	stream("surface")

func tile(key:String,data:PackedFloat32Array,colored:bool,near:float,far:float,shadow:bool):
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=colored
	mm.mesh=meshes[key]
	mm.instance_count=data.size()/(16 if colored else 12)
	mm.buffer=data
	var node=MultiMeshInstance3D.new()
	node.name=key+str(groups)
	node.multimesh=mm
	node.visibility_range_begin=near
	node.visibility_range_end=far
	node.visibility_range_end_margin=1.5 if far<360. else 27.
	node.lod_bias=1.7 if near==.0 else 1.
	if !shadow:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	groups+=1
	return node

func tick(delta:float):
	clock+=delta
	for m in wood_mats:
		m.set_shader_parameter("wind_time",clock)
		m.set_shader_parameter("wet",weather.rain)
	park_mat.set_shader_parameter("wet",weather.rain)
	update_wood()

# ---- Wood ---------------------------------------------------------------
# Every tree of the survey stands in wald.dat. Far trees are cards in fixed chunks. Around
# the camera the 32 m cells are joined into one MultiMesh per species and level, so a whole
# forest needs about forty draw calls. The shaders blend the levels tree by tree.
const WOOD=["Fichte0","Fichte1","Fichte2","Kiefer0","Buche0","Buche1","Buche2","Eiche0","Strauch0","Strauch1"]
const REACH=[[38.,125.,80.],[55.,175.,125.],[80.,240.,170.]]
var wood_mats:=[]
var wood_cells:={}
var wood_sets:=[]
var wood_at:=Vector2i(99999,0)
var wood_queue:=[]
var wood_level:=-1
var wood_near
var wood_mid
var wood_far

func wood_material(file:String,textures:Array,from:float,to:float):
	var m=ShaderMaterial.new()
	m.shader=load("res://shaders/"+file+".gdshader")
	for t in textures:m.set_shader_parameter(t,load("res://assets/surface/wald_"+t+".png"))
	m.set_shader_parameter("weich_von",from)
	m.set_shader_parameter("weich_bis",to)
	wood_mats.append(m)
	return m

func forest():
	var source_scene=load("res://assets/models/wald.glb").instantiate()
	var model:={}
	for o in source_scene.find_children("*","MeshInstance3D",true,false):model[str(o.name)]=o.mesh
	source_scene.free()
	wood_near=wood_material("wald",["zweig_c","zweig_n"],0.,0.)
	wood_mid=wood_material("wald",["zweig_c","zweig_n"],0.,0.)
	wood_far=wood_material("wald_fern",["fern_c","fern_n"],0.,0.)
	var mirror=wood_material("wald_fern",["fern_c","fern_n"],0.,0.)
	var shade=wood_material("wald_schatten",["fern_c"],0.,0.)
	var card=QuadMesh.new()
	card.size=Vector2.ONE
	for level in 3:
		for k in WOOD.size():
			var node=MultiMeshInstance3D.new()
			node.name=["Waldnah","Waldmittel","Waldschatten"][level]+str(k)
			node.multimesh=MultiMesh.new()
			node.multimesh.transform_format=MultiMesh.TRANSFORM_3D
			node.multimesh.use_colors=true
			node.multimesh.mesh=model[WOOD[k]+["_nah","_mittel","_schatten"][level]]
			node.material_override=[wood_near,wood_mid,shade][level]
			node.layers=8
			node.lod_bias=1000.
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if level==2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if level==2:node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			add_child(node)
			wood_sets.append(node)
	var input=source("wald")
	var f=input[0]
	for j in input[1]:
		var kind=f.get_32()
		var variant=f.get_32()
		var cell=Vector2i(unsigned(f.get_32()),unsigned(f.get_32()))
		var data=unpack(f).to_float32_array()
		if kind==1:
			if !wood_cells.has(cell):wood_cells[cell]=[]
			wood_cells[cell].append([variant,data])
			continue
		stand_count+=data.size()/20
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.use_custom_data=true
		mm.mesh=card
		mm.instance_count=data.size()/20
		mm.buffer=data
		for copy in 2:
			var node=MultiMeshInstance3D.new()
			node.name=["Wald","Reflexion"][copy]+str(groups)
			node.multimesh=mm
			node.material_override=[wood_far,mirror][copy]
			node.custom_aabb=wood_box(data)
			node.layers=[8,16][copy]
			node.visibility_range_end=[1750.,900.][copy]
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
		groups+=1
	f.close()
	# Grass clumps, rail posts and fence posts.
	input=source("stands")
	f=input[0]
	for j in input[1]:
		var kind=f.get_32()
		f.get_32()
		var data=unpack(f).to_float32_array()
		stand_count+=data.size()/(16 if kind<4 else 12)
		var details=tile(KINDS[kind],data,kind<4,0.,[0.,0.,126.,105.,339.,312.][kind],kind==4)
		if kind<4:details.layers=8
	f.close()

# ---- Parked vehicles, masts, fences, hedges, road furniture -------------
# Places from the survey photo and OpenStreetMap, models from parkplatz.glb.
const SIGHT={"Gittermast":2600.,"Holzmast":1100.,"Strassenlampe":520.,"Hecke":430.,"Maschendraht":165.,"Leitplanke_Strasse":330.,"Leitpfosten":190.,"Lastwagen":1100.,"Wohnmobil":1000.,"Wohnwagen":900.,"Transporter":900.}
const CARS=["Kompakt","Kombi","Limousine","SUV","Kleinwagen","Sportwagen","Transporter","Wohnmobil","Wohnwagen","Anhaenger","Lastwagen","Motorrad"]
var park_mat

func furnish():
	park_mat=ShaderMaterial.new()
	park_mat.shader=load("res://shaders/parkauto.gdshader")
	park_mat.set_shader_parameter("zweig_c",load("res://assets/surface/wald_zweig_c.png"))
	park_mat.set_shader_parameter("zweig_n",load("res://assets/surface/wald_zweig_n.png"))
	var names=JSON.parse_string(FileAccess.get_file_as_string("res://assets/eifel/parkplatz.json")).keys()
	var source_scene=load("res://assets/models/parkplatz.glb").instantiate()
	var model:={}
	for o in source_scene.find_children("*","MeshInstance3D",true,false):model[str(o.name)]=o.mesh
	source_scene.free()
	var input=source("umgebung")
	var f=input[0]
	for j in input[1]:
		var code=f.get_32()
		var title=names[f.get_32()]
		f.get_32()
		f.get_32()
		if code==1:
			wires(vector_array(f,TYPE_PACKED_VECTOR3_ARRAY,12))
			continue
		var data=unpack(f).to_float32_array()
		stand_count+=data.size()/16
		var far=SIGHT.get(title,700. if title in CARS else 260.)
		# level name, from, to, shadow
		var steps=[["_nah",0.,80.,true],["_mittel",80.,210.,true],["_fern",210.,far,false]]
		if !model.has(title+"_mittel"):
			var near=minf(95.,far*.5)
			steps=[["_nah",0.,near,!title in ["Leitpfosten","Maschendraht"]],["_fern",near,far,title=="Hecke"]]
		for step in steps:
			var mm=MultiMesh.new()
			mm.transform_format=MultiMesh.TRANSFORM_3D
			mm.use_colors=true
			mm.mesh=model[title+step[0]]
			mm.instance_count=data.size()/16
			mm.buffer=data
			var node=MultiMeshInstance3D.new()
			node.name="Umgebung_"+title+step[0]+str(j)
			node.multimesh=mm
			node.material_override=park_mat
			node.visibility_range_begin=step[1]
			node.visibility_range_end=step[2]
			node.lod_bias=1000.
			node.layers=1 if step[0]=="_fern" else 8
			if !step[3]:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
		groups+=1
	f.close()

func wires(points:PackedVector3Array):
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=points
	var m=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,a)
	var black=StandardMaterial3D.new()
	black.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color=Color(.045,.05,.055)
	var node=obj("Stromleitungen",m,Transform3D.IDENTITY,black,false,false)
	node.layers=8

func unsigned(v:int)->int:
	return v-4294967296 if v>2147483647 else v

func wood_box(data:PackedFloat32Array)->AABB:
	var low=INF
	var high=-INF
	for i in range(7,data.size(),20):
		low=minf(low,data[i])
		high=maxf(high,data[i])
	var x=(floorf(data[3]/256.))*256.
	var z=(floorf(data[11]/256.))*256.
	return AABB(Vector3(x-9.,low-2.,z-9.),Vector3(274.,high-low+46.,274.))

func update_wood(at_once:=false):
	if wood_sets.is_empty():return
	if wood_level!=weather.quality:
		wood_level=weather.quality
		var r=REACH[wood_level]
		var a=r[0]*.16
		var b=r[1]*.09
		for pair in [[wood_near,r[0]-a,r[0]+a],[wood_mid,0.,0.],[wood_far,r[1]+b,r[1]-b]]:
			pair[0].set_shader_parameter("weich_von",pair[1])
			pair[0].set_shader_parameter("weich_bis",pair[2])
		wood_mid.set_shader_parameter("innen",Vector2(r[0]-a,r[0]+a))
		wood_mid.set_shader_parameter("weich_von",r[1]-b)
		wood_mid.set_shader_parameter("weich_bis",r[1]+b)
		wood_at=Vector2i(99999,0)
	var camera=get_viewport().get_camera_3d()
	if !camera:return
	var p=camera.global_position
	var cell=Vector2i(floori(p.x/32.),floori(p.z/32.))
	if cell!=wood_at:
		# A jump (start, replay, other camera) is filled at once, driving is spread over frames.
		if (cell-wood_at).length()>3.:at_once=true
		wood_at=cell
		wood_queue=[0,1,2]
	while !wood_queue.is_empty():
		fill_wood(wood_queue.pop_front(),cell)
		if !at_once:break

func fill_wood(level:int,at:Vector2i):
	# Half a cell of reserve on both sides: the set stays valid until the next cell.
	var radius=REACH[wood_level][level]*[1.16,1.09,1.][level]
	var n=ceili(radius/32.)+1
	var parts=[]
	for k in WOOD.size():parts.append(PackedFloat32Array())
	for i in range(-n,n+1):
		for j in range(-n,n+1):
			if Vector2(maxi(absi(i)-1,0),maxi(absi(j)-1,0)).length()*32.>radius:continue
			for entry in wood_cells.get(at+Vector2i(i,j),[]):parts[entry[0]].append_array(entry[1])
	for k in WOOD.size():
		var node=wood_sets[level*WOOD.size()+k]
		var mm=node.multimesh
		var count=parts[k].size()/16
		node.visible=count>0
		if !count:continue
		mm.instance_count=count
		mm.buffer=parts[k]
		node.custom_aabb=AABB(Vector3((at.x-n)*32.-12.,-400.,(at.y-n)*32.-12.),Vector3((2*n+1)*32.+24.,1200.,(2*n+1)*32.+24.))

func plate(index:int,s:float,side:float,distance:bool):
	var width=1.26 if distance else 2.76
	var h=1.335 if distance else 1.82
	var x=side*(course.rail(s,side)+width*.52+.39)
	var angle=-side*.3
	place("Bock" if distance else "Signal",s,x,.0,angle)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var w=width*.5
	var dh=width*.125
	var start=Vector2((index%4)*.25,floori(index/4.)*.0625)
	var size=Vector2(.25,.0625)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-w,-dh,0.),Vector3(-w,dh,0.),Vector3(w,dh,0.),Vector3(w,-dh,0.)])
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,2,3,0])
	arrays[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK,Vector3.BACK])
	arrays[Mesh.ARRAY_TEX_UV]=PackedVector2Array([start+Vector2(0.,size.y),start,start+Vector2(size.x,0.),start+size])
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var tf=course.frame(s,x,h)
	tf.basis=tf.basis.rotated(tf.basis.y,angle)
	tf.origin+=tf.basis.z*.121
	var node=obj("Streckenschild"+str(index),mesh,tf,plate_material,false,false)
	node.visibility_range_end=338.

func build_boards():
	plate_material=StandardMaterial3D.new()
	plate_material.albedo_texture=weather.tex("ring_tafeln")
	plate_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	plate_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	plate_material.roughness=.51
	var count=course.starts.size()
	for i in range(1,count-1):
		var s=course.starts[i]
		var side=1. if course.bend(s+48.)<.0 else -1.
		plate(i,s,side,false)
	for i in range(1,21):plate(count+i-1,i*1000.,1.,true)

func build_pit():
	for s in [0.,18120.]:
		place("RingTor",s,.0)
		var sign_name="ring_start" if s==.0 else "ring_gate"
		board(sign_name,course.frame(s,.0,6.732).translated_local(Vector3(.0,.0,.745)),19.85,1.965)
		board(sign_name,course.frame(s,.0,6.732).translated_local(Vector3(.0,.0,-.745)),19.85,1.965,PI)
	for s in [4062.,19851.]:
		place("Talbruecke",s,.0)
		board("ring_green" if s==4062. else "ring_gate",course.frame(s,.0,5.91).translated_local(Vector3(.0,.0,4.562)),14.7,1.418)
	start_lights()
	for j in range(-2,10):
		place("Tribune",j*10.,-11.84,-.23)
		if j%2==0:place("Fahne",j*10.,10.4)
	for k in [34.,86.,439.,972.,1649.,2120.,2950.,3548.,4101.,4786.,5225.,5826.,6511.,7164.,7611.,8114.,8775.,9401.,10249.,11389.,12208.,13002.,13501.,14179.,14952.,15591.,16358.,17169.,17991.,18847.,19661.,20127.,20587.]:
		var side=-1. if course.bend(k)<0. else 1.
		var x=side*(course.rail(k,side)+2.53)
		place("Rettung",k,x,.04,-side*.27)

func assemble():
	load_modules("eifel")
	forest()
	furnish()
	build_pit()
	build_boards()
	print("EIFEL | ",triangles," Dreiecke | ",stand_count," Instanzen | ",groups," Gruppen")
