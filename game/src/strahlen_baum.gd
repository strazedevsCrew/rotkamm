extends RefCounted
# Render thread. One BLAS per shared mesh, one material range per scene node.
const INPUT=RenderingDevice.BUFFER_CREATION_DEVICE_ADDRESS_BIT|RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT
const FAST=RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT
var rd:RenderingDevice
var holes:=[]
var released:=0
var input_bytes:=0
var blas:={}
var groups:={}
var top:=RID()
var capacity:=0
var attributes:=RID()
var used:=0
var alloc:=0
var materials:=RID()
var max_bytes:=0
var table:=PackedByteArray()
var instances:Array[RDAccelerationStructureInstance]=[]
var dirty:=false
var geometry_dirty:=false
var built:=0
var fold_shader:=RID()
var fold_pipeline:=RID()
var folds:=0

func deform(vertex:RID,count:int,params:PackedByteArray,targets:PackedByteArray):
	var data=rd.uniform_buffer_create(params.size(),params)
	var v=RDUniform.new()
	v.binding=0
	v.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	v.add_id(vertex)
	var dents=RDUniform.new()
	dents.binding=1
	dents.uniform_type=RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER
	dents.add_id(data)
	var shapes=rd.storage_buffer_create(targets.size(),targets)
	var source=RDUniform.new()
	source.binding=2
	source.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	source.add_id(shapes)
	var normals=RDUniform.new()
	normals.binding=3
	normals.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	normals.add_id(attributes)
	var list:Array[RDUniform]=[v,dents,source,normals]
	var set0=UniformSetCacheRD.get_cache(fold_shader,0,list)
	var cl=rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl,fold_pipeline)
	rd.compute_list_bind_uniform_set(cl,set0,0)
	rd.compute_list_dispatch(cl,(count+63)/64,1,1)
	rd.compute_list_end()
	rd.free_rid(data)
	rd.free_rid(shapes)
	if params.decode_s32(320)>0:folds+=1

func free_all():
	if top:rd.free_rid(top)
	for b in blas.values():
		rd.free_rid(b[0])
		for r in b[2]:rd.free_rid(r)
	if materials:rd.free_rid(materials)
	if attributes:rd.free_rid(attributes)
	holes.clear()
	input_bytes=0
	geometry_dirty=false
	dirty=false
	blas.clear()
	groups.clear()
	instances.clear()
	table.clear()
	used=0
	alloc=0
	max_bytes=0
	capacity=0
	top=RID()
	materials=RID()
	attributes=RID()
	built=0

# All shader attribute offsets are byte ranges in one shared buffer.
# Merge adjacent free ranges and trim the tail. No live offsets move.
func recycle(start:int,bytes:int):
	if !bytes:return
	var stop=start+bytes
	var i=0
	while i<holes.size() and holes[i].y<start:i+=1
	while i<holes.size() and holes[i].x<=stop:
		start=mini(start,holes[i].x)
		stop=maxi(stop,holes[i].y)
		holes.remove_at(i)
	if stop==used:used=start
	else:holes.insert(i,Vector2i(start,stop))

func reserve(bytes:int)->int:
	if !bytes:return 0
	var best=-1
	var room=2147483647
	for i in holes.size():
		var length=holes[i].y-holes[i].x
		if length>=bytes and length<room:
			best=i
			room=length
			if length==bytes:break
	if best<0:
		used+=bytes
		return used-bytes
	var first=holes[best].x
	if bytes==room:holes.remove_at(best)
	else:holes[best].x+=bytes
	return first

func release(key:int):
	if !blas.has(key):return
	var b=blas[key]
	rd.free_rid(b[0])
	for r in b[2]:rd.free_rid(r)
	recycle(b[3],b[4])
	input_bytes-=b[5]
	blas.erase(key)
	geometry_dirty=true
	released+=1

func mesh(key:int,parts:Array,writes:Array,jobs:Array):
	var work=[]
	var buffers=[]
	var bytes=0
	var inputs=0
	for part in parts:
		bytes+=part[2].size()+part[1].size()+part[6].size()
		inputs+=part[0].size()+part[1].size()
	var start=reserve(bytes)
	var upload=PackedByteArray()
	var geometries:Array[RDAccelerationStructureGeometry]=[]
	var data=[]
	for part in parts:
		var v:PackedByteArray=part[0]
		var ix:PackedByteArray=part[1]
		var n:PackedByteArray=part[2]
		var g=RDAccelerationStructureGeometry.new()
		g.flags=RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT
		var fold:PackedByteArray=part[4]
		var usage=INPUT
		if !fold.is_empty():usage|=RenderingDevice.BUFFER_CREATION_AS_STORAGE_BIT
		g.vertex_buffer=rd.vertex_buffer_create(v.size(),v,usage)
		g.vertex_stride=12
		g.vertex_count=v.size()/12
		g.vertex_format=RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT
		buffers.append(g.vertex_buffer)
		if !ix.is_empty():
			g.index_count=ix.size()/4
			g.index_buffer=rd.index_buffer_create(g.index_count,RenderingDevice.INDEX_BUFFER_FORMAT_UINT32,ix,false,INPUT)
			buffers.append(g.index_buffer)
		var offset=(start+upload.size())/4
		if !fold.is_empty():
			fold.encode_u32(328,offset if !n.is_empty() else 0xffffffff)
			work.append([g.vertex_buffer,v.size()/12,fold,part[5]])
		# Low bits indicate indices and normals. High bits store the texture
		# slot per material and the first UV word (+1, zero means absent).
		var uv=part[6]
		var coord=0 if uv.is_empty() else offset+(n.size()+ix.size())/4+1
		data.append([part[3],PackedInt32Array([offset,offset+n.size()/4,int(!ix.is_empty()),(coord<<1)|int(!n.is_empty())]).to_byte_array()])
		upload.append_array(n)
		upload.append_array(ix)
		upload.append_array(uv)
		geometries.append(g)
	var rid=rd.blas_create(geometries,FAST)
	if !rid:
		for r in buffers:rd.free_rid(r)
		recycle(start,bytes)
		return
	if bytes:writes.append([start,upload])
	blas[key]=[rid,data,buffers,start,bytes,inputs]
	input_bytes+=inputs
	jobs.append([key,work])

func set_material(id:int,values:PackedFloat32Array):
	var group=groups[id]
	var base:int=group[0]*48
	for part in blas[group[1]][1]:
		var start:int=part[0]*9
		for i in 8:table.encode_float(base+i*4,values[start+i])
		for i in 16:table[base+32+i]=part[1][i]
		table.encode_u32(base+40,part[1].decode_u32(8)|(int(values[start+8])<<1))
		base+=48
	dirty=true

func add_group(id:int,key:int,tf:Transform3D,flags:int,local:Array,values:PackedFloat32Array):
	var base=table.size()/48
	var b=blas[key]
	table.resize(table.size()+b[1].size()*48)
	var items:Array[RDAccelerationStructureInstance]=[]
	for i in maxi(1,local.size()):
		var inst=RDAccelerationStructureInstance.new()
		inst.transform=tf if local.is_empty() else tf*local[i]
		inst.blas=b[0]
		inst.id=base
		inst.mask=flags
		# 4.8 validates a nonzero range even for inline queries. Count in high
		# word, offset zero. No hit shader or SBT is read by rayQueryEXT.
		inst.hit_sbt_range=b[1].size()<<32
		items.append(inst)
	groups[id]=[base,key,items,local]
	set_material(id,values)
	geometry_dirty=true

func update(batch:Array):
	var writes=[]
	var jobs=[]
	for key in batch[4]:release(key)
	var keep=used
	for item in batch[0]:mesh(item[0],item[1],writes,jobs)
	if used>alloc or !attributes:
		var size=maxi(4194304,nearest_po2(used+16))
		var next=rd.storage_buffer_create(size)
		if attributes:
			if keep>0:rd.buffer_copy(attributes,next,0,0,keep)
			rd.free_rid(attributes)
		attributes=next
		alloc=size
	for item in writes:rd.buffer_update(attributes,item[0],item[1].size(),item[1])
	for job in jobs:
		for work in job[1]:deform(work[0],work[1],work[2],work[3])
		if rd.blas_build(blas[job[0]][0])!=OK:release(job[0])
		else:built+=1
	for id in batch[2]:
		if groups.erase(id):geometry_dirty=true
	var moved=false
	for change in batch[1]:
		var id:int=change[0]
		var key:int=change[1]
		if !blas.has(key):continue
		if change[4]!=null:
			add_group(id,key,change[2],change[3],change[4],change[5])
		elif groups.has(id):
			var group=groups[id]
			var local=group[3]
			for i in group[2].size():
				var inst=group[2][i]
				inst.transform=change[2] if local.is_empty() else change[2]*local[i]
				inst.mask=change[3]
			if change[5]!=null:set_material(id,change[5])
			moved=true
	if geometry_dirty:
		instances.clear()
		for group in groups.values():instances.append_array(group[2])
		# Compact dead material ranges after streaming out a sector.
		if table.size()>maxi(65536,groups.size()*192):
			var packed=PackedByteArray()
			for group in groups.values():
				var offset:int=group[0]*48
				group[0]=packed.size()/48
				for inst in group[2]:inst.id=group[0]
				packed.append_array(table.slice(offset,offset+blas[group[1]][1].size()*48))
			table=packed
			dirty=true
	if instances.is_empty():return false
	if dirty:
		if max_bytes<table.size():
			if materials:rd.free_rid(materials)
			max_bytes=maxi(65536,nearest_po2(table.size()))
			materials=rd.storage_buffer_create(max_bytes)
		rd.buffer_update(materials,0,table.size(),table)
		dirty=false
	if instances.size()>capacity:
		if top:rd.free_rid(top)
		capacity=maxi(1024,nearest_po2(instances.size()))
		top=rd.tlas_create(capacity,RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_BUILD_BIT)
		geometry_dirty=true
	if geometry_dirty or moved:
		if rd.tlas_build(top,instances)!=OK:return false
		geometry_dirty=false
	return true
