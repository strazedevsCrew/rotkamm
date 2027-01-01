extends SceneTree
# Real vehicle trajectories and the full contact solver, with a delayed
# 20 Hz snapshot / reliable event transport clocked independently of frames.
const Room=preload("res://src/room.gd")
const Race=preload("res://src/race.gd")
const Wire=Room.Wire
var c
var grid={}
var tests=0
var failures=[]
var worst=.0
func check(ok,msg):
	tests+=1
	if !ok:
		failures.append(msg)
		print("FAIL ",msg)
func make(id):
	var r=Race.new(c)
	r.reset(0,1,1,false)
	r.party(grid,id)
	r.race_time=22.
	return r
func spot(r,id):
	for p in r.drivers:
		if p.seat==id:return p
func set_speed(r,front,gap,slow,fast,x):
	var p=r.player
	p.pit.state=0
	p.lap_start=1.
	p.s=20.+(gap if front else .0)
	p.x=x if front else .0
	p.v=slow if front else fast
	p.gear=2 if front else 4
	r.dynamics.place(p)
func simulate(delay:int,behind:int,front:int,step:int,miss:bool,fast:=39.,slow:=14.):
	var h=make(0)
	var a=make(behind) if behind else h
	var b=make(front) if front else h
	var dt=step/120.
	var gap=4.7+(fast-slow)*.38
	set_speed(a,false,gap,slow,fast,.0)
	set_speed(b,true,gap,slow,fast,2.77 if miss else .0)
	var queue=[]
	var buffers={}
	var change_id={}
	var highest_closure=.0
	var last_sent=-100
	var peak_pose_error=.0
	var peak_energy=.0
	var initial=a.player.spec.mass*fast*fast+b.player.spec.mass*slow*slow
	var error_after=.0
	var previous_s=.0
	var repeats=0
	var tag="RTT %d rear %d leader %d step %d miss %s fast %.1f"%[roundi(delay*2000./120.),behind,front,step,miss,fast]
	for tick in range(0,180,step):
		var now=22.+tick/120.
		while !queue.is_empty() and queue[0][0]<=tick:
			var item=queue.pop_front()
			if item.size()==3:
				for x in [a,b]:
					if x!=h:x.traffic.apply(x.drivers,item[2],item[1],now)
				for row in item[2]:change_id[row[0]]=row[1]
				last_sent=-100
			elif item[1][77]>=spot(h,int(item[1][1])).contact_id:
				Wire.keep(buffers,item[1])
		for p in [a.player,b.player]:
			if buffers.has(p.seat):
				var proxy=spot(h,p.seat)
				h.traffic.sync(proxy,buffers[p.seat],h.race_time)
				if tick>120:error_after=maxf(error_after,p.pos.distance_to(proxy.pos))
				if h.race_time<22.35:peak_pose_error=maxf(peak_pose_error,p.pos.distance_to(proxy.pos))
		if a!=h:a.advance(dt,.0,.0,.0,false,.0)
		if b!=h:b.advance(dt,.0,.0,.0,false,.0)
		h.advance(dt,.0,.0,.0,false,.0)
		var contacts=h.traffic.flush()
		if !contacts.is_empty():
			var decoded=JSON.parse_string(JSON.stringify(contacts))
			check(h.traffic.valid(decoded),"numeric encoding "+tag)
			queue.append([tick+delay,h.race_time,decoded])
			repeats+=1
		if tick-last_sent>=6:
			last_sent=tick
			for r in [a,b]:
				if r!=h:
					var v=Wire.pack(r.player,r.player.seat,1,r.race_time)
					queue.append([tick+delay,v.to_byte_array().to_float32_array()])
		var a0=spot(h,behind)
		var b0=spot(h,front)
		if a0.fresh_until>=h.race_time or !a0.remote:
			if b0.fresh_until>=h.race_time or !b0.remote:
				highest_closure=maxf(highest_closure,4.573-(b0.s-a0.s))
				var energy=a0.spec.mass*a0.speed*a0.speed+b0.spec.mass*b0.speed*b0.speed
				peak_energy=maxf(peak_energy,energy/initial)
	var pa=a.player
	var pb=b.player
	var report="contacts %d / %d batches %d separation %.2f closure %.3f late_error %.2f energy %.3f"%[pa.collisions,pb.collisions,repeats,pb.s-pa.s,highest_closure,error_after,peak_energy]
	print(tag," ",report)
	check(peak_pose_error<.45,"predicted trajectory "+tag)
	check(peak_energy<=1.05,"no artificial energy "+tag)
	if miss:
		check(repeats==0 and pa.collisions==0 and pb.collisions==0 and pa.s>pb.s,"overtake "+tag)
	else:
		worst=maxf(worst,highest_closure)
		check(pa.collisions==1 and pb.collisions==1 and repeats<=3,"one collision "+tag)
		check(pa.damage.zones[6]>.2 and pb.damage.zones[7]>.2,"both damaged "+tag)
		check(pb.s>pa.s+4.4 and highest_closure<.9,"cars separate "+tag)
		check(pb.speed>pa.speed and error_after<.65,"motion resumes "+tag)
func sustained(delay,step):
	var h=make(0)
	var a=make(1)
	var b=make(2)
	set_speed(a,false,.0,.0,14.,.0)
	set_speed(b,true,5.1,13.,.0,.0)
	var queue=[]
	var buffers={}
	var blocked=0
	var reports=0
	var span=0
	var worst_gap=10.
	var last=-100
	for tick in range(0,480,step):
		var t=h.race_time
		while !queue.is_empty() and queue[0][0]<=tick:
			var item=queue.pop_front()
			if item.size()==3:
				for r in [a,b]:r.traffic.apply(r.drivers,item[2],item[1],t)
				last=-100
			elif item[1][77]>=spot(h,int(item[1][1])).contact_id:
				Wire.keep(buffers,item[1])
		for p in [a.player,b.player]:
			if buffers.has(p.seat):h.traffic.sync(spot(h,p.seat),buffers[p.seat],t)
		var rear=spot(h,1)
		var lead=spot(h,2)
		if tick>50 and rear.fresh_until<t:
			span+=step
			blocked=maxi(blocked,span)
		else:span=0
		a.advance(step/120.,.44 if tick<300 else .0,.0 if tick<300 else .38,.0,false,.0)
		b.advance(step/120.,.0,.0,.0,false,.0)
		h.advance(step/120.,.0,.0,.0,false,.0)
		worst_gap=minf(worst_gap,b.player.s-a.player.s)
		var hits=h.traffic.flush()
		if hits.size():
			reports+=1
			queue.append([tick+delay,h.race_time,hits])
		if tick-last>=6:
			last=tick
			for r in [a,b]:
				var v=Wire.pack(r.player,r.player.seat,1,r.race_time)
				queue.append([tick+delay,v.to_byte_array().to_float32_array()])
	print("PUSH ",delay," ticks ",step," stale ticks ",blocked," messages ",reports," gap ",worst_gap," end ",b.player.s-a.player.s)
	check(blocked<10,"sustained contact keeps telemetry live")
	check(worst_gap>3.64 and b.player.s-a.player.s>5.,"no passing through sustained contact")
	check(reports<145,"do not saturate a reliable connection")
func _initialize():
	c=load("res://src/course.gd").new()
	for j in 6:grid[j]=Room.car("Driver"+str(j),0,j)
	for delay in [4,8,12]:
		for step in [1,2,4]:sustained(delay,step)
	if OS.get_cmdline_user_args().has("sustained"):
		quit(0 if failures.is_empty() else 1)
		return
	for delay in [1,4,8,12]:
		for ids in [[0,1],[1,0],[1,2]]:
			for step in [2,4]:
				simulate(delay,ids[0],ids[1],step,false)
				simulate(delay,ids[0],ids[1],step,true)
	simulate(8,1,2,4,false,65.,5.)
	print("DELAY ",tests," worst overlap ",worst," FAILURES ",failures)
	quit(0 if failures.is_empty() else 1)

