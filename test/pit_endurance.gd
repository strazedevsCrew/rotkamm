extends SceneTree
# Drive the whole race in alternating rain, including starts, wear and stops.
const Course=preload("res://src/course.gd")
const Race=preload("res://src/race.gd")
var failures=[]
func _initialize():
	var args=OS.get_cmdline_user_args()
	var ring=int(args[0])
	var n=int(args[1])
	var party=args.has("party")
	var full=args.has("grid") or party
	var early=args.has("early")
	var c=Course.new(ring)
	var r=Race.new(c)
	r.model=3
	r.reset(0,1,n,!full)
	var room
	if party:
		room=load("res://src/room.gd").new()
		room.host_room("Lea",3,0,[ring,n,0],true)
		if !room.prepare():failures.append("host with five bots blocked")
		room.loaded()
		r.party(room.roster,room.me)
	else:r.begin_pits(true)
	var p=r.player
	var done=0
	var peak=.0
	var entry_laps=[]
	var contacts=0
	var max_yaw=0.
	var wet=.0
	var starts=0
	var t0=.0
	var last_lap=0
	var finish_events=0
	var last_s=0.
	var laps=[]
	for j in (34000 if ring else 5700)*n:
		var ratio=fposmod(p.s/c.length_m,1.)
		var target=1. if ratio>.23 and ratio<.71 else .0
		wet=move_toward(wet,target,.00116 if target>.0 else .00071)
		if j%2==0 and !p.pit.in_lane() and !p.finished:r.plan_ai(p)
		var u=r.pilot(p,p.target,p.plan*(.963 if full else 1.))
		if p.pit.in_lane():u=Vector3(.91,.0,.0)
		if early and p.laps==0 and p.s>270. and p.pit.stops==0 and !p.pit.requested and !p.pit.in_lane():p.pit.toggle()
		var prev=p.pit.state
		peak=maxf(peak,p.pit.peak())
		r.advance(1./30.,u.x,u.y,u.z,false,wet)
		if party:
			if !r.traffic.pending.is_empty():room.send_contacts(r.race_time,r.traffic.flush())
			for car in r.drivers:
				if car.finished and !room.roster[car.seat].done:room.publish(car,r.race_time,car.seat)
		if p.pit.state!=prev and p.pit.state==p.pit.INBOUND:entry_laps.append(p.laps+1)
		if p.pit.stops>done:
			if p.pit.mask!=15 or p.pit.peak()>.001:failures.append("Incomplete service")
			print("STOP ",p.pit.stops," next lap ",p.laps+2," max wear ",peak)
			done=p.pit.stops
		if p.lap_start>=0. and starts==0:
			t0=p.lap_start
			starts=1
		if p.s>0 and last_s>0. and absf(p.s-last_s)>4.:failures.append(["jump",p.s,last_s])
		last_s=p.s
		for e in r.events:
			if e[0] in ["rival","contact","wall"]:contacts+=1
			if e[0]=="lap":
				laps.append(e[1])
				print("LAP ",p.laps," time ",snappedf(e[1],.01)," position ",r.place," s ",p.s," contacts ",contacts)
				if p.laps!=last_lap+1 or absf(p.s-c.length_m*p.laps)>4.:failures.append("line")
				last_lap=p.laps
			if e[0]=="finish":finish_events+=1
		r.events.clear()
		if !p.pit.in_lane():max_yaw=maxf(max_yaw,absf(p.heading))
		if j%900==0 and j>0 and p.s<.1:break
		if r.finished and (!party or r.drivers.all(func(car):return car.finished)):break
	if !p.finished or !r.finished or finish_events!=1 or p.laps!=n or laps.size()!=n or r.lap_times.size()!=n:failures.append("finish")
	if laps.size()>0 and (absf(laps.min()-r.best_lap)>.0001 or absf(laps.reduce(func(a,b):return a+b,.0)+t0-p.finish_time)>.0001):failures.append("timing")
	if max_yaw>.8 or p.damage.total>.09:failures.append("collision")
	if n>=3 and (done==0 or entry_laps[0]>=n):failures.append("mandatory")
	if n<=2 and done>0 and peak<.81:failures.append("unneeded stop")
	if early and (entry_laps.is_empty() or entry_laps[0]!=1):failures.append("early change")
	if early and n>=5 and (done<2 or peak<.74):failures.append("wear stop missing")
	if n>=5 and (peak>=.96 or entry_laps[-1]>=n):failures.append("replace before tyres are exhausted")
	if early and n==3 and done!=1:failures.append("early change already counts")
	print("LAPS WITH SERVICE ",entry_laps)
	for a in r.drivers:
		print("CAR ",a.num," lap ",a.laps," stops ",a.pit.stops," profile ",snappedf(1.-a.pit.peak(),.01)," damage ",snappedf(a.damage.total,.01))
		if a.laps>=3 and a.pit.stops==0 and n==3:failures.append("missed stop rival")
	if party:
		if room.roster.size()!=6 or !room.roster.values().all(func(e):return e.done and e.finish>.0):failures.append("unclassified online driver")
		if n>=3 and !r.drivers.all(func(car):return car.pit.stops>=1):failures.append("unserved bot")
		room.shutdown()
		print("ONLINE FIELD ",r.drivers.size()," finishers ",r.drivers.filter(func(car):return car.finished).size())
	print("PIT ENDURANCE ",c.title," ",n," laps, grid ",full," ",r.race_time," s, yaw ",max_yaw," contacts ",contacts," FAILURES ",failures)
	quit(0 if failures.is_empty() else 1)

