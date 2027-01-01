extends SceneTree
# Exercise the real menus, world and rendered driver assembly on two
# isolated game scenes. This test never uses the Internet.
var h
var c
var checks=0
var failures=[]
func _initialize():call_deferred("begin")
func verify(ok,msg):
	checks+=1
	print("OK " if ok else "FAIL ",msg)
	if !ok:failures.append(msg)
func key(g,k,unicode:=0):
	var e=InputEventKey.new()
	e.keycode=k
	e.unicode=unicode
	e.physical_keycode=k
	e.pressed=true
	g._input(e)
func game(track:int,model:int):
	var g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=track
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.select_model(model)
	return g
func progress(stop:Callable,total:=200):
	for i in total:
		h._process(1./60.)
		c._process(1./60.)
		await process_frame
		if stop.call():return true
	return false
func done():
	h.net.room.shutdown()
	c.net.room.shutdown()
	h.exit_game()
	c.exit_game()
	print("FRIENDS TESTS ",checks," FAILURES ",failures)
func line(g):
	# Come up to the last line after an already credited service. Leave
	# timing, classification, transmission and the menus to the game.
	var p=g.race.player
	p.s=g.course.length_m*3.-.32
	p.lap_start=.01
	p.fastest=128.
	p.x=.21
	p.v=21.
	p.laps=2
	p.heading=0.
	p.pit.state=p.pit.ROAD
	p.pit.mask=15
	p.pit.clock=p.pit.TIME
	p.pit.stops=1
	g.race.dynamics.place(p)
func put(g,s,v):
	var p=g.race.player
	p.s=s
	p.lap_start=.01
	p.x=.0
	p.v=v
	p.side_v=.0
	p.heading=.0
	p.gear=2
	p.invuln=.0
	p.pit.state=p.pit.ROAD
	g.race.dynamics.place(p)
func begin():
	h=game(0,3)
	key(h,KEY_F4)
	verify(h.screen=="online","F4 opens multiplayer")
	if h.screen!="online":
		print("FAIL screen missing")
		await h.exit_game()
		return
	c=game(1,1)
	c.mode=1
	c.lap_count=1
	c.weather.set_instant(0)
	h.lap_count=3
	h.weather.set_instant(2)
	h.net.nickname="VANTA"
	c.net.nickname="ORSA"
	h.net.loopback=true
	h.skill=2
	h.action("room_host")
	verify(h.net.room.can_start(),"one local driver can start with five bots")
	verify(h.net.room.has_method("lineup") and h.net.room.lineup().size()==6,"six boxes with replaceable bots before join")
	key(c,KEY_F4)
	c.net.loopback=true
	c.net.local_port=h.net.room.port
	c.action("room_code")
	for ch in h.net.room.invite:key(c,KEY_C,ch.unicode_at(0))
	verify(c.net.code==h.net.room.invite and c.screen=="online","typing unaffected by driving keys")
	key(c,KEY_ENTER)
	var connected=await progress(func():return c.net.room.roster.size()==2)
	verify(connected,"join by code")
	if !connected:
		done()
		return
	verify(!h.net.room.can_start(),"a real guest replaces a bot and must confirm")
	c.action("room_ready")
	await progress(func():return h.net.room.can_start())
	h.action("room_start")
	var launch=await progress(func():return c.screen=="countdown" and h.screen=="countdown",290)
	verify(launch and !c.course.ring and c.lap_count==3 and c.weather.weather==2,"track, weather, laps and countdown")
	if !launch:
		done()
		return
	verify(h.race.drivers.size()==6 and c.race.drivers.size()==6 and h.race.drivers[1].remote and h.race.drivers[1].name=="ORSA","two friends plus four bots")
	if h.race.drivers.size()!=6 or c.race.drivers.size()!=6:
		done()
		return
	verify(h.race.difficulty==2 and c.race.difficulty==2 and c.skill!=2,"shared bot difficulty without overwriting local options")
	for i in range(2,6):
		var a=h.race.drivers[i]
		var b=c.race.drivers[i]
		verify(a.bot and b.bot and !a.remote and b.remote and a.seat==i and b.seat==i,"host owns bot in box "+str(i+1))
		verify(a.name==b.name and a.paint==b.paint and a.spec.id==b.spec.id and c.cars[i].model==b.spec.id,"same bot and livery "+str(i+1))
	verify(c.cars[1].model==3 and c.cars[0].model==1 and h.cars[1].model==1,"remote liveries and car models")
	verify(c.race.player.pit.slot==h.race.drivers[1].pit.slot and c.race.player.pit.slot!=h.race.player.pit.slot,"same assigned bays")
	var started=await progress(func():return h.screen=="drive" and c.screen=="drive",700)
	verify(started,"real countdown completes")
	h.race.player.pit.release_time=1.75
	await progress(func():return c.race.drivers[1].speed>1.,160)
	verify(c.race.drivers[1].speed>.3 and c.race.player.speed<.05,"one local driver and a remote driver move independently")
	verify(await progress(func():return c.race.drivers.all(func(d):return !d.bot or d.speed>2.),210),"host sends all four moving AI cars after their own reaction delays")
	for i in range(2,6):
		verify(h.race.drivers[i].speed>1. and c.race.drivers[i].speed>.1 and absf(h.race.drivers[i].s-c.race.drivers[i].s)<5.,"active bot position "+str(i+1))
	key(c,KEY_ESCAPE)
	var old=c.race.race_time
	await progress(func():return c.race.race_time-old>.18,72)
	verify(c.screen=="pause" and c.race.race_time>old,"menu is not a global pause")
	key(c,KEY_ESCAPE)
	key(c,KEY_T)
	verify(c.weather.weather==2 and h.weather.weather==2,"weather stays locked")
	put(h,48.,34.)
	put(c,59.,12.)
	var local=h.race.player
	var guest=c.race.player
	var clock=h.race.race_time
	verify(await progress(func():return local.damage.zones[6]>.2 and guest.damage.zones[7]>.2,140),"online impact damages both players")
	verify(local.speed<27. and guest.speed>19. and guest.fresh_until<.0,"guest receives physical push without losing ownership")
	verify(await progress(func():return h.race.drivers[1].damage.zones[7]>.2 and c.race.drivers[1].damage.zones[6]>.2,95),"both see each other's collision damage")
	await progress(func():return h.race.race_time-clock>1.1,140)
	verify(guest.collisions==1 and local.collisions==1 and absf(guest.s-h.race.drivers[1].s)<2. and guest.s>local.s+4.5,"single impact, separation and resumed motion")
	verify(c.cars[0].damage_state==guest.damage and c.cars[0].damage_state.peak>.16 and c.cars[1].damage_state.peak>.16,"collision reaches both displayed meshes")
	print("SHUNT ",local.collisions," / ",guest.collisions," speed ",snappedf(local.speed,.1)," / ",snappedf(guest.speed,.1)," damage ",snappedf(local.damage.peak,.01)," / ",snappedf(guest.damage.peak,.01))
	# Watch the service from the adjacent bay so the crew is in detail range.
	guest.pit.begin(guest,guest.seat,true,c.race.dynamics)
	var d=h.race.player
	d.pit.state=d.pit.WORK
	d.pit.clock=3.1
	d.v=.0
	d.s=d.pit.bay()
	d.x=d.pit.STALL
	h.race.dynamics.place(d)
	await progress(func():return c.race.drivers[1].pit.working(),140)
	verify(c.race.drivers[1].pit.working(),"remote service clock")
	verify(c.world.paddock.crews.has(1) and c.world.paddock.crews[1].visible,"remote tyre change animated")
	line(h)
	await progress(func():return h.screen=="finish" and c.race.drivers[1].finished,120)
	verify(h.screen=="finish" and c.screen=="drive" and c.race.drivers[1].finished,"leader finishes while friend keeps driving")
	var bot=h.race.drivers[2]
	var previous=bot.s
	verify(await progress(func():return bot.s>previous+1. and c.race.drivers[2].s>previous+.2,130),"AI keeps racing when host has finished")
	h.action("room_again")
	verify(h.net.live(),"early rematch requires confirmation")
	if h.net.live():
		line(c)
		await progress(func():return c.screen=="finish" and h.race.drivers[1].finished,120)
		verify(c.screen=="finish" and h.race.drivers[1].finished,"guest result arrives after leader")
		verify(h.race.place==1 and c.race.place==2 and h.race.order[0].name==c.race.order[0].name,"identical finish order")
		print("CLOCK %.16f / %.16f / %.16f / %.16f"%[h.race.order[0].finish_time,c.race.order[0].finish_time,h.race.order[1].finish_time,c.race.order[1].finish_time])
		verify(h.race.order[0].finish_time==c.race.order[0].finish_time and h.race.order[1].finish_time==c.race.order[1].finish_time,"same official time even across a rounding boundary")
		verify(h.net.on_track()==0,"no bot blocks a rematch when all friends have finished")
		h.action("room_again")
	await progress(func():return h.screen=="online" and c.screen=="online")
	verify(h.screen=="online" and c.screen=="online" and !c.net.room.roster[c.net.room.me].ready,"rematch")
	verify(h.net.room.roster.size()==2 and c.net.room.roster.size()==2 and h.net.room.lineup().size()==6,"only real people reserve seats in rematch")
	c.action("room_ready")
	await progress(func():return h.net.room.can_start())
	h.action("room_start")
	await progress(func():return h.screen=="countdown" and c.screen=="countdown",300)
	verify(h.net.room.heat==2 and c.net.room.heat==2 and h.screen=="countdown" and c.screen=="countdown","same code new race")
	verify(h.race.player.pit.stops==0 and c.race.player.pit.peak()==0. and h.net.room.samples.is_empty() and !c.race.drivers[1].finished,"clear old finish, tyres and states")
	verify([h,c].all(func(g):return g.race.drivers.all(func(d):return !d.finished and d.damage.peak==.0 and d.contact_id==0 and d.collisions==0 and d.pit.peak()==.0)),"clean bodies, contacts and tyres for all six seats")
	h.action("room_leave")
	await progress(func():return c.net.room.phase==0)
	verify(c.screen=="online" and c.net.room.phase==0 and c.net.room.problem!="" and c.course.ring and c.lap_count==1 and c.mode==1 and c.weather.weather==0,"disconnect and restore local settings")
	key(c,KEY_ESCAPE)
	verify(c.screen=="race","solo menu after multiplayer")
	done()

