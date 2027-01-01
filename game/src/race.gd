extends RefCounted

# Free motion in the horizontal plane. Road station s and lateral position x
# are derived readings used by timing, AI, terrain, and presentation.
const Spec=preload("res://src/spec.gd")
const Dynamics=preload("res://src/dynamics.gd")
const AIDS={"abs":Dynamics.ABS,"tc":Dynamics.TC,"esc":Dynamics.ESC}
const STEP=1./120.
class Driver:
	var spec
	var pit=preload("res://src/pit.gd").new()
	var remote:=false
	var bot:=false
	var contact_id:=0
	var fresh_until:=-1.
	var retired:=false
	var seat:=0
	var pos:=Vector2.ZERO
	var velocity:=Vector2.ZERO
	var forward:=Vector2.UP
	var right:=Vector2.RIGHT
	var yaw:=0.
	var track_yaw:=0.
	var yaw_rate:=0.
	var visual_dt:=0.
	var speed:=0.
	var long_v:=0.
	var side_v:=0.
	var along_speed:=0.
	var grade:=0.
	var bank:=0.
	var wheel_angle:=.0
	var direct_wheel:=false
	var pedal_mode:=false
	var rack_limit:=.47
	var feedback:=.0
	var pitch_v:=.0
	var roll_v:=.0
	var bounce:=.0
	var tc:=.0
	var tc_cut:=.0
	var abs_active:=.0
	var esc_active:=.0
	var changed_gear:=0
	var synced:=false
	var anchor:=Vector4.ZERO
	var reverse:=false
	var jammed:=.0
	var collisions:=0
	var rear_skid:=.0
	var wheel_spin:=PackedFloat32Array([0.,0.,0.,0.])
	var wheel_omega:=PackedFloat32Array([0.,0.,0.,0.])
	var wheel_lateral:=PackedFloat32Array([0.,0.,0.,0.])
	var wheel_long:=PackedFloat32Array([0.,0.,0.,0.])
	var road_angles:=PackedFloat32Array([0.,0.,0.,0.])
	var slides:=PackedFloat32Array([0.,0.,0.,0.])
	var tyre_skid:=PackedFloat32Array([0.,0.,0.,0.])
	var suspension:=PackedFloat32Array([0.,0.,0.,0.])
	var spring_v:=PackedFloat32Array([0.,0.,0.,0.])
	var loads:=PackedFloat32Array([0.,0.,0.,0.])
	var damage=preload("res://src/damage.gd").new()
	var num:int
	var name:String
	var paint:Color
	var s:=0.0
	var x:=0.0
	var v:=0.0
	var heading:=0.0
	var steer:=0.0
	var slip:=0.0
	var accel:=0.0
	var lateral:=0.0
	var brake:=0.0
	var throttle:=0.0
	var skid:=0.0
	var roll:=0.0
	var pitch:=0.0
	var shift:=0.0
	var manual:=false
	var hold_gear:=.0
	var gear:=1
	var rpm:=950.
	var hit:=0.0
	var jolt:=0.0
	var impact_side:=0.0
	var grid:=0.
	var finished:=false
	var finish_time:=0.
	var laps:=0
	var lap_start:=-1.
	var last_lap:=0.
	var fastest:=999999.
	var plan:=0.0
	var target:=0.0
	var lane:=0.0
	var changing:=0.
	var overtaking:=-1
	var pass_exit:=0.
	var ai_time:=-1.
	var ai_target:=0.
	var react:=0.
	var spin:=0.
	var cut:=false
	var reverse_t:=0.
	var launch:=0.0
	var scrub:=0.0
	var wobble:=0.
	var contact_cd:=0.
	var invuln:=0.
	var last_sector:=0
	var draft:=0.
	var offset_velocity:=0.0

	func stale(t:float)->bool:
		return remote and t>fresh_until and !pit.in_lane() and damage.repair_left<=.0 and !finished and !retired

	func solid(t:float)->bool:
		return !finished and !retired and !pit.in_lane() and invuln<=.0 and damage.repair_left<=.0 and (!remote or t<=fresh_until)

const NAMES=["DU","L. Meier","S. König","N. Costa","T. Berger","A. Sato"]
const TEAM=["303843","1f388b","e7e8ee","7344ac","16826e","92aebb","921b32","1d2027"]
# Paints of the saloon: black, grey, silver, white, blue, red, green, bronze.
const SALOON=["0b0c0f","3c4045","a9aeb3","eceded","14264a","5d0d18","16302a","6a5646"]
static func swatch(kind:int,index:int)->Color:
	return Color(TEAM[index] if kind==3 else (SALOON[index] if kind==5 else PAINT[index]))

const PAINT=["ec401c","2179db","f8ce39","7c56cb","17cda5","d4e4eb","bf2052","383e49"]
const COLOR_NAMES=["Magma","Azur","Sonnenblume","Ultraviolett","Mint","Perlweiß","Rubin","Graphit"]
const GRID_X=[2.82,-2.82,2.82,-2.82,2.82,-2.82]
const GEARS=[0.,22.,33.,44.,55.5,68.,81.2]
const MAX_V=80.
const CURB=6.47
const HALF_WIDTH=8.04
var course
var model:=0
var dynamics
var contacts
var brake_help:=false
var air_wake:=1.
var drivers:Array=[]
var player:Driver
var order:Array=[]
var laps_to_win:=3
var difficulty:=1
var aids:=Dynamics.ALL_AIDS
var mechanical:=true
var time_trial:=false
var hosting:=false
var traffic
var race_time:=0.
var lap_times:Array=[]
var events:Array=[]
var finished:=false
var next_rank:=1
var place:=6
var winner_time:=0.0
var recalc_cooldown:=0.
var hint_speed:=0.
var hint_dist:=0.
var hint_sign:=1.
var hint_curve:=0.
var limit:=0.
var best_lap:=999999.
var lap_times_all:Dictionary={}
var assists_applied:=false
var _accum_t:=0.
var grip:=1.
var track_wet:=0.
var dry_plan:=PackedFloat32Array()
var bot_path:=PackedFloat32Array()

func _init(data):
	course=data
	dynamics=Dynamics.new(course)
	contacts=preload("res://src/contact.gd").new(dynamics,events)
	precalculate()
	reset(0,1,3,false)

func aid_enabled(key:String)->bool:
	return (aids&AIDS[key])!=0

func set_aid(key:String,state:bool):
	var bit:int=AIDS[key]
	aids=(aids|bit) if state else (aids&~bit)

func precalculate():
	# For each point, propagate the corner entry speed backwards through braking zones.
	var n=course.count
	dry_plan.resize(n)
	bot_path.resize(n)
	for i in n:
		var s=i*course.stride
		dry_plan[i]=minf(MAX_V,sqrt(10.04/maxf(absf(course.curvature[i]),.0001)))
		bot_path[i]=course.line_x(s+6.)*.617
	for i in range(2*n-1,-1,-1):
		var nxt=dry_plan[(i+1)%n]
		dry_plan[i%n]=minf(dry_plan[i%n],sqrt(nxt*nxt+2.*8.6*course.stride))
	for step in [4,7,9,10,12]:
		var data=bot_path.duplicate()
		for i in n:
			bot_path[i]=.25*data[posmod(i-step,n)]+.5*data[i]+.25*data[(i+step)%n]

func sample(data:PackedFloat32Array,s:float)->float:
	var f=fposmod(s,course.length_m)/course.stride
	var i=int(f)%course.count
	return lerpf(data[i],data[(i+1)%course.count],f-floor(f))

func reset(paint_index:int,skill:int,lap_count:int,solo:bool,enabled_aids:int=Dynamics.ALL_AIDS):
	difficulty=skill
	laps_to_win=lap_count
	aids=enabled_aids
	time_trial=solo
	hosting=false
	traffic=null
	drivers.clear()
	order.clear()
	lap_times.clear()
	events.clear()
	race_time=0.
	_accum_t=0.
	finished=false
	winner_time=0.
	recalc_cooldown=0.
	best_lap=999999.
	next_rank=1
	place=1 if solo else 6
	assists_applied=false
	var chosen=1
	for id in range(1 if solo else 6):
		var p=Driver.new()
		p.num=id
		p.bot=id!=0
		p.spec=Spec.new(model if id==0 else posmod(model+id,Spec.NAMES.size()))
		p.damage.model=p.spec.id
		p.name=NAMES[id]
		var row=5 if id==0 else id-1
		p.s=-4.15-row*8. if !solo else -5.
		p.grid=p.s
		p.x=GRID_X[row] if !solo else 0.
		p.lane=p.x
		p.target=p.x
		if id==0:
			p.paint=swatch(p.spec.id,paint_index)
		else:
			if chosen==paint_index:chosen+=1
			p.paint=swatch(p.spec.id,chosen)
			chosen+=1
			p.react=[.57,.356,.161][skill]+(.086*posmod(id*3,5))
		dynamics.place(p)
		drivers.append(p)
		order.append(p)
	player=drivers[0]
	update_order()
	get_hint()

func begin_pits(from_bays:bool):
	for p in drivers:
		var slot=0 if time_trial else (5 if p==player else p.num-1)
		p.seat=slot
		p.pit.begin(p,slot,from_bays,dynamics)
	update_order()

func party(roster:Dictionary,local_id:int):
	# The local driver always uses the fully detailed model and local controls.
	# Each machine maps the same server seats to its own presentation order.
	hosting=local_id==0
	traffic=preload("res://src/traffic.gd").new(dynamics,contacts)
	var seats=[local_id]
	for id in 6:
		if id!=local_id and roster.has(id):seats.append(id)
	drivers.resize(seats.size())
	order.clear()
	for i in seats.size():
		var seat=seats[i]
		var record=roster[seat]
		var p=drivers[i]
		p.bot=record.get("bot",false)
		p.remote=i!=0 and !(hosting and p.bot)
		p.num=i
		p.seat=seat
		p.name=record.name
		p.spec=Spec.new(record.model)
		p.damage.model=p.spec.id
		p.paint=swatch(record.model,record.paint)
		p.pit.begin(p,seat,true,dynamics)
		order.append(p)
	update_order()

func recover():
	if player.finished or player.pit.in_lane() or player.damage.repair_left>0.:return
	var p=player
	var x=clampf(p.x*.62,-3.65,3.65)
	for opponent in drivers:
		if opponent!=p and opponent.solid(race_time) and absf(dist(p,opponent))<6.2 and absf(x-opponent.x)<2.6:
			x=-3.85 if opponent.x>0 else 3.85
	p.x=x
	p.v=0.
	p.heading=0.
	p.steer=0.
	p.slip=0.
	p.roll=0.
	p.pitch=0.
	p.jolt=0.
	p.gear=1
	p.shift=.0
	p.hold_gear=.0
	p.changed_gear=0
	p.skid=0.
	p.reverse_t=0.
	p.invuln=1.6
	p.offset_velocity=0.
	p.side_v=0.
	p.accel=0.
	p.lateral=0.
	p.reverse=false
	p.rpm=950.
	p.pitch=0.
	p.wobble=0.
	dynamics.place(p)
	events.append(["recover"])

func repair()->bool:
	var p=player
	if p.finished or p.pit.in_lane() or p.damage.peak<.001 or p.damage.repair_left>0.:return false
	recover()
	p.damage.repair_left=p.damage.SERVICE_TIME
	p.invuln=p.damage.repair_left+1.6
	p.contact_cd=0.
	p.hit=0.
	p.wobble=0.
	p.accel=0.
	p.lateral=0.
	p.brake=1.
	p.throttle=0.
	assists_applied=false
	return true

func dist(p:Driver,q:Driver)->float:
	return fposmod(q.s-p.s+course.length_m*.5,course.length_m)-course.length_m*.5

func update_order():
	order.sort_custom(func(a,b):
		if a.retired!=b.retired:return b.retired
		if a.finished or b.finished:
			if a.finished and b.finished:
				if a.finish_time==b.finish_time:return a.seat<b.seat
				return a.finish_time<b.finish_time
			return a.finished
		return a.s>b.s if a.s!=b.s else a.seat<b.seat
	)
	place=order.find(player)+1

func get_hint():
	var best=MAX_V
	hint_dist=0.
	hint_sign=0.
	hint_curve=0.
	for i in 36:
		var ds=6.*i
		var k=course.bend(player.s+ds)
		var max_corner=sqrt(11.45*grip/maxf(.0001,absf(k)))
		if max_corner+ds*.111<best:
			hint_sign=signf(k)
			hint_curve=absf(k)
			hint_dist=ds
			hint_speed=max_corner
			best=max_corner+ds*.111

func plan_ai(p:Driver):
	var level=[.799,.895,.966][difficulty]
	var skill=level*(1.008-minf(p.num,6)*.0085)
	var speed_target=sample(dry_plan,p.s+1.65)*skill*sqrt(grip)*(1.-.73*p.damage.grip_loss if mechanical else 1.)
	var center=sample(bot_path,p.s+5.25)
	var lane=p.lane*exp(-maxf(0.,p.s-54.)*.021)
	var spacing=sin(p.num*5.7+p.s*.006)*.538
	var desired=clampf(center+lane+spacing,-4.65,4.65)
	var lane_limit=5.
	var max_bend=absf(course.bend(p.s+maxf(11.,p.v*.66)))
	if course.ring:
		# Reserve a full car width ahead of any side-by-side move. On a
		# narrowing bend the AI stays behind instead of targeting the verge.
		var hw=course.half_width(p.s)
		var forward_step=maxf(8.,p.speed*.32)
		for i in range(1,6):
			var point=p.s+forward_step*i
			hw=minf(hw,course.half_width(point))
			max_bend=maxf(max_bend,absf(course.bend(point)))
		lane_limit=clampf(hw-1.23-.43*smoothstep(.008,.025,max_bend),1.81,4.48)
		desired=clampf(center*.74+lane+spacing*.63,-lane_limit,lane_limit)
	var avoid=.0
	var closest=39.
	var left=-lane_limit
	var right=lane_limit
	var ahead:Driver=null
	var target:Driver=null
	var neighbours=0
	var arc=absf(course.bend(p.s+maxf(11.,p.v*.66)))
	for other in drivers:
		if other==p or !other.solid(race_time):continue
		var d=dist(p,other)
		var sep=other.x-p.x
		if d> -6. and d<8.65:
			neighbours+=1
			if sep<0.:left=maxf(left,other.x+3.03)
			else:right=minf(right,other.x-3.03)
			if absf(sep)<2.57:avoid-=signf(sep+.002)*(2.57-absf(sep))*.94
		if d>.02 and d<closest and absf(sep)<2.85:
			ahead=other
			closest=d
		if p.overtaking==other.num and d> -7.3 and d<42.:
			target=other
	if !target:
		p.overtaking=-1
		p.changing=.0
	var passing_ok=!course.ring or (lane_limit>2.42 and max_bend*maxf(121.,p.speed*p.speed)<5.35 and !p.finished and (race_time>6. or neighbours<2))
	if !target and ahead and closest<32. and race_time>1.3 and p.v>14. and passing_ok and (speed_target>ahead.v+1.4 or closest<11.):
		var pref=-1. if ahead.x>0. else 1.
		if ahead.x-p.x< -1.1:pref=1.
		elif ahead.x-p.x>1.1:pref=-1.
		for side in [pref,-pref]:
			var shift=ahead.x+side*3.47
			if shift<left or shift>right:continue
			var open=true
			for other in drivers:
				if other==p or other==ahead or !other.solid(race_time):continue
				var d=dist(p,other)
				if d> -8.7 and d<closest+6.6 and absf(other.x-shift)<2.47:
					open=false
					break
			if open and arc*maxf(0.,p.long_v)*maxf(0.,p.long_v)<8.6:
				p.overtaking=ahead.num
				p.changing=side
				target=ahead
				break
	if target:
		var gap=dist(p,target)
		var side_pos=target.x+p.changing*3.39
		var lane_target=maxf(desired,side_pos) if p.changing>0. else minf(desired,side_pos)
		if !passing_ok and gap>7.:
			p.overtaking=-1
			p.changing=.0
		else:desired=lerpf(desired,lane_target,1.-smoothstep(8.,33.,gap))
	if drivers.size()>1:
		# Follow every car we could converge with. Include closing speed and
		# the approach to a narrowing corner. Fading by lateral separation
		# avoids acceleration spikes when a different leader becomes nearest.
		var desired_speed=speed_target
		var risk=smoothstep(.005,.022,max_bend)
		for other in drivers:
			if other==p or !other.solid(race_time):continue
			var d=dist(p,other)
			if d<.15 or d>35.:continue
			var sep=absf(other.x-p.x)
			var clear_lane=smoothstep(2.4+risk*.4,3.2+risk*.74,sep)
			if clear_lane>=1.:continue
			var closing=maxf(.0,p.v-other.v)
			var safe=7.6+minf(4.5,.063*p.speed)+1.2*track_wet+.55*closing
			var following=other.v+clampf((d-safe)*.84,-7.,20.)
			var side_by_side=1.-smoothstep(2.4,6.3,d)
			var clear_side=side_by_side*smoothstep(2.15,2.77,sep)
			speed_target=minf(speed_target,lerpf(following,desired_speed,maxf(clear_lane,clear_side)))
	if neighbours>0 or target:
		speed_target*=1.-.067*smoothstep(3.,10.,arc*p.speed*p.speed)
	if left<right:desired=clampf(desired,left,right)
	else:desired=p.x
	var dt=clampf(race_time-p.ai_time,.0,.075)
	if p.ai_time<.0:p.ai_target=p.x
	p.ai_time=race_time
	var rate=lerpf(3.2,1.44,smoothstep(17.,62.,p.speed))
	p.ai_target=move_toward(p.ai_target,clampf(desired,-5.,5.),dt*rate)
	var margin=lane_limit+(.0 if course.ring else .24)
	p.target=clampf(p.ai_target+avoid,-margin,margin)
	p.plan=minf(79.,maxf(0.,speed_target))
	if p.finished:p.plan=minf(26.,p.plan*.91)

# Pursuit is exclusive to AI drivers and scripted tests. This returns ordinary
# throttle, brake, and steering requests, subject to the same contact physics.
func pilot(p:Driver,lane:float,goal:float)->Vector3:
	var speed=maxf(.0,p.long_v)
	var look=clampf(6.7+.433*speed,6.7,30.)
	var future=course.pos(p.s+look,clampf(lane,-5.27,5.27))
	var delta=Vector2(future.x,future.z)-p.pos
	var angle=atan2(delta.dot(p.right),delta.dot(p.forward))
	var curve=2.*sin(angle)/maxf(4.4,delta.length())
	var target_rate=speed*curve
	var desired=atan(p.spec.wb*curve)+p.spec.k_under*clampf(curve*speed*speed,-15.,15.)
	desired-=.047*(p.yaw_rate-target_rate)
	desired-=.35*signf(p.slip)*maxf(.0,absf(p.slip)-.074)
	var amount=clampf(desired/p.spec.steering_limit(p.speed),-1.,1.)
	var axis=signf(amount)*(sqrt(.638*.638+1.448*absf(amount))-.638)/.724
	var diff=goal-speed
	if absf(p.heading)>.63:diff=minf(diff,7.-speed)
	var acc=clampf(.435*diff,.0,1.)
	var br=clampf(-.448*diff,.0,.98)
	return Vector3(acc,br,axis)

func step_car(p:Driver,dt:float,drive:Vector3,hand:bool):
	if p.damage.repair_left>0.:
		p.damage.repair_left=maxf(.0,p.damage.repair_left-dt)
		if p.damage.repair_left<=0.:
			p.damage.clear()
			if p==player:events.append(["service"])
		return
	if p!=player and race_time<p.react:return
	if p.pit.enabled:
		p.pit.request_entry(p,course.length_m,laps_to_win)
		if p.pit.in_lane():
			var served=p.pit.stops
			p.pit.queue(p,drivers,course.length_m)
			p.pit.run(p,dynamics,dt,drive if p==player else Vector3(.91,.0,.0))
			if p==player and p.pit.stops>served:events.append(["tyres"])
			return
	if p==player:
		limit=sample(dry_plan,p.s+1.72)*sqrt(grip)
		assists_applied=false
		if brake_help and !hand and p.long_v>limit+1.1 and p.speed>18.:
			var strength=clampf((p.long_v-limit)*.32,.0,1.)
			drive.x*=1.-strength
			drive.y=maxf(drive.y,.84*strength)
			assists_applied=true
	dynamics.tick(p,dt,drive.x,drive.y,drive.z,hand,track_wet,aids if p==player else Dynamics.ALL_AIDS,mechanical)
	p.pit.consume(p,dt,course.length_m)
	if p.changed_gear!=0:
		if p==player:events.append(["shift",p.changed_gear>0])
		p.changed_gear=0
	contacts.fence(p)
	if p!=player and !p.finished:
		var stuck=(p.along_speed<1.6 or absf(p.heading)>1.01 or absf(p.x)>6.855) and race_time>3.
		p.jammed=p.jammed+dt if stuck else maxf(.0,p.jammed-3.*dt)
		if p.jammed>2.9:
			p.x=clampf(p.x*.57,-4.,4.)
			p.heading=0.
			p.v=0.
			p.side_v=0.
			p.steer=.0
			p.invuln=1.45
			p.jammed=.0
			dynamics.place(p)

func collide(a:Driver,b:Driver):
	if dynamics.changed(a):dynamics.place(a)
	if dynamics.changed(b):dynamics.place(b)
	contacts.pair(a,b)

func check_lap(p:Driver,before:float,dt:float):
	if p.finished:return
	var mark=p.laps*course.length_m
	if p.lap_start<0.:mark=0.
	else:mark+=course.length_m
	if before<mark and p.s>=mark:
		var t=race_time-dt+dt*(mark-before)/maxf(p.s-before,.0001)
		if p.lap_start<0.:
			p.lap_start=t
			return
		p.last_lap=t-p.lap_start
		p.lap_start=t
		p.fastest=minf(p.fastest,p.last_lap)
		p.laps+=1
		if p==player:
			lap_times.append(p.last_lap)
			events.append(["lap",p.last_lap,p.last_lap<best_lap])
			best_lap=minf(best_lap,p.last_lap)
		if p.laps==laps_to_win:
			p.finished=true
			# One precision for every online result, including the driver's
			# own display. A photo finish must sort identically on every PC.
			p.finish_time=PackedFloat32Array([t])[0] if traffic!=null else t
			if winner_time<=0.:winner_time=p.finish_time
			if p==player:
				finished=true
				events.append(["finish"])

func step(dt:float,acc:float,brk:float,steer:float,hand:bool,wet:float):
	if finished and !hosting:return
	track_wet=wet
	grip=1.-.306*wet
	race_time+=dt
	recalc_cooldown-=dt
	if recalc_cooldown<=0.:
		recalc_cooldown=.055
		get_hint()
		for p in drivers:
			if p.remote or (hosting and p.finished):continue
			if p!=player and !p.pit.in_lane():plan_ai(p)
			var draft_goal=.0
			for leader in drivers:
				if leader==p or !leader.solid(race_time):continue
				var distance=leader.pos-p.pos
				var gap=distance.dot(p.forward)
				var lateral=absf(distance.dot(p.right))
				if gap>3.9 and gap<38. and lateral<3.8 and leader.speed>17.:
					var f=smoothstep(17.,36.,leader.speed)*(1.-smoothstep(.54,2.4+gap*.018,lateral))
					draft_goal=maxf(draft_goal,f*(1.-smoothstep(5.,37.,gap)))
			p.draft=lerpf(p.draft,draft_goal,.156)
	var prev=PackedFloat64Array()
	for p in drivers:
		prev.append(p.s)
		if hosting and p.finished:continue
		p.damage.cooldown=maxf(.0,p.damage.cooldown-dt)
		p.damage.scrape_time=maxf(.0,p.damage.scrape_time-dt)
		p.jolt=maxf(.0,p.jolt-dt*2.35)
		p.hit=maxf(.0,p.hit-dt*4.85)
		p.contact_cd=maxf(.0,p.contact_cd-dt)
		if p.remote:
			if p.fresh_until>=race_time:traffic.predict(p,dt)
			continue
		p.invuln=maxf(.0,p.invuln-dt)
		if p==player:
			step_car(p,dt,Vector3(acc,brk,steer),hand)
		else:
			step_car(p,dt,pilot(p,p.target,p.plan),false)
	if hosting or traffic==null:
		for i in drivers.size():
			var a=drivers[i]
			if a.pit.in_lane() or a.finished or a.retired:continue
			for j in range(i+1,drivers.size()):
				var b=drivers[j]
				if b.pit.in_lane() or b.finished or b.retired:continue
				if absf(dist(a,b))>6.4:continue
				if hosting:traffic.solve(a,b,race_time)
				else:contacts.pair(a,b)
	for i in drivers.size():
		var p=drivers[i]
		if p.remote or p.pit.in_lane() or (hosting and p.finished):continue
		if absf(p.x)>(2.18 if course.ring else 5.49) and p.contact_cd>.01:contacts.fence(p)
		check_lap(p,prev[i],dt)
	update_order()

func advance(delta:float,acc:float,br:float,steer:float,hand:bool,wet:float):
	for p in drivers:
		if !p.remote and dynamics.changed(p):dynamics.place(p)
	_accum_t+=minf(delta,.125)
	while _accum_t+.00000001>=STEP:
		step(STEP,acc,br,steer,hand,wet)
		_accum_t-=STEP
	# Leaves the motion state, contact points and race clock on exact physics
	# ticks. The renderer fills the fractional tick independently.
	var remainder=clampf(_accum_t,.0,STEP)
	for p in drivers:
		if !p.remote:p.visual_dt=remainder if p.damage.repair_left<=0. and !p.finished else .0

func lap_time()->float:
	if player.finished:return player.last_lap
	if player.lap_start<0.:return 0.
	return maxf(.0,race_time-player.lap_start)
