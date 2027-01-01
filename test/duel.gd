extends SceneTree
# Run as two independent headless game processes sharing only an isolated
# test profile. The room and its fixed test credentials are loopback-only.
var g
var host=false
var fails=[]
var checks=0
var max_skew=0.
var at=0.
var port_file="user://test_duel_port.txt"
var fixture="test-local-room.02468ace13579bdf2468"
func _initialize():call_deferred("begin")
func check(v,msg):
	checks+=1
	if !v:
		print("FAIL ",msg)
		fails.append(msg)
func advance_to(pred:Callable,timeout:float)->bool:
	var deadline=Time.get_ticks_msec()+int(timeout*1000)
	while Time.get_ticks_msec()<deadline:
		var dt=clampf((Time.get_ticks_usec()-at)*.000001,.0001,.085)
		at=Time.get_ticks_usec()
		g._process(dt)
		if pred.call():return true
		await process_frame
	return false
func done():
	print("DUEL ",("HOST" if host else "GUEST")," ",checks," FAILURES ",fails)
	await g.exit_game()
func begin():
	var spot=ProjectSettings.globalize_path("user://").replace("\\","/")
	if !spot.contains("/work/test/fresh-profile") or DisplayServer.get_name()!="headless":
		print("FAIL requires isolated fresh-profile test folder")
		quit(1)
		return
	host=OS.get_cmdline_user_args().has("host")
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=0
	root.add_child(g)
	Engine.max_fps=36 if host else 31
	g.set_process(false)
	g.set_process_input(false)
	g.select_model(3 if host else 4)
	g.set_paint(2 if host else 4)
	g.lap_count=3
	g.action("online")
	g.net.loopback=true
	g.net.nickname="KIRA" if host else "ERIK"
	at=Time.get_ticks_usec()
	if host:
		g.action("room_host")
		g.net.room.secret=fixture.get_slice(".",1).hex_decode()
		g.net.room.invite=fixture
		var f=FileAccess.open(port_file,FileAccess.WRITE)
		f.store_line(str(g.net.room.port))
		f.close()
		var ready=await advance_to(func():return g.net.room.roster.size()==2 and g.net.room.can_start(),24.)
		check(ready,"second client ready")
		if !ready:
			await done()
			return
		g.action("room_start")
	else:
		g.net.local_port=int(FileAccess.get_file_as_string(port_file))
		if g.net.local_port<1024:
			print("FAIL no host port")
			await done()
			return
		g.net.code=fixture
		g.action("room_join")
		var joined=await advance_to(func():return g.net.room.roster.size()==2,9.)
		check(joined,"connected to second process")
		if !joined:
			await done()
			return
		g.action("room_ready")
	var go=await advance_to(func():return g.screen=="drive",13.)
	check(go,"shared start")
	if !go:
		await done()
		return
	print("START_MSEC ",roundi(Time.get_unix_time_from_system()*1000.)," offset ",snappedf(g.net.room.offset,.001))
	var p=g.race.player
	var other=g.race.drivers[1]
	check(p.pit.slot!=other.pit.slot and other.remote,"own and remote driver assigned to different bays")
	check(p.spec.id!=other.spec.id and g.cars[1].body_color==other.paint,"different liveries and car model")
	p.pit.release_time=2.3
	check(await advance_to(func():return p.speed>2. and other.speed>2.,3.),"two moving drivers")
	check(g.race.drivers.size()==6 and g.race.drivers.filter(func(d):return d.bot).size()==4,"four bots in both processes")
	await advance_to(func():return g.race.race_time>=1.8,3.)
	p.pit.state=p.pit.ROAD
	p.lap_start=.01
	p.s=55. if host else 40.
	p.x=.0
	p.v=14. if host else 31.
	p.heading=.0
	p.gear=2
	g.race.dynamics.place(p)
	check(await advance_to(func():return p.collisions>0 and other.damage.peak>.16,2.4),"impact with the other process")
	var zone=7 if host else 6
	check(p.damage.zones[zone]>.2 and (p.speed>18. if host else p.speed<26.),"directed damage and velocity change")
	print("CRASH ",p.collisions," speed ",snappedf(p.speed,.1)," m/s, damage ",snappedf(p.damage.zones[zone],.01))
	await advance_to(func():return g.race.race_time>=3.65,3.)
	check(p.collisions==1 and p.contact_id>=1 and absf(other.s-p.s)>4.8,"single agreed hit, then separation")
	check(g.race.drivers.all(func(d):return !d.bot or d.speed>9.),"four moving bots")
	# Advance both clients to just before a mandatory change on lap two.
	p.laps=1
	p.lap_start=.01
	p.pit.state=p.pit.ROAD
	p.s=g.course.length_m*2.-(206. if host else 217.)
	p.x=.21
	p.side_v=.0
	p.v=21.
	p.gear=2
	p.heading=.0
	p.pit.wear.fill(.58)
	p.damage.zones[13]=.182
	p.damage.refresh()
	g.race.dynamics.place(p)
	var service=await advance_to(func():return p.pit.working() and other.pit.working() and p.pit.clock>3.7,20.)
	check(service,"simultaneous pit stops")
	if !service:
		await done()
		return
	check(g.world.paddock.crews.has(1) and g.world.paddock.crews[1].visible and g.world.paddock.crews[0].visible,"both four-person crews visible")
	check(absf(p.pit.clock-other.pit.clock)<1.17,"neighbour bay service time offset")
	check(absf(other.damage.zones[13]-.182)<.0001 and absf(other.pit.wear[1]-.58)<.001,"remote tyre wear and damage")
	print("WORK ",p.pit.clock," REMOTE ",other.pit.clock," ping ",g.net.room.ping)
	check(await advance_to(func():return p.pit.stops==1 and other.pit.stops==1,8.),"both drivers taken off jacks")
	check(other.pit.mask==15 and other.pit.peak()<.001,"four fresh tyres in other process")
	var target=26.23 if host else 26.78
	await advance_to(func():return g.race.race_time>=target,7.)
	p.s=g.course.length_m*3.-.21
	p.pit.state=p.pit.ROAD
	p.laps=2
	p.side_v=.0
	p.v=22.
	p.x=-.57
	p.gear=2
	p.heading=.0
	g.race.dynamics.place(p)
	check(await advance_to(func():return g.screen=="finish" and other.finished,4.),"both finish")
	print("FINISH ",p.finish_time," remote ",other.finish_time)
	check(g.race.place==(1 if host else 2) and g.race.order[0].name=="KIRA","shared result")
	if host:
		var wait=g.timer+.55
		await advance_to(func():return g.timer>wait,1.)
		g.action("room_again")
	check(await advance_to(func():return g.screen=="online" and g.net.room.roster.size()==2,5.),"lobby intact")
	if host:
		var wait=g.timer+.6
		await advance_to(func():return g.timer>wait,1.)
	await done()
