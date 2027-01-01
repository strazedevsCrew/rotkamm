extends SceneTree
const Course=preload("res://src/course.gd")
const Race=preload("res://src/race.gd")
var failures=[]
var checked=0
func check(ok,msg):
	checked+=1
	if !ok:
		failures.append(msg)
		print("FAIL ",msg)
func _initialize():
	for track in [0,1]:
		var r=Race.new(Course.new(track))
		if !r.has_method("begin_pits"):
			check(false,"Missing pit lane")
			continue
		for model in preload("res://src/spec.gd").NAMES.size():
			r.model=model
			test_model(r)
		test_grid(r)
		test_request(r)
		test_fast_arrival(r)
		test_remaining_life(r)
	print("BOX TESTS ",checked," FAILURES ",failures)
	quit(0 if failures.is_empty() else 1)
func test_model(r):
	r.reset(0,0,3,true)
	r.begin_pits(true)
	var p=r.player
	var b=p.pit
	check(p.s< -40. and p.x>15. and b.in_lane(),"start in bay")
	for j in 35:r.advance(.02,.0,.0,.0,false,.0)
	check(absf(p.v)<.001 and p.s==p.grid,"no launch without throttle")
	var peak=.0
	for j in 720:
		r.advance(.02,1.,.0,.0,false,.0)
		if !b.in_lane():break
		peak=maxf(peak,p.speed)
	check(peak<=60./3.6+.02 and peak>12.,"speed limiter")
	check(!b.in_lane() and p.x>=.0 and p.x<3.35 and p.s<.0 and p.damage.peak<.0001,"smooth merge before timing line")
	for j in 50:r.advance(.02,1.,.0,.0,false,.0)
	check(p.lap_start>=0. and p.laps==0 and b.stops==0,"out lap timing")
	var base=b.wear[2]
	var normal=b.wear[0]
	p.speed=32.
	p.tyre_skid[2]=.87
	p.wheel_omega[2]=217.
	for i in 300:b.consume(p,1./60.,r.course.length_m)
	check(b.wear[2]-base>b.wear[0]-normal and b.wear[0]>normal,"separate tread, wheelspin")
	b.wear[0]=.95
	check(b.grip(0)<.91 and b.grip(1)>.985 and b.due(),"worn tyres lose grip")
	r.reset(1,1,3,true)
	r.begin_pits(false)
	p=r.player
	b=p.pit
	p.lap_start=0.
	check(b.required(3) and !b.required(1),"three-lap rule")
	place(r,0)
	r.advance(.02,.0,.0,.0,false,.0)
	check(!b.in_lane(),"fresh tyres optional on lap one")
	place(r,1)
	var old_time=r.race_time
	var worked=false
	var partial=false
	var completed=false
	var dt=.0166666667
	var elapsed=.0
	var old_pos=p.pos
	var oldv=p.speed
	var worst=.0
	b.wear.fill(.52)
	for j in 1900:
		r.advance(dt,.88,.0,.0,false,.0)
		worst=maxf(worst,p.pos.distance_to(old_pos))
		old_pos=p.pos
		if b.working():
			worked=true
			elapsed+=dt
			if b.mask>0 and b.mask<15:
				partial=true
				check(b.stops==0 and b.required(3),"four tyres before credit")
			check(p.speed<.001 and p.x>15. and absf(p.s-2.*r.course.length_m-b.bay())<.05,"car immobilised at correct stall")
			r.recover()
		if b.stops==1 and !b.in_lane():
			completed=true
			break
	check(worked and completed and partial,"compulsory stop with staggered wheels")
	check(worst<.95,"no teleport across wall %.2f"%worst)
	check(elapsed>=8. and elapsed<10. and r.race_time-old_time>elapsed+7.,"service consumes race time")
	check(b.peak()<.002 and !b.required(3) and p.damage.peak<.01 and p.laps==1,"new tyres and lap count")
	check(p.s<r.course.length_m*2. and p.s>r.course.length_m*2.-6.,"release before line")
	for j in 30:r.advance(.02,.6,.0,.0,false,.0)
	check(p.laps==2 and !r.finished,"lap counted once after service")
func place(r,lap):
	var p=r.player
	p.laps=lap
	p.lap_start=0.
	p.s=r.course.length_m*(lap+1)-205.
	p.v=25.
	p.gear=2
	p.x=-1.24
	p.heading=0.
	r.dynamics.place(p)
func test_grid(r):
	r.reset(0,0,5,false)
	r.begin_pits(true)
	var places=[]
	for d in r.drivers:
		check(!places.has(d.pit.slot) and d.s==d.pit.bay(),"unique bay")
		places.append(d.pit.slot)
	for i in 375:
		var u=Vector3(.74,0,0)
		if !r.player.pit.in_lane():
			r.plan_ai(r.player)
			u=r.pilot(r.player,r.player.target,r.player.plan*.97)
		r.advance(1./30.,u.x,u.y,u.z,false,.0)
	for d in r.drivers:
		print("GRID ",r.course.title," ",d.num," s ",d.s," x ",d.x," v ",d.v," dmg ",d.damage.peak," lap ",d.lap_start)
		check(!d.pit.in_lane() and d.damage.peak<.01 and d.lap_start>=0.,"grid exits safely "+str(d.num))
func test_request(r):
	for worn in [false,true]:
		r.reset(1,1,1,true)
		r.begin_pits(false)
		var b=r.player.pit
		place(r,0)
		if worn:b.wear[1]=.9
		else:
			check(b.toggle() and b.requested,"queue")
			check(!b.toggle() and !b.requested,"cancel")
			b.toggle()
		r.advance(.05,.4,.0,.0,false,.0)
		check(b.in_lane(),"requested / worn on short race")
		check(!r.repair() and b.in_lane(),"roadside service cannot replace tyres")
func test_remaining_life(r):
	r.reset(0,1,5,true)
	r.begin_pits(false)
	var b=r.player.pit
	b.stops=1
	b.wear[3]=.75
	place(r,3)
	check(b.forced(r.player,5),"not enough reserve for another lap")
	place(r,4)
	check(!b.forced(r.player,5),"remaining tread sufficient for finish")
	b.wear[3]=.82
	check(b.forced(r.player,5),"automatic stop at wear limit")
func test_fast_arrival(r):
	r.reset(0,1,3,true)
	r.begin_pits(false)
	var p=r.player
	var b=p.pit
	b.slot=5
	place(r,1)
	var line=2.*r.course.length_m
	p.s=line-440.
	p.v=72.
	p.gear=6
	p.x=.68
	r.dynamics.place(p)
	var max_lane_speed=.0
	var max_decel=.0
	for i in 2000:
		if !b.in_lane():
			if !b.request_entry(p,r.course.length_m,3):
				p.s+=p.v/120.
				r.dynamics.place(p)
				continue
		var prev=p.v
		b.run(p,r.dynamics,1./120.,Vector3.ONE)
		max_decel=maxf(max_decel,120.*(prev-p.v))
		if p.s>=line-155.:max_lane_speed=maxf(max_lane_speed,p.speed)
		if b.working():break
	check(b.working(),"reaches early stall from 259 km/h")
	check(max_lane_speed<=b.LIMIT+.1,"brakes before limiter board %.1f"%max_lane_speed)
	check(max_decel<12.,"no braking discontinuity %.1f"%max_decel)

