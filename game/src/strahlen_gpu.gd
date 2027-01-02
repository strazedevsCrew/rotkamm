extends RefCounted
# All RenderingDevice operations and frame history live on the render thread.
const H=RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
const R=RenderingDevice.DATA_FORMAT_R8_UNORM
const USAGE=RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT|RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
const SRC="res://shaders/strahlen/"
const ZERO={"reflections":0.,"shadows":0.,"light":0.,"build":0.}
var rd:RenderingDevice
var as_tree=preload("res://src/strahlen_baum.gd").new()
var shaders:={}
var pipelines:={}
var images:={}
var frame_ubo:=RID()
var sampler:=RID()
var linear:=RID()
var size:=Vector2i.ZERO
var low:=Vector2i.ZERO
var last_depth:=RID()
var eye:=Transform3D.IDENTITY
var old_scale:=Vector2.ZERO
var frame:=0
var valid:=false
var ok:=false
var live:=false
var bits:=0
var q:=0
var env:Environment
var sun:DirectionalLight3D
var contact:=false
var light_data:=PackedFloat32Array()
var pane:=Rect2()
var pending:=[]
var ms:=ZERO.duplicate()
var count:=0
var samples:=0
var wrappers:=[]
var parity:=0
var staged:=[]
var rebind:=false
var dense:=false
const SKY=Vector2i(768,384)
var sky_map:=RID()
var blank:=RID()
var repeat:=RID()
var panorama:=RID()
var cloud:=RID()
var wind:=.0
var cabin:=.0
var steps:=0
var row:=0
var last_sun:=Vector4.ZERO
var last_cloud:=RID()
var last_steps:=-1
var sources:=[]
var texture_set:=[]
var tiled:=RID()

func source(name_:String)->String:
	return FileAccess.get_file_as_string(SRC+name_+".glslinc")+"\n"

func compile_program(label:String,s:String)->bool:
	var source_code=RDShaderSource.new()
	source_code.source_compute=s
	var spv=rd.shader_compile_spirv_from_source(source_code)
	if !spv.compile_error_compute.is_empty():
		push_error("Strahlen "+label+" "+spv.compile_error_compute)
		return false
	var shader=rd.shader_create_from_spirv(spv,"Strahlen "+label)
	if !shader:return false
	shaders[label]=shader
	pipelines[label]=rd.compute_pipeline_create(shader)
	return pipelines[label].is_valid()

func init(textures:Array):
	rd=RenderingServer.get_rendering_device()
	as_tree.rd=rd
	wrappers=textures
	var base=source("basis")
	var query=base+source("treffer")
	var kernel=source("strahl")
	for pass_name in ["MIRROR","SUN","LIGHT","GLOSS"]:
		if !compile_program(pass_name,query+"#define "+pass_name+"\n"+kernel):return
	for pass_name in ["filter","ausgabe","speicher","himmel"]:
		if !compile_program(pass_name,base+source(pass_name)):return
	if !compile_program("falten",source("falten")):return
	as_tree.fold_shader=shaders.falten
	as_tree.fold_pipeline=pipelines.falten
	frame_ubo=rd.uniform_buffer_create(272)
	var state=RDSamplerState.new()
	sampler=rd.sampler_create(state)
	state.mag_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	state.min_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	linear=rd.sampler_create(state)
	state.repeat_u=RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	panorama=rd.sampler_create(state)
	state.repeat_v=RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	state.repeat_w=RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	repeat=rd.sampler_create(state)
	state.mip_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	state.max_lod=8.
	tiled=rd.sampler_create(state)
	var dummy=fmt(Vector2i.ONE,R)
	dummy.texture_type=RenderingDevice.TEXTURE_TYPE_3D
	blank=rd.texture_create(dummy,RDTextureView.new())
	sky_map=rd.texture_create(fmt(SKY,H),RDTextureView.new())
	ok=true

func clear_images():
	for t in wrappers:t.texture_rd_rid=RID()
	for r in staged:rd.free_rid(r)
	staged.clear()
	rebind=false
	for r in images.values():rd.free_rid(r)
	images.clear()
	valid=false
	last_depth=RID()

func reset():
	pending.clear()
	sources.clear()
	texture_set.clear()
	dense=false
	as_tree.free_all()
	valid=false
	count=0
	samples=0

func dispose():
	ok=false
	reset()
	clear_images()
	wrappers.clear()
	for pipeline in pipelines.values():
		if pipeline:rd.free_rid(pipeline)
	for shader in shaders.values():rd.free_rid(shader)
	for r in [frame_ubo,sampler,linear,panorama,repeat,tiled,blank,sky_map]:
		if r:rd.free_rid(r)
	env=null
	sun=null

func config(mode:int,level:int,environment:Environment,sunlight:DirectionalLight3D,native_contact:bool):
	bits=mode
	q=level
	env=environment
	sun=sunlight
	contact=native_contact
	ms=ZERO.duplicate()
	valid=false
	if !mode:
		clear_images()
		reset()

func queue(packet:Array,lighting:PackedFloat32Array,field:RID,time:float,layers:int,inside:=0.):
	cabin=inside
	# Never replace a material texture while Forward+ is drawing. Its cached
	# descriptor set may still be bound by the transparent pass.
	if rebind:
		wrappers[0].texture_rd_rid=images.coat
		wrappers[1].texture_rd_rid=images.glass
		for r in staged:rd.free_rid(r)
		staged.clear()
		rebind=false
	pending.append(packet)
	light_data=lighting
	cloud=RenderingServer.texture_get_rd_texture(field) if field else blank
	wind=time
	steps=layers if cloud!=blank else 0

func fmt(dim:Vector2i,format:int,array:bool=false)->RDTextureFormat:
	var f=RDTextureFormat.new()
	f.width=dim.x
	f.height=dim.y
	f.format=format
	f.usage_bits=USAGE|RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	if array:f.texture_type=RenderingDevice.TEXTURE_TYPE_2D_ARRAY
	return f

func image_buffer(name_:String,format:int=H):
	var f=fmt(low,format)
	images[name_]=rd.texture_create(f,RDTextureView.new())
	rd.texture_clear(images[name_],Color(0,0,0,0),0,1,0,1)

func resize(dim:Vector2i,depth:RID):
	var div:int=[4,3,2][q]
	# Dense forest sectors increase traversal costs. Hysteresis prevents
	# reallocating on each crossing of a tile boundary.
	if count>3400:dense=true
	elif count<2200:dense=false
	var scaled=(dim+Vector2i.ONE*(div-1))/div
	if dense:scaled=(scaled*4+Vector2i.ONE*4)/5
	if dim==size and low==scaled and last_depth==depth:return
	staged.append_array(images.values())
	images.clear()
	valid=false
	size=dim
	low=scaled
	last_depth=depth
	for name_ in ["glass","coat","rr","rl","rs","lit","r0","r1","l0","l1","n0","n1"]:image_buffer(name_)
	for name_ in ["s0","s1"]:image_buffer(name_,RenderingDevice.DATA_FORMAT_R16_SFLOAT)
	for entry in [["dummy",H,false],["byte",R,false],["array",R,true]]:
		images[entry[0]]=rd.texture_create(fmt(Vector2i.ONE,entry[1],entry[2]),RDTextureView.new())
	images.gloss=rd.texture_create(fmt(size if q==2 else Vector2i.ONE,H),RDTextureView.new())
	rebind=true

func target(b:RenderSceneBuffersRD,scope:String,id:String,format:int,array:bool=false)->RID:
	if !b.has_texture(scope,id):
		var f=fmt(size,format,array)
		if id=="ssr":
			var v=mini(size.x,size.y)
			while v>1:
				f.mipmaps+=1
				v/=2
		b.create_texture_from_format(scope,id,f,RDTextureView.new(),true)
	if id=="ssr":return b.get_texture_slice(scope,id,0,0,1,1)
	return b.get_texture(scope,id)

func dispatch(key:String,dim:Vector2i,textures:Array,outputs:Array,trace:bool=false):
	var uniforms:Array[RDUniform]=[]
	var list=[[RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER,frame_ubo]]
	for i in textures.size():
		if trace and i==2:
			list.append([RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE,as_tree.top])
			list.append([RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,as_tree.materials])
			list.append([RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER,as_tree.attributes])
		var bilinear=key=="filter" and i in [5,6,7]
		var sample_state=linear if bilinear else sampler
		if key=="himmel" and i==2:sample_state=repeat
		if trace and i==3:sample_state=panorama
		if trace and i==2:sample_state=linear
		list.append([RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,sample_state,textures[i]])
	if trace:list.append([RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,texture_set])
	for out in outputs:list.append([RenderingDevice.UNIFORM_TYPE_IMAGE,out])
	if key=="ausgabe":list.append([RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE,sampler,images.gloss])
	for i in list.size():
		var u=RDUniform.new()
		u.binding=i
		u.uniform_type=list[i][0]
		if list[i][1] is Array:
			for tex in list[i][1]:
				u.add_id(tiled)
				u.add_id(tex)
		else:u.add_id(list[i][1])
		if list[i].size()>2:u.add_id(list[i][2])
		uniforms.append(u)
	var set0=UniformSetCacheRD.get_cache(shaders[key],0,uniforms)
	if !set0:return
	var cl=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl,pipelines[key])
	rd.compute_list_bind_uniform_set(cl,set0,0)
	rd.compute_list_dispatch(cl,(dim.x+7)/8,(dim.y+7)/8,1)
	rd.compute_list_end()

func matrix(v:PackedFloat32Array,t:Transform3D):
	for a in [t.basis.x,t.basis.y,t.basis.z,t.origin]:
		v.append_array([a.x,a.y,a.z,0.])
	v[v.size()-1]=1.

func camera(data:RenderSceneData,half:bool):
	var t=data.get_cam_transform()
	var proj=data.get_cam_projection()
	var params=PackedFloat32Array()
	matrix(params,t)
	matrix(params,eye.affine_inverse())
	var keep=valid and eye.origin.distance_squared_to(t.origin)<16. and eye.basis.z.dot(t.basis.z)>.94
	# RenderSceneData is already Y-flipped and reversed-Z, unlike Camera3D.
	params.append_array([1./proj.x.x,1./proj.y.y,proj.w.z,proj.z.z,old_scale.x,old_scale.y,float(keep),float(frame%256)])
	params.append_array(light_data)
	params.append_array([size.x,size.y,low.x,low.y,bits,q,float(!half),float(contact),pane.position.x,pane.position.y,pane.end.x,pane.end.y])
	var now=Vector4(light_data[0],light_data[1],light_data[2],light_data[3])
	var fresh=!valid or now.distance_to(last_sun)>.04 or last_cloud!=cloud or last_steps!=steps
	row=0 if fresh else frame%16*(SKY.y/16)
	params.append_array([wind,steps,row,cabin,proj.z.x,proj.z.y,0.,0.])
	last_cloud=cloud
	last_sun=now
	last_steps=steps
	rd.buffer_update(frame_ubo,0,params.size()*4,params.to_byte_array())
	eye=t
	old_scale=Vector2(proj.x.x,proj.y.y)
	frame+=1
	return fresh

func times():
	var stamps={}
	for i in rd.get_captured_timestamps_count():
		var name_=rd.get_captured_timestamp_name(i)
		if name_.begins_with("Strahlen/"):stamps[name_.substr(9)]=rd.get_captured_timestamp_gpu_time(i)
	if stamps.size()!=8:return
	var result=ZERO.duplicate()
	var prev=stamps.start
	for key in ["build","reflections","shadows","light","filter"]:
		var dt=maxf(0.,(stamps[key]-prev)*1e-6)
		prev=stamps[key]
		if key=="filter":
			# Shared filter cost is split over the enabled effects.
			var share=dt/(int(bool(bits&1))+int(bool(bits&2))+int(bool(bits&4)))
			if bits&1:result.reflections+=share
			if bits&2:result.shadows+=share
			if bits&4:result.light+=share
		else:result[key]=dt
	var copy=maxf(0.,(stamps.end-stamps.copy)*1e-6)
	if bits&1:result.reflections+=copy
	elif bits&4:result.light+=copy
	ms=result
	samples+=1

func toggle(on:bool):
	if bits&1:env.ssr_enabled=on
	if bits&4 or (bits&2 and !contact):
		env.ssao_enabled=on
		env.ssil_enabled=on
	if bits&2 and contact and is_instance_valid(sun):sun.set_allow_contact_shadows(!on)

func render(t:int,data:RenderData):
	if !ok or !bits:return
	var b:RenderSceneBuffersRD=data.get_render_scene_buffers()
	if !b or b.get_view_count()!=1 or data.get_environment()!=env.get_rid():return
	if t==CompositorEffect.EFFECT_CALLBACK_TYPE_POST_OPAQUE:
		if !live:return
		toggle(false)
		live=false
		rd.capture_timestamp("Strahlen/copy")
		if bits&5:
			dispatch("speicher",low,[last_depth,b.get_texture("forward_clustered","normal_roughness"),b.get_color_layer(0)],[images.lit])
		rd.capture_timestamp("Strahlen/end")
		valid=true
		return
	if !b.has_texture("forward_clustered","normal_roughness") or light_data.is_empty():return
	times()
	rd.capture_timestamp("Strahlen/start")
	var ready=!as_tree.instances.is_empty()
	for packet in pending:
		ready=as_tree.update(packet)
		pane=packet[3]
		if packet[5]!=null:
			sources=packet[5]
			texture_set=[]
			for tex in sources:
				var rid=RenderingServer.texture_get_rd_texture(tex.get_rid(),true) if tex else RID()
				texture_set.append(rid if rid else sky_map)
	pending.clear()
	count=as_tree.instances.size()
	if !ready:
		if count>0:print("TLAS failure ",count)
		return
	resize(b.get_internal_size(),b.get_depth_layer(0))
	var half=b.has_texture("rb_ssr","final")
	var fresh=camera(data.get_render_scene_data(),half)
	rd.capture_timestamp("Strahlen/build")
	var common=[last_depth,b.get_texture("forward_clustered","normal_roughness")]
	if bits&5:dispatch("himmel",SKY if fresh else Vector2i(SKY.x,SKY.y/16),common+[cloud],[sky_map])
	var inputs=common+[images.lit,sky_map]
	if bits&1:
		dispatch("MIRROR",low,inputs,[images.rr,images.glass],true)
		if q==2:dispatch("GLOSS",size,inputs,[images.gloss],true)
	rd.capture_timestamp("Strahlen/reflections")
	if bits&2:dispatch("SUN",low,inputs,[images.rs],true)
	rd.capture_timestamp("Strahlen/shadows")
	if bits&4:dispatch("LIGHT",low,inputs,[images.rl],true)
	rd.capture_timestamp("Strahlen/light")
	var old=str(parity)
	parity=1-parity
	var swap=str(parity)
	var prior=[]
	var result=[]
	for key in ["r","s","l","n"]:
		prior.append(images[key+old])
		result.append(images[key+swap])
	dispatch("filter",low,common+[images.rr,images.rs,images.rl]+prior,result+[images.coat])
	var ssr=images.dummy
	var mip=images.byte
	var ao=images.byte
	var il=images.dummy
	var sun_mask=images.array
	if bits&1:
		ssr=target(b,"rb_ssr","final" if half else "ssr",H)
		if !half:mip=target(b,"rb_ssr","mip_level",R)
	if bits&4 or (bits&2 and !contact):
		ao=target(b,"rb_ssao","final",R)
		il=target(b,"rb_ssil","final",H)
	if bits&2 and contact:sun_mask=target(b,"rb_sscs","sscs",R,true)
	dispatch("ausgabe",size,common+result,[ssr,mip,ao,il,sun_mask])
	rd.capture_timestamp("Strahlen/filter")
	toggle(true)
	live=true
