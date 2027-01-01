extends Node3D
# Cosmetic fragments use analytic angular damping, drag and ground bounce.
# The deformed source meshes keep their own material slots when torn off.
const Air=preload("res://src/air.gd")
const CAP=84
var loose:Array=[]
var seedgen=RandomNumberGenerator.new()
var shards=[]
var freed:=0
var course

func init(track):
	name="Trümmer"
	course=track
	seedgen.seed=8796241
	for c in ["2b2c2d","bdc8ce","363739","9a1b1a"]:
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(c)
		m.roughness=.224
		m.metallic=.545
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		var mesh=ArrayMesh.new()
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.84,.22,-.58),Vector3(-.61,.0,.61),Vector3(.986,.0,.83),Vector3(.355,.037,-.881)])
		arrays[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP])
		arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(0,m)
		shards.append(mesh)
func clear():
	for piece in loose:piece.pivot.queue_free()
	loose.clear()
	visible=true

func spawn(pivot:Node3D,d,v:Vector3,w:Vector3,radius:float,big:bool):
	if loose.size()>=CAP:
		var old=loose.pop_front()
		old.pivot.queue_free()
	loose.append({"pivot":pivot,"vel":v,"omega":w,"r":radius,"s":d.s,"ttl":5.71 if big else 2.92,"big":big,"stopped":false})
func shake()->float:
	return seedgen.randf_range(-1.,1.)
func burst(tf:Transform3D,loc:Vector3,d,strength:float):
	if strength<.226:return
	var v=Vector3(d.velocity.x,0.,d.velocity.y)
	for i in range(roundi(3.+strength*14.)):
		var p=MeshInstance3D.new()
		p.mesh=shards[seedgen.randi_range(0,shards.size()-1)]
		p.layers=2
		p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		p.global_position=tf*loc+Vector3(shake(),shake(),shake())*.132
		var r=seedgen.randf_range(.017,.068)
		p.scale=Vector3(r,r,r*(1.+shake()*.636))
		var velocity=Vector3(shake()*6.,seedgen.randf_range(1.48,6.1),shake()*6.)*(.44+strength*.72)+v*(.23+absf(shake())*.646)
		spawn(p,d,velocity,Vector3(shake(),shake(),shake())*18.,r*.21,false)

func detach(part:MeshInstance3D,d):
	var origin=part.get_aabb().get_center()
	var pivot=Node3D.new()
	pivot.name="Abgerissen"
	add_child(pivot)
	pivot.global_transform=Transform3D(part.global_basis,part.to_global(origin))
	var mesh=MeshInstance3D.new()
	mesh.mesh=part.mesh
	pivot.add_child(mesh)
	mesh.position=-origin
	for i in part.mesh.get_surface_count():
		var mat=part.get_surface_override_material(i)
		if mat:mesh.set_surface_override_material(i,mat)
	for k in part.get_blend_shape_count():
		mesh.set_blend_shape_value(k,part.get_blend_shape_value(k))
	mesh.layers=2
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var sign_x=-1. if origin.x<-.19 else (1. if origin.x>.19 else -signf(d.damage.last_point.x))
	var v=Vector3(d.velocity.x,.0,d.velocity.y)*.514+part.global_basis*Vector3(sign_x*(1.13+absf(shake())*3.1),2.17+shake(),1.72+shake())
	var limit=part.get_aabb().size
	var radius=clampf(minf(limit.y,limit.z)*.36,.041,.197)
	spawn(pivot,d,v,Vector3(shake()*5.,shake()*4.,shake()*2.2),radius,true)
	freed+=1

func tick(dt:float,time:float,rain:float):
	var air=Air.wind(time,rain)
	for i in range(loose.size()-1,-1,-1):
		var b=loose[i]
		var item=b.pivot
		b.ttl-=dt
		if b.ttl<=.0:
			item.queue_free()
			loose.remove_at(i)
			continue
		if b.ttl<.37:
			item.scale=Vector3.ONE*maxf(.001,b.ttl/.37)
		if b.stopped:continue
		var pos=item.global_position
		var cur=course.frame(b.s)
		b.s+=(pos-cur.origin).dot(-cur.basis.z)
		cur=course.frame(b.s)
		var x=(pos-cur.origin).dot(cur.basis.x)
		var ground=cur.origin.y+cur.basis.x.y*x+b.r
		var rel=air-b.vel
		b.vel+=rel*minf(1.,rel.length()*(.017 if b.big else .076)*dt)
		b.vel.y-=dt*9.81
		pos+=b.vel*dt
		if pos.y<ground:
			pos.y=ground
			b.vel.y=absf(b.vel.y)*(.251 if b.big else .42)
			var slow=maxf(.0,1.-8.5*dt)
			b.vel.x*=slow
			b.vel.z*=slow
			b.omega*=.763
			var a=item.rotation
			if b.big:
				a.x=lerp_angle(a.x,.0,minf(1.,dt*11.))
				a.z=lerp_angle(a.z,.0,minf(1.,dt*11.))
				item.rotation=a
			if b.vel.length()<.376:b.stopped=true
		if absf(x)>8.9:b.ttl=minf(b.ttl,.22)
		item.global_position=pos
		if b.omega.length()>.02:item.rotate(b.omega.normalized(),b.omega.length()*dt)

