extends SceneTree
# Test gear requests independently of the USB driver and rendering.
const Race=preload("res://src/race.gd")
const Course=preload("res://src/course.gd")
var r
var checks:=0
var failures=[]
func check(ok,note):
	checks+=1
	if !ok:failures.append([r.model,note])
func at_speed(gear,v,manual=true):
	var p=r.player
	p.manual=manual
	p.gear=gear
	p.v=v
	p.shift=0.
	p.hold_gear=0.
	p.changed_gear=0
	p.reverse=false
	p.s=84.
	r.dynamics.place(p)
func _initialize():
	r=Race.new(Course.new())
	for id in preload("res://src/spec.gd").NAMES.size():
		r.model=id
		r.reset(0,1,1,false)
		var p=r.player
		var d=r.dynamics
		var spec=p.spec
		var v1=spec.gears[1]
		at_speed(1,v1*.988)
		for j in 35:d.update_engine(p,1./120.,1.)
		check(p.gear==1,"full manual holds first at limiter")
		check(d.request_shift(p,1)==1 and p.gear==2 and p.changed_gear==1,"upshift")
		check(d.request_shift(p,1)==0 and p.gear==2,"no shift skipping")
		r.step_car(p,1./120.,Vector3.ZERO,false)
		check(r.events.has(["shift",true]),"shift sound generated")
		at_speed(2,v1*1.1)
		check(d.request_shift(p,-1)==-1 and p.gear==2,"reject over-rev")
		at_speed(2,v1*.75)
		p.wheel_omega.fill(v1*1.1/spec.radius)
		check(d.request_shift(p,-1)==-1 and p.gear==2,"reject downshift while wheels spin")
		at_speed(2,v1*.75)
		check(d.request_shift(p,-1)==1 and p.gear==1 and p.changed_gear==-1,"safe downshift")
		at_speed(1,1.)
		check(d.request_shift(p,-1)==0 and p.gear==1,"no implicit reverse")
		at_speed(6,64.)
		check(d.request_shift(p,1)==0 and p.gear==6,"sixth limit")
		p.reverse=true
		check(d.request_shift(p,-1)==0,"reverse ignores paddles")
		at_speed(2,7.)
		p.damage.repair_left=1.
		check(d.request_shift(p,-1)==0,"service locks gearbox")
		p.damage.repair_left=0.
		at_speed(1,v1*.70,false)
		check(d.request_shift(p,1)==1 and p.hold_gear>2.,"paddle override")
		for j in 70:d.update_engine(p,1./120.,.3)
		check(p.gear==2,"automatic does not fight paddle")
		for j in 380:d.update_engine(p,1./120.,.3)
		check(p.gear==1 and p.hold_gear==0,"automatic resumes")
		at_speed(1,v1*.981,false)
		d.update_engine(p,1./120.,1.)
		check(p.gear==2,"automatic upshift unmodified")
		at_speed(1,v1*.82,false)
		d.request_shift(p,1)
		p.long_v=1.
		for j in 22:d.update_engine(p,1./120.,.0)
		check(p.gear==1 and p.hold_gear==.0,"auto returns to first on stop")
		at_speed(3,27.)
		d.request_shift(p,1)
		r.recover()
		check(p.gear==1 and p.shift==0. and p.manual and p.hold_gear==.0,"recovery resets clutch, retains transmission mode")
		check(!r.drivers[1].manual,"opponents unaffected")
	print("PADDLES TESTS ",checks," FAILURES ",failures)
	quit(0 if failures.is_empty() else 1)

