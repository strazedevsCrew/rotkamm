extends SceneTree
# Contact physics for a six-seat field. Replay the impact on the other
# driver's timeline, with the player at a different array index.
const Room=preload("res://src/room.gd")
const Race=preload("res://src/race.gd")
const Wire=Room.Wire
var c
var grid
var tests=0
var failures=[]
func check(ok,msg):
	tests+=1
	if !ok:
		failures.append(msg)
		print("FAIL ",msg)
func seat(r,id):
	for p in r.drivers:
		if p.seat==id:return p
func race(id):
	var r=Race.new(c)
	r.reset(0,1,3,false)
	r.party(grid,id)
	r.race_time=5.
	return r
func park(r,i,s,x,v,side:=.0,angle:=.0):
	var p=seat(r,i)
	p.pit.state=p.pit.ROAD
	p.s=s
	p.lap_start=1.
	p.x=x
	p.heading=angle
	p.v=v
	p.side_v=side
	p.gear=2
	r.dynamics.place(p)
	return p
func snapshot(dest,src,t:=5.):
	var p=seat(dest,src.seat)
	var samples=[Wire.pack(src,src.seat,1,t)]
	if dest.get("traffic")!=null:dest.traffic.sync(p,samples,dest.race_time)
	else:Wire.present(p,samples,dest.race_time+Wire.BUFFER,dest.dynamics)
	return p
func _initialize():
	c=load("res://src/course.gd").new()
	var lobby=Room.new()
	lobby.host_room("Ada",0,1,[0,3,0],true)
	lobby.roster[1]=Room.car("Kai",0,2)
	lobby.roster[2]=Room.car("Lea",1,3)
	grid=lobby.lineup()
	lobby.shutdown()
	var h=race(0)
	var g=race(1)
	var a=park(h,0,50.,.0,35.)
	var b=park(g,1,54.64,.0,16.)
	var hb=snapshot(h,b)
	snapshot(g,a)
	var initial=a.velocity*a.spec.mass+b.velocity*b.spec.mass
	h.advance(1./120.,.0,.0,.0,false,.0)
	check(a.speed<29. and hb.speed>22.,"host brakes and guest is pushed by rear impact")
	check(a.damage.zones[6]>.2 and hb.damage.zones[7]>.2,"nose and rear damage at opposite ends")
	check(h.events.any(func(e):return e[0]=="contact"),"local impact sound and camera shock event")
	if h.get("traffic")==null:
		finish()
		return
	var hits=h.traffic.flush()
	check(hits.size()==2,"one contact report for each participant")
	g.traffic.apply(g.drivers,hits,5.,5.)
	check(absf(b.speed-hb.speed)<.04 and absf(b.yaw_rate-hb.yaw_rate)<.012,"guest receives physical response")
	check(b.damage.zones[7]>.2 and b.jolt>.2 and g.events.any(func(e):return e[0]=="contact"),"guest damage, vibration and sound")
	check((a.velocity*a.spec.mass+b.velocity*b.spec.mass-initial).length()<250.,"conservation of momentum")
	var before=b.velocity
	var dent=b.damage.peak
	g.traffic.apply(g.drivers,hits,5.,5.03)
	check(before==b.velocity and dent==b.damage.peak,"duplicate event never repeats the kick")
	var ack=Wire.pack(b,1,1,5.04)
	check(Wire.valid(ack,1,3) and ack[77]>0.,"acknowledged contact in next movement")
	var old=ack.duplicate()
	old[77]=0.
	old[7]=3.
	h.traffic.sync(hb,[old],5.05)
	check(hb.speed>20.,"pre-impact packet cannot reverse impulse")
	h.traffic.sync(hb,[ack],5.05)
	check(absf(hb.speed-b.speed)<.25,"movement resumes after acknowledgment")
	var before_count=g.events.size()
	g.advance(.04,.0,.0,.0,false,.0)
	check(g.traffic.flush().is_empty() and g.events.size()==before_count,"guest never solves the same hit twice")
	remote_pair()
	exclusions()
	proximity()
	lost_signal()
	finish()
func remote_pair():
	var h=race(0)
	var a=race(1)
	var b=race(2)
	var va=park(a,1,52.,-1.08,23.,4.7)
	var vb=park(b,2,52.95,.99,23.,-2.6)
	var x=snapshot(h,va)
	var y=snapshot(h,vb)
	var spectator=park(h,0,132.,-1.,31.)
	h.advance(.041,.0,.0,.0,false,.0)
	var changes=h.traffic.flush()
	check(changes.size()==2 and x.side_v<2. and y.side_v>-.5,"two guests collide on host")
	a.traffic.apply(a.drivers,changes,5.04,5.07)
	b.traffic.apply(b.drivers,changes,5.04,5.07)
	check(va.side_v<2. and vb.side_v>-.5 and spectator.damage.peak==.0,"both guests receive their own side impulse")
	check(absf(va.yaw_rate)>.12 or absf(vb.yaw_rate)>.12,"off-centre contact produces yaw")
	check(va.damage.zones[3]>.0 and vb.damage.zones[2]>.0,"damage sides match the collision")
	h=race(0)
	a=race(1)
	var bot=park(h,4,60.,.0,14.)
	var guest=park(a,1,55.55,.0,27.)
	x=snapshot(h,guest)
	h.advance(.009,.0,.0,.0,false,.0)
	changes=h.traffic.flush()
	a.traffic.apply(a.drivers,changes,5.01,5.02)
	check(bot.speed>17. and guest.speed<24. and bot.damage.peak>.1 and guest.damage.peak>.1,"guest hits a bot")
func exclusions():
	for condition in ["pit","recover","stale","finished","retired","repair","near miss"]:
		var h=race(0)
		var g=race(1)
		var a=park(h,0,55.,.0,32.)
		var b=park(g,1,59.55,.0,13.)
		match condition:
			"pit":b.pit.state=b.pit.LEAVING
			"recover":b.invuln=1.2
			"stale":b.s-=3.
			"finished":
				b.finished=true
				b.laps=3
				b.finish_time=4.5
			"repair":b.damage.repair_left=1.
			"near miss":b.x=2.31
		var copy=snapshot(h,b,4.2 if condition=="stale" else 5.)
		if condition=="retired":copy.retired=true
		h.advance(.05,.0,.0,.0,false,.0)
		check(h.traffic.flush().is_empty() and a.speed>31. and a.damage.peak==0.,"no phantom hit "+condition)
func lost_signal():
	var h=race(0)
	var other=park(h,2,70.,.0,.0)
	var bot=park(h,4,63.,.0,25.)
	other.fresh_until=6.
	h.plan_ai(bot)
	check(bot.plan<7.,"bot yields to a stopped rival")
	other.fresh_until=4.5
	h.plan_ai(bot)
	check(bot.plan>23.,"bot ignores obsolete position after packet loss")
	other.v=32.
	h.dynamics.place(other)
	h.recalc_cooldown=.0
	h.advance(.02,.0,.0,.0,false,.0)
	check(bot.draft<.001,"no invisible tow from a stalled connection")
	other.fresh_until=5.24
	h.recalc_cooldown=.0
	h.advance(.02,.0,.0,.0,false,.0)
	check(bot.draft>.01,"tow returns with live traffic")
func proximity():
	var h=race(0)
	var a=park(h,0,66.,.0,33.)
	var b=park(h,4,65.,2.85,34.)
	var d=park(h,5,64.,-3.1,34.)
	if !h.traffic.has_method("flanks"):
		check(false,"warn when another car overlaps the blind spot")
		return
	var near=h.traffic.flanks(h.drivers,5.)
	check(near[0]==d and near[1]==b,"correct left and right neighbours")
	var contender=park(h,2,63.,2.27,37.)
	contender.fresh_until=6.
	near=h.traffic.flanks(h.drivers,5.)
	check(near[1]==contender,"nearest side gap wins")
	b.pit.state=1
	d.invuln=1.
	contender.fresh_until=4.8
	check(h.traffic.flanks(h.drivers,5.)==[null,null],"no alerts for ghosts, distant or stale cars")
	contender.fresh_until=6.
	a.invuln=1.
	check(h.traffic.flanks(h.drivers,5.)==[null,null],"protection suppresses collision warning")
	a.invuln=0.
	a.heading=PI
	h.dynamics.place(a)
	near=h.traffic.flanks(h.drivers,5.)
	check(near[0]==contender and near[1]==null,"warning anchored to vehicle not road")
func finish():
	print("TRAFFIC ",tests," FAILURES ",failures)
	quit(0 if failures.is_empty() else 1)

