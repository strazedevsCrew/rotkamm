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
const OBJECTS=["Fichte","Larch","SteinA","SteinB","Bueschel"]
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

func place(kind:String,s:float,x:float,h:float=0.,yaw:float=0.,size:float=1.):
	var tf=course.frame(s,x,h)
	tf.basis=tf.basis.rotated(tf.basis.y,yaw).scaled(Vector3.ONE*size)
	add_item(kind,tf)

func build_safety():
	var chrome=mat("a5adb0",.39,.6)
	var edge=mat("717e87",.4,.51)
	var black=mat("202833",.44,.27)
	var cream=mat("eae4d7",.61,.12)
	var yellow=mat("e3ff35",.32,.06,.12)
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
			ribbon("Schutzplanke",start,stop,profile,chrome,2.4)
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
		m.roughness=.417
		m.emission_enabled=true
		m.emission_texture=m.albedo_texture
		m.emission_energy_multiplier=.221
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
		var plant=kind in OBJECTS or kind in ["LarchFern","FichteFern"] or kind.ends_with("Detail")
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
		elif kind in ["SteinA","SteinB"]:
			node.visibility_range_end=694.
		elif kind in ["Pfosten","Leitpfahl","Kegel"]:
			node.visibility_range_end=327.
		elif kind in ["Boxen","Tribune","Bruecke","Chalet","Pfeiler"]:
			node.gi_mode=GeometryInstance3D.GI_MODE_STATIC
		add_child(node)
	batches.clear()

func forest():
	var v=FileAccess.get_file_as_bytes("res://assets/scatter.dat").to_float32_array()
	for i in range(0,v.size(),7):
		var type=int(v[i])
		var sz=v[i+4]
		var tf=Transform3D(Basis(Vector3.UP,v[i+5]).scaled(Vector3(sz,sz,sz)),Vector3(v[i+1],v[i+2],v[i+3]))
		var c=v[i+6]
		if type<4:
			var blocked=false
			for town in VILLAGE:
				if tf.origin.distance_squared_to(town)<77.:
					blocked=true
					break
			if blocked:continue
		var color=Color(c,c,c)
		if type==0:color=Color(.9*c,c,1.03*c)
		if type==1:color=Color(c,c*rng.randf_range(.62,1.11),c*.76)
		if type==4:color=Color(c,c*.93,c*.75)
		add_item(OBJECTS[type],tf,color,126.)
		if type<2:
			add_item(OBJECTS[type]+"Fern",tf,color,126.)
			add_item(OBJECTS[type]+"Detail",tf,color,126.)

