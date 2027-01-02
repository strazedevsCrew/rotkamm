extends RefCounted
# Main thread only. Scan static sectors incrementally, track the live subset every frame.
const CAR=2
const CAB=4
const BUDGET=2400
const WOOD=["Fichte0","Fichte1","Fichte2","Kiefer0","Buche0","Buche1","Buche2","Eiche0","Strauch0","Strauch1"]
var root:Node3D
var nodes:=[]
var cursor:=0
var rounds:=0
var near:={}
var meshes:={}
var users:={}
var unused:={}
var pending:={}
var changes:=[]
var geo:=[]
var retired:=[]
var serial:=0
var triangles:=0
var trees:=[]
var paints:={}
var averages:={}
const BOARDS=["sponsor","title","start","flag","ring_tafeln"]
const SLOTS=12
var textures:=[]
var texture_slots:={}
var bindings_changed:=false
var deformed:={}
var shape_cache:={}
var damage:={}
var last_damage:={}
var damage_batches:=0
const DAMAGE_INTERVAL=200
var horizon:=160.
var eye:=Vector3.ZERO
var layers:=15
var glass_rect:=Rect2()
var cam:Camera3D
var running:=false

func reset(scene:Node3D):
	root=scene
	running=true
	nodes=root.find_children("*","MultiMeshInstance3D",true,false)
	nodes.append_array(root.find_children("*","MeshInstance3D",true,false))
	cursor=nodes.size()
	rounds=0
	near.clear()
	meshes.clear()
	users.clear()
	unused.clear()
	pending.clear()
	paints.clear()
	averages.clear()
	texture_slots.clear()
	textures.clear()
	textures.resize(SLOTS)
	bindings_changed=true
	deformed.clear()
	shape_cache.clear()
	damage.clear()
	last_damage.clear()
	changes.clear()
	retired.clear()
	geo.clear()
	if trees.is_empty():
		for wide in [false,true]:trees.append(crown(wide))
		# Nordschleife: one simple crown per species of wald.glb, inside the
		# real one: otherwise the outer leaves would stand in the shadow of their own stand-in.
		var size=JSON.parse_string(FileAccess.get_file_as_string("res://assets/eifel/wald.json"))
		for k in WOOD.size():trees.append(natural(k<4,size[WOOD[k]].hoehe*.94,size[WOOD[k]].radius*.68,k>7))

# Tapered layered crown with a separate trunk instead of opaque alpha cards.
func crown(wide:bool)->ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in 4:
		var y=[-.85,2.,5.,8.][band]
		var r=[.23,2.7,2.4,1.87][band]
		if wide and band:r=[.23,3.8,4.7,3.7][band]
		var top=[6.,9.,12.,15.][band]
		for j in 9:
			var a=Vector3.RIGHT.rotated(Vector3.UP,j*TAU/9.+band)*r
			var b=a.rotated(Vector3.UP,TAU/9.)
			var p=a+Vector3.UP*(y+(j%3)*.28)
			var q=b+Vector3.UP*(y+((j+1)%3)*.28)
			for v in [p,q,Vector3.UP*top,p,Vector3.UP*(y-.52),q]:st.add_vertex(v)
	st.generate_normals()
	var mesh=st.commit()
	var m=StandardMaterial3D.new()
	m.albedo_color=Color("466131" if wide else "24432c")
	mesh.surface_set_material(0,m)
	return mesh

func natural(conifer:bool,height:float,radius:float,bush:bool)->ArrayMesh:
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings=[[.14,.62],[.34,.95],[.62,.6],[1.,.02]] if conifer else [[.26,.35],[.46,.92],[.74,.98],[1.,.2]]
	if bush:rings=[[0.,.7],[.35,1.],[.7,.8],[1.,.2]]
	else:rings=[[-.03,.05],[rings[0][0],.045]]+rings
	for i in rings.size()-1:
		for j in 8:
			var q=[]
			for c in [[i,j],[i,j+1],[i+1,j],[i+1,j+1]]:
				var r=rings[c[0]]
				var wave=1.+.16*sin(c[1]%8*2.4+c[0]*1.9)
				q.append(Vector3.RIGHT.rotated(Vector3.UP,c[1]*TAU/8.)*radius*r[1]*wave+Vector3.UP*height*r[0])
			for v in [q[0],q[2],q[1],q[1],q[2],q[3]]:st.add_vertex(v)
	st.generate_normals()
	var mesh=st.commit()
	var m=StandardMaterial3D.new()
	m.albedo_color=Color("24432c" if conifer else "3f5a2b")
	mesh.surface_set_material(0,m)
	return mesh

func added(o:Node):
	if running and (o is MeshInstance3D or o is MultiMeshInstance3D) and root.is_ancestor_of(o):
		nodes.append(o)
		pending[o.get_instance_id()]=o

func removed(o:Node):
	if !running:return
	last_damage.erase(o.get_instance_id())
	damage.erase(o.get_instance_id())
	if !(o is MeshInstance3D or o is MultiMeshInstance3D):return
	var id=o.get_instance_id()
	deformed.erase(id)
	pending.erase(id)
	drop(id)

func drop(id:int):
	if !near.has(id):return
	var entry=near[id]
	var key=entry.key
	users[key]-=1
	if users[key]==0:unused[key]=entry.mid
	near.erase(id)
	retired.append(id)

func refresh(o:MeshInstance3D):
	if !o.mesh or !o.is_inside_tree() or !root.is_ancestor_of(o):return
	var owner_node=o.get_parent()
	while owner_node!=root and !owner_node.has_method("sync_damage"):
		owner_node=owner_node.get_parent()
	var car=owner_node if owner_node!=root else o
	var key=car.get_instance_id()
	if !damage.has(key):
		var batch={}
		# sync_damage notifies before updating the low LOD and dent uniforms.
		# Read both at flush time, including painted panels without morph targets.
		if car!=o:
			if "low_skin" in car and is_instance_valid(car.low_skin):
				batch[car.low_skin.get_instance_id()]=car.low_skin
			if "wear_panels" in car:
				for panel in car.wear_panels:batch[panel.get_instance_id()]=panel
		damage[key]=batch
	damage[key][o.get_instance_id()]=o

func flush_damage():
	var now=Time.get_ticks_msec()
	for key in damage.keys():
		if now-last_damage.get(key,-DAMAGE_INTERVAL)<DAMAGE_INTERVAL:continue
		last_damage[key]=now
		damage_batches+=1
		var batch=damage[key]
		damage.erase(key)
		for id in batch:
			var o=batch[id]
			if !is_instance_valid(o) or !o.is_inside_tree() or !o.mesh:continue
			var was_bent=deformed.erase(id)
			if !near.has(id):continue # Evaluated on entry, including LOD swaps.
			var changed=bake(o,id)
			if !was_bent and !changed and id!=key:continue
			if id==key and !changed:meshes.erase(o.mesh.get_instance_id())
			drop(id)
			pending[id]=o

func folds_for(o:MeshInstance3D)->Dictionary:
	var folds={}
	for i in o.mesh.get_surface_count():
		var m=o.get_active_material(i)
		if !(m is ShaderMaterial) or !m.shader or !paints.get(m,m.shader).resource_path.ends_with("/paint.gdshader"):continue
		var count=m.get_shader_parameter("dent_count")
		if !count:continue
		var points:PackedVector4Array=m.get_shader_parameter("dents")
		var dirs:PackedVector3Array=m.get_shader_parameter("impact_dirs")
		var data=PackedByteArray()
		data.resize(336)
		var total=0
		for j in mini(10,mini(count,mini(points.size(),dirs.size()))):
			var p=points[j]
			var dir=dirs[j]
			var v=Vector3(p.x,p.y,p.z)
			if v.distance_squared_to(v.clamp(o.get_aabb().position,o.get_aabb().end))>1.44:continue
			for axis in 4:data.encode_float(total*16+axis*4,p[axis])
			for axis in 3:data.encode_float(160+total*16+axis*4,dir[axis])
			total+=1
		if total:
			data.encode_s32(320,total)
			folds[i]=data
	return folds

func bake(o:MeshInstance3D,id:int)->bool:
	var weights=PackedFloat32Array()
	for i in mini(32,o.get_blend_shape_count()):
		var weight=o.get_blend_shape_value(i)
		if absf(weight)>.0001 or !weights.is_empty():
			if weights.is_empty():weights.resize(i)
			weights.append(weight)
	var folds=folds_for(o) if o.layers&CAR else {}
	if weights.is_empty() and folds.is_empty():return false
	# A private identity per revision. Only immutable source bytes are shared.
	deformed[id]=[o.mesh,RefCounted.new(),folds,weights]
	return true

func morph_source(mesh:Mesh,i:int)->Array:
	var mid=mesh.get_instance_id()
	if !shape_cache.has(mid):shape_cache[mid]=[weakref(mesh),{}]
	var cache=shape_cache[mid][1]
	if cache.has(i):return cache[i]
	var base=mesh.surface_get_arrays(i)
	var shapes=[]
	if mesh is ArrayMesh and mesh.get_blend_shape_count():
		for shape in mesh.surface_get_blend_shape_arrays(i):
			var bytes=shape[Mesh.ARRAY_VERTEX].to_byte_array()
			if base[Mesh.ARRAY_NORMAL]!=null:
				if shape[Mesh.ARRAY_NORMAL]!=null:bytes.append_array(shape[Mesh.ARRAY_NORMAL].to_byte_array())
				else:bytes.resize(bytes.size()*2)
			shapes.append(bytes)
	cache[i]=[base,shapes]
	return cache[i]

func collect(mesh:Mesh,mid:int,state:Array)->int:
	if meshes.has(mid):return meshes[mid]
	if geo.size()>=16 or triangles>72000:return -1
	var parts=[]
	for i in mesh.get_surface_count():
		if mesh is ArrayMesh and mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:continue
		var source=morph_source(mesh,i) if !state.is_empty() else []
		var a=source[0] if !state.is_empty() else mesh.surface_get_arrays(i)
		if a.is_empty() or !a[Mesh.ARRAY_VERTEX] or a[Mesh.ARRAY_VERTEX].size()<3:continue
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var normal=PackedByteArray()
		var ix=PackedByteArray()
		if a[Mesh.ARRAY_NORMAL]!=null:normal=a[Mesh.ARRAY_NORMAL].to_byte_array()
		if a[Mesh.ARRAY_INDEX]!=null:ix=a[Mesh.ARRAY_INDEX].to_byte_array()
		if (v.size() if ix.is_empty() else ix.size()/4)%3:continue
		triangles+=v.size()/3 if ix.is_empty() else ix.size()/12
		var params=PackedByteArray()
		var shapes=PackedByteArray()
		if !state.is_empty():
			params=state[2].get(i,PackedByteArray()).duplicate()
			params.resize(464)
			var n=0
			for j in mini(state[3].size(),source[1].size()):
				if absf(state[3][j])<.0001:continue
				params.encode_float(336+n*4,state[3][j])
				shapes.append_array(source[1][j])
				n+=1
			if n==0 and !params.decode_s32(320):params.clear()
			else:
				params.encode_u32(324,v.size())
				params.encode_s32(332,-n if n and mesh.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED else n)
				if !n:shapes.resize(4)
		var uv=PackedByteArray()
		if a[Mesh.ARRAY_TEX_UV]!=null:uv=a[Mesh.ARRAY_TEX_UV].to_byte_array()
		parts.append([v.to_byte_array(),ix,normal,i,params,shapes,uv])
	if parts.is_empty():
		meshes[mid]=0
		return 0
	serial+=1
	meshes[mid]=serial
	geo.append([serial,parts])
	return serial

func mean_color(texture:Texture2D)->Color:
	if !(texture is CompressedTexture2D):return Color(.39,.39,.39)
	var id=texture.get_instance_id()
	if averages.has(id):return averages[id]
	var c=Color(.39,.39,.39)
	var im=texture.get_image()
	if im and im.has_mipmaps():
		var data=im.get_data().slice(im.get_mipmap_offset(im.get_mipmap_count()))
		var tiny=Image.create_from_data(1,1,false,im.get_format(),data)
		if tiny and (!tiny.is_compressed() or tiny.decompress()==OK):c=tiny.get_pixel(0,0).srgb_to_linear()
	averages[id]=c
	return c

func slot(texture:Texture2D)->int:
	if texture_slots.has(texture):return texture_slots[texture]
	var index=BOARDS.find(texture.resource_path.get_file().get_basename())
	if index<0:index=textures.find(null,BOARDS.size())
	if index<0:return 0
	textures[index]=texture
	texture_slots[texture]=index+1
	bindings_changed=true
	return index+1

func material(m:Material)->PackedFloat32Array:
	var col=Color(.19,.21,.23)
	var emit=Color.BLACK
	var gloss=.73
	var met=.0
	var index=0
	if m is BaseMaterial3D:
		col=m.albedo_color.srgb_to_linear()
		if m.albedo_texture:
			if !m.uv1_triplanar and m.uv1_scale==Vector3.ONE and m.uv1_offset==Vector3.ZERO:
				index=slot(m.albedo_texture)
			if !index:col*=mean_color(m.albedo_texture)
		gloss=m.roughness
		met=m.metallic
		if m.emission_enabled:emit=m.emission.srgb_to_linear()*m.emission_energy_multiplier
		if index and m.emission_enabled and m.emission_texture==m.albedo_texture:
			index|=16
			emit=Color.WHITE*m.emission_energy_multiplier
	elif m is ShaderMaterial and m.shader:
		var path=m.shader.resource_path.get_file()
		if paints.has(m):path=paints[m].resource_path.get_file()
		match path:
			"paint.gdshader":
				var tint=m.get_shader_parameter("tint")
				if tint is Color:col=tint.srgb_to_linear()
				elif tint is Vector4:col=Color(tint.x,tint.y,tint.z).srgb_to_linear()
				gloss=.105
				met=.47
			"asphalt.gdshader":col=Color(.083,.084,.085);gloss=.62
			"planke.gdshader":col=Color(.42,.44,.47);met=.74;gloss=.31
			"landscape.gdshader":col=Color(.095,.142,.054)
			"lake.gdshader":col=Color(.017,.168,.192);gloss=.17
			"glass.gdshader":col=Color(.028,.057,.079);gloss=.068;met=.35
			"twill.gdshader":col=Color(.028,.03,.032);gloss=.34
			"parkauto.gdshader":col=Color(.31,.315,.32);gloss=.34
			"wald_schatten.gdshader":col=Color(.05,.09,.03)
			"fassaden.gdshader":col=Color(.47,.415,.369)
	return PackedFloat32Array([col.r,col.g,col.b,gloss,emit.r,emit.g,emit.b,met,index])

func eligible(o:GeometryInstance3D)->bool:
	return (o.layers&layers)!=0 and o.is_visible_in_tree() and !o.is_queued_for_deletion()

func mask(o:GeometryInstance3D,glass:bool)->int:
	if glass:return 4
	# 1 seen in reflections, 2 shadow, 4 glass, 8 shadow of a crown in reflections.
	# The rays know a tree only as a smooth crown. It would throw a round dark spot on its own
	# leaves, so the picture takes tree shadows from the shadow map alone.
	if String(o.name).begins_with("Waldschatten"):return 9
	var val=0 if o.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else 1
	if o.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:val|=2
	return val

func skinned(o:MeshInstance3D)->bool:
	# Skinning happens after import. A raw surface contains the rest pose.
	# Keep the animated caster in Godot's shadow map, with its original flags.
	if o.skin!=null:return true
	return !o.skeleton.is_empty() and o.get_node_or_null(o.skeleton) is Skeleton3D

func submit(id:int,o:GeometryInstance3D):
	if !eligible(o):return
	var multi=o is MultiMeshInstance3D
	if !multi and skinned(o):return
	var mm:MultiMesh=o.multimesh if multi else null
	if multi and (!mm or !mm.mesh or mm.transform_format!=MultiMesh.TRANSFORM_3D or mm.instance_count==0 or o.has_meta("tile")):return
	var mesh:Mesh=mm.mesh if multi else o.mesh
	if !mesh or mesh.get_surface_count()==0:return
	var name_=String(o.name)
	var tree=false
	var species=-1
	if multi:
		# The shadow set of each species stands for the tree, its cards and levels stay out.
		if name_.begins_with("Waldschatten"):species=int(name_.trim_prefix("Waldschatten"))
		elif name_.begins_with("Waldnah") or name_.begins_with("Waldmittel") or mm.use_custom_data:return
		if name_.begins_with("Umgebung_"):
			if name_.contains("Maschendraht") or name_.contains("Leitpfosten") or name_.contains("_nah"):return
			if name_.contains("_fern") and o.visibility_range_begin>150.:return
		if name_.begins_with("Reflexion") or name_.begins_with("Bueschel") or name_.contains("Fern") or name_.begins_with("FichteDetail") or name_.begins_with("LarchDetail"):return
		if name_.begins_with("BucheDetail") and o.visibility_range_end>110.:return
		tree=name_.begins_with("Wald") or name_.begins_with("Larch") or name_.begins_with("Fichte") or name_.begins_with("Buche")
	var tf=o.global_transform
	if !tf.is_finite() or absf(tf.basis.determinant())<.00000001:return
	var box=tf*o.get_aabb()
	var closest=eye.clamp(box.position,box.end)
	if closest.distance_squared_to(eye)>horizon*horizon:return
	if species>=0:mesh=trees[2+species]
	elif tree:mesh=trees[1 if name_.begins_with("Larch") or name_.begins_with("Buche") or name_.begins_with("Wald1") else 0]
	var live=(o.layers&(CAR|CAB))!=0
	var state=[]
	var mid=mesh.get_instance_id()
	if !multi:
		if deformed.has(id) and deformed[id][0]!=mesh:deformed.erase(id)
		if !deformed.has(id) and (live or o.get_blend_shape_count()):bake(o,id)
		if deformed.has(id):
			state=deformed[id]
			mid=state[1].get_instance_id()
	var mats=[]
	var values=PackedFloat32Array()
	var glass=false
	var dynamic=false
	for i in mesh.get_surface_count():
		var m=(o.material_override if o.material_override else mesh.surface_get_material(i)) if multi else o.get_active_material(i)
		if m is ShaderMaterial and m.shader:
			var path=paints.get(m,m.shader).resource_path.get_file()
			if path in ["gras.gdshader","lake_mist.gdshader","wear.gdshader","windscreen.gdshader","lampglass.gdshader","fangnetz.gdshader","drops.gdshader"]:return
			if path in ["paint.gdshader","glass.gdshader","asphalt.gdshader"]:
				paints[m]=paints.get(m,m.shader)
				glass=path=="glass.gdshader"
				dynamic=path!="asphalt.gdshader"
		if m is BaseMaterial3D:
			if m.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and m.albedo_color.a<.8:return
			# Painted soft shadows are no solid sheet: rays would turn them into a dark box.
			if m.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and mesh is PlaneMesh and m.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED:return
			if m.emission_enabled:dynamic=true
		if species>=0:m=mesh.surface_get_material(i)
		mats.append(m)
		values.append_array(material(m))
	var local=[]
	var n=1
	var watch=[]
	if mm:
		# The game's level batches are immutable. Generic and moving MultiMeshes
		# can also change individual instance transforms without a node signal.
		var parent_script=o.get_parent().get_script()
		var fixed=parent_script and parent_script.resource_path.get_file() in ["world.gd","eifel.gd"]
		n=mm.instance_count if mm.visible_instance_count<0 else mm.visible_instance_count
		for i in n:
			var t=mm.get_instance_transform(i)
			if !fixed:watch.append(t)
			if (tf*t.origin).distance_squared_to(eye)>horizon*horizon:continue
			if absf(t.basis.determinant())>.00000001:local.append(t)
		if local.is_empty():return
	var key=collect(mesh,mid,state)
	if key<0:
		pending[id]=o
		return
	if !key:return
	users[key]=users.get(key,0)+1
	unused.erase(key)
	var flags=mask(o,glass)
	near[id]={"mid":mid,"o":o,"key":key,"mesh":mesh,"mm":mm,"n":n,"local":local,"tf":tf,"flags":flags,"mats":mats,"val":values,"dynamic":dynamic,"glass":glass,"live":live,"tree":tree,"center":eye,"bounds":box}
	near[id].watch=watch
	changes.append([id,key,tf,flags,local,values])

func update_entry(id:int,e:Dictionary):
	var o:GeometryInstance3D=e.o
	if !is_instance_valid(o) or !eligible(o):
		drop(id)
		return
	var tf=o.global_transform
	var mm:MultiMesh=e.mm
	if !mm and e.live and skinned(o):
		drop(id)
		return
	var moved=tf!=e.tf
	var change=meshes.get(e.mid,-1)!=e.key
	if mm:
		change=change or mm!=o.multimesh or (!e.tree and mm.mesh!=e.mesh) or (mm.instance_count if mm.visible_instance_count<0 else mm.visible_instance_count)!=e.n
		if !change:
			for j in e.watch.size():
				if mm.get_instance_transform(j)!=e.watch[j]:
					change=true
					break
		if e.center.distance_squared_to(eye)>1600.:change=true
	else:
		change=change or (deformed[id][0] if deformed.has(id) else e.mesh)!=o.mesh or (e.live and e.mats[0]!=o.get_active_material(0))
	if change:
		drop(id)
		pending[id]=o
		return
	if moved:e.bounds=tf*o.get_aabb()
	var box:AABB=e.bounds
	if eye.clamp(box.position,box.end).distance_squared_to(eye)>pow(horizon+28.,2.):
		drop(id)
		return
	if e.glass:
		var rect=Rect2()
		for j in 8:
			var p=box.get_endpoint(j)
			if cam.is_position_behind(p):continue
			var st=cam.unproject_position(p)/cam.get_viewport().get_visible_rect().size
			rect=rect.expand(st) if rect.size!=Vector2.ZERO else Rect2(st,Vector2(.0001,.0001))
		if rect.has_area():glass_rect=glass_rect.merge(rect) if glass_rect.has_area() else rect
	var flags=mask(o,e.glass)
	var changed=false
	if e.dynamic:
		var v=PackedFloat32Array()
		for m in e.mats:v.append_array(material(m))
		if v!=e.val:
			changed=true
			e.val=v
	if moved or flags!=e.flags or changed:
		e.tf=tf
		e.flags=flags
		changes.append([id,e.key,tf,flags,null,e.val if changed else null])

func frame(camera:Camera3D,q:int)->Array:
	cam=camera
	eye=cam.global_position
	layers=cam.cull_mask
	horizon=[108.,154.,202.][q]
	glass_rect=Rect2()
	triangles=0
	flush_damage()
	for id in near.keys():update_entry(id,near[id])
	var until=Time.get_ticks_usec()+BUDGET
	for id in pending.keys():
		var o=pending[id]
		pending.erase(id)
		if is_instance_valid(o) and !near.has(id):submit(id,o)
		if Time.get_ticks_usec()>until:break
	var steps=0
	while steps<mini(720,nodes.size()) and Time.get_ticks_usec()<until:
		if cursor<=0:
			rounds+=1
			for k in shape_cache.keys():
				if !shape_cache[k][0].get_ref():shape_cache.erase(k)
			cursor=nodes.size()
		cursor-=1
		var o=nodes[cursor]
		steps+=1
		if !is_instance_valid(o) or !o.is_inside_tree():continue
		var id=o.get_instance_id()
		if !near.has(id) and !pending.has(id):submit(id,o)
	# A group may leave and return within this frame. Retire only the final
	# zero-count keys and keep newer revisions of a re-used source mesh.
	for key in unused:
		var mid=unused[key]
		if meshes.get(mid)==key:meshes.erase(mid)
		users.erase(key)
	var packet=[geo,changes,retired,glass_rect.grow(.003) if glass_rect.has_area() else Rect2(),unused.keys()]
	packet.append(textures.duplicate() if bindings_changed else null)
	bindings_changed=false
	unused.clear()
	geo=[]
	changes=[]
	retired=[]
	return packet
