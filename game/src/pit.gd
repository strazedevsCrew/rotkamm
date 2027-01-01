extends RefCounted

# Lane control lives on the fixed 120 Hz clock. Only the presentation reads
# the service clock, so skipping a frame cannot skip a wheel or credit a stop.
enum { ROAD, LEAVING, INBOUND, WORK }
const LIMIT=60./3.6
const ENTRY=-205.
const RELEASE=-3.
const STALL=16.48
const LANE=10.82
const TIME=8.6
const CHANGE_ORDER=[0,2,1,3]
const TIGHT=6.56
const WARN=.64
const DUE=.82
const MIN_LAP_WEAR=.258
var enabled:=false
var slot:=0
var state:=ROAD
var wear:=PackedFloat32Array([0.,0.,0.,0.])
var stops:=0
var mask:=0
var clock:=0.
var requested:=false
var anchor:=0.
var entry_x:=.0
var entry_s:=.0
var entry_heading:=.0
var active_lap:=-1
var release_time:=0.
var follow:=INF # highest speed that keeps the distance to the car in front

func bay()->float:
	return -58.-10.5*slot

func in_lane()->bool:
	return state!=ROAD

func working()->bool:
	return state==WORK

func required(laps:int)->bool:
	return enabled and laps>=3 and stops==0

func peak()->float:
	return maxf(maxf(wear[0],wear[1]),maxf(wear[2],wear[3]))

func due()->bool:
	return enabled and peak()>=DUE-.000001

func needs_tyres(p,laps:int)->bool:
	# If another lap follows, an almost spent set cannot last until the
	# next entry. The final lap itself only needs the hard wear limit.
	return due() or (enabled and p.laps+1<laps and peak()>=1.-MIN_LAP_WEAR-.000001)

func toggle()->bool:
	if !enabled or in_lane():return false
	requested=!requested
	return requested

func forced(p,laps:int)->bool:
	return needs_tyres(p,laps) or (required(laps) and p.laps>=laps-2)

func grip(i:int)->float:
	var x=wear[i]
	return 1.-.045*smoothstep(.22,.72,x)-.238*smoothstep(.68,1.,x)

func consume(p,dt:float,length_m:float):
	if !enabled or p.finished or state!=ROAD:return
	# Short races use compressed tyre life. Distance and contact work, not
	# wall-clock time, determine wear, including a driven wheel spinning in place.
	var scale=dt/length_m
	for i in 4:
		var spin=absf(p.wheel_omega[i]*(p.spec.front_radius if i<2 else p.spec.radius)-p.long_v)
		var rub=p.tyre_skid[i]
		var scrub=absf(p.wheel_lateral[i])*.00032
		var distance=p.speed*(MIN_LAP_WEAR+.038*absf(p.lateral)/9.81+.38*rub*rub)
		wear[i]=minf(1.,wear[i]+scale*(distance+minf(spin,72.)*(.041+.42*rub)+minf(scrub,9.)*.063))

func begin(p,number:int,from_box:bool,dynamics):
	enabled=true
	slot=number
	if !from_box:return
	state=LEAVING
	p.s=bay()
	p.grid=p.s
	p.x=STALL
	p.target=1.84
	p.lane=.0
	p.heading=.0
	p.v=.0
	p.side_v=.0
	p.gear=1
	locate(p,dynamics)

func locate(p,dynamics):
	# Reprojection at kilometre-scale coordinates naturally has float error.
	# Pin the controlled station until normal tyre physics takes over.
	var s=p.s
	var x=p.x
	dynamics.place(p)
	p.s=s
	p.x=x
	p.anchor=Vector4(p.s,p.x,p.v,p.heading)

# Start the assistant early enough to brake smoothly before the 60 sign.
func approach(v:float)->float:
	return minf(ENTRY,-163.-maxf(.0,v*v-LIMIT*LIMIT)/(2.*9.6))

func too_late(p,length_m:float)->bool:
	var distance=p.s-(p.laps+1)*length_m
	return distance> -178. or distance> -148.-maxf(.0,p.v*p.v-LIMIT*LIMIT)/(2.*10.7)

func request_entry(p,length_m:float,laps:int)->bool:
	if !enabled or in_lane() or p.finished or p.lap_start<.0:return false
	if p.laps==active_lap or !(requested or forced(p,laps)):return false
	var line=(p.laps+1)*length_m
	var distance=p.s-line
	if distance<approach(p.v) or too_late(p,length_m) or p.long_v<.0:return false
	active_lap=p.laps
	state=INBOUND
	anchor=line
	entry_s=distance
	entry_x=p.x
	entry_heading=p.heading
	requested=false
	clock=.0
	mask=0
	p.reverse=false
	p.reverse_t=.0
	p.side_v=.0
	p.shift=.0
	p.hold_gear=.0
	p.skid=.0
	p.wobble=.0
	p.bounce=.0
	p.roll=.0
	p.pitch=.0
	p.tyre_skid.fill(.0)
	p.road_angles.fill(.0)
	p.steer=.0
	p.yaw_rate=.0
	p.contact_cd=.0
	p.lateral=.0
	p.accel=.0
	p.feedback=.0
	return true

func path(s:float)->float:
	if state==INBOUND:
		var target=lerpf(entry_x,LANE,smoothstep(maxf(entry_s,-184.),-128.,s))
		return lerpf(target,STALL,smoothstep(bay()-16.,bay(),s))
	var target=lerpf(STALL,LANE,smoothstep(bay(),bay()+14.,s))
	return lerpf(target,1.98,smoothstep(-43.,RELEASE,s))

func offset(i:int)->float:
	return CHANGE_ORDER[i]*.164

func wheel_time(i:int)->float:
	return maxf(.0,clock-offset(i))

func height()->float:
	return .188*smoothstep(.27,1.13,clock)*(1.-smoothstep(7.21,8.04,clock)) if working() else .0

func phase()->String:
	if state==LEAVING:return "AUSFAHRT"
	if state==INBOUND:return "EINFAHRT"
	if clock<1.1:return "ANHEBEN"
	if clock<2.27:return "LÖSEN"
	if clock<3.86:return "ABNEHMEN"
	if clock<5.64:return "AUFSTECKEN"
	if clock<7.16:return "FESTZIEHEN"
	if clock<8.03:return "ABSENKEN"
	return "FREIGABE"

func service(p,dt:float):
	clock=minf(TIME,clock+dt)
	for i in 4:
		if wheel_time(i)>=TIGHT and !(mask&(1<<i)):
			mask|=1<<i
			wear[i]=.0
	if clock>=TIME and mask==15:
		stops+=1
		state=LEAVING
		release_time=2.4
		p.brake=.0
		p.gear=1

# Cars in the lane have no contacts, so they queue: one length plus a third of a second.
func queue(p,drivers:Array,length_m:float):
	follow=INF
	if working():return
	for other in drivers:
		if other==p or !other.pit.in_lane() or other.pit.working():continue
		var gap=fposmod(other.s-p.s,length_m)
		if gap<.01 or gap>70.:continue
		if other.x>STALL-1.2:continue # still in its box, the lane is free
		if absf(other.x-p.x)>2.6 and !(state==LEAVING and other.pit.state==LEAVING):continue
		follow=minf(follow,maxf(.0,other.v+(gap-6.6-.33*p.v)*1.4))

func run(p,dynamics,dt:float,drive:Vector3):
	if working():
		service(p,dt)
		return
	var before=p.s-anchor
	var entering=state==INBOUND
	var speed=maxf(.0,p.v)
	var goal=LIMIT
	if entering:
		var end_speed=maxf(.0,sqrt(maxf(.0,2.*6.3*(bay()-before)))-6.3*dt)
		goal=minf(end_speed,maxf(LIMIT,speed-10.7*dt))
		if before< -168.:goal=maxf(goal,LIMIT)
	else:
		release_time=maxf(.0,release_time-dt)
		var power=drive.x
		if release_time>0. and drive.y<.03:power=maxf(power,.61)
		goal=clampf(speed+dt*(6.8*power-10.*drive.y-.61),.0,LIMIT)
	goal=minf(goal,follow)
	p.v=move_toward(speed,goal,(10.7 if goal<speed else 6.78)*dt)
	if !entering:p.v=minf(LIMIT,p.v)
	p.brake=clampf((speed-p.v)/dt*.102,.0,1.)
	p.throttle=clampf((p.v-speed)/dt*.15,.0,1.)
	p.gear=2 if p.v>14. else 1
	p.rpm=1130.+p.v*(189. if p.gear==2 else 298.)
	var s=before+p.v*dt
	if entering and (s>=bay() or (s>=bay()-.0005 and p.v<.099)):
		s=bay()
		state=WORK
		clock=.0
		p.v=.0
		p.throttle=.0
		p.brake=1.
		p.gear=1
		p.rpm=1130.
		p.heading=.0
		p.x=STALL
		p.road_angles.fill(.0)
		p.steer=.0
	elif !entering and s>=RELEASE:
		state=ROAD
		p.x=1.98
		p.heading=.0
		p.road_angles.fill(.0)
		p.steer=.0
		p.invuln=1.36
		p.ai_time=-1.
		p.gear=1
		p.lane=1.98
		p.target=1.98
		p.plan=25.
	else:
		p.x=path(s)
		var radius=clampf(1.-dynamics.course.bend(p.s)*p.x,.58,1.53)
		var aim=atan((path(s+.19)-path(s-.19))/(.38*radius))
		if entering:aim=lerp_angle(entry_heading,aim,smoothstep(entry_s,entry_s+8.,s))
		p.heading=aim
		var rack=clampf((path(s+1.)+path(s-1.)-2.*p.x+dynamics.course.bend(p.s))*p.spec.wb,-.41,.41)
		p.road_angles[0]=rack
		p.road_angles[1]=rack
		p.steer=rack
	p.s=anchor+s
	locate(p,dynamics)
	for i in 4:
		p.wheel_spin[i]=fposmod(p.wheel_spin[i]+p.wheel_omega[i]*dt,TAU)
	p.spin=p.wheel_spin[2]

