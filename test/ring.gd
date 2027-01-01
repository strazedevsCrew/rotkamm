extends SceneTree
# Automated laps use the identical free tyre model to normal driving.
const Race=preload("res://src/race.gd")
const Course=preload("res://src/course.gd")
var c
var r
var errors=[]
var flags
var rig
var wheel_x:=0.
var max_torque:=0.
var shift_count:=0
const Wheel=preload("res://src/wheel.gd")
func _initialize():
	flags=OS.get_cmdline_user_args()
	c=Course.new(1)
	print(c.title," ",c.length_m," m ",c.count," sections ",c.areas.size()," start ",c.pos(0.))
	if c.length_m!=20832. or c.areas.size()<39 or c.pos(.0).distance_to(c.pos(c.length_m))>.002:errors.append("Geometry")
	r=Race.new(c)
	for id in preload("res://src/spec.gd").NAMES.size():
		if flags.size()>0 and !flags.has(str(id)):continue
		for wx in [.0,1.]:
			if wx>.0 and flags.has("dry") or wx==.0 and flags.has("wet"):continue
			for level in [0,1,2]:
				if level!=1 and !flags.has("levels"):continue
				lap(id,wx,level)
	print("EIFEL ",errors)
	quit(0 if errors.is_empty() else 1)
func report(x:float,a:float,b:float,buttons:=0):
	var turn=roundi(x*65535.)
	var throttle=roundi((1.-2.*a)*65535.)
	var brake=roundi((1.-2.*b)*65535.)
	rig.ingest("1|13422|5|7|1|-1|%d|0|0|0|%d|%d|%d|0|0|0|0|0|R3 Racing Wheel and Pedals"%[buttons,turn,throttle,brake],1./30.)

func calibrate():
	rig=Wheel.new()
	rig.setup(ConfigFile.new(),true)
	wheel_x=.0
	max_torque=.0
	report(0.,0.,0.)
	rig.begin()
	for v in [Vector3.ZERO,Vector3.LEFT,Vector3.RIGHT,Vector3.UP,Vector3.BACK,Vector3.ZERO]:
		report(v.x,v.y,v.z)
		rig.capture()
	for j in 9:report(.0,.0,.0)
	if !rig.ready:errors.append("pedal setup")
	rig.gain=2
	rig.bind("shift_up",5)
	rig.bind("shift_down",4)
	shift_count=0

func virtual_wheel(p,u):
	# Send the AI's requests through the same calibrated DirectInput sample
	# path used by the game. Limit physical wheel speed to 594 degrees/sec.
	var steering=p.spec.steering_limit(p.speed)*u.z*(.638+.362*absf(u.z))
	var desired=clampf(steering*p.spec.steering_ratio/deg_to_rad(270.),-1.,1.)
	wheel_x=move_toward(wheel_x,desired,.07333)
	var paddle=0
	if p.manual and p.shift<=0.:
		if p.gear<6 and p.long_v>p.spec.gears[p.gear]*.95:paddle=32
		elif p.gear>1 and p.long_v<p.spec.gears[p.gear-1]*.773:paddle=16
	report(signf(wheel_x)*(.01+.99*absf(wheel_x)),.02+.972*u.x,.02+.972*u.y,paddle)
	for event in rig.actions:
		if r.dynamics.request_shift(p,1 if event=="shift_up" else -1)>0:shift_count+=1
	var pedals=rig.control(p,[.0,.0,.0,false,false])
	var torque=rig.feedback(p,true,1./30.)
	max_torque=maxf(max_torque,absf(torque))
	return Vector3(pedals[0],pedals[1],pedals[2])

func lap(id,wx,level):
	r.model=id
	var grid=flags.has("grid")
	r.reset(0,level,1,!grid)
	var p=r.player
	var wheel=flags.has("wheel")
	if wheel:
		calibrate()
		p.manual=flags.has("manual")
	var next=0
	var minimum=99.
	var mx=.0
	var t=Time.get_ticks_msec()
	var touches=[0,0,0,0,0,0]
	var knocks=[0,0,0,0,0,0]
	var margin=99.
	var worst=.0
	var worst_s=.0
	var last=.0
	var heading=.0
	var wetness=wx
	var stop=43000
	var recent=-40.
	for j in stop:
		if flags.has("mixed"):wetness=.5+.5*sin(p.s*.00141)
		if j%2==0:r.plan_ai(p)
		if flags.has("trace") and j%5==0 and p.s>114.:
			print("TRACE ",roundi(r.race_time*100.)," ",r.drivers.map(func(a):return "%d @ %.1f / %.1f -> %.1f; %.1f -> %.1f"%( [a.num,a.s,a.x,a.target,a.speed,a.plan] )))
		var u=r.pilot(p,p.target,p.plan*(.963 if grid else 1.))
		if wheel:u=virtual_wheel(p,u)
		r.advance(1./30.,u.x,u.y,u.z,false,wetness)
		for a in r.drivers:
			var remain=c.half_width(a.s)-absf(a.x)-a.spec.track_w*.5
			margin=minf(margin,remain)
			if absf(a.slip)>worst and a.speed>10.:
				worst=absf(a.slip)
				worst_s=a.s
			heading=maxf(heading,absf(a.heading))
		mx=maxf(mx,p.speed)
		if p.s>100.:minimum=minf(minimum,p.speed)
		for e in r.events:
			if e[0] in ["wall","contact","rival"]:
				if e[0]=="wall":touches[e[3]]+=1
				else:knocks[e[3]]+=1
				var a=r.drivers[e[3]]
				if r.race_time-recent>.9:
					print("CONTACT ",e[0]," s ",roundi(a.s)," ",c.sector(a.s)," v ",int(a.v*3.6)," x ",snappedf(a.x,.1)," id ",a.num," dmg ",roundi(100.*a.damage.total))
					recent=r.race_time
		r.events.clear()
		if p.s>=next:
			if flags.has("details"):print("AT ",next," ",c.sector(next)," t=",snappedf(r.race_time,.1)," v=",roundi(p.v*3.6)," lateral=",snappedf(p.x,.1)," margin=",snappedf(margin,.1))
			next+=500
		if j%360==0:
			if j>0 and p.s-last<2.:break
			last=p.s
		if flags.has("short") and p.s>340.:break
		if r.finished:break
	if wheel:
		print("WHEEL MOTION ",rig.ready," peak feedback ",max_torque," basis points, paddle shifts ",shift_count)
		if p.manual and !flags.has("short") and shift_count<10:errors.append("paddles")
		if !rig.ready or !p.direct_wheel or max_torque<250. or max_torque>1400.:errors.append("wheel")
	var pair=[id,wx,level,grid]
	var damage=r.drivers.map(func(a):return roundi(a.damage.total*100.))
	print("LAP ",pair," s ",roundi(p.s)," time ",snappedf(p.last_lap,.01)," speed ",roundi(mx*3.6)," min ",roundi(minimum*3.6)," slip ",snappedf(rad_to_deg(worst),.1)," near ",int(worst_s)," heading ",snappedf(rad_to_deg(heading),.1)," margin ",snappedf(margin,.1)," rails ",touches," contacts ",knocks," damage ",damage," CPU ",(Time.get_ticks_msec()-t)*.001)
	if (!flags.has("short") and (!r.finished or p.laps!=1 or p.last_lap<300. or p.last_lap>1100.)) or touches.max()>0 or damage.max()>12 or heading>.85:errors.append(pair)
