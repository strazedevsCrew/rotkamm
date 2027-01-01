extends SceneTree
# How easily does a car break away? Everyday upsets on a flat plane, driven with a
# wheel: lifting, full throttle, braking in a bend, a quick lane change, two wheels
# on the grass and a nudge. The driver countersteers 0.2 s late, as people do.
class Flat extends RefCounted:
	var ring=false
	var length_m=1000000.
	var half=1000.
	func frame(s:float,x:float=0.,h:float=0.)->Transform3D:return Transform3D(Basis.IDENTITY,Vector3(x,h,-s))
	func bend(_s):return 0.
	func sample(_s,_c):return 0.
	func shelter(_s):return 0.
	func profile(_s):return Vector4(half,0.,0.,0.)
	func carrousel_slope(_x,_s):return 0.
const DT=1./120.
var race
var flat=Flat.new()
var failures=[]
func drive(p,power,brake,angle,wet,aids):
	p.direct_wheel=true
	p.rack_limit=.5
	race.dynamics.tick(p,DT,power,brake,clampf(angle/.5,-1.,1.),false,wet,aids,false)
func cruise(p,v):return clampf((v-p.long_v)*.8+.22,0.,1.)
func put(v,aids):
	race.reset(0,1,1,true,aids)
	var p=race.player
	p.s=50000.
	p.x=0.
	p.v=v
	p.gear=1
	while p.gear<6 and v>p.spec.gears[p.gear]*.9:p.gear+=1
	flat.half=1000.
	race.dynamics.course=flat
	race.dynamics.place(p)
	return p
# Steering angle with the most cornering force at this speed.
func limit(v,wet,aids)->float:
	var best=0.
	var at=.02
	var p=put(v,aids)
	for i in 900:
		var angle=.16*i/900.*(30./v)
		drive(p,cruise(p,v),0.,angle,wet,aids)
		if absf(p.slip)>.2:break
		if p.lateral>best*1.003:
			best=p.lateral
			at=angle
	return at
func upset(kind:String,wet:float,aids:int)->float:
	var v={"lift":36.,"power":21.,"brake":45.,"flick":50.,"grass":45.,"nudge":50.,"exit":32.}[kind]
	var hold=limit(v,wet,aids)*{"lift":.95,"power":.9,"brake":.7,"flick":.8,"grass":.3,"nudge":.6,"exit":.9}[kind]
	var p=put(v,aids)
	var worst=0.
	var seen=[]
	for i in 480:
		var t=i*DT-1.5
		var power=cruise(p,v)
		var brake=0.
		var angle=hold*clampf(i*DT/.5,0.,1.)
		if t>0.:
			match kind:
				"lift":power=0.
				"power","exit":power=1.
				"brake":
					power=0.
					brake=.65
				"flick":angle=hold if t<.1 else (-hold if t<.7 else 0.)
				"grass":
					flat.half=p.x-1000. if t>.7 else p.x+.1
					if t>.7:flat.half=1000.
					power=.7
				"nudge":if i==180:p.yaw_rate+=.55
		seen.append(p.slip if absf(p.slip)>.05 else 0.)
		if seen.size()>24:
			var s=seen[seen.size()-24]
			if s!=0.:angle=lerpf(angle,-s*1.,clampf(absf(s)/.14,0.,1.))
		drive(p,power,brake,angle,wet,aids)
		if t>0.:worst=maxf(worst,absf(atan2(p.side_v,p.long_v)) if p.speed>3. else 0.)
	return rad_to_deg(worst)
func _initialize():
	race=load("res://src/race.gd").new(load("res://src/course.gd").new())
	var all=race.Dynamics.ALL_AIDS
	var table={"alle":all,"ohne ESC":all&~race.Dynamics.ESC,"keine":0}
	for wet in [0.,1.]:
		for k in preload("res://src/spec.gd").NAMES.size():
			race.model=k
			for key in table:
				var text=""
				for kind in ["lift","power","exit","brake","flick","grass","nudge"]:
					var a=upset(kind,wet,table[key])
					text+="%s %5.1f  "%[kind,a]
					# With the two usual aids no upset may end in a spin.
					if key!="keine" and a>(30. if wet>0. else 22.):failures.append("%d %s %s %s"%[k,key,kind,"nass" if wet else "trocken"])
				print("%d %-8s %s  %s"%[k,key,"nass" if wet else "trocken",text])
	print("HANDLING ",failures)
	quit(0 if failures.is_empty() else 1)
