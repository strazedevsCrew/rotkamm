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
var local_lod:Array=[]
var used_quality:=-1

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
	surfaces=[weather.landscape,weather.asphalt,steel,net,house]
	stream("terrain")
	stream("buildings")

func build_asphalt():
	stream("surface")

func silhouette(index:int):
	var material=ShaderMaterial.new()
	material.shader=preload("res://shaders/forst.gdshader")
	material.set_shader_parameter("crown",weather.tex(["ring_tanne","ring_baum"][index]))
	var m=ArrayMesh.new()
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	var pts=PackedVector3Array()
	var tex=PackedVector2Array()
	var indices=PackedInt32Array()
	var normals=PackedVector3Array()
	var width=[3.78,5.75][index]
	var u=width/(16.5*.875)
	for i in 3:
		var r=Vector3.RIGHT.rotated(Vector3.UP,PI*i/3.)*width
		var k=pts.size()
		for q in [-1.,1.]:
			pts.append(q*r-Vector3.UP*1.25)
			pts.append(q*r+Vector3.UP*15.25)
			normals.append(Vector3.UP)
			normals.append(Vector3.UP)
			tex.append(Vector2(.5+u*q,1.))
			tex.append(Vector2(.5+u*q,0.))
		indices.append_array(PackedInt32Array([k,k+1,k+2,k+2,k+1,k+3]))
	a[Mesh.ARRAY_VERTEX]=pts
	a[Mesh.ARRAY_TEX_UV]=tex
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_INDEX]=indices
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	m.surface_set_material(0,material)
	meshes["Wald"+str(index)]=m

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

func update_detail():
	if used_quality==weather.quality:return
	used_quality=weather.quality
	var cutoff=[62.,87.,126.][used_quality]
	for pair in local_lod:
		pair[0].visibility_range_end=cutoff+2.
		pair[1].visibility_range_begin=cutoff-2.

func tick(delta:float):
	clock+=delta
	update_detail()

func forest():
	silhouette(0)
	silhouette(1)
	var input=source("stands")
	var f=input[0]
	for j in input[1]:
		var kind=f.get_32()
		var zone=f.get_32()
		var data=unpack(f).to_float32_array()
		stand_count+=data.size()/(16 if kind<4 else 12)
		if kind<2:
			if zone==0:
				var high=tile(KINDS[kind],data,true,.0,89.,false)
				var low=tile("Wald"+str(kind),data,true,85.,1456.,false)
				high.layers=8
				low.layers=8
				local_lod.append([high,low])
				# Each sun cascade uses six alpha-tested crown triangles per tree.
				# Share the transforms with the distant mesh, but keep the shadow
				# visible through both detail levels. Layer 16 is mirror-only.
				var shade=MultiMeshInstance3D.new()
				shade.name="Waldschatten"+str(groups)
				shade.multimesh=low.multimesh
				shade.layers=8
				shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				shade.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
				shade.visibility_range_end=186.
				shade.visibility_range_end_margin=7.
				add_child(shade)
				# Secondary cameras use the same tree positions and pre-rendered
				# crowns. Avoid an additional full geometry pass in the mirrors.
				var secondary=MultiMeshInstance3D.new()
				secondary.name="Reflexion"+str(groups)
				secondary.multimesh=low.multimesh
				secondary.layers=16
				secondary.visibility_range_end=911.
				secondary.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(secondary)
			else:tile("Wald"+str(kind),data,true,.0,1498.,false)
		else:
			var details=tile(KINDS[kind],data,kind<4,0.,[0.,0.,126.,105.,339.,312.][kind],kind==3 or kind==4)
			if kind<4:details.layers=8
	f.close()
	update_detail()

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
	build_pit()
	build_boards()
	print("EIFEL | ",triangles," Dreiecke | ",stand_count," Instanzen | ",groups," Gruppen")
