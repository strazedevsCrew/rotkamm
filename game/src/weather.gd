extends Node3D

const Air=preload("res://src/air.gd")
var probe:=ReflectionProbe.new()
var probe_valid:=false
var probe_wet:=-1.
var probe_time:=-1.
var probe_angle:=Vector3.ZERO
var wind:=Vector3.ZERO
var env := Environment.new()
var sun := DirectionalLight3D.new()
var backdrop:WorldEnvironment
var sky_mat := ShaderMaterial.new()
var asphalt := ShaderMaterial.new()
var apron: ShaderMaterial
var render_height:=0
# AMD FSR joins several pictures into one. It smooths leaves, wires and shadows better than
# multisampling and may draw fewer pixels for it. FSR 4 on a Radeon that can do it, FSR 2
# anywhere else. -1: chosen by the quality level.
const FSR=["Aus","Nativ","Ultra-Qualität","Qualität","Ausgewogen","Leistung"]
const FSR_SCALE=[1.,1.,.77,.667,.588,.5]
const FSR4=6 # Viewport.SCALING_3D_MODE_FSR4, unknown to the official engine
var fsr:=-1
var lit_mats:=[] # everything with baked light
var fsr_old:=false # tests compare both
var landscape := ShaderMaterial.new()
var lake := ShaderMaterial.new()
var spray := GPUParticles3D.new()
var threed := ImageTexture3D.new()
var wet := 0.13
var rain := 0.0
var time := 0.0
var weather := 0
var quality:=1
var sun_dir := Vector3(.456,.568,-.778).normalized()
var cloud_mats=[]
var lens:ColorRect
var ssr:=true
var gi:=true
var bloom:=true
var clouds:=true
var shadows:=true
# "Wetter": clear air in the sun, mist only with rain.
const FOG=["Aus","Wetter","Leicht","Dicht"]
const Strahlen=preload("res://src/strahlen.gd")
const RAYS=["Aus","Spiegelungen","+ Schatten","Alles"]
var rays:=0
var tracer:Node
var fog_level:=1
var fog_shown:=false
var banks:Array=[]
var mist:=ShaderMaterial.new()
var mist_flow:=Vector3.ZERO
var view_wet:float=0.
var _last_light := -1.0

func tex(id:String):
	return load("res://assets/surface/"+id+".png")

# Photo scans in the order of boden.gdshaderinc, packed by build/scans_packen.py.
const SCANS=["wiese","laub","moos","schotter","acker","fels","beton","asphalt","altasphalt","granit"]
static var scans:=[]
static func load_scans()->Array:
	if scans.is_empty():
		for kind in ["_c","_n"]:
			var images:Array[Image]=[]
			for id in SCANS:images.append(load("res://assets/boden/"+id+kind+".res"))
			var set_=Texture2DArray.new()
			set_.create_from_images(images)
			scans.append(set_)
	return scans

func init():
	var voxels=FileAccess.get_file_as_bytes("res://assets/clouds.dat")
	var images:Array[Image]=[]
	for i in 128:
		images.append(Image.create_from_data(128,128,false,Image.FORMAT_R8,voxels.slice(16384*i,16384*(i+1))))
	threed.create(Image.FORMAT_R8,128,128,128,false,images)
	sky_mat.shader=load("res://shaders/sky.gdshader")
	asphalt.shader=load("res://shaders/asphalt.gdshader")
	landscape.shader=load("res://shaders/landscape.gdshader")
	lake.shader=load("res://shaders/lake.gdshader")
	lake.set_shader_parameter("wave",tex("wave_n"))
	for pair in [["grime","weather"],["wave","wave_n"]]:
		asphalt.set_shader_parameter(pair[0],tex(pair[1]))
	landscape.set_shader_parameter("pattern",tex("weather"))
	load_scans()
	asphalt.set_shader_parameter("stencils",tex("ring_kreide"))
	for m in [asphalt,landscape]:
		m.set_shader_parameter("scan_c",scans[0])
		m.set_shader_parameter("scan_n",scans[1])
	apron=asphalt.duplicate()
	apron.set_shader_parameter("is_pit",true)
	cloud_mats=[sky_mat,asphalt,landscape,apron]
	for m in cloud_mats:
		m.set_shader_parameter("cloud_field",threed)
		m.set_shader_parameter("sun_dir",sun_dir)
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=sky_mat
	env.sky.process_mode=Sky.PROCESS_MODE_REALTIME
	env.sky.radiance_size=Sky.RADIANCE_SIZE_256
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution=.64
	env.ambient_light_color=Color("abbfd9")
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	# AgX keeps the colour in bright and dark places like a photo does.
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.8
	env.adjustment_enabled=true
	env.adjustment_saturation=1.075
	env.adjustment_contrast=1.06
	env.sdfgi_cascades=4
	env.sdfgi_min_cell_size=.49
	env.sdfgi_use_occlusion=true
	env.sdfgi_bounce_feedback=.564
	env.sdfgi_read_sky_light=true
	env.sdfgi_energy=2.5
	env.ssil_radius=2.731
	env.ssil_intensity=1.193
	env.ssil_sharpness=.746
	env.ssil_normal_rejection=.846
	env.ssr_max_steps=72
	env.ssr_depth_tolerance=.071
	env.ssr_fade_in=.49
	env.ssr_fade_out=1.17
	env.ssao_enabled=true
	env.ssao_radius=1.22
	env.ssao_intensity=2.23
	env.ssao_power=1.44
	env.ssao_light_affect=.04
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_bloom=.012
	env.glow_hdr_threshold=1.34
	env.glow_intensity=.255
	env.glow_strength=.83
	env.fog_enabled=true
	env.fog_mode=Environment.FOG_MODE_EXPONENTIAL
	env.fog_height=5.
	env.fog_height_density=0.
	env.fog_aerial_perspective=.41
	env.fog_sky_affect=.03
	env.fog_sun_scatter=.062
	backdrop=WorldEnvironment.new()
	backdrop.environment=env
	add_child(backdrop)
	sun.name="Sonne"
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1=.065
	sun.directional_shadow_split_2=.206
	sun.directional_shadow_split_3=.475
	sun.directional_shadow_blend_splits=true
	sun.shadow_bias=.046
	sun.shadow_normal_bias=.92
	sun.shadow_blur=1.2
	sun.light_indirect_energy=1.161
	sun.light_angular_distance=.0
	sun.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)
	sun.look_at(-sun_dir,Vector3.UP)
	prepare_probe()
	precipitation()
	configure()
	refresh()

func prepare_probe():
	probe.name="Umgebungsreflexion"
	probe.cull_mask=17
	probe.update_mode=ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode=ReflectionProbe.AMBIENT_DISABLED
	probe.intensity=.947
	probe.size=Vector3(139.,55.,139.)
	probe.blend_distance=9.
	probe.max_distance=195.
	probe.enable_shadows=false
	probe.box_projection=false
	if "reflection_mask" in probe:probe.set("reflection_mask",6)
	add_child(probe)

func track_reflections(position_world:Vector3,velocity:Vector2):
	if quality==0 and !ssr:
		probe.visible=false
		probe_valid=false
		return
	probe.visible=true
	var travel=position_world.distance_to(probe.global_position)
	var shift=travel>[47.,35.,26.][quality] and time-probe_time>.44
	var changed_sky=absf(rain-probe_wet)>.129 and time-probe_time>.312
	if !probe_valid or travel>64. or shift or changed_sky:
		probe.global_position=position_world+Vector3(velocity.x*.151,1.12,velocity.y*.151)
		# A small height adjustment also invalidates a stationary showroom capture.
		probe.position.y+=rain*.061
		probe_wet=rain
		probe_time=time
		probe_valid=true

func place_fog(course):
	for cloud in banks:cloud.free()
	banks.clear()
	asphalt.set_shader_parameter("ring",course.ring)
	landscape.set_shader_parameter("ring",course.ring)
	# A cool layer above the lake, patches among the trees and a low bank
	# across the downhill. The rock gallery stays free of local mist.
	mist.shader=preload("res://shaders/lake_mist.gdshader")
	mist.set_shader_parameter("field",threed)
	var anchors=[
		[65.,-43.,256.,28.,213.],[231.,24.,213.,27.,227.],
		[417.,-18.,209.,19.,166.],[917.,-19.,168.,20.,124.],
		[1081.,37.,143.,18.,134.],[1482.,28.,197.,19.,144.],
		[1761.,-33.,191.,27.,239.],[1923.,18.,183.,22.,204.],
		[2141.,-31.,193.,28.,164.],[2357.,13.,147.,23.,139.],
		[2692.,-29.,211.,26.,162.],[2906.,3.,163.,23.,187.],
		[3086.,-26.,199.,24.,156.]]
	if course.ring:
		anchors.clear()
		# Locally thicker patches descend with the road into Adenau and
		# collect below the wooded crests, away from exposed high ground.
		for s in [24.,501.,1328.,1556.,1885.,2441.,3028.,3641.,4130.,4461.,4732.,5300.,5796.,6524.,7209.,7641.,7942.,8116.,8571.,9104.,9447.,10167.,10966.,11849.,12311.,13070.,13784.,14243.,14635.,15140.,15677.,16549.,17245.,17965.,18452.,19076.,19898.,20370.]:
			anchors.append([s,sin(s*.51)*41.,243.+36.*sin(s*.17),24.+9.*sin(s*.7),239.+51.*sin(s*.34)])
	for k in anchors.size():
		var a=anchors[k]
		var volume=FogVolume.new()
		volume.name="Talnebel_%02d"%k
		volume.size=Vector3(a[2],a[3],a[4])
		volume.position=course.pos(a[0],.0,.0)+Vector3.UP*2.84
		var across=course.frame(a[0]).basis.x
		volume.position+=Vector3(across.x,.0,across.z)*a[1]
		volume.rotation.y=atan2(-across.z,across.x)
		volume.material=mist
		add_child(volume)
		banks.append(volume)
	configure_fog()

func configure_fog():
	var enabled=fog_level>1 or fog_level==1 and rain>.004
	env.volumetric_fog_enabled=enabled
	env.volumetric_fog_length=[99.,146.,191.][quality]
	env.volumetric_fog_detail_spread=1.617
	env.volumetric_fog_anisotropy=.371
	env.volumetric_fog_temporal_reprojection_enabled=true
	env.volumetric_fog_temporal_reprojection_amount=.631
	env.volumetric_fog_gi_inject=.151 if gi else .0
	env.volumetric_fog_ambient_inject=.834
	env.volumetric_fog_sky_affect=.341
	env.volumetric_fog_emission=Color("cadbec")
	sun.light_volumetric_fog_energy=.734
	for patch in banks:patch.visible=enabled
	fog_shown=enabled
	fog_light(rain)
	probe_valid=false

func fog_light(wetness:float):
	var storm=smoothstep(.0,.92,wetness)
	var global_density=[.0,.0027*storm,.0049+.00137*storm,.0129+.00154*storm][fog_level]
	env.volumetric_fog_density=global_density
	env.volumetric_fog_albedo=Color("d9e7f1").lerp(Color("becfdc"),storm)
	env.volumetric_fog_emission_energy=.02+storm*.06
	var local_density=[.0,.0070*storm,.0112+.0038*storm,.0244+.0057*storm][fog_level]
	if mist.shader:
		mist.set_shader_parameter("mist",local_density)
		mist.set_shader_parameter("color",Color("d6e5f1").lerp(Color("b1c8da"),storm))
	# Existing distance haze continues beyond the finite light volume.
	env.fog_density=lerpf(.00013,.00204,wetness)+[.0,.0,.00169,.00428][fog_level]

func configure():
	# The rays borrow the sun's own shadow settings. Hand them back before they change.
	if tracer:tracer.restore_sun()
	configure_fog()
	env.ssr_enabled=ssr
	env.sdfgi_enabled=gi
	env.glow_enabled=bloom
	sun.shadow_enabled=shadows
	sky_mat.set_shader_parameter("steps",[13,25,40][quality])
	sky_mat.set_shader_parameter("clouds",clouds)
	sun.directional_shadow_max_distance=[130.,230.,340.][quality]
	for m in lit_mats:shadow_end(m)
	RenderingServer.directional_shadow_atlas_set_size([4096,8192,8192][quality],false)
	RenderingServer.directional_soft_shadow_filter_set_quality([2,4,5][quality])
	RenderingServer.environment_set_ssao_quality([2,3,4][quality],quality<1,.5,2,50.,300.)
	env.ssr_max_steps=[40,72,100][quality]
	env.ssao_enabled=quality>0
	env.ssil_enabled=gi and quality>=2
	probe_valid=false
	env.sdfgi_min_cell_size=[.68,.49,.39][quality]
	env.sdfgi_cascades=[4,4,4][quality]
	var viewport=get_viewport()
	# FXAA softens every texture. With multisampling the edges are smooth already,
	# SMAA only touches what is left. Sharper mip levels or a sharpening filter
	# would turn leaves, grass and wet asphalt into single flickering pixels.
	viewport.use_taa=false
	viewport.texture_mipmap_bias=0.
	scale_view()
	trace()

# The light of the wood is baked, see waldlicht.gdshaderinc.
func wood_light(mats:Array):
	for m in mats:
		m.set_shader_parameter("waldlicht",load("res://assets/eifel/waldlicht.webp"))
		shadow_end(m)
		lit_mats.append(m)

func shadow_end(m:ShaderMaterial):
	var end=sun.directional_shadow_max_distance
	m.set_shader_parameter("schattenende",Vector2(end*sun.directional_shadow_fade_start,end))

func rays_possible()->bool:
	return Strahlen.supported()

# Light rays on the graphics card. The module is made when it is needed for the first time.
func trace():
	if !tracer:
		if rays==0 or !rays_possible() or !is_inside_tree():return
		tracer=Strahlen.new()
		tracer.name="Strahlen"
		tracer.add_to_group("strahlen")
		add_child(tracer)
		tracer.setup(get_parent(),env,sun,backdrop)
		var eye=get_viewport().get_camera_3d()
		if eye:tracer.attach(eye)
	tracer.configure(rays>0,rays>1 and shadows,rays>2,quality)

# A new track or car. Everything the rays can hit is collected again.
func retrace():
	if tracer:tracer.rebuild()

func scale_view():
	# Menus and instruments keep the sharpness of the window. Only the 3D picture
	# follows the chosen height. Without a choice, quality level 0 reduces it.
	var viewport=get_viewport()
	var ratio=[.82,1.,1.][quality]
	if render_height>0:ratio=clampf(float(render_height)/maxf(1.,viewport.size.y),.25,1.5)
	var level=fsr_level()
	var mode=Viewport.SCALING_3D_MODE_BILINEAR
	var smooth=[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][quality]
	var edges=Viewport.SCREEN_SPACE_AA_FXAA if quality==0 else Viewport.SCREEN_SPACE_AA_SMAA
	if level>0:
		# It always ends at the size of the window and brings its own edge smoothing.
		ratio=minf(ratio if render_height>0 else 1.,1.)*FSR_SCALE[level]
		mode=FSR4 if fsr4() else Viewport.SCALING_3D_MODE_FSR2
		smooth=Viewport.MSAA_DISABLED
		edges=Viewport.SCREEN_SPACE_AA_DISABLED
	elif ratio>1.2:
		# Each pixel already is the mean of several. Full smoothing on top cannot be seen.
		if quality>0:smooth=Viewport.MSAA_2X
		edges=Viewport.SCREEN_SPACE_AA_DISABLED
	elif ratio<.995 and render_height>0:mode=Viewport.SCALING_3D_MODE_FSR
	# Setting even the same value again restarts light and shadow for some pictures.
	if mode==Viewport.SCALING_3D_MODE_BILINEAR and viewport.scaling_3d_mode!=mode:viewport.scaling_3d_mode=mode
	if !is_equal_approx(viewport.scaling_3d_scale,ratio):viewport.scaling_3d_scale=ratio
	if viewport.msaa_3d!=smooth:viewport.msaa_3d=smooth
	if viewport.screen_space_aa!=edges:viewport.screen_space_aa=edges
	var sharp=.35 if level>0 else .6
	if !is_equal_approx(viewport.fsr_sharpness,sharp):viewport.fsr_sharpness=sharp
	if viewport.scaling_3d_mode!=mode:viewport.scaling_3d_mode=mode

# Only our own build of the engine has it, and only with a Radeon that can do it.
func fsr4()->bool:
	return !fsr_old and RenderingServer.has_method("is_fsr4_available") and RenderingServer.call("is_fsr4_available")

func fsr_name()->String:
	return "AMD FSR 4" if fsr4() else "AMD FSR 2"

func fsr_level()->int:
	return ([5,3,3] if fsr4() else [0,3,2])[quality] if fsr<0 else fsr

func attach_lens(holder:CanvasLayer):
	lens=ColorRect.new()
	lens.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens.material=ShaderMaterial.new()
	lens.material.shader=load("res://shaders/drops.gdshader")
	holder.add_child(lens)
	lens.visible=false

func precipitation():
	var proc=ParticleProcessMaterial.new()
	proc.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents=Vector3(19,2.,23)
	proc.direction=Vector3(-.135,-1.,.04)
	proc.spread=3.
	proc.initial_velocity_min=24.
	proc.initial_velocity_max=32.
	proc.gravity=Vector3(1.,-9.8,0.)
	proc.scale_min=.63
	proc.scale_max=1.03
	var mesh=QuadMesh.new()
	mesh.size=Vector2(.022,.652)
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color=Color(.84,.9,1.,.44)
	m.albedo_texture=tex("glint")
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.distance_fade_mode=BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance=.94
	m.distance_fade_max_distance=2.76
	m.vertex_color_use_as_albedo=true
	mesh.material=m
	spray.layers=2
	spray.name="Niederschlag"
	spray.emitting=false
	spray.amount=15500
	spray.lifetime=.67
	spray.local_coords=false
	spray.fixed_fps=60
	spray.visibility_aabb=AABB(Vector3(-48,-35,-48),Vector3(96,65,96))
	spray.transform_align=GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	spray.process_material=proc
	spray.draw_pass_1=mesh
	spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spray)

const WETNESS=[.13,.62,1.] # how wet the road gets in sun, rain and heavy rain
func target_rain()->float:
	return [0.,.54,1.][weather]

func set_instant(mode:int):
	weather=mode
	rain=target_rain()
	wet=WETNESS[mode]
	_last_light=-1.
	refresh()

func refresh():
	var r=rain
	var storm=clampf(r*1.35,0.,1.)
	if absf(_last_light-r)>.0005:
		_last_light=r
		sun.light_energy=lerpf(2.1,.22,storm)
		sun.light_color=Color("ffe0b6").lerp(Color("becdea"),storm)
		sun.shadow_opacity=lerpf(.94,.48,storm)
		# Without the indirect light of the scene the sky has to fill the shadows alone.
		env.ambient_light_energy=lerpf(1.45,1.2,storm)
		env.fog_light_color=Color("aec6df").lerp(Color("a0b4c6"),storm)
		env.fog_light_energy=lerpf(.687,.53,storm)
		if (fog_level>1 or fog_level==1 and r>.004)!=fog_shown:configure_fog()
		fog_light(r)
		env.tonemap_exposure=lerpf(1.8,2.0,storm)
		env.adjustment_saturation=lerpf(1.2,1.08,storm)
		sky_mat.set_shader_parameter("wet",storm)
		landscape.set_shader_parameter("wet",r)
		lake.set_shader_parameter("wet",r)
	for m in [asphalt,apron]:
		m.set_shader_parameter("wet",wet)
		m.set_shader_parameter("rain",rain)
	for m in cloud_mats:m.set_shader_parameter("wind_time",time)

func tick(delta:float,cam:Camera3D,speed:float,cover:float,on_track:bool):
	time+=delta
	rain=move_toward(rain,target_rain(),delta*.66)
	var goal:float=WETNESS[weather]
	wet=move_toward(wet,goal,delta*(.32 if goal>wet else .164))
	refresh()
	wind=Air.wind(time,rain,cover)
	if fog_level>0 and mist.shader:
		mist_flow+=Vector3(wind.x,.035,wind.z)*delta*.731
		mist.set_shader_parameter("flow",mist_flow)
	var strength=rain*(1.-cover)
	if strength>.005:
		spray.process_material.direction=(Vector3.DOWN*26.+wind).normalized()
		spray.process_material.gravity=wind*.874+Vector3.DOWN*9.81
	spray.global_position=cam.global_position+Vector3.UP*11.41-cam.global_basis.z*(9.+maxf(speed,0.)*.29)
	spray.emitting=strength>.008
	spray.amount_ratio=clampf(strength*(.85 if quality>0 else .44),0.,1.)
	view_wet=move_toward(view_wet,strength,delta*.72)
	if lens:
		lens.visible=on_track and view_wet>.023
		if lens.visible:
			lens.material.set_shader_parameter("amount",view_wet)
			lens.material.set_shader_parameter("motion",minf(1.,absf(speed)*.019))
