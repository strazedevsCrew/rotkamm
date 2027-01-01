extends SceneTree
# Exercise every combination through the normal race step, using the same car,
# wet surface and initial state. No steering or corner-brake assistance.
const Race=preload("res://src/race.gd")
const D=preload("res://src/dynamics.gd")
const DT=1./120.
var r
var checks:=0
var errors:=[]
func check(ok:bool,what:String):
	checks+=1
	if !ok:errors.append(what)

func setup(mask:int,speed:float):
	r.reset(0,1,1,true,mask)
	var d=r.player
	d.s=.0
	d.v=speed
	d.gear=3 if speed>30. else (2 if speed>22. else 1)
	d.x=.0
	r.dynamics.place(d)
	return d

func run(mask:int):
	var d=setup(mask,38.)
	var anti_lock=.0
	var min_slide=.0
	for i in 51:
		r.advance(DT,.0,1.,.0,false,1.)
		anti_lock=maxf(anti_lock,d.abs_active)
		min_slide=minf(min_slide,d.slides[0])
	d=setup(mask,9.)
	var traction=.0
	var spin=.0
	var shaft_peak=.0
	for i in 56:
		r.advance(DT,1.,.0,.0,false,1.)
		traction=maxf(traction,d.tc)
		spin=maxf(spin,absf(d.slides[2]))
		var wheels=d.wheel_omega
		var shaft=.5*d.spec.radius*lerpf(wheels[2]+wheels[3],wheels[0]+wheels[1],d.spec.drive_front)
		shaft_peak=maxf(shaft_peak,shaft/d.spec.gears[d.gear])
	check(shaft_peak<1.068,"shaft overspeed %d mask %d peak %.3f"%[r.model,mask,shaft_peak])
	d=setup(mask,24.)
	d.side_v=-5.4
	r.dynamics.place(d)
	d.yaw_rate=.78
	var stability=.0
	for i in 20:
		r.advance(DT,.0,.0,.0,false,.0)
		stability=maxf(stability,d.esc_active)
	return [anti_lock,traction,stability,min_slide,spin,d.yaw_rate,shaft_peak]

func _initialize():
	r=Race.new(load("res://src/course.gd").new())
	for k in preload("res://src/spec.gd").NAMES.size():
		r.model=k
		var none=run(0)
		var all_on=run(D.ALL_AIDS)
		print("CAR ",k," off ",none," on ",all_on)
		check(all_on[0]>.4 and none[0]==.0 and all_on[3]>none[3]+.025,"ABS at wet braking "+str(k))
		check(all_on[1]>.01 and none[1]==.0 and all_on[4]<none[4],"TC under power "+str(k))
		check(all_on[2]>.01 and none[2]==.0 and all_on[5]<none[5],"ESC controls yaw "+str(k))
		for mask in 8:
			var readings=run(mask)
			for i in 3:
				var active=(mask&(1<<i))!=0
				var expected=all_on if active else none
				var name="%d mask %d system %d"%[k,mask,i]
				check(is_equal_approx(readings[i],expected[i]),name+" signal")
				check(absf(readings[i+3]-expected[i+3])<.00005,name+" effect")
			check(!r.brake_help and !r.assists_applied,"no automatic brake")
	print("AIDS TESTS ",checks," FAILURES ",errors)
	quit(0 if errors.is_empty() else 1)

