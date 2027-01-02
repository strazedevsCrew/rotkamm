extends SceneTree
var course
var race
var failures:=[]
const DT=1./120.
func check(result:bool,label:String):
	if !result:failures.append(label)
func place(s:=0.,v:=0.,heading:=0.,assist:=true):
	race.reset(0,1,1,true,race.Dynamics.ALL_AIDS if assist else 0)
	var p=race.player
	p.s=s
	p.v=v
	p.heading=heading
	race.dynamics.place(p)
	return p
func _initialize():
	course=load("res://src/course.gd").new()
	race=load("res://src/race.gd").new(course)
	for car in preload("res://src/spec.gd").NAMES.size():
		race.model=car
		var distances=[]
		for wet in [0.,1.]:
			var p=place()
			for i in 1450:
				race.advance(DT,1.,0.,0.,false,wet)
				if p.v>100./3.6:break
			var stamp=race.race_time
			var progress=p.s
			var t=0
			for i in 950:
				race.advance(DT,0.,1.,0.,false,wet)
				t+=1
				if p.speed<.14:break
			distances.append(p.s-progress)
			print("%s %s 0-100 %.3fs 100-0 %.2fm (%ds) at s%.1f x%.2f"%[p.spec.NAMES[car],"wet" if wet else "dry",stamp,p.s-progress,t/120.,p.s,p.x])
			check(stamp>2.2 and stamp<8.5,"acceleration %d"%car)
			check(t<700 and p.s-progress>21. and p.s-progress<65.,"braking %d"%car)
		check(distances[1]>distances[0]*1.15,"wet brake distance")
		var q=place(.0,28.)
		var h0=q.yaw
		for i in 125:race.advance(DT,0.,0.,.61 if i<32 else .0,false,.0)
		var dyaw=angle_difference(h0,q.yaw)
		print("Steer pulse: yaw %.3f, x %.2f, front %.3f, yaw_rate %.3f"%[dyaw,q.x,q.wheel_angle,q.yaw_rate])
		check(dyaw>.033 and absf(q.wheel_angle)<.002,"no heading correction")
		q=place(116.,32.)
		h0=q.yaw
		for i in 535:
			if absf(q.x)>5.:break
			race.advance(DT,0.,0.,0.,false,.0)
		print("Free run: s%.1f x%.2f heading relative %.3f abs change %.3f"%[q.s,q.x,q.heading,angle_difference(h0,q.yaw)])
		check(absf(angle_difference(h0,q.yaw))<.035 and absf(q.x)>5.,"free run")
		q=place(.0,25.)
		var slide=.0
		for i in 94:
			race.advance(DT,0.,0.,.72 if i<53 else -.5,i>22 and i<70,.0)
			slide=maxf(slide,absf(q.slip))
		print("Handbrake: %.1f deg drift, %.3f rad/s yaw"%[rad_to_deg(slide),q.yaw_rate])
		check(slide>.16,"handbrake slip")
		q=place()
		for i in 179:race.advance(DT,0.,1.,0.,false,.0)
		check(q.v< -2. and q.reverse,"reverse")
		for i in 250:race.advance(DT,1.,0.,0.,false,.0)
		check(q.v>3. and !q.reverse,"forward")
		for wet in [0.,1.]:
			lap(wet)
	print("PHYSICS ",failures)
	quit(0 if failures.is_empty() else 1)

func lap(wet:float):
	var p=place(-5.)
	var max_x=0.
	var max_slip=.0
	var max_speed=.0
	var impacts=0
	var u=Vector3.ZERO
	for i in 22500:
		if i%2==0:
			u=race.pilot(p,race.sample(race.bot_path,p.s+4.1),race.sample(race.dry_plan,p.s+1.6)*sqrt(race.grip)*.927)
		race.advance(DT,u.x,u.y,u.z,false,wet)
		max_x=maxf(max_x,absf(p.x))
		max_slip=maxf(max_slip,absf(p.slip))
		max_speed=maxf(max_speed,p.speed)
		for e in race.events:
			if e[0]=="wall":
				if !impacts:print("  first wall s%.1f x%.2f v%.1f heading%.2f at %.1fs"%[p.s,p.x,p.v,p.heading,race.race_time])
				impacts+=1
		race.events.clear()
		if race.finished or impacts>18:break
	print("  lap %.2f s  %d m  %.1f kph   max x %.2f   drift %.1f deg   walls %d"%[race.race_time,p.s,max_speed*3.6,max_x,rad_to_deg(max_slip),impacts])
	check(race.finished and impacts==0,"lap %d %.0f"%[race.model,wet])
