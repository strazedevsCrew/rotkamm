extends SceneTree
# Keep the preview driver on the normal game physics path through multiple full
# laps. Check continuous timing at the seam in both directions.
const Course=preload("res://src/course.gd")
const Race=preload("res://src/race.gd")
var failures=[]
func _initialize():
	var args=OS.get_cmdline_user_args()
	var ring=int(args[0])
	var n=int(args[1])
	var full=args.has("grid")
	var c=Course.new(ring)
	var r=Race.new(c)
	r.model=3
	r.reset(0,1,n,!full)
	var p=r.player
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
		if j%2==0:r.plan_ai(p)
		var u=r.pilot(p,p.target,p.plan*(.963 if full else 1.))
		r.advance(1./30.,u.x,u.y,u.z,false,wet)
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
		max_yaw=maxf(max_yaw,absf(p.heading))
		if j%900==0 and j>0 and p.s<.1:break
		if r.finished:break
	if !p.finished or !r.finished or finish_events!=1 or p.laps!=n or laps.size()!=n or r.lap_times.size()!=n:failures.append("finish")
	if laps.size()>0 and (absf(laps.min()-r.best_lap)>.0001 or absf(laps.reduce(func(a,b):return a+b,.0)+t0-p.finish_time)>.0001):failures.append("timing")
	if max_yaw>.8 or p.damage.total>.09:failures.append("collision")
	print("ENDURANCE ",c.title," ",n," laps, grid ",full," ",r.race_time," s, yaw ",max_yaw," contacts ",contacts," FAILURES ",failures)
	quit(0 if failures.is_empty() else 1)
