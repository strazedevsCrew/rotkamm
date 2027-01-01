extends Node3D
const BANK=preload("res://assets/models/boxenteam.glb")
const WHEELS=preload("res://assets/models/wechsel.glb")
const Crew=preload("res://src/crew.gd")
const Pit=preload("res://src/pit.gd")
const TITLE=preload("res://assets/typography/BarlowCondensed-BoldItalic.res")
var meshes={}
var crews={}
var course
var boards=[]
var lamps=[]
var red
var green
var white
var focus:OmniLight3D
var fills=[]
var visible_zone:=false

func label(text:String,tf:Transform3D,scale_m:float,ink:Color):
	var n=Label3D.new()
	n.text=text
	n.font=TITLE
	n.font_size=112
	n.outline_size=0
	n.modulate=ink
	n.pixel_size=scale_m/112.
	n.transform=tf
	n.double_sided=false
	n.visibility_range_end=84.
	n.visibility_range_end_margin=3.
	add_child(n)
	return n

func trim(n):
	n.visibility_range_end=168.
	n.visibility_range_end_margin=8.
	return n

func coating()->StandardMaterial3D:
	# Sealed concrete under the roof, one metre of track is one unit of UV.
	var m=StandardMaterial3D.new()
	m.albedo_texture=load("res://assets/surface/boxenboden_c.jpg")
	m.normal_enabled=true
	m.normal_texture=load("res://assets/surface/boxenboden_n.jpg")
	m.normal_scale=.34
	m.roughness_texture=load("res://assets/surface/boxenboden_r.jpg")
	m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic_specular=.5
	m.uv1_scale=Vector3(.37,.37,.37)
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func rubber()->StandardMaterial3D:
	var m=StandardMaterial3D.new()
	m.albedo_texture=load("res://assets/surface/boxenspur.png")
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness=.58
	m.render_priority=1
	return m

# Right edge of the lane. Behind the boxes it swings in until it meets the edge
# of the track, in front of them it opens the same way.
func edge(c,s:float)->float:
	var hw=c.half_width(s)+.05
	return lerpf(14.5,hw,maxf(smoothstep(-40.,-1.,s),1.-smoothstep(-182.,-146.,s)))

# Tarmac without a gap: it starts on the racing surface and crosses the verge.
func apron(c,s:float)->Array:
	var hw=c.half_width(s)
	var out=edge(c,s)
	var near=[[hw-.05,.003],[hw+.3,.012]] if c.ring else [[hw-.08,.003],[hw+.17,.03],[hw+.79,.057],[hw+1.2,.012]]
	var last=near[-1][0]
	var list=near.duplicate()
	for k in 4:list.append([maxf(last,lerpf(last,out,(k+1)/4.)),.011])
	for p in list:p[0]=minf(p[0],maxf(out,hw-.05))
	return list

func setup(world):
	course=world.course
	name="Boxengasse"
	for bank in [BANK,WHEELS]:
		var pack=bank.instantiate()
		for child in pack.get_children():
			if child is MeshInstance3D:meshes[child.name]=child.mesh
		pack.free()
	var c=world.course
	var ink=world.mat("17232d",.52,.41)
	var canopy=world.mat("54606c",.62,.29)
	var wall=world.mat("142330",.49,.18)
	var gold=world.mat("ecff57",.52,.01,.063)
	var snow=world.mat("eaeeea",.65)
	var line=world.mat("efe6df",.52)
	red=world.mat("ff3d1c",.27,.0,2.4)
	green=world.mat("a1ff47",.27,.0,2.7)
	white=world.mat("d6ecff",.17,.0,2.31)
	# The raised apron matches the actual camber and grade on both tracks.
	trim(world.ribbon("Einfahrt",-181.,-1.5,func(s):return apron(c,s),world.weather.apron,.62,true,false))
	trim(world.ribbon("Garage",-128.,-46.,[[14.46,.016],[18.,.015],[23.69,.015]],coating(),.69,true,false))
	trim(world.ribbon("Kante",-128.,-46.,[[14.40,.004],[14.41,.019],[14.47,.019],[14.48,.012]],world.mat("aeb6ba",.34,.8),.69,false,false))
	# The old pit lane of the lake circuit already continues beside the exit.
	var end=-1.5 if c.ring else -146.
	trim(world.ribbon("Rand",-181.,end,func(s):return [[edge(c,s)-.08,.014],[edge(c,s)+.1,.005],[edge(c,s)+.1,-1.8]],ink,.95,false,false))
	# Solid white line on the outside, short dashes where the lane joins the track.
	for span in [[-177.,-136.],[-39.,-4.]]:
		trim(world.ribbon("Randlinie",span[0],span[1],func(s):return [[edge(c,s)-.34,.022],[edge(c,s)-.22,.022]],line,.8,false,false))
	for s in range(-45,-3,3):
		trim(world.box("Einfaedeln",c.frame(s,c.half_width(s)-.154,.01),Vector3(.13,.007,1.4),line,false,false))
	trim(world.ribbon("Hallendach",-117.,-51.,[[13.1,4.196],[13.1,4.439],[22.87,4.439],[22.87,4.196],[13.1,4.196]],canopy,.621))
	trim(world.ribbon("Blendstreifen",-117.,-51.,[[13.05,3.682],[13.05,4.521]],wall,.68))
	trim(world.ribbon("Lichtband",-117.,-51.,[[13.02,3.691],[13.02,3.767]],gold,.84,false,false))
	trim(world.ribbon("Rueckwand",-119.,-50.,[[22.157,-1.07],[22.157,4.41]],ink,.716))
	for y in [1.035,2.227,3.86]:
		trim(world.ribbon("Paneel",-119.,-50.,[[22.141,y],[22.141,y+.078]],canopy,.8))
	for x in [9.163,12.95]:
		trim(world.ribbon("Spur",-136.,-39.,[[x-.051,.027],[x+.051,.027]],line,1.,false,false))
	for i in range(-130,-40,5):
		trim(world.box("Spurlinie",c.frame(i,10.81,.022),Vector3(.082,.007,1.71),gold,false,false))
	var marks=rubber()
	var strip=PlaneMesh.new()
	strip.size=Vector2(.37,8.6)
	for j in 6:
		var s=-58.-j*10.5
		var tf=c.frame(s,Pit.STALL,.015)
		var furniture=world.obj("Werkstatt_%02d"%(j+1),meshes["Werkstatt"],tf,null,false,true)
		furniture.visibility_range_end=61.
		furniture.visibility_range_end_margin=4.
		furniture.lod_bias=.59
		var props=world.obj("Requisiten_%02d"%(j+1),meshes["Requisiten"],tf,null,false,true)
		props.visibility_range_end=34.
		props.visibility_range_end_margin=3.
		props.lod_bias=.6
		var head=c.frame(s,13.,4.11)
		head.basis*=Basis(Vector3.UP,-PI/2.)
		label("ROTKAMM     /     BOX   %02d"%(j+1),head,.622,Color("eff0e8"))
		var gantry=c.frame(s+3.26,Pit.STALL,3.138)
		trim(world.box("Freigabe",gantry,Vector3(3.21,.648,.161),ink,false,true))
		label("BOX   %02d"%(j+1),gantry.translated_local(Vector3(-.724,.0,.088)),.513,Color("eaf1f3"))
		var lights=[]
		for k in 3:
			var face=CylinderMesh.new()
			face.top_radius=.121
			face.bottom_radius=.121
			face.height=.09
			face.radial_segments=16
			var loc=gantry.translated_local(Vector3(.31+.387*k,.0,.097))
			loc.basis*=Basis(Vector3.RIGHT,PI*.5)
			lights.append(trim(world.obj("Signal",face,loc,white,false,false)))
		lamps.append(lights)
		for a in [-1,1]:
			var trace=trim(world.obj("Reifenspur",strip,tf.translated_local(Vector3(a*.81,.016,-.6)),marks,false,false))
			trace.visibility_range_end=70.
			trim(world.box("Radmarke",tf.translated_local(Vector3(.0,.021,a*2.731)),Vector3(3.21,.007,.084),gold,false,false))
			trim(world.box("Aussenlinie",tf.translated_local(Vector3(a*1.572,.021,0.)),Vector3(.079,.007,5.48),snow,false,false))
		trim(world.box("Etage",tf.translated_local(Vector3(4.108,4.68,.0)),Vector3(1.11,1.1,9.87),wall))
	# Anchoring signage in lane space keeps it outside the racing line.
	for info in [[-147.,13.08,"BOX   /   60"],[-40.,13.26,"AUSFAHRT"]]:
		var sign_tf=c.frame(info[0],info[1],1.61)
		trim(world.box("Boxenschild",sign_tf,Vector3(2.57,.82,.133),wall))
		label(info[2],sign_tf.translated_local(Vector3(.0,.0,.079)),.54,Color("deff3d"))
		for dx in [-.81,.81]:
			trim(world.box("Halter",sign_tf.translated_local(Vector3(dx,-.815,.0)),Vector3(.078,1.77,.091),canopy))
	for i in range(-126,-51,9):
		trim(world.box("Licht",c.frame(i,14.05,4.034),Vector3(.19,.109,5.06),white,false,false))
	focus=OmniLight3D.new()
	focus.omni_range=7.65
	focus.light_color=Color("dfedff")
	focus.light_energy=4.26
	focus.light_volumetric_fog_energy=.19
	focus.shadow_enabled=false
	focus.visible=false
	add_child(focus)
	# Strip lights of the own box: towards the lane, over the bench, over the nose.
	for spec in [[Vector3(-3.1,3.2,2.5),2.7,6.8],[Vector3(3.1,3.3,.0),3.1,5.6],[Vector3(-2.7,3.2,-3.1),2.2,6.5]]:
		var lamp=OmniLight3D.new()
		lamp.omni_range=spec[2]
		lamp.light_energy=spec[1]
		lamp.light_color=Color("e9f1ff")
		lamp.light_specular=.35
		lamp.light_volumetric_fog_energy=.1
		lamp.shadow_enabled=false
		lamp.visible=false
		add_child(lamp)
		fills.append([lamp,spec[0]])

func clear():
	for crew in crews.values():crew.visible=false
	if focus:focus.visible=false
	for f in fills:f[0].visible=false
	visible_zone=false

func crews_frame(own,car)->Transform3D:
	var tf=car.global_transform
	tf.origin-=tf.basis.y*own.pit.height()
	return tf

func update(cars,drivers,waiting:=false):
	var own=drivers[0]
	var near=own.pit.in_lane()
	if !near and !visible_zone:
		var work=false
		for p in drivers:
			if p.pit.working() and cars[p.num].visible and !cars[p.num].low_active:work=true
		if !work:return
	for crew in crews.values():crew.visible=false
	visible_zone=near
	var gap_own=own.s-own.pit.anchor-own.pit.bay()
	focus.visible=near and ((own.pit.state==Pit.LEAVING and own.pit.stops==0 and own.x>11. and absf(gap_own)<10.) or (own.pit.state!=Pit.LEAVING or own.pit.stops>0) and gap_own>-62. and gap_own<26.)
	if focus.visible:
		# The lamps hang over the box, also while the car is not in it.
		var tf=course.frame(own.pit.anchor+own.pit.bay(),Pit.STALL,.0)
		focus.global_position=tf*Vector3(-1.3,3.028,.24)
		for f in fills:f[0].global_position=tf*f[1]
	for f in fills:f[0].visible=focus.visible
	var reserved=0
	for p in drivers:
		var b=p.pit
		if !b.enabled or !b.in_lane() or p.retired:continue
		reserved|=1<<b.slot
		var gap=p.s-b.anchor-b.bay()
		# The team waits for the car and looks after it, as long as it is near.
		var waiting_for=b.state==Pit.INBOUND and gap>-62.
		var seen_off=b.state==Pit.LEAVING and b.stops>0 and gap<26. and crews.has(p.num)
		if (b.working() or waiting_for or seen_off) and cars[p.num].visible and !cars[p.num].low_active:
			if !crews.has(p.num):
				var crew=Crew.new()
				add_child(crew)
				crew.setup(meshes)
				crews[p.num]=crew
			var box=crews_frame(p,cars[p.num])
			if !b.working():
				box=course.frame(b.anchor+b.bay(),Pit.STALL,.0)
			crews[p.num].animate(cars[p.num],p,box)
			visible_zone=true
		var mat=red if waiting or (b.state!=Pit.LEAVING and b.clock<8.04) else green
		for lamp in lamps[b.slot]:
			if lamp.material_override!=mat:lamp.material_override=mat
	for slot in 6:
		if reserved&(1<<slot):continue
		for lamp in lamps[slot]:
			if lamp.material_override!=white:lamp.material_override=white

