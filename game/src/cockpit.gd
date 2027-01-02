extends Node3D
const GLASS_UP=Vector3(0.,.47414,.88045)
const AXIS=Vector3(0.,-.88045,.47414)
const Dash=preload("res://src/dash.gd")
var cabin
var badge
var twill
var carbon_trim
var id:=-1
var steering
var hood
var wiper
var mirror_surface
var mirror_cam
var mirror
var lcd
var lcd_face
var pad_light
var glass
var material_glass
var active:=false
var angle:=0.
var sweep:=0.
var clock:=0.
var interval:=-1.
var dash_rate:=-1.
var mirror_env
var last_weather:=-1.
var drawable:=true

var prototype:=false
var lc:=false
# The saloon: no race cabin but the screens, mirrors and two wipers of a road car.
var road:=false
var centre
var centre_face
var road_lcd
var road_face
var centre_rate:=0.
var dash_tach
var curved_glass
var wheel_panel
var leds
var tach
var tft
var tft_face
var wipe_states:Array=[]
var driver
var legs
var angle_v:=0.
var aim:=0.
var pedals:=[]
# The wheel and the hands on it are shown larger than life, a screen has less
# depth than a real cabin.
const SIZE=1.09
const SIZE_LC=1.04
const SIZE_ROAD=1.

func setup(car):
	name="Fahrersitz"
	visible=false
	drawable=DisplayServer.get_name()!="headless"
	create_window()
	displays()
	driver=preload("res://src/arms.gd").new()
	add_child(driver)
	legs=preload("res://src/pilot.gd").new()
	add_child(legs)
	legs.build(true)
	load_car(car)

func displays():
	pad_light=OmniLight3D.new()
	pad_light.name="Instrumentenlicht"
	pad_light.light_color=Color("dfecff")
	pad_light.light_energy=.256
	pad_light.omni_range=1.28
	pad_light.omni_attenuation=1.23
	pad_light.position=Vector3(-.337,1.103,.14)
	pad_light.light_cull_mask=4
	pad_light.light_indirect_energy=.0
	pad_light.light_volumetric_fog_energy=.0
	add_child(pad_light)
	if !drawable:return
	lcd=SubViewport.new()
	lcd.name="Fahrdaten"
	lcd.size=Vector2i(960,492)
	lcd.disable_3d=true
	lcd.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(lcd)
	lcd_face=Dash.new()
	lcd_face.size=lcd.size
	lcd.add_child(lcd_face)
	mirror=SubViewport.new()
	mirror.name="Digitaler Innenspiegel"
	mirror.size=Vector2i(448,192)
	mirror.world_3d=get_viewport().world_3d
	mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
	mirror.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	mirror.audio_listener_enable_3d=false
	add_child(mirror)
	mirror_cam=Camera3D.new()
	mirror_cam.name="Heckkamera"
	mirror_cam.near=.23
	mirror_cam.far=3500.
	mirror_cam.fov=34.
	mirror_cam.cull_mask=19
	mirror.add_child(mirror_cam)
	mirror_cam.current=true
	tft=SubViewport.new()
	tft.size=Vector2i(512,256)
	tft.disable_3d=true
	tft.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(tft)
	tft_face=preload("res://src/wheel_tft.gd").new()
	tft_face.size=tft.size
	tft.add_child(tft_face)

# Instrument cluster and centre screen of the saloon, made when it is first driven.
func road_displays():
	if road_lcd:return
	for i in 2:
		var view=SubViewport.new()
		view.name=["Kombiinstrument","Zentralbildschirm"][i]
		view.size=[Vector2i(1072,400),Vector2i(1160,641)][i]
		view.disable_3d=true
		view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		add_child(view)
		var face=preload("res://src/kombi.gd").new() if i==0 else preload("res://src/zentral.gd").new()
		face.size=view.size
		view.add_child(face)
		if i==0:
			road_lcd=view
			road_face=face
		else:
			centre=view
			centre_face=face

static var shades:={}
static func shade_texture(v:float)->Texture2D:
	if !shades.has(v):
		var im=Image.create(4,4,false,Image.FORMAT_L8)
		im.fill(Color(v,v,v))
		shades[v]=ImageTexture.create_from_image(im)
	return shades[v]

func composite(m,trim:bool):
	var data=carbon_trim if trim else twill
	if !data:
		data=ShaderMaterial.new()
		data.shader=preload("res://shaders/twill.gdshader")
		data.set_shader_parameter("tow",m.albedo_texture)
		data.set_shader_parameter("relief",m.normal_texture)
		data.set_shader_parameter("density",2.63 if trim else 1.)
		data.set_shader_parameter("sheen",.76 if trim else 1.)
		if trim:carbon_trim=data
		else:twill=data
	return data

func select_emblem():
	for index in 4:
		var b=cabin.get_node_or_null("Emblem"+str(index))
		if b:
			b.visible=index==id
			if b.visible:badge=b

func load_car(car):
	if id==car.model:return
	id=car.model
	if cabin:
		if !lc and !prototype and !road and id<3:
			select_emblem()
			return
		hide_display()
		unbind()
		remove_child(cabin)
		cabin.queue_free()
	prototype=car.model==3
	lc=car.model==car.Spec.LC
	road=car.model==car.Spec.ROAD
	dash_tach=null
	badge=null
	angle=.0
	angle_v=.0
	aim=.0
	pedals.clear()
	sweep=.0
	hood=null
	leds=null
	wheel_panel=null
	curved_glass=null
	wipe_states.clear()
	glass.visible=false
	if lc:cabin=preload("res://assets/models/lcgt3_cockpit.glb").instantiate()
	elif road:cabin=preload("res://assets/models/eklasse_cockpit.glb").instantiate()
	elif prototype:cabin=preload("res://assets/models/vanta_cockpit.glb").instantiate()
	else:cabin=preload("res://assets/models/cockpit.glb").instantiate()
	driver.seat(prototype,lc,road)
	legs.sit(car.model)
	legs.drive(null,0.)
	driver.split_paddles(cabin.get_node("Lenkrad"))
	if road:split_pedals(cabin.get_node("Cockpit"))
	if !lc and !prototype and !road:clear_seat(cabin.get_node("Gurte"))
	for o in cabin.get_children():
		o.layers=4
		o.lod_bias=8.
		o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		o.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		if o.name=="Lenkrad":steering=o
		if o.name=="Einarmwischer":wiper=o
		if o.name=="Motorhaube":
			hood=o
			hood.visible=false # The body now supplies the selected model's bonnet directly.
		if o.name=="Spiegelglas":mirror_surface=o
		if road and o.mesh:
			# Little light of the sky reaches the surfaces inside a closed saloon.
			for i in o.mesh.get_surface_count():
				var m=o.mesh.surface_get_material(i)
				if m is StandardMaterial3D and !m.ao_enabled and m.resource_name.begins_with("E ") and o.name!="Einarmwischer" and !String(o.name).begins_with("Spiegel"):
					m.ao_enabled=true
					m.ao_texture=shade_texture(.62 if m.metallic>.5 else (.34 if m.resource_name=="E Piano" else .30))
					m.ao_light_affect=.05
					if m.metallic<.5 and m.resource_name!="E Piano":m.metallic_specular=.2
		if o.name in ["Cockpit","Motorhaube","Spiegelrahmen","SpiegelrahmenR","Lenkrad","Instrumente","Gurte","Schaltpult","Seitenverkleidung"]:
			for i in o.mesh.get_surface_count():
				var m=o.mesh.surface_get_material(i)
				if m.resource_name.begins_with("Twill"):o.set_surface_override_material(i,composite(m,false))
				elif m.resource_name in ["Gewebe","Kohlefaser"] and m.albedo_texture and m.normal_texture:o.set_surface_override_material(i,composite(m,true))
				elif m.resource_name=="Lack":o.set_surface_override_material(i,car.paint)
				elif m.resource_name=="LED":o.set_surface_override_material(i,car.lamps)
				elif m.resource_name=="Zelle":o.set_surface_override_material(i,car.paint)
	for o in steering.get_children():
		for i in o.mesh.get_surface_count():
			var m=o.mesh.surface_get_material(i)
			if m.resource_name.begins_with("Twill"):o.set_surface_override_material(i,composite(m,false))
	add_child(cabin)
	select_emblem()
	leds=cabin.get_node_or_null("Schaltleuchten")
	tach=ShaderMaterial.new()
	tach.shader=preload("res://shaders/shift_led.gdshader")
	if leds:leds.material_override=tach
	pad_light.position=Vector3(-.09,.859,.088) if prototype else Vector3(-.337,1.103,.14)
	material_glass.set_shader_parameter("prototype",prototype)
	material_glass.set_shader_parameter("lc",lc)
	material_glass.set_shader_parameter("road",road)
	if road:pad_light.position=Vector3(-.19,1.20,-.22)
	if lc:
		pad_light.position=Vector3(-.368,1.036,.277)
		tach.set_shader_parameter("lc",true)
		dash_tach=tach.duplicate()
		dash_tach.set_shader_parameter("cowl",true)
		cabin.get_node("Drehzahl").material_override=dash_tach
	if prototype or lc or road:
		curved_glass=cabin.get_node("Frontglas")
		curved_glass.material_override=material_glass
		curved_glass.visible=false
		wheel_panel=cabin.get_node_or_null("Raddisplay")
		for i in wiper.get_blend_shape_count():
			wipe_states.append(float(String(wiper.mesh.get_blend_shape_name(i)).get_slice("_",1)))
	if !drawable:return
	lcd.size=Vector2i(640,480) if lc else Vector2i(960,492)
	lcd_face.size=lcd.size
	lcd_face.lc=lc
	lcd_face.stock=cabin.get_node("Bildschirm").mesh.surface_get_material(0).emission_texture if lc else null
	tft.size=Vector2i(512,298) if lc else Vector2i(512,76)
	tft_face.size=tft.size
	tft_face.lc=lc
	tft_face.stock=wheel_panel.mesh.surface_get_material(0).emission_texture if lc else null
	if road:
		road_displays()
		centre_rate=0.
		show_display(cabin.get_node("Mittelschirm"),centre,false)
	show_display(cabin.get_node("Bildschirm"),road_lcd if road else lcd,false)
	if prototype or lc:show_display(wheel_panel,tft,false)
	show_display(mirror_surface,mirror,true)
	show_display(cabin.get_node("Spiegelflaeche"),mirror,true)
	show_display(cabin.get_node("SpiegelflaecheR"),mirror,true)

func show_display(screen,sub,flip:bool):
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog=true
	m.albedo_texture=sub.get_texture()
	m.albedo_color=Color(1.14,1.15,1.16) if flip else Color(1.16,1.16,1.16)
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	if flip:
		m.uv1_scale.x=-1.
		m.uv1_offset.x=1.
		if screen==mirror_surface:
			m.uv1_scale.x=-.722
			m.uv1_offset.x=.861
			if road:
				m.uv1_scale.y=.43
				m.uv1_offset.y=.27
		else:
			# Select the matching outer portion of the wide rear camera.
			m.uv1_scale.x=-1.
			m.uv1_offset.x=1.
			m.uv1_scale.y=.44 if lc else .323
			m.uv1_offset.y=(1.-m.uv1_scale.y)*.5
			if road:
				var right=String(screen.name).ends_with("R")
				m.uv1_scale=Vector3(-.62,.86,1.)
				m.uv1_offset=Vector3(.62 if right else 1.,.07,0.)
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
	screen.material_override=m

func create_window():
	var a=Vector3(0.,.775,-.971)
	var b=a+GLASS_UP*1.096
	var vertices=PackedVector3Array([a-Vector3.RIGHT*.807,a+Vector3.RIGHT*.807,b+Vector3.RIGHT*.645,b-Vector3.RIGHT*.645])
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,0,3,2])
	var panel=ArrayMesh.new()
	panel.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	glass=MeshInstance3D.new()
	glass.mesh=panel
	glass.name="Verbundglas"
	glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	glass.layers=4
	material_glass=ShaderMaterial.new()
	material_glass.shader=preload("res://shaders/windscreen.gdshader")
	material_glass.set_shader_parameter("fracture",preload("res://assets/surface/bruch.png"))
	material_glass.render_priority=12
	glass.material_override=material_glass
	add_child(glass)
	glass.visible=false

func deform(state,overlay):
	for i in 2:
		var loss=state.zones[i+18] if state else .0
		for prefix in ["Spiegelrahmen","Spiegelflaeche"]:
			var part=cabin.get_node(prefix+("" if i==0 else "R"))
			part.visible=loss<=.805
			part.set_blend_shape_value(0,loss)
	for k in (hood.get_blend_shape_count() if hood else 0):
		var id=state.SHAPES.find(String(hood.mesh.get_blend_shape_name(k))) if state else -1
		hood.set_blend_shape_value(k,state.zones[id] if id>=0 else .0)
	var amount=Vector2(state.zones[14],state.zones[15]) if state else Vector2.ZERO
	material_glass.set_shader_parameter("damage",amount)

func hide_display():
	if !active:return
	active=false
	visible=false
	if drawable:
		lcd.render_target_update_mode=SubViewport.UPDATE_DISABLED
		mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
		tft.render_target_update_mode=SubViewport.UPDATE_DISABLED
		if road_lcd:
			road_lcd.render_target_update_mode=SubViewport.UPDATE_DISABLED
			centre.render_target_update_mode=SubViewport.UPDATE_DISABLED

# Arms have mass. The wheel gathers speed, settles without overshoot and never
# turns faster than a driver can. Kerbs shake it in the hands.
func turn_wheel(p,target:float,dt:float):
	var time=clampf(dt,0.,.1)
	var count=maxi(1,ceili(time*240.))
	var h=time/float(count)
	# Two arms start and stop a wheel softly. In the saloon they also have to take new holds.
	var most=15. if road else 13.
	var pull=330. if road else 1500.
	var drag=29. if road else 74.
	for i in count:
		aim=lerpf(aim,target,1.-exp(-h*80.))
		angle_v+=((aim-angle)*pull-angle_v*drag)*h
		angle_v=clampf(angle_v,-most,most)
		angle+=angle_v*h

# Brake and accelerator of the saloon become parts of their own, the foot moves them.
func split_pedals(part:MeshInstance3D):
	const BOX=[[Vector3(-.405,.425,-1.16),Vector3(-.288,.80,-.855)],[Vector3(-.262,.425,-1.16),Vector3(-.200,.80,-.855)]]
	const HINGE=[Vector3(-.347,.80,-.99),Vector3(-.232,.43,-.89)]
	var source=part.mesh
	var rest=ArrayMesh.new()
	var own=[ArrayMesh.new(),ArrayMesh.new()]
	for s in source.get_surface_count():
		var m=source.surface_get_material(s)
		var a=source.surface_get_arrays(s)
		var lists=[PackedInt32Array(),PackedInt32Array(),a[Mesh.ARRAY_INDEX]]
		if m.resource_name in ["E Pedal","E Gummi","E Innenkunststoff"]:
			var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var mark=PackedByteArray()
			mark.resize(v.size())
			for i in v.size():
				mark[i]=2
				for k in 2:
					var lo:Vector3=BOX[k][0]
					var hi:Vector3=BOX[k][1]
					var q=v[i]
					if q.x>lo.x and q.x<hi.x and q.y>lo.y and q.y<hi.y and q.z>lo.z and q.z<hi.z:mark[i]=k
			var all:PackedInt32Array=a[Mesh.ARRAY_INDEX]
			lists[2]=PackedInt32Array()
			for i in range(0,all.size(),3):
				var k=mark[all[i]]
				if mark[all[i+1]]!=k or mark[all[i+2]]!=k:k=2
				for j in 3:lists[k].append(all[i+j])
		for k in 3:
			if lists[k].is_empty():continue
			var mesh=rest if k==2 else own[k]
			var b=a.duplicate()
			b[Mesh.ARRAY_INDEX]=lists[k]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,b)
			mesh.surface_set_material(mesh.get_surface_count()-1,m)
	part.mesh=rest
	for k in 2:
		var o=MeshInstance3D.new()
		o.name="Bremspedal" if k==0 else "Gaspedal"
		o.mesh=own[k]
		o.set_meta("hinge",HINGE[k])
		cabin.add_child(o)
		pedals.append(o)

# The belt module of the GT cabin fills the place of the driver with a cushion
# and two tubes. With a person in the seat they are not there.
func clear_seat(part:MeshInstance3D):
	var source=part.mesh
	var mesh=ArrayMesh.new()
	for s in source.get_surface_count():
		var a=source.surface_get_arrays(s)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var all:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var index=PackedInt32Array()
		for i in range(0,all.size(),3):
			var m=(v[all[i]]+v[all[i+1]]+v[all[i+2]])/3.
			if m.x>-.60 and m.x<-.13 and m.y<.64 and m.z>-.46 and m.z<.3:continue
			index.append(all[i])
			index.append(all[i+1])
			index.append(all[i+2])
		if index.is_empty():continue
		a[Mesh.ARRAY_INDEX]=index
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.surface_set_material(mesh.get_surface_count()-1,source.surface_get_material(s))
	part.mesh=mesh

func animate_car(game,dt:float):
	if !active:
		active=true
		visible=true
		dash_rate=-1.
		interval=-1.
	var p=game.race.player
	var w=game.weather
	var strength=w.view_wet
	clock+=dt
	var wheel_target=driver.Greifen.turn_of(p)
	if game.screen=="cabin":angle=.0
	var moving=game.screen not in ["cabin","countdown"]
	var shown=angle
	if p.direct_wheel:
		# A real wheel in the player's hands is shown without any delay.
		angle=lerpf(angle,wheel_target,1.-exp(-dt*36.))
		angle_v=0.
		aim=angle
		shown=angle
	else:
		turn_wheel(p,wheel_target,dt)
		var rough=clampf(absf(p.wobble),0.,1.)*smoothstep(2.,14.,p.speed)
		shown=angle+(rough*.021*sin(driver.travel)+rough*.011*sin(driver.travel*.63)+smoothstep(5.,40.,p.speed)*(.0030*sin(driver.travel*.11)+.0022*sin(driver.travel*.047+1.3))) if moving else angle
	if road and moving and !p.direct_wheel:
		# Nobody holds a loaded wheel still: small corrections, more of them in a fast bend.
		var work=smoothstep(2.,9.,absf(p.lateral))*smoothstep(4.,14.,p.speed)
		shown+=work*(.026*sin(clock*5.1)+.015*sin(clock*8.7+1.1)+.008*sin(clock*13.9+.4))
	var tilt=-PI/12. if lc else (-.093 if prototype else (-.3491 if road else -.149))
	var size=SIZE_LC if lc else (SIZE_ROAD if road else SIZE)
	steering.basis=(Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,shown)).scaled(Vector3.ONE*size)
	var hands=(!p.direct_wheel or game.wheel_hands) and game.screen!="cabin"
	driver.visible=hands
	driver.scale=Vector3.ONE*size
	driver.position=steering.position*(1.-size)
	if hands:driver.advance(p,steering,tilt,shown,dt,moving)
	legs.visible=hands
	if hands:legs.drive(p,dt)
	for i in pedals.size():
		var press:float=legs.stop if i==0 else legs.gas
		var at:Vector3=pedals[i].get_meta("hinge")
		# The brake hangs from above, the accelerator stands on the floor.
		var turn=Basis(Vector3.RIGHT,(.10 if i==0 else -.20)*press)
		pedals[i].transform=Transform3D(turn,at-turn*at)
	if badge:badge.transform=steering.transform
	if leds:leds.transform=steering.transform
	var engine=p.launch if game.screen=="countdown" else p.rpm
	tach.set_shader_parameter("revs",engine/p.spec.engine_limit)
	if lc:dash_tach.set_shader_parameter("revs",engine/p.spec.engine_limit)
	if prototype or lc:
		wheel_panel.transform=steering.transform
	var speed=.742+strength*.527
	if strength>.049:sweep=fposmod(sweep+dt*speed,1.)
	elif sweep>.0:
		sweep+=dt*.93
		if sweep>=1.:sweep=.0
	var blade=.052+2.833*(.5-.5*cos(sweep*TAU))
	var need_glass=strength>.008 or maxf(p.damage.zones[14],p.damage.zones[15])>.13
	if prototype or lc or road:
		var step=12.*absf(2.*sweep-1.) if lc else -4.*cos(sweep*TAU)
		if road:step=14.*(1.-absf(2.*sweep-1.))
		for i in wipe_states.size():
			wiper.set_blend_shape_value(i,clampf(1.-absf(float(wipe_states[i])-step),0.,1.))
		curved_glass.visible=need_glass
	else:
		wiper.basis=Basis(AXIS.normalized(),blade)
		glass.visible=need_glass
	if need_glass:
		material_glass.set_shader_parameter("elapsed",clock)
		material_glass.set_shader_parameter("water",strength)
		material_glass.set_shader_parameter("phase",sweep)
		material_glass.set_shader_parameter("speed",smoothstep(3.,43.,absf(p.v)))
	pad_light.light_energy=((.29 if game.screen=="cabin" else .186)+w.rain*.149)*(.64 if lc else 1.)
	if !drawable:return
	if !mirror_env:
		mirror_env=w.env.duplicate(false)
		mirror_env.ssr_enabled=false
		mirror_env.volumetric_fog_enabled=false
		mirror_env.sdfgi_enabled=false
		mirror_env.ssao_enabled=false
		mirror_env.ssil_enabled=false
		mirror_env.glow_enabled=false
		mirror_cam.environment=mirror_env
	interval-=dt
	dash_rate-=dt
	if interval<=.0:
		interval=.25 if game.screen=="cabin" else 1./[18.,30.,44.][w.quality]
		var tf=get_parent().global_transform
		mirror_cam.far=912. if game.course.ring else 3500.
		mirror_cam.global_transform=tf*Transform3D(Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-.061),Vector3(.0,.926,2.493) if prototype else Vector3(.0,1.131,2.476))
		mirror_env.fog_density=w.env.fog_density
		mirror_env.fog_light_color=w.env.fog_light_color
		mirror_env.ambient_light_energy=w.env.ambient_light_energy
		mirror_env.tonemap_exposure=w.env.tonemap_exposure*.82
		mirror_env.adjustment_saturation=w.env.adjustment_saturation
		mirror.render_target_update_mode=SubViewport.UPDATE_ONCE
	if dash_rate<=.0:
		dash_rate=1./58.
		if road:
			road_face.report(p,game)
			road_lcd.render_target_update_mode=SubViewport.UPDATE_ONCE
		else:
			lcd_face.update_dash(p,game)
			lcd.render_target_update_mode=SubViewport.UPDATE_ONCE
		if prototype or lc:
			tft_face.report(p,game)
			tft.render_target_update_mode=SubViewport.UPDATE_ONCE
	if road:
		centre_rate-=dt
		if centre_rate<=0.:
			centre_rate=.1
			centre_face.report(p,game)
			centre.render_target_update_mode=SubViewport.UPDATE_ONCE

func unbind():
	if drawable and mirror and is_instance_valid(mirror_surface):
		mirror_surface.material_override=null
		cabin.get_node("Spiegelflaeche").material_override=null
		cabin.get_node("SpiegelflaecheR").material_override=null
		cabin.get_node("Bildschirm").material_override=null
		if road:cabin.get_node("Mittelschirm").material_override=null
		if prototype or lc:wheel_panel.material_override=null

func _exit_tree():
	unbind()
