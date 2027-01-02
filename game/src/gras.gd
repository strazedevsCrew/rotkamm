extends Node3D
# Real grass blades along both edges of the track. A few tiles wander with the
# camera, all of them share one set of clumps. build/gras.gd measured the ground.
const TILE=16.
const AHEAD=[3,7,11]
const BEHIND=2
# Clumps per tile close to the eye. Further away only the first of them are drawn, and wider.
const DENSITY=[5200,17000,38000]
const PART=[1.,.36,.14]
const REACH=[48.,100.,168.]
const WIDE=35.
var course
var weather
var tiles:Array=[]
var blades:=[MultiMesh.new(),MultiMesh.new(),MultiMesh.new()]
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
		at.append_array([t.origin.x,t.origin.y,t.origin.z,0.,course.rail(s,-1.),course.rail(s,1.),0.,0.])
		side.append_array([t.basis.x.x,t.basis.x.y,t.basis.x.z,course.half_width(s)])
	material.shader=preload("res://shaders/gras.gdshader")
	for p in [["centers",picture(2,rows,Image.FORMAT_RGBAF,at.to_byte_array())],["rights",picture(1,rows,Image.FORMAT_RGBAF,side.to_byte_array())],["ground",picture(cols,rows,Image.FORMAT_RGH,raw.slice(8))],["rows",rows],["cell",course.length_m/rows],["start_x",0. if course.ring else 1.72],["pattern",weather.tex("weather")]]:
		material.set_shader_parameter(p[0],p[1])
	if course.ring:
		material.set_shader_parameter("boden",load("res://assets/eifel/boden.webp"))
		material.set_shader_parameter("boden_anteil",.8)
		weather.wood_light([material])
	material.set_shader_parameter("scan_c",weather.load_scans()[0])
	var mesh=clump()
	for b in blades:
		b.transform_format=MultiMesh.TRANSFORM_3D
		b.use_custom_data=true
		b.mesh=mesh

static func picture(w:int,h:int,format:int,data:PackedByteArray)->ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(w,h,false,format,data))

# Nine bent blades and one stalk with a seed head or a flower, one metre high in model
# space. COLOR: shade of the blade, 1 for the stalk, 1 for its head.
func clump()->ArrayMesh:
	var rng=RandomNumberGenerator.new()
	rng.seed=5120
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n=0
	for i in 9:
		var a=TAU*(i+rng.randf()*.8)/9.
		var out=Vector3(cos(a),0.,sin(a))
		var flat=Vector3(-out.z,0.,out.x).rotated(Vector3.UP,rng.randf_range(-.9,.9))
		var root=out*rng.randf_range(.01,.14)
		var high=rng.randf_range(.45,1.)
		var bend=rng.randf_range(.04,.30)
		var width=rng.randf_range(.0032,.0068)
		st.set_color(Color(rng.randf(),0.,0.))
		for p in [[root-flat*width,0.],[root+flat*width,0.],[root+out*bend*.16-flat*width*.95,.42],[root+out*bend*.16+flat*width*.95,.42],[root+out*bend*.52-flat*width*.65,.77],[root+out*bend*.52+flat*width*.65,.77],[root+out*bend,1.]]:
			st.add_vertex(p[0]+Vector3.UP*p[1]*high)
		for k in [0,1,2,2,1,3,2,3,4,4,3,5,4,5,6]:st.add_index(n+k)
		n+=7
	# The stalk: a thin strip and a small crossed head.
	st.set_color(Color(.5,1.,0.))
	for p in [Vector3(-.0016,0.,0.),Vector3(.0016,0.,0.),Vector3(.0284,1.18,0.),Vector3(.0316,1.18,0.)]:st.add_vertex(p)
	for k in [0,1,2,2,1,3]:st.add_index(n+k)
	n+=4
	st.set_color(Color(.5,1.,1.))
	for turn in 2:
		var across=Vector3(.011,0.,0.).rotated(Vector3.UP,turn*PI*.5)
		for p in [Vector3(.03,1.14,0.),Vector3(.03,1.22,0.)-across,Vector3(.03,1.22,0.)+across,Vector3(.035,1.37,0.)]:st.add_vertex(p)
		for k in [0,1,2,2,1,3]:st.add_index(n+k)
		n+=4
	st.generate_normals()
	return st.commit()

func rebuild():
	level=weather.quality
	for t in tiles:t.queue_free()
	tiles.clear()
	var rng=RandomNumberGenerator.new()
	rng.seed=811
	var total=DENSITY[level]
	var data=PackedFloat32Array()
	data.resize(total*16)
	for i in total:
		for k in [0,5,10]:data[i*16+k]=1.
		# Three times as dense along the road as at the far end of the strip.
		var x=rng.randf()*WIDE
		while rng.randf()>lerpf(1.,.26,smoothstep(1.,16.,x)):x=rng.randf()*WIDE
		var u=clampf((sqrt(2.6*2.6+4.*33.*x)-2.6)/66.,.002,.999)
		data[i*16+12]=rng.randf()*TILE
		data[i*16+13]=u if i%2 else -u
		data[i*16+14]=rng.randf()
		data[i*16+15]=rng.randf_range(.7,1.3)
	for k in 3:
		var some=int(total*PART[k])
		blades[k].instance_count=0
		blades[k].instance_count=some
		blades[k].buffer=data.slice(0,some*16)
	material.set_shader_parameter("reach",REACH[level])
	material.set_shader_parameter("total",float(total))
	for i in BEHIND+AHEAD[level]+1:
		var node=MultiMeshInstance3D.new()
		node.multimesh=blades[0]
		node.material_override=material
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		node.layers=8
		node.set_meta("tile",-9999999)
		add_child(node)
		tiles.append(node)

# Call once per picture with any known track position near the camera.
func look(camera:Camera3D,s:float,delta:float):
	if blades[0].mesh==null:return
	if level!=weather.quality:rebuild()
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
		# The shader has thinned a tile out by the time it changes its set.
		var off=maxf(0.,absf((index+.5)*TILE-s)-TILE*.5)
		node.multimesh=blades[0 if off<REACH[level]*.20 else (1 if off<REACH[level]*.48 else 2)]
		if node.get_meta("tile")==index:continue
		node.set_meta("tile",index)
		node.set_instance_shader_parameter("start",fposmod(index*TILE,course.length_m))
		var box=AABB(course.pos(index*TILE),Vector3.ZERO)
		for k in 5:
			for x in [-40.,40.]:box=box.expand(course.pos(index*TILE+k*TILE*.25,x))
		node.custom_aabb=box.grow(4.)
