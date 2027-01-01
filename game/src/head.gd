extends RefCounted
# Driver's head moves in the seat frame. Inputs are measured accelerations and
# the movement of the four loaded corners. No course or racing-line information.
var offset:=Vector3.ZERO
var velocity:=Vector3.ZERO
var lean:=Vector3.ZERO
var lean_v:=Vector3.ZERO
var eye:=Vector3.ZERO
var angles:=Vector3.ZERO
var previous_hit:=.0
var previous_jolt:=.0
var heave:=.0
var engine:=.0
var travel:=.0
var shock:=.0

func reset():
	offset=Vector3.ZERO
	velocity=Vector3.ZERO
	lean=Vector3.ZERO
	lean_v=Vector3.ZERO
	eye=Vector3.ZERO
	angles=Vector3.ZERO
	heave=.0
	shock=.0
	previous_hit=.0
	previous_jolt=.0

func advance(p,dt:float,level:float):
	if level<.001:
		reset()
		return
	var time=clampf(dt,.0,.085)
	var side=clampf(p.lateral/9.81,-1.7,1.7)
	var drive=clampf(p.accel/9.81,-1.82,1.59)
	var speed=smoothstep(1.,22.,p.speed)
	var intent=clampf(p.yaw_rate*.573,-.55,.55)*speed
	var vibration=clampf(absf(p.wobble)+.38*absf(p.spring_v[0]-p.spring_v[1]),.0,1.45)
	var lift=clampf((p.spring_v[0]+p.spring_v[1]+p.spring_v[2]+p.spring_v[3])*.25,-1.,1.)
	heave=lerpf(heave,lift,1.-exp(-time*23.))
	# Short impulses from contact land on the head springs just once.
	var impulse=maxf(.0,maxf(p.hit-previous_hit,p.jolt-previous_jolt))
	previous_hit=p.hit
	previous_jolt=p.jolt
	velocity+=Vector3(p.impact_side*.446,.197,-.383)*impulse
	lean_v+=Vector3(-.527,.26*p.impact_side,.371*p.impact_side)*impulse
	shock=maxf(shock*exp(-time*8.2),impulse)
	var target=Vector3(-.0267*side+.008*intent,-.0052*absf(side)-.031*heave-.0051*absf(drive),.0226*drive)
	# Roll partly compensates the chassis tilt. The gaze leads the car into
	# the bend a little, without locking to the road when it starts sliding.
	var rotation=Vector3(.013*drive-.39*p.pitch+.018*heave,clampf(intent*.133+p.steer*.014*speed-p.slip*.061*speed,-.11,.11),-.019*side-.323*p.roll)
	# Bounded substeps keep the same response on slow and fast renderers.
	var count=maxi(1,ceili(time*180.))
	var h=time/float(count)
	for j in count:
		velocity+=((target-offset)*181.-velocity*17.53)*h
		offset+=velocity*h
		lean_v+=((rotation-lean)*214.-lean_v*20.17)*h
		lean+=lean_v*h
	travel=fposmod(travel+p.speed*time,8000.)
	engine=fposmod(engine+time*(22.7+.0129*p.rpm),TAU)
	var mag=.00046*speed+.0041*vibration+.0028*shock
	var roll_tap=cos(travel*3.13)*vibration
	var stroke=sin(travel*1.93)+.52*sin(travel*3.91)+.34*sin(engine)
	var bump=Vector3(.0019*roll_tap,mag*stroke,.00076*stroke*speed)
	eye=(offset+bump)*level
	eye=eye.clamp(Vector3(-.064,-.037,-.067),Vector3(.064,.037,.048))
	angles=(lean+Vector3(mag*.45*stroke,.00076*roll_tap,.00172*roll_tap))*level
	angles=angles.clamp(Vector3(-.072,-.146,-.083),Vector3(.072,.146,.083))

