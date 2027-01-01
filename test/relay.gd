extends SceneTree
# Two guests and a host, plus three bots. Both guests collide remotely.
const Room=preload("res://src/room.gd")
const Race=preload("res://src/race.gd")
var h=Room.new()
var a=Room.new()
var b=Room.new()
var c
var checks=0
var problems=[]
func check(ok,msg):
	checks+=1
	if !ok:
		problems.append(msg)
		print("FAIL ",msg)
func until(pred):
	for j in 145:
		for q in [h,a,b]:q.tick()
		if pred.call():return true
		await process_frame
	return false
func race(q,s,v):
	var r=Race.new(c)
	r.reset(0,1,1,false)
	r.party(q.roster,q.me)
	r.race_time=5.
	var p=r.player
	p.pit.state=0
	p.lap_start=3.
	p.s=s
	p.x=.0
	p.v=v
	p.gear=2
	r.dynamics.place(p)
	return r
func _initialize():call_deferred("start")
func end():
	for q in [a,b,h]:q.shutdown()
	print("RELAY ",checks," FAILURES ",problems)
	quit(0 if problems.is_empty() else 1)
func start():
	Engine.max_fps=100
	c=load("res://src/course.gd").new()
	h.host_room("A",0,3,[0,1,0],true)
	a.join_room(h.invite,"B",3,1,h.port)
	b.join_room(h.invite,"C",1,5,h.port)
	if !await until(func():return a.roster.size()==3 and b.roster.size()==3):
		check(false,"three actual reservations")
		end()
		return
	a.ready_up()
	b.ready_up()
	check(await until(func():return h.can_start()),"all three ready")
	h.prepare()
	check(await until(func():return a.phase==Room.STAGING and b.phase==Room.STAGING),"loading")
	h.loaded()
	a.loaded()
	b.loaded()
	if !await until(func():return a.phase==Room.LIVE and b.phase==Room.LIVE):
		check(false,"common race")
		end()
		return
	var host=race(h,125.,21.)
	var left=race(a,42.,36.)
	var right=race(b,47.,13.)
	var untouched=host.player
	var x=left.player
	var y=right.player
	a.publish(x,5.)
	b.publish(y,5.)
	check(await until(func():return h.samples.size()==2 and a.samples.has(b.me) and b.samples.has(a.me)),"forward both remote bodies before contact")
	for d in host.drivers:
		if d.remote:host.traffic.sync(d,h.samples[d.seat],5.)
	host.advance(.025,.0,.0,.0,false,.0)
	var hit=host.traffic.flush()
	check(hit.size()==2 and untouched.damage.peak==0.,"host can solve a crash between guests")
	if hit.size()!=2:
		end()
		return
	a.send(a.peers[0],["hit",a.heat,5.025,hit])
	a.publish(x,5.01,4)
	check(await until(func():return h.peers.all(func(q):return q.ws.get_available_packet_count()==0) and h.revisions[a.me]==0),"a guest cannot issue a contact or control a bot")
	h.send_contacts(5.025,hit)
	a.publish(x,5.02)
	b.publish(y,5.02)
	check(await until(func():return a.impacts.size()==1 and b.impacts.size()==1),"reliable delivery to both PCs")
	check(h.samples.is_empty() and !a.samples.has(b.me) and !b.samples.has(a.me),"old positions discarded")
	for pair in [[a,left],[b,right]]:
		var q=pair[0]
		var r=pair[1]
		var packet=q.impacts.pop_front()
		r.traffic.apply(r.drivers,packet[1],packet[0],5.05)
		check(r.player.contact_id==1 and r.player.collisions==1 and r.player.damage.peak>.16,"single event applied locally")
		q.publish(r.player,5.055)
	check(await until(func():return h.samples.has(a.me) and h.samples.has(b.me) and a.samples.has(b.me) and b.samples.has(a.me)),"acknowledged movement forwarded")
	check(x.speed<26. and y.speed>21.,"relative momentum split with different masses")
	check(a.samples[b.me][-1][51]>.1 and b.samples[a.me][-1][50]>.1,"rear and nose damage reach observers")
	h.broadcast(["hit",h.heat,5.025,hit])
	h.broadcast(["hit",h.heat-1,5.025,hit])
	h.broadcast(["hit",h.heat,5.026,[[1,2,"bad"]]])
	h.broadcast(["hit",h.heat,5.026,[hit[0],hit[0]]])
	for i in 12:
		for q in [h,a,b]:q.tick()
		await process_frame
	check(a.impacts.is_empty() and b.impacts.is_empty(),"no replay, wrong heat or partial message")
	h.lobby_again()
	check(await until(func():return a.phase==Room.LOBBY and b.phase==Room.LOBBY and b.roster.size()==3),"rematch opens three bot seats")
	check([a,b,h].all(func(q):return q.impacts.is_empty() and q.samples.is_empty() and q.revisions.count(0)==6),"no leftover impulses or revisions")
	end()

