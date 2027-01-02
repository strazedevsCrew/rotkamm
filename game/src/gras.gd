extends Node3D
# Real grass blades along both edges of the track. A few tiles wander with the
# camera, all of them share one set of clumps. build/gras.gd measured the ground.
const TILE=16.
const AHEAD=[0,5,7]
const BEHIND=2
const DENSITY=[0,4200,8600]
const REACH=[1.,62.,92.]
var course
var weather
var tiles:Array=[]
var blades:=MultiMesh.new()
var material:=ShaderMaterial.new()
var level:=-1
var clock:=0.

func setup(track,sky):
	name="Gras"
	course=track
	weather=sky
	var path="res://assets/gras%d.dat"%int(course.ring)
	if !FileAccess.file_exists(path):return
	var f=FileAccess.open(path,FileAccess.READ)
	var size=f.get_32()
	var raw=f.get_buffer(f.get_length()-4).decompress(size,FileAccess.COMPRESSION_ZSTD)
	var rows=raw.decode_u32(0)
	var cols=raw.decode_u32(4)*2
	var at=PackedFloat32Array()
	var side=PackedFloat32Array()
	for r in rows:
		var s=course.length_m*r/rows
		var t=course.frame(s)
		at.append_array([t.origin.x,t.origin.y,t.origin.z,0.])
		side.append_array([t.basis.x.x,t.basis.x.y,t.basis.x.z,course.half_width(s)])
	material.shader=preload("res://shaders/gras.gdshader")
	for p in [["centers",picture(1,rows,Image.FORMAT_RGBAF,at.to_byte_array())],["rights",picture(1,rows,Image.FORMAT_RGBAF,side.to_byte_array())],["ground",picture(cols,rows,Image.FORMAT_RGH,raw.slice(8))],["rows",rows],["cell",course.length_m/rows],["start_x",0. if course.ring else 1.72],["pattern",weather.tex("weather")],["meadow",load("res://assets/surface/wiese_c.jpg")]]:
		material.set_shader_parameter(p[0],p[1])
	if course.ring:
		material.set_shader_parameter("boden",load("res://assets/eifel/boden.webp"))
		material.set_shader_parameter("boden_anteil",.8)
	blades.transform_format=MultiMesh.TRANSFORM_3D
	blades.use_custom_data=true
	blades.mesh=clump()

static func picture(w:int,h:int,format:int,data:PackedByteArray)->ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(w,h,false,format,data))

# Eight bent blades with two joints each, one metre high in model space.
func clump()->ArrayMesh:
	var rng=RandomNumberGenerator.new()
	rng.seed=5120
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n=0
	for i in 8:
		var a=TAU*(i+rng.randf()*.8)/8.
		var out=Vector3(cos(a),0.,sin(a))
		var flat=Vector3(-out.z,0.,out.x).rotated(Vector3.UP,rng.randf_range(-.7,.7))
		var root=out*rng.randf_range(.015,.13)
		var high=rng.randf_range(.62,1.)
		var bend=rng.randf_range(.03,.14)
		var width=rng.randf_range(.005,.0105)
		for p in [[root-flat*width,0.],[root+flat*width,0.],[root+out*bend*.3-flat*width*.8,.55],[root+out*bend*.3+flat*width*.8,.55],[root+out*bend,1.]]:
			st.add_vertex(p[0]+Vector3.UP*p[1]*high)
		for k in [0,1,2,2,1,3,2,3,4]:st.add_index(n+k)
		n+=5
	st.generate_normals()
	return st.commit()

func rebuild():
	level=weather.quality
	for t in tiles:t.queue_free()
	tiles.clear()
	visible=level>0
	if level==0:return
	var rng=RandomNumberGenerator.new()
	rng.seed=811
	blades.instance_count=0
	blades.instance_count=DENSITY[level]
	for i in blades.instance_count:
		blades.set_instance_transform(i,Transform3D.IDENTITY)
		# Most clumps stand close to the road, where the eye passes them.
		var u=pow(rng.randf(),1.25)
		u=clampf(u,.002,.999)
		blades.set_instance_custom_data(i,Color(rng.randf()*TILE,u if i%2 else -u,rng.randf(),rng.randf_range(.7,1.3)))
	material.set_shader_parameter("reach",REACH[level])
	for i in BEHIND+AHEAD[level]+1:
		var node=MultiMeshInstance3D.new()
		node.multimesh=blades
		node.material_override=material
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		node.layers=8
		node.set_meta("tile",-9999999)
		add_child(node)
		tiles.append(node)

# Call once per picture with any known track position near the camera.
func look(camera:Camera3D,s:float,delta:float):
	if blades.mesh==null:return
	if level!=weather.quality:rebuild()
	if level==0:return
	var eye=camera.global_position
	var here=course.frame(s)
	for i in 3:
		s+=(eye-here.origin).dot(-here.basis.z)
		here=course.frame(s)
	var back=camera.global_basis.z.dot(here.basis.z)<0.
	clock+=delta
	material.set_shader_parameter("eye",eye)
	material.set_shader_parameter("wind_time",clock)
	material.set_shader_parameter("wet",weather.wet)
	var first=floori(s/TILE)-(tiles.size()-1-BEHIND if back else BEHIND)
	for i in tiles.size():
		var index=first+posmod(i-first,tiles.size())
		var node=tiles[i]
		if node.get_meta("tile")==index:continue
		node.set_meta("tile",index)
		node.set_instance_shader_parameter("start",fposmod(index*TILE,course.length_m))
		var box=AABB(course.pos(index*TILE),Vector3.ZERO)
		for k in 5:
			for x in [-22.,22.]:box=box.expand(course.pos(index*TILE+k*TILE*.25,x))
		node.custom_aabb=box.grow(4.)
