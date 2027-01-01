extends SceneTree
# Telemetry tests sample world yaw rather than orientation relative to the spline.
var race
const DT=1./120.
var failures=[]
func expect(value,label):
	if !value:failures.append(label)
func put(v,wet,aid:=true):
	race.reset(0,1,1,true,race.Dynamics.ALL_AIDS if aid else 0)
	var p=race.player
	p.s=.0
	p.v=v
	p.gear=2 if v>22. else 1
	p.x=-2.
	race.dynamics.place(p)
	return p
func steer_record(aim:int,wet:float,aid:bool):
	var d=put(23.,wet,aid)
	var start=d.yaw
	var peak=.0
	var minr=100.
	var maxs=.0
	var fw=.0
	var spin=.0
	for i in 156:
		var hand=i>=24 and i<43
		var axis=.573 if i<36 else (.0 if aim==0 else (-.81 if i<71 else .0))
		race.dynamics.tick(d,DT,.0,.0,axis,hand,wet,race.aids,true)
		if hand:
			minr=minf(minr,maxf(absf(d.wheel_omega[2]),absf(d.wheel_omega[3])))
			fw=maxf(fw,absf(d.wheel_omega[1]))
		maxs=maxf(maxs,absf(d.slip))
		peak=maxf(peak,absf(d.yaw_rate))
		spin=maxf(spin,absf(d.road_angles[1]))
	expect(minr<.01 and fw>30.,"handbrake must lock rear only")
	return [snappedf(rad_to_deg(maxs),.1),snappedf(rad_to_deg(d.slip),.1),snappedf(rad_to_deg(angle_difference(start,d.yaw)),.1),snappedf(peak,.01)]
func traction_circle(vel,pressure,wet):
	var p=put(vel,wet)
	var start=p.yaw
	var inner=0.
	var outer=0.
	for i in 60:
		race.dynamics.tick(p,DT,.0,pressure,.7,false,wet,race.aids,true)
		inner=p.loads[1]+p.loads[3]
		outer=p.loads[0]+p.loads[2]
	var steer=angle_difference(start,p.yaw)
	expect(outer>inner and inner>0.,"left side loads in right turn")
	return snappedf(steer,.0001)
func top_speed(draft):
	var d=put(51.,0.)
	d.gear=4
	d.draft=draft
	var initial=d.speed
	for i in 84:race.dynamics.tick(d,DT,.85,.0,.0,false,.0,race.aids,true)
	return d.speed-initial
func _initialize():
	race=load("res://src/race.gd").new(load("res://src/course.gd").new())
	for k in preload("res://src/spec.gd").NAMES.size():
		race.model=k
		for wx in [0.,1.]:
			var a=steer_record(0,wx,true)
			var b=steer_record(1,wx,true)
			var c=steer_record(0,wx,false)
			var free=traction_circle(37.,.0,wx)
			var br=traction_circle(37.,.98,wx)
			print("ID",k," wet=",wx," hold ",a," counter ",b," no aids ",c," corner ",free," ABS ",br)
			expect(absf(b[2])<absf(a[2]),"countersteer must reduce yaw")
			expect(absf(c[2])>=absf(a[2])-.21,"yaw with aids")
			expect(free>br and br>.01,"combined braking and steering")
		var gain=top_speed(1.)-top_speed(.0)
		print("ID",k," draft gain ",gain)
		expect(gain>.075,"drag reduction in wake")
	print("TRACTION ",failures)
	quit(0 if failures.is_empty() else 1)
