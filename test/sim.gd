extends SceneTree
# Automated closed-loop opponent and timing test. Commands use public driving inputs.
var course
var race
var failures=[]
func _initialize():
	course=load("res://src/course.gd").new()
	race=load("res://src/race.gd").new(course)
	var flags=OS.get_cmdline_user_args()
	for car in preload("res://src/spec.gd").NAMES.size():
		if !flags.is_empty() and !flags.has(str(car)):continue
		race.model=car
		for level in [0,1,2]:
			for wet in [.0,1.]:
				drive(level,wet)
	print("GRID ",failures)
	quit(0 if failures.size()==0 else 1)
func drive(level:int,wet:float):
	race.reset(0,level,1,false)
	var p=race.player
	var impacts=[0,0,0,0,0,0]
	var walls=[0,0,0,0,0,0]
	var reset_count=[0,0,0,0,0,0]
	var previous=[0.,0.,0.,0.,0.,0.]
	var peak=0.
	var mustfinish=false
	var test=("%d lv%d %s"%[race.model,level,"dry" if wet==0. else "wet"])
	var wallpts=[]
	var finishers=0
	for i in 5500:
		if i%2==0:race.plan_ai(p)
		var u=race.pilot(p,p.target,p.plan*.985)
		race.advance(1./30.,u.x,u.y,u.z,false,wet)
		for e in race.events:
			if e[0] in ["rival","contact"]:impacts[e[3]]+=1
			if e[0]=="wall":
				walls[e[3]]+=1
				if wallpts.size()<4:wallpts.append("%d-%dm"%[e[3],race.drivers[e[3]].s])
		race.events.clear()
		finishers=0
		for d in race.drivers:
			if d.finished or d.s>course.length_m-175.:finishers+=1
			if d.invuln>0. and previous[d.num]==0.:reset_count[d.num]+=1
			previous[d.num]=d.invuln
			peak=maxf(peak,d.damage.peak)
		if race.finished:break
	var left=[]
	for d in race.drivers:left.append(roundi(course.length_m-d.s))
	print("%s %.2fs %d/6  left %s  walls %s  hits %s  resets %s  max %.2f  %s"%[test,race.race_time,finishers,left,walls,impacts,reset_count,peak,wallpts])
	if !race.finished or finishers<3 or reset_count.max()>1:failures.append(test)
