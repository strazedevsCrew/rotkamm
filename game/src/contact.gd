extends RefCounted

# Contact impulses in the horizontal XZ plane, including off-centre angular impulse.
# SAT is the narrow phase. The centre of the clipped overlap patch is the lever arm.
var dynamics
var events
var course
const EPS=.00001

func _init(engine,queue):
	dynamics=engine
	course=engine.course
	events=queue

func circ(v:Vector2)->Vector2:
	return Vector2(-v.y,v.x)

func centre(p)->Vector2:
	return p.pos-p.forward*p.spec.center_offset

func speed_at(p,arm:Vector2)->Vector2:
	return p.velocity+circ(arm)*p.yaw_rate

func denominator(p,arm:Vector2,normal:Vector2)->float:
	var k=arm.cross(normal)
	return 1./p.spec.mass+k*k/p.spec.inertia

func apply_hit(p,arm:Vector2,impulse:Vector2):
	apply_delta(p,impulse/p.spec.mass,arm.cross(impulse)/p.spec.inertia)

func apply_delta(p,push:Vector2,turn:float):
	p.velocity+=push
	p.yaw_rate=clampf(p.yaw_rate+turn,-5.7,5.7)
	p.roll_v=clampf(p.roll_v+push.dot(p.right)*.041,-.96,.96)
	p.pitch_v=clampf(p.pitch_v+push.dot(p.forward)*.032,-.86,.86)

func register(p,world_point:Vector2,n:Vector2,normal_speed:float,slide:float,wall:bool):
	var r=world_point-p.pos
	var local_point=Vector3(clampf(r.dot(p.right),-p.spec.body.x,p.spec.body.x),clampf(.395+normal_speed*.007,.4,.649),-clampf(r.dot(p.forward),-p.spec.body.y,p.spec.body.y))
	var direct=Vector2(n.dot(p.right),n.dot(p.forward))
	var impact=normal_speed*(1. if wall else .67)
	var accepted=p.damage.strike(p.spec,local_point,direct,impact,slide,wall)
	if !accepted:return false
	if !wall:p.collisions+=1
	p.contact_cd=.233
	p.hit=clampf(.091+normal_speed*.047,.115,1.)
	p.impact_side=signf(local_point.x)
	p.jolt=maxf(p.jolt,p.hit)
	if wall or p.num==0:
		events.append(["wall" if wall else "contact",p.hit,local_point,p.num,normal_speed,slide])
	else:events.append(["rival",p.hit,local_point,p.num,normal_speed,slide])
	return true

func fence(p):
	if absf(p.x)<(1.95 if course.ring else 5.23):return
	var side=signf(p.x)
	var rail=course.rail(p.s,side)
	var n=Vector2(cos(p.track_yaw),sin(p.track_yaw))*side
	var f=p.forward
	var r=p.right
	var w=p.spec.body.x
	var l=p.spec.body.y
	var nf=n.dot(f)
	var nr=n.dot(r)
	var edge=absf(p.x)+w*absf(nr)+l*absf(nf)
	if edge<rail-(.94 if course.ring else .163):return
	var sy=signf(nf) if absf(nf)>.0001 else 1.
	var sx=signf(nr) if absf(nr)>.0001 else 1.
	# Two bevels on each corner avoid catching a perfectly sharp virtual bumper.
	var body=p.spec.body
	var points=[Vector2(sx*(w-.164),sy*l),Vector2(sx*w,sy*(l-.224)),Vector2(sx*w,-sy*(l-.224)),Vector2(-sx*(w-.164),sy*l)]
	var penetration=.0
	var strongest=-1.
	var pt:Vector2
	var wall_normal=n
	var friction_v=.0
	for corner in points:
		var arm=r*corner.x+f*corner.y
		var point=p.pos+arm
		var tangent=Vector2(sin(p.track_yaw),-cos(p.track_yaw))
		var station_here=p.s+arm.dot(tangent)/clampf(1.-p.x*course.bend(p.s),.58,1.48)
		var local_rail=course.rail(station_here,side) if course.ring else rail
		var tf=course.frame(station_here,local_rail*side)
		var normal=Vector2(tf.basis.x.x,tf.basis.x.z).normalized()*side
		if course.ring:
			var gradient=(course.rail(station_here+.75,side)-course.rail(station_here-.75,side))/1.5
			normal=(normal-tangent*gradient).normalized()
		var depth=(point-Vector2(tf.origin.x,tf.origin.z)).dot(normal)
		if depth<-.0015:continue
		penetration=maxf(penetration,depth)
		var lever=arm+f*p.spec.center_offset
		var cv=speed_at(p,lever)
		var vn=cv.dot(normal)
		if vn<=0.:continue
		var tan=circ(normal)
		var vt=cv.dot(tan)
		var rebound=lerpf(.061,.189,smoothstep(.72,8.,vn))
		var jn=(1.+rebound)*vn/denominator(p,lever,normal)
		var jt=clampf(vt/denominator(p,lever,tan),-jn*.297,jn*.297)
		apply_hit(p,lever,-normal*jn-tan*jt)
		if vn>strongest:
			strongest=vn
			pt=point
			wall_normal=normal
			friction_v=absf(vt)
	if strongest>=.0:register(p,pt,wall_normal,strongest,friction_v,true)
	if penetration>.0:p.pos-=wall_normal*(penetration+.0007)
	if strongest>=.0 or penetration>.0:dynamics.project(p)

func extent(p,n:Vector2)->float:
	return absf(p.forward.dot(n))*p.spec.body.y+absf(p.right.dot(n))*p.spec.body.x

func patch(a,b)->Vector2:
	var x=a.right*a.spec.body.x
	var z=a.forward*a.spec.body.y
	var poly=[a.pos+x+z,a.pos-x+z,a.pos-x-z,a.pos+x-z]
	for n in [b.right,-b.right,b.forward,-b.forward]:
		var threshold=extent(b,n)
		var new_poly=[]
		if !poly.size():return (a.pos+b.pos)*.5
		var prev=poly[-1]
		var d0=(prev-b.pos).dot(n)-threshold
		for point in poly:
			var d1=(point-b.pos).dot(n)-threshold
			if (d0>0.)!=(d1>0.):
				new_poly.append(prev.lerp(point,d0/(d0-d1)))
			if d1<=.0:new_poly.append(point)
			prev=point
			d0=d1
		poly=new_poly
	if poly.is_empty():return (a.pos+b.pos)*.5
	var mid=Vector2.ZERO
	for point in poly:mid+=point
	return mid/float(poly.size())

func pair(a,b,report:=false):
	if a.invuln>0. or b.invuln>0. or a.finished or b.finished:return
	var ab=b.pos-a.pos
	if ab.length_squared()>28.6:return
	var normal=Vector2.RIGHT
	var overlap=100.
	for axis in [a.right,a.forward,b.right,b.forward]:
		var projected=ab.dot(axis)
		var dx=extent(a,axis)+extent(b,axis)-absf(projected)
		if dx<=0.:return
		if dx<overlap:
			overlap=dx
			normal=axis if projected>=0. else -axis
	var m=patch(a,b)
	var ra=m-centre(a)
	var rb=m-centre(b)
	var rel=speed_at(a,ra)-speed_at(b,rb)
	var vn=rel.dot(normal)
	var vt=.0
	var hit_a=false
	var hit_b=false
	if vn>.0:
		var tangent=circ(normal)
		vt=rel.dot(tangent)
		var restitution=lerpf(.08,.229,smoothstep(.5,9.,vn))
		var jn=(1.+restitution)*vn/(denominator(a,ra,normal)+denominator(b,rb,normal))
		var jt=vt/(denominator(a,ra,tangent)+denominator(b,rb,tangent))
		var impulse=normal*jn+tangent*clampf(jt,-jn*.264,jn*.264)
		apply_hit(a,ra,-impulse)
		apply_hit(b,rb,impulse)
		hit_a=register(a,m,normal,vn,absf(vt),false)
		hit_b=register(b,m,-normal,vn,absf(vt),false)
	var share=b.spec.mass/(a.spec.mass+b.spec.mass)
	var correction=minf(.39,overlap+.0028)
	a.pos-=normal*(correction*share)
	b.pos+=normal*(correction*(1.-share))
	dynamics.project(a)
	dynamics.project(b)
	if report:return [m,normal,maxf(.0,vn),absf(vt),hit_a,hit_b]

