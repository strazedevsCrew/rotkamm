extends SceneTree
# Loopback by default. The separate public option is only used for an
# explicitly approved test. No invitation, token or URL is written to a log.
var Room
var Race=preload("res://src/race.gd")
var Course=preload("res://src/course.gd")
var h
var team=[]
var public_run=false
var fails=[]
var checks=0
var began=0
var state=""
var trace
var mark=0
var hosts=0
var handshakes=0
var query=-1
var resolved=0
func stamp(s):
	if trace:
		trace.store_line(str(Time.get_ticks_msec()-began)+" "+s)
		trace.flush()
func watch():
	hosts=maxi(hosts,h.peers.size())
	if h.peers.any(func(x):return x.opened):handshakes=1
	if query>=0:
		var result=IP.get_resolve_item_status(query)
		if result!=IP.RESOLVER_STATUS_WAITING:
			if result==IP.RESOLVER_STATUS_DONE:resolved=1
			IP.erase_resolve_item(query)
			query=-1
	if mark>Time.get_ticks_msec():return
	mark=Time.get_ticks_msec()+5000
	if resolved==0 and query<0 and h.pending_label!="":
		query=IP.resolve_hostname_queue_item(h.pending_label+".trycloudflare.com")
	stamp("phase %d   attempts %d   DNS %d   TCP %d   WS %d"%[h.phase,h.check_tries,resolved,hosts,handshakes])
func _initialize():
	call_deferred("begin")
func check(v,msg):
	checks+=1
	if !v:
		print("FAIL ",msg)
		fails.append(msg)
func tick():
	h.tick()
	for q in team:q.tick()
	if public_run:watch()
	if public_run and team.size()>0 and h.phase==Room.LOBBY:
		var c=team[0]
		var status=[h.peers.size(),h.peers.any(func(x):return x.opened),c.attempts,c.peers.size(),c.peers.any(func(x):return x.opened),c.phase]
		if state!=str(status):
			state=str(status)
			stamp("handshake "+state)
func until(pred:Callable,ms:int)->bool:
	var end=Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<end:
		tick()
		if pred.call():return true
		if public_run and Time.get_ticks_msec()-began>882000:return false
		await process_frame
	return false
func end():
	if query>=0:IP.erase_resolve_item(query)
	for q in team:q.shutdown()
	h.shutdown()
	check(h.server==null and h.invite=="" and h.phase==h.OFF,"clean exit")
	if public_run:check(ClassDB.class_call_static("RotkammTunnel","status",2,0,0)=="OFF","tunnel stopped")
	stamp("closed, failures "+str(fails.size()))
	if trace:trace.close()
	print("ROOM TESTS ",checks," PUBLIC ",public_run," FAILURES ",fails)
	quit(0 if fails.is_empty() else 1)
func join_one(n:int,code:String):
	var c=Room.new()
	team.append(c)
	c.join_room(code,"Fahrer "+str(n),n%4,n%8,0 if public_run else h.port)
	return c
func begin():
	Engine.max_fps=160
	public_run=OS.get_cmdline_user_args().has("public-test")
	if public_run:
		Engine.max_fps=50
		if OS.get_cmdline_user_args().has("trace"):
			trace=FileAccess.open("user://room_test_status.txt",FileAccess.WRITE)
	if !ResourceLoader.exists("res://src/room.gd"):
		print("FAIL room missing")
		quit(1)
		return
	Room=load("res://src/room.gd")
	began=Time.get_ticks_msec()
	h=Room.new()
	check(Room.valid_code("cool-pine-tree-hero.a987654321abcdef0809"),"normal code")
	for bad in ["","ws://localhost","a.b","0...1.a987654321abcdef0809","127.0.0.1:8080","bad/name-foo.a987654321abcdef0809","hello-world.12345678998765432100@host"]:
		check(!Room.valid_code(bad),"invalid input")
	h.host_room("Meister",3,1,[1,3,2],!public_run)
	var up=await until(func():return h.phase==Room.LOBBY or h.phase==Room.OFF,862000 if public_run else 33000)
	check(up and h.phase==Room.LOBBY,"host lobby "+h.problem)
	if h.phase!=Room.LOBBY:
		end()
		return
	stamp("room reachable")
	check(Room.valid_code(h.invite) and h.roster.size()==1,"invite and host")
	check(h.can_start(),"host may run with five bot replacements")
	var bad=join_one(1,h.invite.left(-1)+("7" if !h.invite.ends_with("7") else "6"))
	var rejected=await until(func():return bad.phase==Room.OFF,15200)
	if public_run:print("LINK access ",bad.problem)
	check(rejected and bad.problem=="Falscher Raumcode." and h.roster.size()==1,"wrong secret rejected")
	team.erase(bad)
	bad.shutdown()
	var count=1 if public_run else 5
	for i in range(1,count+1):join_one(i,h.invite)
	var c=team[0]
	var joined=await until(func():return h.roster.size()==count+1 and team.all(func(v):return v.phase==Room.LOBBY and v.roster.size()==count+1),24300)
	check(joined,"all joined "+str(h.roster.size())+" "+c.problem)
	if !joined:
		end()
		return
	check(c.rules==[1,3,2] and c.me>0 and c.roster[c.me].model==1 and h.me==0,"settings, identities, cars")
	check(!h.prepare(),"requires ready")
	if !public_run:
		var extra=join_one(7,h.invite)
		check(await until(func():return extra.phase==Room.OFF,2000) and h.roster.size()==6,"capacity")
		team.erase(extra)
		extra.shutdown()
	for q in team:q.ready_up()
	check(await until(func():return h.can_start(),4000),"all ready")
	check(h.prepare(),"start accepted")
	check(await until(func():return team.all(func(v):return v.phase==Room.STAGING),4000),"waiting for track")
	for q in team:q.loaded()
	check(h.phase==Room.STAGING,"host not yet loaded")
	h.loaded()
	check(await until(func():return team.all(func(v):return v.phase==Room.LIVE),4000),"start signal")
	check(absf(h.left()-c.left())<.4 and h.heat==c.heat,"matched countdown")
	if public_run:check(await until(func():return h.left()<=.0 and c.left()<=.0,5150),"shared start reached")
	var r=Race.new(Course.new(1))
	r.model=3
	r.reset(0,0,3,true)
	r.begin_pits(false)
	var p=r.player
	p.s=87.;p.v=18.;p.gear=2;p.lap_start=0.;p.pit.wear[2]=.34
	p.damage.zones[13]=.69
	p.damage.refresh()
	r.dynamics.place(p)
	if public_run or OS.get_cmdline_user_args().has("motion"):
		for j in 17:
			var start=Time.get_ticks_msec()
			p.s=54.+1.2*j
			h.publish(p,j*.05+.001)
			p.s=51.+1.2*j
			c.publish(p,j*.05+.001)
			await until(func():return Time.get_ticks_msec()>=start+50,95)
		check(await until(func():return h.samples.has(c.me) and c.samples.has(0) and h.samples[c.me].size()>=9 and c.samples[0].size()>=9,3000),"two moving network drivers at 20 Hz")
		p.s=87.
	h.publish(p,1.3)
	p.s=74.;p.x=1.5
	c.publish(p,1.35)
	check(await until(func():return h.samples.has(c.me) and h.samples[c.me][-1][3]>1.3 and team.all(func(v):return v.samples.has(0) and v.samples[0][-1][3]>1.28) and (count<2 or team[1].samples.has(c.me)),3500),"bidirectional game snapshots and relay")
	if h.samples.has(c.me) and c.samples.has(0):
		h.present(p,c.me,1.46,r.dynamics)
		print("RENDER STATION ",snappedf(p.s,.001)," SIDE ",snappedf(p.x,.001)," requested 74 / 1.5")
		check(absf(p.s-74.)<1. and absf(p.x-1.5)<.05,"peer movement")
		c.present(p,0,1.41,r.dynamics)
		check(absf(p.s-87.)<1. and absf(p.pit.wear[2]-.34)<.005 and p.damage.peak>.68,"damage and tyres")
		p.s=128.;p.pit.state=p.pit.WORK;p.pit.clock=3.5;p.v=.0
		h.publish(p,2.)
		check(await until(func():return c.samples[0][-1][3]>=2.,3000),"later service delivered")
		c.present(p,0,2.+Room.Wire.BUFFER+.01,r.dynamics)
		check(p.pit.working() and p.pit.clock>=3.49,"pit clock")
		p.pit.state=p.pit.ROAD
		p.pit.stops=1
		p.s=20832.*3.;p.laps=3;p.fastest=687.;p.last_lap=700.;p.finished=true;p.finish_time=2096.
		h.publish(p,2096.)
		check(await until(func():return c.roster[0].done,3000),"finish result")
	if count>1:
		var gone=team.pop_back()
		var old=gone.me
		gone.shutdown()
		check(await until(func():return !c.roster[old].live and !h.roster[old].live,3000),"disconnect during race")
	h.lobby_again()
	check(await until(func():return c.phase==Room.LOBBY and !c.roster[c.me].ready and h.roster.size()==(2 if public_run else 5),4000),"rematch and cleanup")
	print("PEERS ",h.roster.size()," RTT ",c.ping," ms")
	h.shutdown()
	check(await until(func():return c.phase==Room.OFF and c.problem!="",6000),"guest leaves on room closure")
	end()
