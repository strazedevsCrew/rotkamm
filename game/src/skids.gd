extends MeshInstance3D
# Each wheel deposits its own ribbon. Points are transformed by chassis yaw,
# then by the individual steering angle. A reset always breaks the segment.
var pieces:Array=[]
var previous:Dictionary={}
var surface:=StandardMaterial3D.new()
func _ready():
	surface.albedo_color=Color(.037,.045,.054,.534)
	surface.vertex_color_use_as_albedo=true
	surface.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface.roughness=.587
	layers=2
	mesh=ImmediateMesh.new()
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func clear():
	pieces.clear()
	mesh=ImmediateMesh.new()
	previous.clear()
func record(d,track,wet:float):
	if d.skid<.162 or wet>.72 or d.speed<2.1 or d.invuln>0.:
		previous.clear()
		return
	var tf=track.frame(d.s,d.x,.024)
	var axle=tf.basis*Basis(Vector3.UP,-d.heading)
	var dirty=false
	for i in 4:
		if d.tyre_skid[i]<.219:
			previous.erase(i)
			continue
		var point=tf.origin+axle*Vector3(d.spec.track_w*(.5 if i%2 else -.5),d.suspension[i],d.spec.wb*(-.5 if i<2 else .5))
		var w=(axle*Basis(Vector3.UP,-d.road_angles[i])).x*(.129 if i>1 else .116)
		if previous.has(i):
			var past=previous[i]
			var dist=point.distance_squared_to(past[0])
			if dist<.156:continue
			if dist<35.:
				pieces.append([past[0]-past[1],past[0]+past[1],point-w,point+w,Color(1.,1.,1.,(1.-wet)*(.3+d.tyre_skid[i]*.69))])
				if pieces.size()>457:pieces.pop_front()
				dirty=true
		previous[i]=[point,w]
	if dirty:
		mesh.clear_surfaces()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,surface)
		mesh.surface_set_normal(Vector3.UP)
		for p in pieces:
			mesh.surface_set_color(p[4])
			for i in [0,2,1,1,2,3]:mesh.surface_add_vertex(p[i])
		mesh.surface_end()
