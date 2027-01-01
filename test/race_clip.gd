extends SceneTree
# Loopback opponent and the regular Windows game as a guest. Reposition
# only at cuts. Steering, contacts, HUD, tyre state and audio are in-game.
const Room=preload("res://src/room.gd")
const Race=preload("res://src/race.gd")
const DT=1./30.
const SECOND=166
const THIRD=322
const END=458
var g
var h=Room.new()
var r
var render=false
var snaps=false
var target=""
var flanks=0
var contacts=0
var peak=.0
var start=0.
var cockpit=0
var elapsed=0.
var warm=0
var failures=[]
var mode=0
var n=0

func _initialize():call_deferred("begin")
func check(b,msg):
	if !b:
		print("FAIL ",msg)
		failures.append(msg)
func frame(label:=""):
	if render:OS.delay_msec(72)
	if snaps and label!="":
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image()
		im.save_png(target+"/field_"+label+".png")
	n+=1
	await process_frame
func launch():
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=1
	root.add_child(g)
	Engine.max_fps=13 if render else 42
	g.set_process(false)
	g.set_process_input(false)
	g.hud.pad=false
	g.select_model(3)
	g.set_paint(0)
	g.camera.preset=0
	g.mode=0
	g.skill=1
	g.lap_count=3
	g.weather.set_instant(0)
	g.net.nickname="Alex"
	g.net.loopback=true
	g.action("online")
	h.host_room("Mira",1,6,[1,3,0],true)
	g.net.local_port=h.port
	g.net.code=h.invite
	g.action("room_join")
	# Hide the invitation throughout the recording, even though it is local.
	g.net.room.invite="In der Vorschau ausgeblendet"
	g.net.code=""
	var ready=false
	for i in 152:
		h.tick()
		g._process(DT)
		if g.net.room.phase==Room.LOBBY and !ready:
			ready=true
			g.action("room_ready")
		if h.roster.size()==2 and h.can_start():break
		await frame()
	check(g.net.room.phase==Room.LOBBY and h.roster.size()==2,"room by loopback")
	g.fade=1.
	for i in 76:
		h.tick()
		g._process(DT)
		if i>=66:g.fade=smoothstep(66.,75.,i)
		await frame("lobby" if i==40 else "")
	if !h.prepare():return false
	r=Race.new(g.course)
	r.model=1
	r.reset(6,1,3,false)
	r.party(h.roster,0)
	h.loaded()
	for j in 128:
		h.tick()
		g.net.tick(g)
		g.fade=1.
		if h.phase==Room.LIVE and g.net.live():break
		await frame()
	check(g.net.live() and h.phase==Room.LIVE,"six driver start")
	return g.net.live()

func place(car,simulation,station,x,speed):
	car.s=station
	car.x=x
	car.v=speed
	car.side_v=.0
	car.invuln=.0
	car.lap_start=6.
	car.laps=0
	car.heading=.0
	car.steer=.0
	car.gear=4 if speed>36. else 3
	car.rpm=6200.
	car.skid=.0
	car.pit.state=car.pit.ROAD
	car.pit.wear.fill(.253)
	car.lane=.0
	car.target=x
	car.plan=50.
	car.ai_time=-1.
	car.overtaking=-1
	car.accel=.0
	car.lateral=.0
	car.roll=.0
	car.pitch=.0
	simulation.dynamics.place(car)
func cut(which):
	mode=which
	start=465. if which==1 else 482.
	elapsed=start
	var base=18450. if which==1 else 18920.
	var local=g.race.player
	g.race.race_time=start
	r.race_time=start
	r._accum_t=.0
	g.race._accum_t=.0
	if which==1:
		place(local,g.race,base,.86,50.)
		place(r.player,r,base+7.25,-1.69,45.)
	else:
		place(local,g.race,base,.20,43.)
		place(r.player,r,base+24.,-.18,30.)
	for i in range(2,6):
		var d=r.drivers[i]
		var offset=[0.,0.,39.,57.,-21.,-72.][i]
		place(d,r,base+offset,(-1. if i%2 else 1.)*1.72,42. if i<4 else 34.)
	place(r.drivers[1],r,local.s,local.x,local.v)
	h.samples.clear()
	g.net.room.samples.clear()
	for d in r.drivers:
		if !d.remote:h.publish(d,start)
	g.net.room.publish(local,start)
	h.tick()
	g.net.room.tick()
	g.net.next_send=.0
	g.camera.preset=4 if which==1 else 0
	g.camera.previous=-1
	g.camera.head.reset()
	g.skids.clear()
	g.fade=1.

func controls(car,is_host):
	if mode==0:return Vector3(.94 if is_host else .92,.0,.0)
	var age=elapsed-start
	var simulation=r if is_host else g.race
	var x=car.x
	var goal=42.
	if mode==1:
		if is_host:
			x=-1.69
			goal=46.
		else:
			x=1.09
			goal=51.
			if age>1.92 and age<2.77:
				var u=simulation.pilot(car,1.96,33.)
				u.y=.87
				u.x=.0
				return u
	else:
		if is_host:
			x=-.18
			goal=30.
		else:
			x=.2 if age<1.6 else 2.45
			goal=43. if age<1.6 else 31.
	return simulation.pilot(car,x,goal)
func tick(i):
	if i==SECOND:cut(1)
	if i==THIRD:cut(2)
	var local=g.race.player
	elapsed+=DT
	var time=elapsed if mode>0 else elapsed-1.08
	h.started=Room.now()-time
	g.net.room.started=h.started+g.net.room.offset
	h.tick()
	if time>=.0:
		if h.samples.has(1):r.traffic.sync(r.drivers[1],h.samples[1],r.race_time)
		var u=controls(r.player,true)
		r.advance(DT,u.x,u.y,u.z,false,.0)
		if !r.traffic.pending.is_empty():h.send_contacts(r.race_time,r.traffic.flush())
		r.events.clear()
		if i%2==0:
			for car in r.drivers:
				if !car.remote:h.publish(car,r.race_time)
	h.tick()
	g.net.tick(g)
	g.timer+=DT
	g.toast_time=maxf(.0,g.toast_time-DT)
	var v=controls(local,false)
	g.net.room.started=Room.now()-time+g.net.room.offset
	g.play_frame(DT,[v.x,v.y,v.z,false,false])
	if i%2==0:g.net.next_send=.0
	g.net.send_car(g)
	g.net.room.tick()
	var shelter=g.course.shelter(local.s)
	g.world.tick(DT)
	g.weather.tick(DT,g.camera,local.speed,shelter,true)
	g.weather.track_reflections(g.cars[0].global_position,local.velocity)
	if g.cars[0].cockpit.active:
		g.weather.lens.visible=false
		cockpit+=1
	g.sfx.mix_car(DT,g.race,g.cars,g.weather.rain,g.screen=="drive",g.screen=="countdown",false,shelter)
	g.fade=maxf(.0,g.fade-2.7*DT)
	for mark in [SECOND,THIRD,END]:
		if i>=mark-9 and i<mark:g.fade=smoothstep(mark-9.,mark-1.,i)
	g.sfx.amount=.71*(1.-g.fade)
	if mode>0 and g.race.traffic.flanks(g.race.drivers,g.race.race_time)[0]!=null:flanks+=1
	if local.collisions>contacts:
		contacts=local.collisions
		print("CONTACT ",i," other ",r.player.collisions," peak ",snappedf(local.damage.peak,.01))
	peak=maxf(peak,local.damage.peak)
	if i%30==0:print("CLIP ",i," guest ",snappedf(local.s,.1)," x ",snappedf(local.x,.1)," gap ",snappedf(r.player.s-local.s,.1)," steer %.2f brake %.2f"%[local.steer,local.brake])
func begin():
	render=DisplayServer.get_name()!="headless"
	var args=OS.get_cmdline_user_args()
	snaps=render and args.size()>0
	if snaps:target=args[0]
	if await launch():
		g.sfx.muted=!render
		for i in END:
			tick(i)
			if !g.net.live():
				failures.append("dropped")
				break
			await frame(str(i) if i in [20,105,185,208,239,267,302,342,360,367,372,384,420,441] else "")
	check(flanks>10 and cockpit>110,"cockpit and blind spot")
	check(contacts>0 and r.player.collisions>0 and peak>.1,"online contacts")
	print("RACE CLIP ",n," warnings ",flanks," impacts ",contacts," FAILURES ",failures)
	h.shutdown()
	await g.exit_game()

