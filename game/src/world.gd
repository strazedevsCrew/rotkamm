extends Node3D
var course
var paddock
var grass
var weather
var meshes:Dictionary={}
var batches:Dictionary={}
var starts:Array=[]
var gondolas:Array=[]
var balloons:Array=[]
var static_materials:Dictionary={}
var signs:Dictionary={}
var banner_data:Dictionary={}
var probe:ReflectionProbe
var rng:=RandomNumberGenerator.new()
var clock:=0.0
const OBJECTS=["Fichte","Larch","SteinA","SteinB"]
const CORNERS=[[421,1],[851,1],[1160,-1],[1440,1],[1705,-1],[2275,1],[2545,-1],[2822,1]]
const T_SIGN=Vector3(0,0,1)

const VILLAGE=[Vector3(335.0,27.5,150.0),Vector3(-52.5,38.8,342.5),Vector3(332.5,55.1,477.5),Vector3(15.0,41.5,-375.0),Vector3(190.0,45.8,-580.0),Vector3(620.0,31.1,-182.5),Vector3(495.0,22.3,-25.0),Vector3(517.5,19.6,-162.5),Vector3(567.5,25.8,-95.0),Vector3(190.0,33.3,-465.0),Vector3(205.0,23.7,315.0),Vector3(560.0,32.2,-57.5),Vector3(425.0,20.8,-75.0),Vector3(502.5,23.6,55.0),Vector3(427.5,15.1,-597.5),Vector3(182.5,40.0,-555.0),Vector3(270.0,41.0,-592.5),Vector3(495.0,22.1,-152.5),Vector3(642.5,31.0,-157.5),Vector3(445.0,25.6,-132.5),Vector3(352.5,27.9,175.0),Vector3(505.0,22.2,-137.5),Vector3(505.0,29.2,87.5),Vector3(207.5,43.5,-575.0),Vector3(257.5,37.9,-512.5),Vector3(437.5,20.5,-560.0),Vector3(265.0,37.0,-547.5),Vector3(302.5,22.2,187.5),Vector3(307.5,52.0,460.0)]
const A=Vector3(114,73.2,-186)
const B=Vector3(-115,47.4,-448)
func cable(t:float,sign_:float)->Vector3:
	var h=32.78-.0-19.*4.*t*(1.-t)
	return A.lerp(B,t)+Vector3.UP*h+Vector3.UP.cross(B-A).normalized()*sign_*4.8
func build_valley():
	for p in VILLAGE:
		var tf=Transform3D(Basis(Vector3.UP,rng.randf_range(-.37,.37)),p-Vector3.UP*.43)
		add_item("Chalet",tf)
		box("Fundament",tf.translated(Vector3.DOWN*.94),Vector3(9.14,2.4,7.23),mat("8e8883",.839))
	var b=Basis.looking_at((B-A)*Vector3(1.,0.,1.),Vector3.UP).rotated(Vector3.UP,PI*.5)
	for p in [A,B]:
		add_item("Mast",Transform3D(b,p))
	for side in [-1,1]:
		for i in range(24):
			var p0=cable(i/24.,side)
			var p1=cable((i+1)/24.,side)
			var tf=Transform3D(Basis.looking_at(p1-p0),p0.lerp(p1,.5))
			box("Tragseil",tf,Vector3(.112,.112,p1.distance_to(p0)+.07),mat("343333",.6),false,false)
		for i in 5:
			var tf=Transform3D(b,cable(.5,side)-Vector3.UP*5.08)
			var cabin=obj("Gondel",meshes["Seilbahn"],tf,null,false)
			gondolas.append([cabin,side,i*.2+.047])
	for p in [Vector3(-197.,101.,-327.),Vector3(-402.,82.,-425.),Vector3(434.,157.,-14.),Vector3(124.,123.,420.)]:
		var balloon=obj("Heissluftballon",meshes["Ballon"],Transform3D(Basis.IDENTITY,p),null,false,false)
		balloons.append([balloon,p])

func build_boards():
	for s in [215.,643.,1495.,1934.,2021.,2312.,2912.]:
		var side=signf(course.bend(s))
		if is_zero_approx(side):side=1.
		for j in 3:
			place("Kegel",s+j*2.7,side*7.77)

func environment_probe():
	probe=ReflectionProbe.new()
	probe.name="Eifel" if course.ring else "Seeufer"
	probe.position=course.pos(course.show_at,0.,2.8)
	probe.size=Vector3(174.,62.,252.)
	probe.max_distance=1875.
	probe.blend_distance=28.
	probe.intensity=1.02
	probe.enable_shadows=false
	probe.cull_mask=17
	probe.reflection_mask=2
	probe.update_mode=ReflectionProbe.UPDATE_ONCE
	add_child(probe)

func tick(delta:float):
	clock+=delta
	for item in gondolas:
		var t=fposmod(item[2]+clock*.017*item[1],1.)
		item[0].position=cable(t,item[1])-Vector3.UP*5.08
	for item in balloons:
		item[0].position.y=item[1].y+sin(clock*.16+item[1].x)*2.71
		item[0].rotate_y(delta*.026)
	wood_weather()
	update_wood()

func place(kind:String,s:float,x:float,h:float=0.,yaw:float=0.,size:float=1.):
	var tf=course.frame(s,x,h)
	tf.basis=tf.basis.rotated(tf.basis.y,yaw).scaled(Vector3.ONE*size)
	add_item(kind,tf)

func build_safety():
	var zinc=ShaderMaterial.new()
	zinc.shader=preload("res://shaders/planke.gdshader")
	zinc.set_shader_parameter("dirt",weather.tex("weather"))
	zinc.set_shader_parameter("valley",true)
	var edge=mat("5f686d",.58,.4)
	var black=mat("202833",.6,.1)
	var cream=mat("c9c4b6",.72,.0)
	var yellow=mat("b9cc35",.55,.0,.02)
	for sig in [-1,1]:
		var num=21
		for i in num:
			var start=98.+(course.length_m-246.)*i/num
			var stop=98.+(course.length_m-246.)*(i+1)/num
			if sig>0:stop=minf(stop,course.length_m-178.)
			var profile=[]
			for p in [[8.38,.208],[8.238,.247],[8.212,.301],[8.372,.397],[8.381,.425],[8.204,.53],[8.201,.609],[8.38,.679],[8.4,.705],[8.219,.779],[8.219,.833],[8.407,.88]]:
				profile.append([p[0]*sig,p[1]])
			if sig<0:profile.reverse()
			ribbon("Schutzplanke",start,stop,profile,zinc,2.4)
			var rail=[[8.43*sig,.243],[8.43*sig,.84]]
			if sig<0:rail.reverse()
			ribbon("Handlauf",start,stop,rail,edge,2.75)
		for s in range(98,int(course.length_m-147.),4):
			if sig>0 and s>course.length_m-178.:continue
			place("Pfosten",s,8.52*sig)
			if (s-98)%24==0:place("Leitpfahl",s,8.747*sig)
		if sig>0:
			for section in [[-126.,-47.],[-9.,98.]]:
				for q in [[8.07,.0,1.15,black],[8.062,.69,.79,yellow],[8.16,1.15,1.21,cream]]:
					ribbon("Boxenmauer",section[0],section[1],[[q[0],q[1]],[q[0],q[2]]],q[3],2.08)
				ribbon("Abdeckung",section[0],section[1],[[7.99,1.155],[8.65,1.159]],edge,2.28)
				for s in range(int(section[0])+2,int(section[1]),4):place("Pfosten",s,8.53)
			continue
		for i in range(-148,98,1):
			if i%4==0:place("Pfosten",i,8.53*sig)
		for q in [[8.07,.0,1.15,black],[8.062,.69,.79,yellow],[8.16,1.15,1.21,cream]]:
			var prof=[[sig*q[0],q[1]],[sig*q[0],q[2]]]
			if sig<0:prof.reverse()
			ribbon("Boxenmauer",-148.,98.,prof,q[3],2.08)
		ribbon("Abdeckung",-148.,98.,[[7.99*sig,1.155],[8.65*sig,1.159]],edge,2.28)
		for s in range(-146,96,10):
			place("Fahne",s,9.12*sig,0.,sig*.54)
		for s in range(-142,100,31):
			place("Lampe",s,9.26*sig,0.,PI if sig<0 else .0)
		for s in range(-125,81,32):
			board("flag" if (s+125)%64==0 else "sponsor",course.frame(s,8.025*sig,.557),7.3,.864,-sig*PI*.5)
	for k in CORNERS:
		var s=float(k[0])
		var sig=float(k[1])
		for j in range(8):
			var t=s-31.+j*11.
			board("right" if sig>0 else "left",course.frame(t,-sig*8.985,1.79),1.68,1.68,sig*.49)
			box("Wegweiser",course.frame(t,-sig*9.221,.699),Vector3(.099,1.841,.101),edge)
		for d in [100,50]:
			var t=s-d-22.
			board(str(d),course.frame(t,-sig*8.668,1.87),1.54,1.54,sig*.13)
			box("Bremspunkt",course.frame(t,-sig*8.808,.811),Vector3(.116,1.871,.141),edge)
		for j in range(7):
			place("Fahne",s-42.+j*13.9,-sig*10.48,-.21,sig*.43,.87)
	for idx in [169.,514.,697.,965.,1380.,1552.,1940.,2189.,2477.,2717.,2922.]:
		var sig=1 if int(idx)%2==1 else -1
		for k in 5:
			var t=idx+k*9.1
			var what="title" if k%2==0 else "start"
			board(what,course.frame(t,8.93*sig,1.316),8.54,1.041,-sig*1.51)

func board(tex_name:String,tf:Transform3D,w:float,h:float,ang:float=0.):
	if !signs.has(tex_name):
		var m=StandardMaterial3D.new()
		m.albedo_texture=weather.tex(tex_name)
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.metallic=.138
		m.roughness=.55
		m.emission_enabled=true
		m.emission_texture=m.albedo_texture
		m.emission_energy_multiplier=.05
		m.albedo_color=Color(.72,.72,.72)
		signs[tex_name]=m
	var kind="Tafel_"+tex_name+"_"+str(w)
	if !meshes.has(kind):
		var quad=QuadMesh.new()
		quad.size=Vector2(w,h)
		quad.material=signs[tex_name]
		meshes[kind]=quad
	tf.basis=tf.basis.rotated(tf.basis.y,ang)
	add_item(kind,tf)

func build_pit():
	for i in range(1,8):
		place("Boxen",i*10.,18.)
		if i%2==0:
			board("start" if i%4==0 else "title",course.frame(i*10.,14.337,7.372),9.2,1.072,-PI*.5)
	for i in range(-12,4):place("Tribune",i*10.,-12.31)
	for i in range(5,86,7):place("Kegel",i,10.)
	for pos in [0.,738.,1372.,2145.,2964.]:
		place("Bruecke",pos,0.)
		var t="start" if pos==0. or pos==2145. else "title"
		board(t,course.frame(pos-.703,0.,6.724),16.6,1.934)
		board(t,course.frame(pos+.703,0.,6.724),16.6,1.934,PI)
	start_lights()

func start_lights():
	place("Ampel",0.,0.,5.124)
	for i in range(-2,3):
		var cyl=CylinderMesh.new()
		cyl.top_radius=.257
		cyl.bottom_radius=.257
		cyl.height=.074
		cyl.radial_segments=24
		var tf=course.frame(-.442,i*.734,5.124)
		tf.basis=tf.basis.rotated(tf.basis.x,PI*.5)
		var m=mat("ff2125",.24,.17,3.8).duplicate()
		starts.append(m)
		obj("Startlicht",cyl,tf,m,false,false)
	set_lights(0)

func set_lights(count:int):
	for i in starts.size():
		var lamp=starts[i]
		var active=i<count
		var c=Color("82ff48") if count>5 else Color("ff1c0c")
		lamp.albedo_color=c if active else Color("380e06")
		lamp.emission=c
		lamp.emission_enabled=active
		lamp.emission_energy_multiplier=6.9

func build_gallery():
	var concrete=mat("858782",.89)
	concrete.normal_enabled=true
	concrete.normal_texture=weather.tex("granite_n")
	concrete.normal_scale=.4
	var black=mat("232e35",.65)
	var stripe=mat("f89938",.23,.1,1.54)
	var light=mat("ffdeb0",.12,.03,3.22)
	var a=1192.
	var b=1357.
	ribbon("Galerie",a,b,[[-9.87,-.41],[-9.856,6.818],[9.78,6.818],[9.7,7.42],[-10.774,7.45],[-10.946,-.61]],concrete,1.61)
	ribbon("Sockel",a,b,[[-9.81,.036],[-9.81,1.432]],black)
	ribbon("Signalband",a,b,[[-9.784,1.32],[-9.784,1.594]],stripe)
	for x in [-5.711,5.711]:
		ribbon("Lichtleiste",a,b,[[x+.091,6.62],[x-.091,6.62]],light,1.42,false,false)
	for i in range(0,21):
		var s=lerpf(a,b,float(i)/20.)
		place("Pfeiler",s,9.13)
		box("Deckenträger",course.frame(s,0.,6.724),Vector3(19.46,.42,.851),black)
		if i%3==0:
			var lamp=OmniLight3D.new()
			lamp.light_color=Color("ffb472")
			lamp.light_energy=2.48
			lamp.omni_range=17.
			lamp.omni_attenuation=1.21
			lamp.distance_fade_enabled=true
			lamp.distance_fade_begin=113.
			lamp.distance_fade_length=35.
			lamp.position=course.pos(s,-2.62,5.48)
			add_child(lamp)
	for s in [a,b]:
		box("Portal",course.frame(s,0.,6.98),Vector3(20.711,1.475,1.117),concrete)
		board("sponsor",course.frame(s-.678,0.,6.884),12.,1.36)

func init(info,weather_controller):
	course=info
	weather=weather_controller
	rng.seed=74326
	build_terrain()
	build_asphalt()
	load_modules("module")
	if !course.ring:rocks()
	assemble()
	paddock=preload("res://src/paddock.gd").new()
	add_child(paddock)
	paddock.setup(self)
	flush_batch()
	grass=preload("res://src/gras.gd").new()
	add_child(grass)
	grass.setup(course,weather)
	environment_probe()
	print(course.title,"  ",course.length_m," m | ",get_child_count()," render groups")

func load_modules(file:String):
	var library=load("res://assets/models/"+file+".glb").instantiate()
	for obj in library.get_children():
		if obj is MeshInstance3D:
			var key=str(obj.name)
			meshes[key]=obj.mesh
			for i in obj.mesh.get_surface_count():
				var m=obj.mesh.surface_get_material(i)
				if key in ["Fichte","FichteFern","Larch","LarchFern","Bueschel","SteinA","SteinB"] or key.ends_with("Detail"):
					m.vertex_color_use_as_albedo=true
				if m.resource_name.ends_with("Nadeln"):
					m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					m.alpha_scissor_threshold=.4
					m.cull_mode=BaseMaterial3D.CULL_DISABLED
					m.backlight_enabled=true
					m.backlight=Color(.19,.21,.08)
					m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				if m.resource_name=="Fensterglas":
					m.roughness=.15
					m.metallic=.63
	library.free()

func assemble():
	forest()
	build_safety()
	build_pit()
	build_gallery()
	build_valley()
	build_boards()

func mat(col:String,rough:float=.62,metal:float=.0,light:float=.0)->StandardMaterial3D:
	var uid=col+str(rough)+str(metal)+str(light)
	if static_materials.has(uid):return static_materials[uid]
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(col)
	m.roughness=rough
	m.metallic=metal
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if light>0:
		m.emission_enabled=true
		m.emission=m.albedo_color
		m.emission_energy_multiplier=light
	static_materials[uid]=m
	return m

func obj(n:String,mesh:Mesh,tf:Transform3D,material=null,gi=true,shad=true)->MeshInstance3D:
	var m=MeshInstance3D.new()
	m.name=n
	m.mesh=mesh
	m.transform=tf
	if material:m.material_override=material
	if gi:m.gi_mode=GeometryInstance3D.GI_MODE_STATIC
	if !shad:m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func box(n:String,tf:Transform3D,size:Vector3,m,gi=true,shad=true):
	var cube=BoxMesh.new()
	cube.size=size
	return obj(n,cube,tf,m,gi,shad)

func build_terrain():
	var file=FileAccess.open("res://assets/terrain.dat",FileAccess.READ)
	var dim=file.get_32()
	var chunks=file.get_32()
	var idx=PackedInt32Array()
	for j in dim:
		for i in dim:
			var a=j*(dim+1)+i
			var b=a+dim+1
			idx.append_array(PackedInt32Array([a,b,a+1,a+1,b,b+1]))
	var blocks=(dim+1)*(dim+1)*12
	for c in chunks:
		var ar=[]
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX]=file.get_buffer(blocks).to_vector3_array()
		ar[Mesh.ARRAY_NORMAL]=file.get_buffer(blocks).to_vector3_array()
		ar[Mesh.ARRAY_INDEX]=idx
		var grid=ArrayMesh.new()
		grid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
		var center:Vector3=grid.get_aabb().get_center()
		var near=Vector2(center.x-246.,center.z+100.).length()<1090.
		obj("Gebirge",grid,Transform3D.IDENTITY,weather.landscape,near,near)
	var water=PlaneMesh.new()
	water.size=Vector2(1178,1520)
	obj("Silbersee",water,Transform3D(Basis.IDENTITY,Vector3(-486,0.,-37)),weather.lake,false,false)

# A swept profile uses the road's exact bank, centre and elevation at every sample.
# The profile may also be a function of s, for lanes that change their width.
func ribbon(n:String,s0:float,s1:float,shape,material,stepsize:float=1.5,road:=false,shadows:=true):
	var steps=ceili((s1-s0)/stepsize)
	var verts=PackedVector3Array()
	var normals=PackedVector3Array()
	var tangents=PackedFloat32Array()
	var coord=PackedVector2Array()
	var coord2=PackedVector2Array()
	var tri=PackedInt32Array()
	var profile:Array=shape.call(s0) if shape is Callable else shape
	var width=profile.size()
	for i in range(steps+1):
		var s=lerpf(s0,s1,float(i)/steps)
		if shape is Callable:profile=shape.call(s)
		var b=course.frame(s)
		var f=-b.basis.z
		var u=b.basis.y
		var r=b.basis.x
		var t2=Vector2(course.shelter(s),course.line_x(s)) if road else Vector2()
		for j in width:
			var item=profile[j]
			var left=profile[maxi(0,j-1)]
			var right=profile[mini(j+1,width-1)]
			var across=(r*(right[0]-left[0])+u*(right[1]-left[1])).normalized()
			verts.append(b.origin+r*item[0]+u*item[1])
			normals.append(across.cross(f).normalized())
			tangents.append_array(PackedFloat32Array([across.x,across.y,across.z,1.]))
			coord.append(Vector2(item[0] if road else float(j),s))
			if road:coord2.append(t2)
			if i>0 and j>0:
				var k=i*width+j
				tri.append_array(PackedInt32Array([k-width-1,k-1,k-width,k-width,k-1,k]))
	var ar=[]
	ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=verts
	ar[Mesh.ARRAY_NORMAL]=normals
	ar[Mesh.ARRAY_TANGENT]=tangents
	ar[Mesh.ARRAY_TEX_UV]=coord
	if road:ar[Mesh.ARRAY_TEX_UV2]=coord2
	ar[Mesh.ARRAY_INDEX]=tri
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
	return obj(n,mesh,Transform3D.IDENTITY,material,true,shadows)

func build_asphalt():
	var edges=[[-8.37,-.049],[-7.62,0.],[-7.47,.051],[-6.85,.024],[-6.68,0.],[0.,0.],[6.68,0.],[6.85,.024],[7.47,.051],[7.62,0.],[8.37,-.049]]
	var n=24
	for i in n:
		ribbon("Rennstrecke",-160.+course.length_m*i/n,-160.+course.length_m*(i+1)/n,edges,weather.asphalt,.95,true,false)
	ribbon("Boxengasse",-149.,95.,[[7.82,-.056],[9.,-.056],[22.,-.045]],weather.apron,1.6,true,false)
	for x in [9.5,15.2]:
		ribbon("Markierung",-148.,92.,[[x-.073,-.038],[x+.073,-.038]],mat("f4f3ea"),2.6,false,false)

func add_item(kind:String,tf:Transform3D,hue:=Color.WHITE,area:float=170.):
	var pos=tf.origin
	var key=kind+"_"+str(floori(pos.x/area))+"_"+str(floori(pos.z/area))
	if !batches.has(key):batches[key]=[kind,[],[]]
	batches[key][1].append(tf)
	batches[key][2].append(hue)

func flush_batch():
	for key in batches:
		var item=batches[key]
		var kind=item[0]
		var data=item[1]
		var colors=item[2]
		var plant=kind.begins_with("Stein")
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=plant
		mm.mesh=meshes[kind]
		mm.instance_count=data.size()
		for i in data.size():
			mm.set_instance_transform(i,data[i])
			if plant:mm.set_instance_color(i,colors[i])
		var node=MultiMeshInstance3D.new()
		node.name=key
		node.multimesh=mm
		if kind.ends_with("Fern"):
			node.visibility_range_begin=301.
			node.visibility_range_end=1560.
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif kind in ["Fichte","Larch"]:
			node.visibility_range_begin=141.
			node.visibility_range_end=305.
		elif kind.ends_with("Detail"):
			node.visibility_range_end=144.
			node.lod_bias=2.1
		elif kind=="Bueschel":
			node.visibility_range_end=177.
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif kind.begins_with("Stein"):
			node.visibility_range_end=694.
		elif kind in ["Pfosten","Leitpfahl","Kegel"]:
			node.visibility_range_end=327.
		elif kind in ["Boxen","Tribune","Bruecke","Chalet","Pfeiler"]:
			node.gi_mode=GeometryInstance3D.GI_MODE_STATIC
		add_child(node)
	batches.clear()

# The valley was planted once (scatter.dat): every old fir or larch becomes a tree of the new
# wood, some of the tufts become shrubs and young trees along its edge.
func forest():
	wood_setup()
	var facts=JSON.parse_string(FileAccess.get_file_as_string("res://assets/eifel/wald.json"))
	var near_road={}
	for i in int(course.length_m/3.):
		var p=course.pos(i*3.)
		var key=Vector2i(floori(p.x/24.),floori(p.z/24.))
		if !near_road.has(key):near_road[key]=[]
		near_road[key].append(Vector2(p.x,p.z))
	var far={}
	var v=FileAccess.get_file_as_bytes("res://assets/scatter.dat").to_float32_array()
	rng.seed=90211
	for i in range(0,v.size(),7):
		var type=int(v[i])
		var at=Vector3(v[i+1],v[i+2],v[i+3])
		var sz=v[i+4]
		var luck=rng.randf()
		var mix_=rng.randf()
		if type<4:
			var blocked=false
			for town in VILLAGE:
				if at.distance_squared_to(town)<77.:blocked=true
			if blocked:continue
		if type in [2,3]:
			var tf=Transform3D(Basis(Vector3.UP,v[i+5]).scaled(Vector3(sz,sz,sz)),at)
			add_item(OBJECTS[type]+str(i%4),tf,Color.WHITE*lerpf(.82,1.1,luck),126.)
			continue
		# Distance to the middle of the road
		var road=99.
		var cell=Vector2i(floori(at.x/24.),floori(at.z/24.))
		for x in range(-1,2):
			for z in range(-1,2):
				for p in near_road.get(cell+Vector2i(x,z),[]):road=minf(road,p.distance_to(Vector2(at.x,at.z)))
		var kind=0
		var size=1.
		if type==4:
			if luck>.10 or road<11.5:continue
			kind=8 if mix_<.5 else (9 if mix_<.85 else 2)
			size=rng.randf_range(.55,1.2) if kind>7 else rng.randf_range(.22,.5)
		else:
			# Spruce and pine on the slopes, beech and oak low above the lake.
			var low=1.-smoothstep(18.,62.,at.y)
			if luck<.30*low+(.16*low if type==1 else 0.):kind=4+int(mix_*3.99)
			elif type==1 or luck>.86:kind=3
			else:kind=0 if mix_<.45 else (1 if mix_<.8 else 2)
			size=lerpf(.60,1.12,rng.randf())*lerpf(1.,.72,smoothstep(90.,210.,at.y))
		var f=facts[WOOD[kind]]
		# A crown may hang over the rail but not over the road.
		var room=road-9.4
		if kind<8 and room<f.radius*size:size=maxf(.3,room/f.radius)
		if room<.8:continue
		var b=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(size*rng.randf_range(.88,1.12),size,size*rng.randf_range(.88,1.12)))
		var c=rng.randf_range(.82,1.16)
		var tint=Color(c*rng.randf_range(.94,1.1),c,c*rng.randf_range(.9,1.04))
		var row=[b.x.x,b.y.x,b.z.x,at.x,b.x.y,b.y.y,b.z.y,at.y-.12,b.x.z,b.y.z,b.z.z,at.z,tint.r,tint.g,tint.b,1.]
		var spot=Vector2i(floori(at.x/32.),floori(at.z/32.))
		if !wood_cells.has(spot):wood_cells[spot]={}
		if !wood_cells[spot].has(kind):wood_cells[spot][kind]=PackedFloat32Array()
		wood_cells[spot][kind].append_array(PackedFloat32Array(row))
		spot=Vector2i(floori(at.x/256.),floori(at.z/256.))
		if !far.has(spot):far[spot]=PackedFloat32Array()
		far[spot].append_array(PackedFloat32Array(row+[kind,f.hoehe,f.karte,1.]))
	for spot in wood_cells:
		var list=[]
		for k in wood_cells[spot]:list.append([k,wood_cells[spot][k]])
		wood_cells[spot]=list
	for spot in far:far_cards(far[spot])
	rng.seed=74326

# Boulders: a ball pushed in and out by three layers of noise and cut flat by cracks.
func boulder(seed_:int,flat:float)->ArrayMesh:
	var noise=FastNoiseLite.new()
	noise.seed=seed_
	noise.frequency=.55
	noise.fractal_octaves=5
	var cells=FastNoiseLite.new()
	cells.seed=seed_+50
	cells.noise_type=FastNoiseLite.TYPE_CELLULAR
	cells.cellular_return_type=FastNoiseLite.RETURN_CELL_VALUE
	cells.frequency=.9
	var ball=SphereMesh.new()
	ball.radial_segments=56
	ball.rings=34
	ball.radius=1.
	ball.height=2.
	var a=ball.get_mesh_arrays()
	var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	for i in p.size():
		var d=p[i]
		var r=1.+.42*noise.get_noise_3dv(d*1.6)+.13*cells.get_noise_3dv(d*1.5)+.10*noise.get_noise_3dv(d*6.5)
		p[i]=Vector3(d.x*r,d.y*r*flat,d.z*r)
	a[Mesh.ARRAY_VERTEX]=p
	var st=SurfaceTool.new()
	var raw=ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	st.create_from(raw,0)
	st.generate_normals()
	return st.commit()

func rocks():
	var stone=ShaderMaterial.new()
	stone.shader=load("res://shaders/fels.gdshader")
	stone.set_shader_parameter("pattern",weather.tex("weather"))
	stone.set_shader_parameter("scan_c",weather.load_scans()[0])
	stone.set_shader_parameter("scan_n",weather.load_scans()[1])
	for kind in ["SteinA","SteinB"]:
		var old:AABB=meshes[kind].get_aabb()
		for k in 4:
			var m=boulder(k*7+(3 if kind=="SteinA" else 40),[.72,.9,.6,1.05][k])
			var box_=m.get_aabb()
			var st=SurfaceTool.new()
			st.append_from(m,0,Transform3D(Basis().scaled(old.size/box_.size),old.position-box_.position*(old.size/box_.size)))
			var done=st.commit()
			done.surface_set_material(0,stone)
			meshes[kind+str(k)]=done

# ---- Wood ---------------------------------------------------------------
# Both tracks use it. Far trees are cards in fixed chunks. Around
# the camera the 32 m cells are joined into one MultiMesh per species and level, so a whole
# forest needs about forty draw calls. The shaders blend the levels tree by tree.
const WOOD=["Fichte0","Fichte1","Fichte2","Kiefer0","Buche0","Buche1","Buche2","Eiche0","Strauch0","Strauch1"]
const REACH=[[38.,125.,80.],[60.,190.,125.],[105.,300.,230.]]
var wood_mats:=[]
var wood_cells:={}
var wood_sets:=[]
var wood_at:=Vector2i(99999,0)
var wood_queue:=[]
# What the trees in sight were last chosen for: place, direction, half the picture's diagonal angle.
var wood_from:=Vector3.INF
var wood_look:=Vector3.ZERO
var wood_half:=0.
var wood_level:=-1
var wood_near
var wood_mid
var wood_far
var wood_mirror
var wood_card
var wood_chunks:=0

func wood_material(file:String,textures:Array,from:float,to:float):
	var m=ShaderMaterial.new()
	m.shader=load("res://shaders/"+file+".gdshader")
	for t in textures:m.set_shader_parameter(t,load("res://assets/surface/wald_"+t+".png"))
	m.set_shader_parameter("weich_von",from)
	m.set_shader_parameter("weich_bis",to)
	wood_mats.append(m)
	return m

# The shadow cards are as wide as the tree is high. Cut the empty sides away.
func narrow(mesh:Mesh,radius:float)->ArrayMesh:
	var a=mesh.surface_get_arrays(0)
	for q in range(0,a[Mesh.ARRAY_VERTEX].size(),4):
		var v=a[Mesh.ARRAY_VERTEX].slice(q,q+4)
		var t=a[Mesh.ARRAY_TEX_UV].slice(q,q+4)
		# Corners: 0 left bottom, 2 right top. The import may turn the order, so find the side by its texture place.
		for i in 4:
			for j in 4:
				if i!=j and is_equal_approx(t[i].y,t[j].y):
					var half=v[i].distance_to(v[j])*.5
					var k=clampf(.5-.5*radius/half,0.,.5)
					a[Mesh.ARRAY_VERTEX][q+i]=v[i].lerp(v[j],k)
					a[Mesh.ARRAY_TEX_UV][q+i]=t[i].lerp(t[j],k)
	var out=ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return out

func wood_weather():
	for m in wood_mats:
		m.set_shader_parameter("wind_time",clock)
		m.set_shader_parameter("wet",weather.rain)

func wood_setup():
	var source_scene=load("res://assets/models/wald.glb").instantiate()
	var model:={}
	for o in source_scene.find_children("*","MeshInstance3D",true,false):model[str(o.name)]=o.mesh
	source_scene.free()
	wood_near=wood_material("wald",["zweig_c","zweig_n"],0.,0.)
	wood_mid=wood_material("wald",["zweig_c","zweig_n"],0.,0.)
	wood_far=wood_material("wald_fern",["fern_c","fern_n"],0.,0.)
	wood_mirror=wood_material("wald_fern",["fern_c","fern_n"],0.,0.)
	var shade=wood_material("wald_schatten",["fern_c"],0.,0.)
	shade.set_shader_parameter("sonne",weather.sun_dir)
	var facts=JSON.parse_string(FileAccess.get_file_as_string("res://assets/eifel/wald.json"))
	wood_card=QuadMesh.new()
	wood_card.size=Vector2.ONE
	for level in 3:
		for k in WOOD.size():
			var node=MultiMeshInstance3D.new()
			node.name=["Waldnah","Waldmittel","Waldschatten"][level]+str(k)
			node.multimesh=MultiMesh.new()
			node.multimesh.transform_format=MultiMesh.TRANSFORM_3D
			node.multimesh.use_colors=true
			node.multimesh.mesh=model[WOOD[k]+["_nah","_mittel","_schatten"][level]]
			if level==2:node.multimesh.mesh=narrow(node.multimesh.mesh,facts[WOOD[k]].radius*1.08+.2)
			node.material_override=[wood_near,wood_mid,shade][level]
			node.layers=8
			node.lod_bias=1000.
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if level==2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if level==2:node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			add_child(node)
			wood_sets.append(node)

# 20 floats per tree: transform, tint, atlas field, height, card width, 1.
func far_cards(data:PackedFloat32Array):
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.use_custom_data=true
	mm.mesh=wood_card
	mm.instance_count=data.size()/20
	mm.buffer=data
	for copy in 2:
		var node=MultiMeshInstance3D.new()
		node.name=["Wald","Reflexion"][copy]+str(wood_chunks)
		node.multimesh=mm
		node.material_override=[wood_far,wood_mirror][copy]
		node.custom_aabb=wood_box(data)
		node.layers=[8,16][copy]
		node.visibility_range_end=[1750.,900.][copy]
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	wood_chunks+=1

func wood_box(data:PackedFloat32Array)->AABB:
	var low=INF
	var high=-INF
	for i in range(7,data.size(),20):
		low=minf(low,data[i])
		high=maxf(high,data[i])
	var x=(floorf(data[3]/256.))*256.
	var z=(floorf(data[11]/256.))*256.
	return AABB(Vector3(x-9.,low-2.,z-9.),Vector3(274.,high-low+46.,274.))

func update_wood():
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
		wood_at=cell
		wood_queue=[2]
		wood_from=Vector3.INF
	# Trees behind the camera are not drawn. Their shadows reach into the picture,
	# so the shadow set stays complete. Chosen anew after eight metres or six degrees.
	var look=-camera.global_basis.z
	var size=get_viewport().get_visible_rect().size
	var half=atan(tan(deg_to_rad(camera.fov*.5))*sqrt(1.+pow(size.aspect(),2.)))
	if p.distance_squared_to(wood_from)>64. or look.dot(wood_look)<.9945 or absf(half-wood_half)>.02:
		wood_from=p
		wood_look=look
		wood_half=half
		for level in 2:fill_wood(level,cell)
	if !wood_queue.is_empty():fill_wood(wood_queue.pop_front(),cell)

# Can anything of this forest cell be in the picture? Cone around the view, with room for
# the crowns, for eight metres of driving and for turning by six degrees.
func in_sight(cell:Vector2i,ground:float)->bool:
	var v=Vector3(cell.x*32.+16.,ground+12.,cell.y*32.+16.)-wood_from
	var d=v.length()
	if d<60.:return true
	var angle=wood_half+.11+asin(50./d)
	return angle>PI or v.dot(wood_look)>d*cos(angle)

func fill_wood(level:int,at:Vector2i):
	# Half a cell of reserve on both sides: the set stays valid until the next cell.
	var radius=REACH[wood_level][level]*[1.16,1.09,1.][level]
	var n=ceili(radius/32.)+1
	var parts=[]
	for k in WOOD.size():parts.append(PackedFloat32Array())
	for i in range(-n,n+1):
		for j in range(-n,n+1):
			if Vector2(maxi(absi(i)-1,0),maxi(absi(j)-1,0)).length()*32.>radius:continue
			var list=wood_cells.get(at+Vector2i(i,j),[])
			if list.is_empty() or level<2 and !in_sight(at+Vector2i(i,j),list[0][1][7]):continue
			for entry in list:parts[entry[0]].append_array(entry[1])
	for k in WOOD.size():
		var node=wood_sets[level*WOOD.size()+k]
		var mm=node.multimesh
		var count=parts[k].size()/16
		node.visible=count>0
		if !count:continue
		mm.instance_count=count
		mm.buffer=parts[k]
		node.custom_aabb=AABB(Vector3((at.x-n)*32.-12.,-400.,(at.y-n)*32.-12.),Vector3((2*n+1)*32.+24.,1200.,(2*n+1)*32.+24.))

