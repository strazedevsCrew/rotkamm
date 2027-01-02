extends Node3D
const Damage=preload("res://src/damage.gd")
const Spec=preload("res://src/spec.gd")
const Air=preload("res://src/air.gd")
const BODIES=[preload("res://assets/models/vela.glb"),preload("res://assets/models/orsa.glb"),preload("res://assets/models/kiro.glb"),preload("res://assets/models/vanta.glb"),preload("res://assets/models/lcgt3.glb"),preload("res://assets/models/eklasse.glb")]
const DISTANT=[preload("res://assets/models/vela_lod.glb"),preload("res://assets/models/orsa_lod.glb"),preload("res://assets/models/kiro_lod.glb"),preload("res://assets/models/vanta_lod.glb"),preload("res://assets/models/lcgt3_lod.glb"),preload("res://assets/models/eklasse_lod.glb")]
const CORNERS=["VL","VR","HL","HR"]
const BONNET=["Haube","FlankeVL","FlankeVR","BrueckeV","LichtVL","LichtVR","SchuerzeV","Splitter","Haubenrand","Scheibenrahmen"]
const WEAR=["TuerL","TuerR","SchwellerL","SchwellerR","Haube","Heckklappe","FlankeVL","FlankeVR","FlankeHL","FlankeHR","BrustL","BrustR","SchuerzeV","SchuerzeH","BrueckeV","BrueckeH","Splitter","Diffusor","SpiegelL","SpiegelR","Fluegel","Blende"]
const GLASS={"Scheibe":0,"FensterL":1,"FensterR":1,"Heckglas":2}
const LAMPS={"LichtVL":0,"LichtVR":1,"LichtHL":2,"LichtHR":3}
var car:Node3D
var shell:Node3D
var wheels:Array=[]
var carriers:Array=[]
var material_map:Dictionary={}
var pieces:Dictionary={}
var low_body
var low_skin
var low_wheels=[]
var low_active:=false
var low_brakes=[]
var panes:Dictionary={}
var light_sources:=[]
var wear_panels:=[]
var deforms:=[]
var wheel_base:=[]
var grounds:=[]
var torn:Dictionary={}
var lights_out:=[]
var debris
var paint:StandardMaterial3D
var finish_paint:ShaderMaterial
var vinyl:Dictionary={}
var paint_speed:=-1.
var lamps:StandardMaterial3D
var spotlight:SpotLight3D
var headlamp_pair=[]
var glow:OmniLight3D
var player_car:=false
var number:int
var rear_spray:Array=[]
var smoke:Array=[]
var steam
var sparks
var water:=0.
var mist_tex=preload("res://assets/surface/mist.png")
var contact_tex=preload("res://assets/surface/contact.png")
var body_color:=Color("ec401c")
var wheel_radius:=.353
var cockpit
var damage_state
var damage_revision:=-1
var scuffs:ShaderMaterial
var lamp_factor:=1.
var model:=-1
var in_cabin:=false
var drive_data
var pilot
var airborne:=.0
var close_up:=true
var pilot_time:=0.
var steam_strength:=.0

func build(id:int):
	number=id
	player_car=id==0
	finish_paint=ShaderMaterial.new()
	finish_paint.shader=preload("res://shaders/paint.gdshader")
	scuffs=ShaderMaterial.new()
	scuffs.shader=preload("res://shaders/wear.gdshader")
	scuffs.set_shader_parameter("abrasion",preload("res://assets/surface/schrammen.png"))
	contact_patch(Vector3(0.,.022,.0),Vector2(2.49,5.36),.80)
	grounds[0].mesh.material.albedo_texture=preload("res://assets/surface/unterboden.png") # follows the outline of the car
	for _i in 4:contact_patch(Vector3(.0,.027,.0),Vector2(.534,.851),.956)
	create_lights()
	for _i in 2:rear_spray.append(particles(0,Vector3.ZERO))
	for _i in 4:smoke.append(particles(1,Vector3.ZERO))
	steam=particles(3,Vector3.ZERO)
	sparks=particles(2,Vector3(.992,.47,.74))
	set_model(id%BODIES.size())
	if player_car:
		cockpit=preload("res://src/cockpit.gd").new()
		add_child(cockpit)
		cockpit.setup(self)
	set_lighting(0.,.0,.0)

func set_model(index:int):
	if index==model:return
	if low_body:
		low_body.visible=false
		low_body.queue_free()
		low_body=null
		low_skin=null
		low_brakes.clear()
		low_wheels.clear()
	low_active=false
	if car:
		car.visible=false
		car.queue_free()
	wheels.clear()
	carriers.clear()
	material_map.clear()
	vinyl.clear()
	pieces.clear()
	panes.clear()
	light_sources.clear()
	wear_panels.clear()
	deforms.clear()
	wheel_base.clear()
	torn.clear()
	lights_out.clear()
	var spec=Spec.new(index)
	model=index
	wheel_radius=spec.radius
	damage_state=null
	damage_revision=-1
	grounds[0].mesh.size=spec.body*2.+Vector2(.56,.56)
	car=Node3D.new()
	car.name=Spec.NAMES[index]
	shell=BODIES[index].instantiate()
	car.add_child(shell)
	shell.name="Aufbau"
	for item in shell.get_children():
		if !(item is MeshInstance3D):continue
		var nm=String(item.name)
		pieces[nm]=item
		item.layers=2
		item.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC
		item.lod_bias=2.3 if player_car else .867
		if nm in WEAR:wear_panels.append(item)
		if nm in GLASS:
			var g=ShaderMaterial.new()
			g.shader=preload("res://shaders/glass.gdshader")
			g.set_shader_parameter("cracks",preload("res://assets/surface/bruch.png"))
			g.set_shader_parameter("pane",GLASS[nm])
			if model==Spec.ROAD:g.set_shader_parameter("smoke",.26)
			item.material_override=g
			item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			panes[nm]=g
		var ids=PackedInt32Array()
		for k in item.get_blend_shape_count():
			var zone=Damage.SHAPES.find(String(item.mesh.get_blend_shape_name(k)))
			if zone<0:push_error("Fehlender Schadenskanal "+String(item.mesh.get_blend_shape_name(k)))
			ids.append(zone)
		if ids.size():deforms.append([item,ids])
		for i in item.mesh.get_surface_count():
			var m=item.mesh.surface_get_material(i)
			if !m:continue
			var key=m.resource_name
			if key=="Lack":
				if !paint:
					paint=m.duplicate()
					paint.clearcoat_enabled=true
					paint.clearcoat=.91
					paint.clearcoat_roughness=.113
					paint.roughness=.201
					paint.metallic=.546
					paint.normal_scale=.136
					finish_paint.set_shader_parameter("orange_peel",paint.normal_texture)
				item.set_surface_override_material(i,finish_paint)
			elif key=="Dekor":
				if !material_map.has(key):
					var decal=m.duplicate()
					decal.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					decal.alpha_scissor_threshold=.4
					decal.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					decal.cull_mode=BaseMaterial3D.CULL_DISABLED
					decal.roughness=.29
					material_map[key]=decal
				item.set_surface_override_material(i,material_map[key])
			elif key in ["DV_Orange","DV_Cyan"]:
				if !vinyl.has(key):vinyl[key]=m.duplicate()
				item.set_surface_override_material(i,vinyl[key])
			elif key in ["E Rubin","E Klarglas"]:
				if !material_map.has(key):
					var cover=ShaderMaterial.new()
					cover.shader=preload("res://shaders/lampglass.gdshader")
					cover.set_shader_parameter("tint",Color(.20,.004,.009) if key=="E Rubin" else Color(.44,.014,.022))
					cover.set_shader_parameter("density",.34 if key=="E Rubin" else .46)
					material_map[key]=cover
				item.set_surface_override_material(i,material_map[key])
			elif key in ["LED","Ruecklicht","Bremslicht","Lichthof","E L Rand"]:
				var source=m.duplicate()
				source.emission_enabled=true
				if key=="Lichthof":soft_light(source)
				if model==Spec.LC:source.emission=Color("e9f4ff") if key=="LED" else Color("ff2115")
				if model==Spec.ROAD and key=="Ruecklicht":source.emission=Color("ffd9a0") # bright core inside the red rim
				source.emission_energy_multiplier=1.68
				if key=="LED" and !lamps:lamps=source
				var lamp= LAMPS.get(nm,-1)
				light_sources.append([source,key,lamp,source.albedo_color])
				item.set_surface_override_material(i,source)
			elif key in ["E Gummi","E Flanke"]:
				if !material_map.has(key):
					var rubber=m.duplicate()
					rubber.metallic_specular=.16 # dull black, no brown shine in low sun
					material_map[key]=rubber
				item.set_surface_override_material(i,material_map[key])
			elif key=="Optik":
				if !material_map.has(key):
					var opt=m.duplicate()
					opt.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
					opt.albedo_color=Color(.209,.267,.315,.174)
					if model==Spec.ROAD:opt.albedo_color=Color(.02,.025,.03,.07) # clear lens over a dark lamp
					opt.metallic=.367
					opt.roughness=.079
					material_map[key]=opt
				item.set_surface_override_material(i,material_map[key])
			elif key=="Carbon":
				if !material_map.has(key):
					var carbon=m.duplicate()
					carbon.roughness=.351
					carbon.clearcoat_enabled=true
					carbon.clearcoat=.357
					carbon.clearcoat_roughness=.27
					material_map[key]=carbon
				item.set_surface_override_material(i,material_map[key])
	if !player_car:prepare_distant()
	paint_car(body_color)
	finish_paint.set_shader_parameter("water",water)
	for pane in panes.values():pane.set_shader_parameter("water",water)
	for j in 4:
		var wheel=pieces["Rad"+CORNERS[j]]
		var holder=pieces["Sattel"+CORNERS[j]]
		wheel.owner=null
		holder.owner=null
		wheel.reparent(car,false)
		holder.reparent(car,false)
		wheels.append(wheel)
		carriers.append(holder)
		var center=wheel.position
		wheel_base.append(center)
		grounds[j+1].position=Vector3(center.x,.027,center.z)
		smoke[j].position=Vector3(center.x,.082,center.z+.073)
		if j>1:rear_spray[j-2].position=Vector3(center.x,.116,center.z+.317)
	steam.position=[Vector3(-.327,.811,1.843),Vector3(-.152,.815,-1.444),Vector3(.207,.834,-1.33),Vector3(-.292,.762,1.66),Vector3(-.211,.839,-1.47),Vector3(-.18,.93,-1.71)][model]
	for i in 2:
		var side=1. if i else -1.
		headlamp_pair[i].position=Vector3(side*.654,[.623,.682,.738,.44,.618,.70][model],-spec.body.y-.036)
		headlamp_pair[i].rotation_degrees=Vector3(-5.3,-1.7*side,.0)
	glow.position=Vector3(0.,.526,spec.body.y+.303)
	# The sculpted figure takes the place of the simple one in the car file.
	if pieces.has("Fahrer"):
		pieces.Fahrer.visible=false
		pieces.erase("Fahrer")
	if !pilot:
		pilot=preload("res://src/pilot.gd").new()
		add_child(pilot)
		pilot.build(false)
	fit_wheel()
	pilot.sit(model)
	pilot.place(Transform3D.IDENTITY)
	pilot.drive(null,0.)
	add_child(car)
	if cockpit:cockpit.load_car(self)
	in_cabin=false
	drive_data=null
	sync_damage(null)
	set_lighting(.0,.0,.0)
	for item in rear_spray+smoke+[steam,sparks]:item.emitting=false

# The steering wheel seen from outside is the one of the cockpit and turns with the
# hands. Two car files carry a fixed wheel in the interior, it goes away.
const CABINS=["cockpit","cockpit","cockpit","vanta_cockpit","lcgt3_cockpit","eklasse_cockpit"]
static var rims:={}
static var cleared:={}
var rim:MeshInstance3D

func fit_wheel():
	var file=CABINS[model]
	if !rims.has(file):
		var cabin=load("res://assets/models/%s.glb"%file).instantiate()
		rims[file]=cabin.get_node("Lenkrad").mesh
		cabin.free()
	rim=MeshInstance3D.new()
	rim.name="Lenkrad"
	rim.mesh=rims[file]
	rim.layers=2
	rim.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	rim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.visibility_range_end=32.
	shell.add_child(rim)
	pieces["Lenkrad"]=rim
	if model in [3,4]:
		var cabin=pieces["Innenraum"]
		if !cleared.has(model):cleared[model]=without_wheel(cabin.mesh,pilot.SEATS[model])
		cabin.mesh=cleared[model]
	var seat=pilot.SEATS[model]
	rim.transform=Transform3D(Basis(Vector3.RIGHT,seat.tilt),seat.wheel)

func turn_wheel():
	var seat=pilot.seat
	rim.transform=Transform3D(Basis(Vector3.RIGHT,seat.tilt)*Basis(Vector3.BACK,pilot.turn),seat.wheel)

static func without_wheel(source:Mesh,seat:Dictionary)->ArrayMesh:
	var back=Basis(Vector3.RIGHT,seat.tilt).transposed()
	var mesh=ArrayMesh.new()
	for s in source.get_surface_count():
		var a=source.surface_get_arrays(s)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var part=PackedByteArray()
		part.resize(v.size())
		for i in v.size():
			var q=back*(v[i]-seat.wheel)
			if q.z>-.045 and q.z<.045 and Vector2(q.x,q.y).length()<seat.rim+.030:part[i]=1
		var all:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var index=PackedInt32Array()
		for i in range(0,all.size(),3):
			if part[all[i]]+part[all[i+1]]+part[all[i+2]]<3:
				index.append(all[i])
				index.append(all[i+1])
				index.append(all[i+2])
		# An empty surface stays, the materials of the car count on the order.
		if index.is_empty():index=PackedInt32Array([0,0,0])
		a[Mesh.ARRAY_INDEX]=index
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.surface_set_material(s,source.surface_get_material(s))
	return mesh

func soft_light(source):
	# The red shine a light body throws on its housing, fading out to the rim.
	var fade=Gradient.new()
	fade.offsets=PackedFloat32Array([0.,.35,1.])
	fade.colors=PackedColorArray([Color(1.,1.,1.),Color(.3,.3,.3),Color(0.,0.,0.)])
	var disc=GradientTexture2D.new()
	disc.gradient=fade
	disc.fill=GradientTexture2D.FILL_RADIAL
	disc.fill_from=Vector2(.5,.5)
	disc.fill_to=Vector2(1.,.5)
	disc.width=64
	disc.height=64
	source.albedo_color=Color.BLACK
	source.metallic=0.
	source.metallic_specular=0.
	source.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	source.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	source.cull_mode=BaseMaterial3D.CULL_DISABLED
	source.emission=Color(1.,.07,.035)
	source.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	source.emission_texture=disc

func prepare_distant():
	low_body=DISTANT[model].instantiate()
	low_body.visible=false
	low_skin=low_body.get_node("Haut")
	for item in low_body.get_children():
		item.layers=2
		item.lod_bias=.773
		item.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		for i in item.mesh.get_surface_count():
			var m=item.mesh.surface_get_material(i)
			if m.resource_name=="Lack":item.set_surface_override_material(i,paint)
			if vinyl.has(m.resource_name):item.set_surface_override_material(i,vinyl[m.resource_name])
			if m.resource_name in ["Bremslicht","Ruecklicht"]:
				var source=m.duplicate()
				if model==Spec.LC:
					source.emission_enabled=true
					source.emission=Color("ff2115")
				low_brakes.append(source)
				item.set_surface_override_material(i,source)
	for key in CORNERS:low_wheels.append(low_body.get_node("Rad"+key))
	add_child(low_body)

func create_lights():
	spotlight=SpotLight3D.new()
	spotlight.name="Abblendlicht"
	spotlight.light_color=Color("e1edff")
	spotlight.light_volumetric_fog_energy=2.3
	spotlight.spot_range=36.8
	spotlight.spot_angle=32.
	spotlight.spot_angle_attenuation=1.94
	spotlight.spot_attenuation=.73
	spotlight.position=Vector3(0.,.711,-1.801)
	spotlight.rotation_degrees.x=-6.1
	spotlight.distance_fade_enabled=true
	spotlight.distance_fade_begin=53.
	spotlight.distance_fade_length=22.
	spotlight.spot_angle=26.87
	add_child(spotlight)
	var right_beam=spotlight.duplicate()
	right_beam.name="Abblendlicht R"
	add_child(right_beam)
	headlamp_pair=[spotlight,right_beam]
	glow=OmniLight3D.new()
	glow.position=Vector3(0.,.556,2.573)
	glow.omni_range=2.43
	glow.omni_attenuation=1.34
	glow.light_color=Color("ff1e06")
	glow.distance_fade_enabled=true
	glow.distance_fade_begin=46.
	glow.distance_fade_length=23.
	glow.light_cull_mask=1
	add_child(glow)

func contact_patch(p:Vector3,dims:Vector2,opacity:float):
	var blob=MeshInstance3D.new()
	var quad=PlaneMesh.new()
	quad.size=dims
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture=contact_tex
	m.albedo_color=Color(.015,.021,.028,opacity)
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.distance_fade_mode=BaseMaterial3D.DISTANCE_FADE_DISABLED
	quad.material=m
	blob.mesh=quad
	blob.position=p
	blob.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.layers=2
	if !player_car:blob.visibility_range_end=81.
	add_child(blob)

	grounds.append(blob)

func particles(kind:int,p:Vector3)->GPUParticles3D:
	var spray=GPUParticles3D.new()
	var proc=ParticleProcessMaterial.new()
	proc.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents=Vector3(.142,.046,.16)
	proc.direction=Vector3(0.,.31 if kind!=2 else .53,1.)
	proc.spread=[16.,26.,28.,21.][kind]
	proc.initial_velocity_min=[3.,1.,7.,.613][kind]
	proc.initial_velocity_max=[9.4,4.,19.,2.2][kind]
	proc.gravity=Vector3(0.,[-2.8,.83,-19.,1.93][kind],0.)
	proc.damping_min=.47
	proc.damping_max=1.44
	proc.scale_min=.51
	proc.scale_max=1.54
	if kind!=2:
		proc.angle_min=-167.
		proc.angle_max=167.
		proc.angular_velocity_min=-61.
		proc.angular_velocity_max=61.
		proc.turbulence_enabled=kind==1 or kind==3
		proc.turbulence_noise_scale=.618
		proc.turbulence_noise_strength=.437
		proc.turbulence_influence_min=.068
		proc.turbulence_influence_max=.212
	var sc=CurveTexture.new()
	sc.curve=Curve.new()
	sc.curve.add_point(Vector2(0.,.175))
	sc.curve.add_point(Vector2(.86,1.))
	proc.scale_curve=sc
	var c=GradientTexture1D.new()
	c.gradient=Gradient.new()
	var base=Color(.79,.875,1.) if kind==0 else (Color(.738,.714,.69) if kind==1 else Color(1.,.51,.15))
	if kind==3:base=Color(.663,.69,.702)
	c.gradient.colors=PackedColorArray([Color(base,0.),Color(base,1.),Color(base,.45),Color(base,0.)])
	c.gradient.offsets=PackedFloat32Array([0.,.116,.54,1.])
	proc.color_ramp=c
	var mesh=QuadMesh.new()
	mesh.size=[Vector2(1.45,1.05),Vector2(1.91,1.83),Vector2(.057,.398),Vector2(1.13,1.304)][kind]
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color=Color(1.,1.,1.,[(.106 if player_car else .162),.194,.91,.221][kind])
	m.albedo_texture=mist_tex
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	if kind==2:
		m.emission_enabled=true
		m.emission=Color("ff8d26")
		m.emission_energy_multiplier=4.2
		m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	else:
		m.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	mesh.material=m
	spray.name=["Gischt","Rauch","Funken","Dampf"][kind]
	spray.emitting=false
	spray.amount=[116 if player_car else 62,83 if player_car else 42,83,56][kind]
	spray.lifetime=[.672,1.327,.547,1.593][kind]
	spray.local_coords=false
	spray.fixed_fps=60 if player_car else 30
	spray.randomness=.364
	spray.visibility_aabb=AABB(Vector3(-32,-12,-32),Vector3(64,29,79))
	if kind==2:
		spray.transform_align=GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		spray.one_shot=true
		spray.explosiveness=.826
	spray.position=p
	spray.process_material=proc
	spray.draw_pass_1=mesh
	spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.layers=2
	add_child(spray)
	return spray

func set_lighting(braking:float,rain:float,covered:float):
	var b=clampf(braking*2.7,.0,1.)
	var rear_power=1.
	if damage_state:
		rear_power=1.-.44*(smoothstep(.24,.91,damage_state.zones[30])+smoothstep(.24,.91,damage_state.zones[31]))
	for entry in light_sources:
		var factor=1.
		if damage_state and entry[2]>=0:
			factor=1.-smoothstep(.283,.738,damage_state.zones[28+entry[2]])
		entry[0].albedo_color=entry[3].darkened((1.-factor)*.953)
		match entry[1]:
			"LED":entry[0].emission_energy_multiplier=(1.87+rain*1.12+covered*.93)*factor
			"Ruecklicht","E L Rand":entry[0].emission_energy_multiplier=(1.752+1.81*b)*factor
			"Lichthof":entry[0].emission_energy_multiplier=(.9+1.9*b)*factor
			"Bremslicht":entry[0].emission_energy_multiplier=(.299+6.53*b)*factor
	if low_active:
		for light in low_brakes:light.emission_energy_multiplier=(1.376+b*3.4)*rear_power
	glow.light_volumetric_fog_energy=.58
	glow.light_energy=(.27+b*1.83)*(.05+.30*b+rain*1.24+covered*.54)*rear_power
	for i in 2:
		var beam=1.-smoothstep(.243,.745,damage_state.zones[28+i]) if damage_state else 1.
		headlamp_pair[i].light_energy=(.298+rain*3.84+covered*5.01)*beam
	if absf(water-rain)>.014:
		water=rain
		paint.roughness=lerpf(.206,.146,rain)
		finish_paint.set_shader_parameter("water",rain)
		for g in panes.values():g.set_shader_parameter("water",rain)

func paint_car(col:Color):
	body_color=col
	paint.albedo_color=col
	finish_paint.set_shader_parameter("tint",col)
	if vinyl.size()==2:
		var team=preload("res://src/race.gd").TEAM.find(col.to_html(false))
		var scheme=maxi(0,team)
		vinyl["DV_Orange"].albedo_color=Color(["ff601c","caff09","ec2011","ff872b","ffc134","deff2b","ffcf62","ff470e"][scheme])
		vinyl["DV_Cyan"].albedo_color=Color(["19dbde","e1ff52","202c35","52d4ea","efe9df","225499","e8e8d9","96162b"][scheme])

func impact(point:Vector3,strength:float,d):
	if !visible or !close_up:return
	sparks.position=point
	sparks.amount_ratio=clampf(strength*1.28,.071,1.)
	var proc=sparks.process_material
	proc.direction=Vector3(-point.x*.817,.823,.21+clampf(d.long_v*.044,-1.62,2.13)).normalized()
	proc.initial_velocity_max=6.9+strength*14.
	sparks.restart()
	sparks.emitting=true
	if debris and strength>.22:
		debris.burst(global_transform,point,d,strength)

func sync_damage(state):
	if state==damage_state and state and state.revision==damage_revision:return
	var previous=damage_state
	damage_state=state
	damage_revision=state.revision if state else -1
	var v=state.zones if state else PackedFloat32Array()
	if !state:v.resize(32)
	for pair in deforms:
		var item=pair[0]
		for k in pair[1].size():
			var index=pair[1][k]
			if index>=0:item.set_blend_shape_value(k,v[index])
		if is_inside_tree():get_tree().call_group("strahlen","refresh",item)
	if low_skin:
		for i in low_skin.get_blend_shape_count():
			low_skin.set_blend_shape_value(i,v[i])
	lamp_factor=state.lamps if state else 1.
	scuffs.set_shader_parameter("left_hits",Vector3(v[0],v[2],v[4]))
	scuffs.set_shader_parameter("right_hits",Vector3(v[1],v[3],v[5]))
	scuffs.set_shader_parameter("main_hits",Vector4(v[6],v[7],v[8],v[9]))
	var points=PackedVector4Array()
	points.resize(10)
	var dirs=PackedVector3Array()
	dirs.resize(10)
	if state:
		for i in state.contact_points.size():
			points[i]=state.contact_points[i]
			dirs[i]=state.contact_dirs[i]
	for mat in [scuffs,finish_paint]:
		mat.set_shader_parameter("dent_count",state.contact_points.size() if state else 0)
		mat.set_shader_parameter("dents",points)
		mat.set_shader_parameter("impact_dirs",dirs)
	var layer=scuffs if state and state.peak>.012 else null
	for panel in wear_panels:panel.material_overlay=layer
	panes["Scheibe"].set_shader_parameter("damage",Vector2(v[14],v[15]))
	panes["Heckglas"].set_shader_parameter("damage",Vector2.ONE*v[21])
	panes["FensterL"].set_shader_parameter("damage",Vector2.ONE*v[16])
	panes["FensterR"].set_shader_parameter("damage",Vector2.ONE*v[17])
	# Covers, loose lenses, glass and mirrors tear off independently.
	var removed={"SpiegelL":v[18]>.805,"SpiegelR":v[19]>.805,
		"FensterL":v[16]>.849,"FensterR":v[17]>.849,"Heckglas":v[21]>.942,
		"Splitter":v[6]+.437*maxf(v[0],v[1])>1.139,
		"SchuerzeV":v[6]+.269*(v[0]+v[1])>1.246,
		"Diffusor":v[7]+.437*maxf(v[4],v[5])>1.15,
		"SchuerzeH":v[7]+.263*(v[4]+v[5])>1.291,
		"Blende":v[7]>.845,"Fluegel":v[20]>.95 and model!=1}
	for i in CORNERS.size():removed["Licht"+CORNERS[i]]=v[28+i]>.91
	for part_name in removed:
		if !pieces.has(part_name):continue # A saloon has no rear wing.
		var mesh=pieces[part_name]
		if removed[part_name]:
			if !torn.has(part_name) and debris and previous==state and drive_data and close_up:
				if part_name in GLASS or part_name in LAMPS:
					debris.burst(global_transform,mesh.get_aabb().get_center(),drive_data,.658)
				else:debris.detach(mesh,drive_data)
			torn[part_name]=true
		else:torn.erase(part_name)
		mesh.visible=!removed[part_name] and (!in_cabin or part_name in BONNET)
	if cockpit:cockpit.deform(state,layer)

func set_interior(inside:bool,game=null,delta:float=0.):
	if !cockpit:return
	if inside!=in_cabin:
		in_cabin=inside
		pilot.visible=!inside
		for nm in pieces:
			var part=pieces[nm]
			var forward_wheel=model==3 and nm in ["RadVL","RadVR","SattelVL","SattelVR","TraegerV"]
			part.visible=(!inside or nm in BONNET or forward_wheel) and !torn.has(nm)
	if inside:
		cockpit.transform=shell.transform
		cockpit.animate_car(game,delta)
	else:cockpit.hide_display()

func still():
	set_interior(false)
	for item in rear_spray+smoke+[steam,sparks]:item.emitting=false
	shell.position=Vector3.ZERO
	shell.rotation=Vector3.ZERO
	pilot.visible=true
	pilot.place(Transform3D.IDENTITY)
	pilot.drive(null,0.)
	turn_wheel()
	pose_wheels(drive_data if damage_state else null,true)
	steam_strength=.0

func pose_wheels(d,parked:bool):
	for i in 4:
		var sgn=-1. if i%2==0 else 1.
		var broken=damage_state.wheel[i] if damage_state else .0
		var amount=smoothstep(.22,.97,broken)
		var a=-d.road_angles[i] if !parked else (.183 if i<2 else .0)
		if parked and damage_state:a-=damage_state.toe[i]
		var w=d.wheel_spin[i] if d else .0
		if !parked:w+=d.wheel_omega[i]*d.visual_dt
		var off=d.suspension[i] if !parked else .0
		var camber=sgn*(.017+.152*amount+.037*broken*sin(w))
		if !parked:camber-=d.roll*.143
		var carrier_basis=Basis(Vector3.UP,a)*Basis(Vector3.BACK,camber)
		var at=wheel_base[i]+Vector3(-sgn*.046*amount,off-.019*amount,(.104 if i<2 else -.072)*amount)
		if low_active:
			low_wheels[i].position=at
			low_wheels[i].basis=carrier_basis*Basis(Vector3.RIGHT,-w)
		else:
			if !in_cabin and !wheels[i].visible:wheels[i].visible=true
			wheels[i].position=at
			carriers[i].position=at
			carriers[i].basis=carrier_basis
			wheels[i].basis=carrier_basis*Basis(Vector3.RIGHT,-w)
		grounds[i+1].position=Vector3(at.x,.026+off,at.z)

func airflow(item:GPUParticles3D,intensity:float,direction:Vector3,speed:float,gravity:Vector3):
	item.emitting=intensity>.032
	if !item.emitting:return
	item.amount_ratio=clampf(intensity,.0,1.)
	var proc=item.process_material
	proc.direction=direction.normalized()
	proc.initial_velocity_min=.283*speed
	proc.initial_velocity_max=speed
	proc.gravity=gravity

func follow(d,course,wet:float,how_close:float,time:float):
	if model!=d.spec.id:set_model(d.spec.id)
	visible=how_close<326.
	if !visible:
		for item in rear_spray+smoke+[steam]:item.emitting=false
		return
	drive_data=d
	var new_speed=smoothstep(2.,43.,d.speed)
	if absf(paint_speed-new_speed)>.048:
		paint_speed=new_speed
		finish_paint.set_shader_parameter("speed",new_speed)
	close_up=how_close<84.
	var covered=course.shelter(d.s)
	var tf=course.view_frame(d)
	var yaw=d.yaw+d.yaw_rate*d.visual_dt
	var heading=yaw-atan2(-tf.basis.z.x,tf.basis.z.z)
	tf.origin+=tf.basis.y*(.005+d.pit.height())
	tf.basis=tf.basis*Basis(Vector3.UP,-heading)
	transform=tf
	shell.position.y=d.bounce+sin(time*65.)*.012*d.jolt
	shell.rotation=Vector3(d.pitch+d.pitch_v*d.visual_dt,0.,d.roll+d.roll_v*d.visual_dt)
	if low_body:
		var step_out=29. if low_active else 33.5
		if d.damage.peak>.45:step_out+=15.
		low_active=how_close>(maxf(39.,step_out) if d.pit.working() else step_out)
		low_body.visible=low_active
		car.visible=!low_active
		if low_active:low_skin.transform=shell.transform
	sync_damage(d.damage)
	pose_wheels(d,false)
	if !player_car:pilot.visible=!low_active
	if pilot.visible:
		pilot.place(shell.transform)
		pilot.drive(d,clampf(time-pilot_time,0.,.1))
		turn_wheel()
	pilot_time=time
	if d.pit.working():
		for i in 4:grounds[i+1].position.y=.026-d.pit.height()
	set_lighting(d.brake,wet,covered)
	if !close_up:
		for item in rear_spray+smoke+[steam]:item.emitting=false
		return
	var rain=wet*(1.-covered)
	var intensity=rain*smoothstep(4.,28.,d.speed)
	var wind=Air.wind(time,wet,covered)
	var apparent=Air.airflow(d,time,wet,covered)
	var local=basis.inverse()*apparent
	var dir=local.normalized()
	airborne=apparent.length()
	var eddy=sin(time*3.679+d.num*7.4)*.337+sin(time*9.67)*.113
	for i in 2:
		var sg=-1. if i==0 else 1.
		airflow(rear_spray[i],intensity,dir+Vector3(sg*.19,.31,.0),3.2+d.speed*.201,wind*.772+Vector3.DOWN*2.92)
	for i in 4:
		var h=smoothstep(.178,.97,d.tyre_skid[i])*(1.-rain*.91)
		var hot=absf(d.wheel_omega[i]*(d.spec.front_radius if i<2 else d.spec.radius)-d.long_v)
		h*=smoothstep(2.1,13.,maxf(d.speed,hot))
		var turn=-1. if i%2==0 else 1.
		var downwind=dir*.886+Vector3(turn*.137+eddy*.168,.368,.0)
		airflow(smoke[i],h,downwind,1.3+minf(4.5,airborne*.132),wind*.917+Vector3(eddy,1.68,.0))
	var motor=d.damage.zones[9 if model in [0,3] else 8]
	var heat=smoothstep(.55,1.,motor)+smoothstep(.65,.978,d.damage.zones[6])*.43
	steam_strength=clampf(heat,.0,1.)
	var vent=dir*smoothstep(.5,21.,airborne)+Vector3(eddy*.227,.91,.0)
	airflow(steam,steam_strength,vent,1.6+minf(2.9,airborne*.118),wind*.8+Vector3(eddy,2.33,.0))
