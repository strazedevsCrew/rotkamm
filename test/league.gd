extends SceneTree
# Two real game scenes and a real room at wall-clock speed. Automatic
# drivers only provide steering, throttle and brake. No shared car states.
var host
var guest
var games=[]
var errors=[]
var track=0
var laps=3
var frames=0
var wet=0
var checks=0
var next_report=0.
var previous=0
var max_skew=.0
var jumps=0
var steps=0
var stops_seen={}
var guest_stops={}
var joined=false
var started=false

func check(ok,msg):
	checks+=1
	if !ok:
		errors.append(msg)
		print("FAIL ",msg)
func _initialize():call_deferred("begin")
func make(name,model,colour):
	var g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=track
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.select_model(model)
	g.set_paint(colour)
	g.lap_count=laps
	g.weather.set_instant(wet)
	g.net.nickname=name
	g.net.loopback=true
	g.action("online")
	games.append(g)
	return g
func frame(g,dt):
	if !g.net.live() or g.screen!="drive":
		g._process(dt)
		return
	g.net.tick(g)
	if !g.net.live():return
	g.timer+=dt
	var r=g.race
	var p=r.player
	var u=Vector3(.92,.0,.0)
	if !p.pit.in_lane():
		r.plan_ai(p)
		u=r.pilot(p,p.target,p.plan*(.985 if g==host else .963))
	g.play_frame(dt,[u.x,u.y,u.z,false,false])
	g.net.send_car(g)
	for d in r.drivers:
		if d.pit.working() and d.pit.clock>2. and d.pit.clock<5.:
			if g==host:stops_seen[d.seat]=true
			else:guest_stops[d.seat]=true

func begin():
	if DisplayServer.get_name()!="headless":
		quit(1)
		return
	var args=OS.get_cmdline_user_args()
	if args.has("ring"):track=1
	if args.has("one"):laps=1
	if args.has("rain"):wet=1
	host=make("LEA",3,0)
	guest=make("MORITZ",0,6)
	Engine.max_fps=30
	host.action("room_host")
	guest.net.local_port=host.net.room.port
	guest.net.code=host.net.room.invite
	guest.action("room_join")
	previous=Time.get_ticks_usec()
	var begin_ms=Time.get_ticks_msec()
	while Time.get_ticks_msec()-begin_ms<(910000 if track else 188000)*laps+42000:
		var now=Time.get_ticks_usec()
		var dt=clampf((now-previous)*.000001,.001,.1)
		previous=now
		frames+=1
		for g in games:frame(g,dt)
		if !joined and guest.net.room.phase==guest.net.Room.LOBBY:
			guest.action("room_ready")
			joined=true
		if !started and joined and host.net.room.roster.size()==2 and host.net.room.can_start():
			host.action("room_start")
			started=true
		if !started and now*.001-begin_ms>16000:break
		if started and (host.net.room.phase==0 or guest.net.room.phase==0):break
		if host.net.live() and guest.net.live() and host.race.race_time>1.:
			var r=host.race
			if r.race_time>next_report:
				next_report+=30.
				print("T ",int(r.race_time)," / ",r.drivers.map(func(d):return "%s %dm L%d S%d C%d"%[d.name,roundi(d.s),d.laps,d.pit.stops,d.collisions]))
			if host.screen=="drive" and guest.screen=="drive":
				var skew=absf(host.race.race_time-guest.race.race_time)
				max_skew=maxf(max_skew,skew)
				for i in range(2,6):
					var a=r.drivers[i]
					var b=guest.race.drivers[i]
					if a.pit.in_lane() or b.pit.in_lane() or a.finished:continue
					steps+=1
					if absf(a.s-b.s)>4.:jumps+=1
			if host.net.room.roster.values().all(func(e):return e.done) and guest.net.room.roster.values().all(func(e):return e.done):break
		await process_frame
	check(started and host.net.live() and guest.net.live(),"two connected racers")
	if started and host.net.live() and guest.net.live():
		check(host.screen=="finish" and guest.screen=="finish","both players reach results")
		check(host.net.on_track()==0,"no hostages after finish")
		check(max_skew<.42 and steps>120 and jumps*100<steps,"sustained motion sync")
		for i in 6:
			var a=host.race.order[i]
			var b=guest.race.order[i]
			print("RESULT ",i+1," ",a.name," / ",b.name," ",a.finish_time," / ",b.finish_time," stops ",a.pit.stops," / ",b.pit.stops," wear ",snappedf(a.pit.peak(),.01)," damage ",snappedf(a.damage.peak,.01))
			check(a.finished and b.finished and a.seat==b.seat and absf(a.finish_time-b.finish_time)<.005,"identical result rank "+str(i+1))
			check(a.bot==b.bot and a.bot==(a.seat>=2),"bot and real seats")
			if laps>=3:
				check(a.pit.stops>=1 and b.pit.stops==a.pit.stops,"mandatory stop")
				check(stops_seen.has(a.seat) or guest_stops.has(a.seat),"service observed")
		host.action("room_again")
		for j in 35:
			for g in games:g._process(1./30.)
			await process_frame
			if host.screen=="online" and guest.screen=="online":break
		check(host.net.room.roster.size()==2 and guest.net.room.roster.size()==2 and host.screen=="online" and guest.screen=="online","clean lobby")
	print("SYNC ",steps," jumps ",jumps," skew ",max_skew," frames ",frames)
	print("LEAGUE ",checks," FAILURES ",errors)
	for g in games:g.exit_game()

