extends Node
# Camera-local Forward+ ray queries. No project or imported resource is saved.
const Scene=preload("res://src/strahlen_szene.gd")
const GPU=preload("res://src/strahlen_gpu.gd")
const CONTACT="rendering/lights_and_shadows/contact_shadow/enabled"
const WEATHER=["ambient_light_energy","fog_density","fog_light_color","fog_light_energy","tonemap_exposure","adjustment_saturation","volumetric_fog_enabled","volumetric_fog_density","volumetric_fog_albedo","volumetric_fog_emission_energy","sdfgi_enabled","sdfgi_min_cell_size","sdfgi_cascades","glow_enabled"]
class Pass extends CompositorEffect:
	var gpu
	func _render_callback(t:int,data:RenderData):
		gpu.render(t,data)

var scene=Scene.new()
var gpu
var source:Environment
var local:Environment
var sun:DirectionalLight3D
var world:WorldEnvironment
var camera:Camera3D
var original_env:Environment
var original_fx:Compositor
var effects:Compositor
var wrappers:=[]
var bits:=0
var quality:=1
var enabled:=false
var native_contact:=false
var shadow_state:=[]
var variants:={}
var attached:={}

static func supported()->bool:
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan":return false
	var rd=RenderingServer.get_rendering_device()
	return rd!=null and rd.has_feature(RenderingDevice.SUPPORTS_RAY_QUERY)

# 1 while the picture is taken from inside a car.
func seated()->float:
	var cars=scene.root.get("cars") if scene.root else null
	if cars is Array:
		for c in cars:
			if is_instance_valid(c) and c.cockpit and c.cockpit.active:return 1.
	return 0.

func setup(root:Node3D,env:Environment,sunlight:DirectionalLight3D,world_env:WorldEnvironment):
	if gpu:shutdown()
	scene.root=root
	source=env
	sun=sunlight
	world=world_env
	process_priority=100
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_process(false)
	if !supported():return
	# Only our own engine leaves the mask of the rays alone, see build/motor. Elsewhere the
	# shadow has to go through the ambient light, which doubles it under trees.
	native_contact=ProjectSettings.get_setting(CONTACT,false) and RenderingServer.has_method("is_fsr4_available")
	gpu=GPU.new()
	wrappers=[Texture2DRD.new(),Texture2DRD.new()]
	RenderingServer.call_on_render_thread(gpu.init.bind(wrappers))
	root.get_tree().node_added.connect(scene.added)
	root.get_tree().node_removed.connect(scene.removed)

func attach(cam:Camera3D):
	if camera==cam:return
	if enabled:stop()
	camera=cam
	if bits and gpu and is_instance_valid(camera):start()

func configure(reflections:bool,shadows:bool,light:bool,level:int):
	var flags=int(reflections)+int(shadows)*2+int(light)*4
	var old=bits
	if enabled and !flags:stop()
	bits=flags
	quality=clampi(level,0,2)
	if !gpu or !bits or !is_instance_valid(camera):return
	if !enabled:start()
	else:
		if old&1 and !(bits&1):restore()
		if old&2 and !(bits&2):restore_sun()
		prepare()

func start():
	original_env=camera.environment
	original_fx=camera.compositor
	effects=Compositor.new()
	var list:Array[CompositorEffect]=[]
	var old=original_fx if original_fx else (world.compositor if is_instance_valid(world) else null)
	if old:list.append_array(old.compositor_effects)
	for i in 2:
		var fx=Pass.new()
		fx.gpu=gpu
		fx.effect_callback_type=i
		fx.needs_normal_roughness=true
		fx.access_resolved_depth=true
		fx.access_resolved_color=i==1
		list.append(fx)
	effects.compositor_effects=list
	enabled=true
	camera.compositor=effects
	prepare()
	rebuild()
	set_process(true)

func prepare():
	local=source.duplicate()
	if bits&1:local.ssr_enabled=false
	var fallback=bits&2 and !native_contact
	if bits&4 or fallback:
		local.ssao_enabled=false
		local.ssil_enabled=false
		local.set_ssao_direct_light_affect(1. if fallback else .13)
		local.set_ssao_ao_channel_affect(1.)
	if bits&2:
		if shadow_state.is_empty():shadow_state=[sun.shadow_enabled,sun.directional_shadow_mode,sun.get_allow_contact_shadows(),sun.shadow_normal_bias,sun.directional_shadow_split_1]
		sun.shadow_enabled=true
		sun.set_allow_contact_shadows(native_contact)
		sun.set_param(Light3D.PARAM_CONTACT_SHADOW_BLUR,-1. if native_contact else 1.)
		# Retain a near raster split for animated figures and a far split for
		# tree cards outside the TLAS. Keep the game's normal offset at low sun.
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_split_1=.17
		# Cars, rails and posts get their edges from the rays. What is left, the soft shadow of
		# the trees, needs a quarter of the map and a quarter of the time.
		if native_contact:RenderingServer.directional_shadow_atlas_set_size(4096,false)
		sun.shadow_normal_bias=shadow_state[3]
	camera.environment=local
	RenderingServer.call_on_render_thread(gpu.config.bind(bits,quality,local,sun,native_contact))

func restore_sun():
	if !shadow_state.is_empty() and is_instance_valid(sun):
		sun.shadow_enabled=shadow_state[0]
		sun.directional_shadow_mode=shadow_state[1]
		sun.set_allow_contact_shadows(shadow_state[2])
		sun.set_param(Light3D.PARAM_CONTACT_SHADOW_BLUR,1.)
		sun.shadow_normal_bias=shadow_state[3]
		sun.directional_shadow_split_1=shadow_state[4]
	shadow_state=[]

func stop():
	set_process(false)
	enabled=false
	scene.running=false
	restore_sun()
	restore()
	if is_instance_valid(camera):
		if camera.environment==local:camera.environment=original_env
		if camera.compositor==effects:camera.compositor=original_fx
	effects=null
	local=null
	RenderingServer.call_on_render_thread(gpu.config.bind(0,quality,null,null,false))
	scene.near.clear()
	scene.nodes.clear()
	scene.deformed.clear()
	scene.shape_cache.clear()
	scene.paints.clear()
	scene.pending.clear()
	scene.meshes.clear()
	scene.textures.clear()
	scene.texture_slots.clear()
	scene.users.clear()
	scene.unused.clear()
	scene.damage.clear()
	scene.last_damage.clear()
	scene.retired.clear()
	scene.geo.clear()
	scene.changes.clear()

func shutdown():
	if !gpu:return
	if enabled:stop()
	if is_instance_valid(scene.root) and scene.root.is_inside_tree():
		var tree=scene.root.get_tree()
		tree.node_added.disconnect(scene.added)
		tree.node_removed.disconnect(scene.removed)
	RenderingServer.call_on_render_thread(gpu.dispose)
	wrappers=[]
	gpu=null

func _exit_tree():
	shutdown()

func refresh(mesh:MeshInstance3D):
	if enabled and is_instance_valid(mesh):scene.refresh(mesh)

func rebuild():
	if !enabled:return
	restore()
	scene.reset(scene.root)
	RenderingServer.call_on_render_thread(gpu.reset)

func active()->bool:
	return enabled and gpu!=null and gpu.ok

func gpu_ms()->Dictionary:
	return gpu.ms.duplicate() if active() else GPU.ZERO.duplicate()

func stats()->Dictionary:
	if !active():return {"instances":0,"blas":0,"samples":0,"passes":0}
	return {"instances":gpu.count,"blas":gpu.as_tree.blas.size(),"samples":gpu.samples,"passes":scene.rounds,"size":gpu.size,"trace":gpu.low,"pending":scene.pending.size(),"materials":attached.size()}

# The engine adds a second probe-only coat after SSR. Redirect its Fresnel
# contribution to the filtered ray result. Transparent panes need a primary ray.
func variant(shader:Shader,glass:bool)->Shader:
	if variants.has(shader):return variants[shader]
	var v=Shader.new()
	var s=shader.code.replace("void fragment()", "uniform sampler2D rt_lack : filter_linear, repeat_disable;\nuniform vec3 rt_auge;\nvoid fragment()")
	var code="""
	if (distance(INV_VIEW_MATRIX[3].xyz,rt_auge)<.025){
		vec4 rt=textureLod(rt_lack,SCREEN_UV,0.);
		float face=clamp(abs(dot(NORMAL,VIEW)),0.,1.);
		float f=mix(.04,1.,pow(1.-face,5.))*CLEARCOAT*rt.a;
		CLEARCOAT*=1.-rt.a;
		ALBEDO*=1.-f;
		EMISSION+=rt.rgb*f;
"""
	if glass:code+="		RADIANCE=rt;\n"
	v.code=s.left(s.rfind("}"))+code+"	}\n}\n"
	variants[shader]=v
	return v

func coat():
	for m in scene.paints:
		# Preserve the engine's full geometric-normal Fresnel, substrate F0
		# correction and direct clearcoat on car paint. SSR drives the base.
		if scene.paints[m].resource_path.ends_with("/paint.gdshader"):continue
		if !attached.has(m):
			var old=scene.paints[m]
			var glass=old.resource_path.ends_with("/glass.gdshader")
			attached[m]=old
			m.shader=variant(old,glass)
			m.set_shader_parameter("rt_lack",wrappers[int(glass)])
		m.set_shader_parameter("rt_auge",camera.global_position)

func restore():
	for m in attached:
		m.set_shader_parameter("rt_lack",null)
		m.shader=attached[m]
	attached.clear()

func _process(_delta:float):
	if !enabled:return
	if !is_instance_valid(camera) or !is_instance_valid(sun) or !is_instance_valid(scene.root) or !scene.root.is_inside_tree():
		stop()
		return
	if !gpu.ok or !camera.is_inside_tree() or !camera.is_current():return
	for p in WEATHER:
		if local.get(p)!=source.get(p):local.set(p,source.get(p))
	var v=sun.global_basis.z.normalized()
	var c=sun.light_color.srgb_to_linear()*sun.light_energy
	var wet=.0
	var wind=.0
	var steps=0
	var field=RID()
	if source.sky and source.sky.sky_material is ShaderMaterial:
		var w=source.sky.sky_material.get_shader_parameter("wet")
		if w!=null:wet=w
		var m=source.sky.sky_material
		var cloud=m.get_shader_parameter("cloud_field")
		if cloud is Texture3D and m.get_shader_parameter("clouds"):
			field=cloud.get_rid()
			wind=float(m.get_shader_parameter("wind_time"))
			steps=clampi(int(m.get_shader_parameter("steps")),8,56)
	var packet=scene.frame(camera,quality)
	if bits&1:coat()
	RenderingServer.call_on_render_thread(gpu.queue.bind(packet,PackedFloat32Array([v.x,v.y,v.z,wet,c.r,c.g,c.b,sun.shadow_opacity]),field,wind,steps,seated()))
