extends Camera3D
var preset:=0
var ambient_clock:=0.
var damp_yaw:=0.
var damp_roll:=0.
var previous:=-1
var menu_orbit:=0.
var rear_view:=false
var menu_timer:=0.
var menu_fov:=25.5
var is_showroom:=false
const MODES=["VERFOLGER","WEIT","MOTORHAUBE","STOSSFÄNGER","COCKPIT"]
const COCKPIT=4
var interior
var seat_pan:=Vector2.ZERO
var seat_fov:=50.
var head=preload("res://src/head.gd").new()
var movement:=2
const MOTION=[0.,.51,1.,1.43]

func _ready():
	near=.072
	cull_mask=15
	far=5500.
	keep_aspect=Camera3D.KEEP_HEIGHT
	current=true

func menu(course,car,delta:float):
	near=.072
	is_showroom=true
	menu_timer+=delta
	previous=-1
	var x=sin(menu_timer*.129)
	var angle=.719+menu_orbit-x*.057
	var lateral=1.37 if course.ring and course.sample(course.show_at,5)>.15 else .0
	if course.ring:
		# Between close barriers a broadside view needs the whole width of the road.
		# From nearby the bonnet would look far too short.
		var free=maxf(0.,course.half_width(course.show_at)-1.15)
		lateral=clampf(lateral-sin(angle)*free*1.25,-free,free)
	var tf=course.frame(course.show_at,lateral,.008)
	tf.basis=tf.basis*Basis(Vector3.UP,PI)
	car.transform=tf
	var aspect=get_viewport().get_visible_rect().size.aspect()
	var wide=clampf(aspect/(16./9.),.72,1.67)
	fov=menu_fov/maxf(.773,minf(wide,1.))
	var tan_y=tan(deg_to_rad(fov*.5))
	var tan_x=tan_y*aspect
	var length=[2.302,2.447,2.17,2.49,2.36,2.53][car.model]
	var ht=[1.239,1.315,1.462,1.257,1.242,1.469][car.model]
	var breadth=absf(cos(angle))+.984*length*absf(sin(angle))
	var range_m=clampf(breadth/(.523*tan_y*minf(1.778,aspect)),9.2,12.9)
	if course.ring:
		# The real run-off widths are often less than a full camera radius.
		# Keep the orbit on this side of the fence even in a broadside view.
		var sign_x=signf(sin(angle))
		var station=course.show_at-range_m*cos(angle)
		var room=course.rail(station,sign_x)-.93-lateral*sign_x
		var clearance=room/maxf(.001,absf(sin(angle)))
		if clearance<range_m:
			tan_y*=1.067*range_m/maxf(3.35,clearance)
			tan_x=tan_y*aspect
			fov=rad_to_deg(2.*atan(tan_y))
			range_m=clearance
	var eye=Vector3(-sin(angle)*range_m,1.654+sin(menu_timer*.162)*.105,-cos(angle)*range_m)
	var b=Basis.looking_at(Vector3(0.,ht*.511,.0)-eye,Vector3.UP)
	# Solve for the bounding rectangle of the actual body envelope. Keeping
	# the projection centred lets the inspection view turn all the way around.
	var xmin=.0
	var xmax=.0
	var ymin=.0
	var ymax=.0
	for k in 4:
		xmin=2.
		xmax=-2.
		ymin=2.
		ymax=-2.
		var inv=b.inverse()
		for sg in [-1,1]:
			for side_sign in [-1,1]:
				for p in [Vector3(.899*sg,.102,(length-.107)*side_sign),Vector3(.982*sg,.661,(length-.251)*side_sign),Vector3(.91*sg,0.,1.4*side_sign),Vector3(.622*sg,ht,-.27+.535*side_sign),Vector3(.62*sg,ht-.052,1.57 if car.model==2 else (1.25 if car.model==5 else .81))]:
					var v=inv*(p-eye)
					xmin=minf(xmin,-v.x/v.z)
					xmax=maxf(xmax,-v.x/v.z)
					ymin=minf(ymin,-v.y/v.z)
					ymax=maxf(ymax,-v.y/v.z)
		var dyaw=atan(tan_x*.339/maxf(1.,wide))-atan(.5*(xmin+xmax))
		var pitch=atan(.5*(ymin+ymax))+.049*tan_y
		b=b*Basis(Vector3.UP,dyaw)*Basis(Vector3.RIGHT,pitch)
		var excess=(xmax-xmin)/(minf(tan_x,tan_y*1.778)*1.131)
		if excess>1.009 and (not course.ring or absf(-eye.x*excess+lateral)<course.rail(course.show_at,signf(-eye.x))-1.17):
			eye.x*=excess
			eye.z*=excess
	transform=tf*Transform3D(b.orthonormalized(),eye)

func seat_view(dt:float,reset:=false):
	if reset:
		seat_pan=Vector2.ZERO
		seat_fov=50.
		fov=seat_fov
	near=.018
	is_showroom=true
	previous=-1
	var seat=interior.global_transform
	var eye=Vector3(-.121,.827,.296) if interior.prototype else Vector3(-.334,1.077,.368)
	var tilt=.558 if interior.prototype else .551
	if interior.lc:
		eye=Vector3(-.362,.993,.45)
		tilt=.482
	if interior.road:
		eye=Vector3(-.30,1.165,.235)
		tilt=.33
	var basis_local=Basis(Vector3.UP,-seat_pan.x)*Basis(Vector3.RIGHT,-tilt+seat_pan.y)
	global_transform=seat*Transform3D(basis_local,eye)
	var ratio=get_viewport().get_visible_rect().size.aspect()
	var aim=rad_to_deg(2.*atan(tan(deg_to_rad(seat_fov*.5))*maxf(1.,1.4/ratio)))
	fov=aim if reset else lerpf(fov,aim,1.-exp(-dt*17.))

func service_shot(track,p):
	var b=p.pit
	var t=b.clock
	var frame=track.frame(p.s,p.x,.0)
	var pos:Vector3
	var focus:Vector3
	var focus_h=.39+b.height()
	previous=-1
	near=.05
	rear_view=false
	if t<2.17:
		var w=smoothstep(.0,2.38,t)
		pos=Vector3(-5.03+.61*w,1.82-.23*w,4.52-.91*w)
		focus=Vector3(.0,.653,.0)
		fov=49.3
	elif t<5.72:
		# Second camera sits just ahead of the left rear gun, above the spare.
		var w=smoothstep(2.07,5.87,t)
		pos=Vector3(-2.87+.28*w,1.191+.182*w,-.347+.154*w)
		focus=Vector3(-1.345-.126*sin(w*PI),focus_h+.031,p.spec.wb*.464)
		fov=46.
	else:
		var w=smoothstep(5.42,8.74,t)
		pos=Vector3(-5.13-.82*w,1.27+.79*w,-3.95-.73*w)
		focus=Vector3(.0,.676,-.29)
		fov=48.2
	position=frame*pos
	look_at(frame*focus,frame.basis.y)

func chase(track,p,delta:float,rear:bool,shake:float=1.):
	is_showroom=false
	ambient_clock+=delta
	if p.pit.working():
		service_shot(track,p)
		return
	var tf=track.view_frame(p)
	var yaw=p.yaw+p.yaw_rate*p.visual_dt
	var track_yaw=atan2(-tf.basis.z.x,tf.basis.z.z)
	var heading=yaw-track_yaw
	var step_change=previous!=preset or rear!=rear_view
	previous=preset
	rear_view=rear
	var fast=smoothstep(8.,74.,p.speed)
	near=.032 if preset==COCKPIT and !rear else .072
	var pos:Vector3
	var target:Vector3
	var new_fov=59.
	var forward=-tf.basis.z
	var up=tf.basis.y
	var side=tf.basis.x
	var motion=clampf(p.slip,-.987,.987)*smoothstep(2.2,9.,p.speed)
	if p.reverse:motion=0.
	var yaw_target=yaw-motion*.627
	if step_change:damp_yaw=yaw_target
	damp_yaw=lerp_angle(damp_yaw,yaw_target,1.-exp(-delta*9.38))
	damp_roll=lerpf(damp_roll,p.roll*.39,1.-exp(-delta*7.51))
	var rel=wrapf(damp_yaw-track_yaw,-PI,PI)
	var tail=(forward*cos(rel)+side*sin(rel))
	var lookahead=clampf(p.yaw_rate*.251-motion*.179,-.254,.254)
	var fwd_dir=(forward*cos(heading)+side*sin(heading)).normalized()
	if rear:
		pos=tf.origin+fwd_dir*6.17+up*2.35
		pos+=side*(clampf((pos-tf.origin).dot(side)+p.x,-7.42,19.1 if p.pit.in_lane() else 7.42)-((pos-tf.origin).dot(side)+p.x))
		target=tf.origin-fwd_dir*8.4+up*.64
		new_fov=61.
	elif preset==COCKPIT:
		var seat=interior.global_transform
		var prototype=p.spec.id==3
		if step_change:head.reset()
		head.advance(p,delta,MOTION[movement]*shake)
		var eye=Vector3(-.125,.833,.278) if prototype else Vector3(-.34,1.08,.369)
		if interior.lc:eye=Vector3(-.362,.965,.39)
		if interior.road:eye=Vector3(-.381,1.158,.205)
		pos=seat*(eye+head.eye)
		var look=head.angles
		var cam_basis=seat.basis*Basis(Vector3.UP,-look.y)*Basis(Vector3.RIGHT,look.x)*Basis(Vector3.BACK,look.z)
		target=pos+cam_basis*Vector3(0.,-.300 if prototype else -.285,-1.)
		up=cam_basis.y
		new_fov=(66.5 if prototype else 64.8)+fast*2.25
		if interior.lc:
			target=pos+cam_basis*Vector3(0.,-tan(deg_to_rad(14.)),-1.)
			new_fov=62.+fast*2.25
		if interior.road:
			target=pos+cam_basis*Vector3(.05,-.232,-1.)
			new_fov=61.+fast*2.25
	elif preset==0 or preset==1:
		var far_view=preset==1
		var distance=(8.74 if far_view else 6.43)+.457*fast
		var height=(3.42 if far_view else 2.31)+.17*fast
		var follow_shift=clampf(-p.x*.046+motion*.23,-.36,.36)
		pos=tf.origin-tail*distance+up*height+side*follow_shift
		var xcam=(pos-tf.origin).dot(side)
		pos+=side*(clampf(p.x+xcam,-7.42,19.01 if p.pit.in_lane() else 7.42)-(p.x+xcam))
		var ahead=14.1 if far_view else 10.96
		var travel=(tf.origin-pos+up*height).normalized()
		var right=travel.cross(up)
		target=tf.origin+travel*ahead+up*(.44 if far_view else .556)+right*lookahead*2.16
		var grade=track.travel(p.s+ahead).y-forward.y
		target.y+=clampf(grade*2.4,-.562,.557)
		new_fov=(58.8 if far_view else 57.4)+fast*7.23
		up=(up.lerp(Vector3.UP,.51)+side*damp_roll).normalized()
		if p.pit.in_lane():
			var w=smoothstep(8.7,15.9,p.x)
			var pose=tf*Vector3(-2.12,2.04,5.19)
			pos=pos.lerp(pose,w)
			target=target.lerp(tf*Vector3(.0,.49,-1.23),w)
			new_fov=lerpf(new_fov,55.,w)
	elif preset==2:
		pos=tf.origin+up*([1.177,1.203,1.245,1.047,1.181,1.255][p.spec.id]+p.bounce)+fwd_dir*.782
		target=pos+fwd_dir*16.5+side*lookahead*1.81-up*.846
		new_fov=67.+fast*8.
	else:
		pos=tf.origin+up*(.646+p.bounce)+fwd_dir*(p.spec.body.y+.124)
		target=pos+fwd_dir*18.+side*lookahead*2.37-up*.443
		new_fov=72.+fast*7.
	var vibration=(.0056*fast+absf(p.wobble)*.041+p.jolt*.083)*shake
	if preset!=COCKPIT or rear:
		pos+=up*sin(ambient_clock*68.78)*vibration+side*cos(ambient_clock*91.7)*vibration*.47
	position=pos
	look_at(target,up)
	fov=new_fov if step_change else lerpf(fov,new_fov,1.-exp(-delta*5.77))

func podium(track,p,t:float):
	previous=-1
	var tf=track.frame(p.s,p.x)
	tf.basis=tf.basis*Basis(Vector3.UP,-p.heading)
	var rot=sin(t*.19)*.26
	position=tf*Vector3(-4.81,1.58,-6.564).rotated(Vector3.UP,rot)
	look_at(tf*Vector3(1.3,1.095,-.619).rotated(Vector3.UP,rot))
	fov=36.
