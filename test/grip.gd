extends SceneTree
# Standardized flat-pavement manoeuvres. No walls, no AI and no tracking forces.
const Race=preload("res://src/race.gd")
const D=preload("res://src/dynamics.gd")
const DT=1./120.
var r
var errors=[]
class Flat:
	func frame(s,x=0.,h=0.):return Transform3D(Basis.IDENTITY,Vector3(x,h,-s))
	func bend(s):return .0
	func shelter(s):return .0
	func profile(s):return Vector4(100000.,.0,.0,.0)
	var ring=false
func measure(k,speed,gas,steering,wet,mode):
	r.model=k
	r.reset(0,1,1,true)
	var d=r.player
	d.x=0.
	d.s=0.
	d.v=speed/3.6
	d.gear=1
	while d.gear<6 and d.spec.gears[d.gear]*.961<d.v:d.gear+=1
	r.dynamics.place(d)
	var peak=0.
	var slide=.0
	var g=.0
	var yaw0=d.yaw
	var yaw1=0.
	var side=0.
	var tcs=.0
	var slip=0.
	var recovery=0.
	var opposite=0.
	for i in 264:
		var steer=.0
		if i<120:steer=steering
		if mode==1 and i>49 and i<104:steer=-steering
		if mode==2:steer=.0
		var acc=gas if i<155 else .0
		r.dynamics.tick(d,DT,acc,0.,steer,false,wet,r.aids,true)
		if i==120:yaw1=d.yaw
		if i>=120 and (absf(d.slip)>deg_to_rad(.75) or absf(d.yaw_rate)>deg_to_rad(3.)):recovery=(i-119)*DT
		if i>63 and i<120:opposite=minf(opposite,d.lateral/9.81)
		peak=maxf(peak,absf(d.slip))
		slide=maxf(slide,absf(d.side_v))
		g=maxf(g,absf(d.lateral)/9.81)
		side=maxf(side,absf(d.slides[2]))
		slip+=absf(d.slip)*DT
		tcs+=d.tc*DT
	return [snappedf(rad_to_deg(peak),.1),snappedf(rad_to_deg(slip),.1),snappedf(rad_to_deg(angle_difference(yaw1,d.yaw)),.1),snappedf(g,.01),snappedf(side,.01),snappedf(d.v*3.6,.1),snappedf(tcs,.1),snappedf(recovery,.01),snappedf(opposite,.01)]
func _initialize():
	r=Race.new(load("res://src/course.gd").new())
	r.dynamics.course=Flat.new()
	for k in preload("res://src/spec.gd").NAMES.size():
		for wet in [.0,1.]:
			for a in [[60.,1.,.73,0],[90.,1.,1.,0],[120.,1.,.85,1],[144.,.0,1.,0],[190.,1.,1.,0],[58.,.0,.75,1],[0.,1.,0.,2]]:
				var val=measure(k,a[0],a[1],a[2],wet,a[3])
				print("TEST ",k," ",int(wet)," ",int(a[0])," ",val)
				if val[0]>(8. if wet else 7.) or absf(val[2])>9. or val[4]>.13:errors.append([k,wet,a[0]])
				# Steady peak lateral acceleration is meaningful at full lock. A
				# brief lane change must instead reverse lateral acceleration
				# and settle quickly once the wheel returns to centre.
				if a[0]>=90. and a[1]>.99 and a[3]==0 and val[3]<(.79 if wet else 1.06):errors.append(["cornering",k,wet,a[0]])
				if a[3]==1 and a[0]==120. and val[8]>-.4:errors.append(["reversal",k,wet,val])
				if val[7]>.61:errors.append(["recovery",k,wet,val])
	print("GRIP ",errors)
	quit(0 if errors.is_empty() else 1)

