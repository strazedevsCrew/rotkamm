extends SceneTree
# Real-time demo. Same input path, track, displays, damage and service as the
# shipped game. Runs with Godot Movie Maker at a fixed 60 frames per second.
var g
var dt:=1./60.
var crash_frame:=-1
var inspection_yaw:=0.
var hud_ready:=false
const FRAMES=3900
func _initialize():call_deferred("start")
func tick(u:Vector3,hand:bool):
	var p=g.race.player
	g.timer+=dt
	g.toast_time=maxf(.0,g.toast_time-dt)
	g.play_frame(dt,[u.x,u.y,u.z,hand,false])
	var cover=g.course.shelter(p.s)
	g.world.tick(dt)
	g.weather.tick(dt,g.camera,p.speed,cover,true)
	g.weather.track_reflections(g.cars[0].global_position,p.velocity)
	if g.cars[0].cockpit.active:g.weather.lens.visible=false
	g.sfx.mix_car(dt,g.race,g.cars,g.weather.rain,g.screen=="drive",g.screen=="countdown",false,cover)
	g.fade=maxf(.0,g.fade-2.7*dt)
func section(station:float,cam:int,w:int,speed:float,fog:=1,kind:=3):
	# A cut to a marked lap location. All subsequent frames are ordinary
	# simulated driving with automated throttle, brake and steering input.
	g.model_choice=kind
	g.camera.preset=cam
	g.mode=1
	g.weather.fog_level=fog
	g.weather.configure_fog()
	g.weather.set_instant(w)
	g.start_grid()
	g.screen="drive"
	g.countdown=.0
	var p=g.race.player
	p.s=station
	p.x=g.race.sample(g.race.bot_path,station)
	p.target=p.x
	p.ai_target=p.x
	p.lane=.0
	p.heading=.0
	p.v=speed
	p.gear=1
	while p.gear<6 and p.spec.gears[p.gear]*.951<p.v:p.gear+=1
	g.race.dynamics.place(p)
	g.race.race_time=station/33.
	p.lap_start=0.
	g.race.grip=1.-.306*g.weather.wet
	g.race.plan_ai(p)
	g.camera.previous=-1
	g.camera.head.reset()
	g.camera.chase(g.course,p,dt,false)
	g.fade=1.
	print("CUT ",station," ",g.course.sector(station)," ",cam," ",w)
func start():
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=1
	root.add_child(g)
	# This road fixture expects normal steering immediately after lights-out.
	g.box_start=false
	g.set_process(false)
	g.set_process_input(false)
	g.sfx.muted=false
	g.sfx.amount=.72
	g.hud.pad=false
	g.select_model(3)
	g.weather.quality=2
	g.weather.configure()
	g.camera.movement=2
	g.lap_count=1
	g.skill=1
	print("CAPTURE ",root.size," ",AudioServer.get_mix_rate())
	for i in FRAMES:
		var t=float(i)/60.
		if i<98:g.camera.menu_orbit=.516-.659*smoothstep(.04,1.,i/98.)
		if i==98:g.select_model(0)
		if i==153:g.select_model(1)
		if i==208:g.select_model(2)
		if i==263:
			g.select_model(3)
			g.set_paint(1)
		if i>=98 and i<375:g.camera.menu_orbit=-.36+1.326*smoothstep(.0,1.,(i-98.)/277.)
		if i==324:g.set_paint(0)
		if i==375:g.start_grid()
		if i==822:g.action("cockpit")
		if i==1074:section(3937.,0,0,29.)
		if i==1337:g.action("cockpit")
		if i==1524:section(12010.,0,0,22.)
		if i==1770:g.action("cockpit")
		if i==2016:section(14128.,0,1,25.,1,2)
		if i==2244:g.action("weather")
		if i==2496:section(17953.,4,2,47.,2)
		if i==2808:section(18409.,0,0,51.)
		if i==3492:section(19701.,4,0,56.)
		if i==3738:g.action("cockpit")
		var kf=i-crash_frame if crash_frame>=0 else -1
		if kf==65:g.do_pause()
		if kf==111:
			g.action("inspect")
			inspection_yaw=g.camera.menu_orbit
		if kf>=111 and kf<344:
			g.camera.menu_orbit=lerpf(inspection_yaw,.646,smoothstep(.06,.91,(kf-111.)/233.))
		if kf==344:g.action("repair")
		if kf==512:g.action("recover")
		if g.sim_active():
			var p=g.race.player
			if i%2==0:g.race.plan_ai(p)
			var u=g.race.pilot(p,p.target,p.plan*.985)
			if g.screen=="countdown":u=Vector3(1.,.0,.0)
			if i>=2872 and crash_frame<0:u=Vector3(.992,.0,-1.)
			if kf>=0 and kf<512:u=Vector3(.0,1.,.0)
			tick(u,false)
			if i>=2872 and p.hit>.0 and crash_frame<0:
				crash_frame=i
				print("IMPACT ",i," zones ",p.damage.zones)
		else:g._process(dt)
		var dip=.0
		for cut in [1074,1524,2016,2496,2808,3492]:
			if i<cut and i>=cut-14:dip=smoothstep(.0,1.,(i-cut+14.)/14.)
			if i>=cut and i<cut+16:dip=1.-smoothstep(.0,1.,(i-cut)/16.)
		if i>=3830:dip=smoothstep(.0,1.,(i-3830.)/63.)
		g.fade=maxf(g.fade,dip)
		g.sfx.amount=.72*(1.-dip)
		if i%60==0:
			var p=g.race.player
			print("shot %ds  "%int(t),g.screen," s=",snappedf(p.s,.1)," x=",snappedf(p.x,.1)," rain=",snappedf(g.weather.rain,.01)," damage=",snappedf(p.damage.total,.01)," speed=",roundi(p.v*3.6)," cam=",g.camera.preset)
		if DisplayServer.get_name()!="headless" or i%60==0:await process_frame
	print("END DEMO ",FRAMES," crash ",crash_frame," service ",g.race.player.damage.total)
	g.exit_game()
