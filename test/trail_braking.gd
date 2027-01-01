extends SceneTree
# Isolate wheel reactions from road camber and the curve assistant.
const Race=preload("res://src/race.gd")
const D=preload("res://src/dynamics.gd")
const DT=1./120.
class Flat:
	var ring=false
	func frame(s,x=0.,h=0.):return Transform3D(Basis.IDENTITY,Vector3(x,h,-s))
	func bend(_s):return .0
	func shelter(_s):return .0
	func profile(_s):return Vector4(100000.,.0,.0,.0)
var r
var checks=0
var failures=[]
func check(ok,label):
	checks+=1
	if !ok:failures.append(label)
func run(k:int,kmh:float,wet:float,axis:float,brake:float,wheel:bool,aids:int=D.ALL_AIDS,gas:float=.0,flip:=false):
	r.model=k
	r.reset(0,1,1,true,aids)
	var p=r.player
	p.s=.0
	p.v=kmh/3.6
	p.direct_wheel=wheel
	p.pedal_mode=wheel
	p.rack_limit=deg_to_rad(270.)/p.spec.steering_ratio
	while p.gear<6 and p.spec.gears[p.gear]*.96<p.v:p.gear+=1
	r.dynamics.place(p)
	var front=.0
	var rear=.0
	var max_slip=.0
	var turned=.0
	var after=.0
	var max_side=.0
	var max_lock=.0
	var peak_brake=.0
	for tick in (144 if flip else 98):
		var input=.0 if tick<12 else (-axis if flip and tick>=68 else axis)
		r.dynamics.tick(p,DT,gas,brake,input,false,wet,aids,true)
		var slide=maxf(absf(p.slides[0]),absf(p.slides[1]))
		if tick>20 and p.speed>6.:
			max_lock=maxf(max_lock,slide)
			front+=slide*DT
			rear+=maxf(absf(p.slides[2]),absf(p.slides[3]))*DT
		max_slip=maxf(max_slip,absf(p.slip))
		max_side=maxf(max_side,absf(p.lateral))
		peak_brake=maxf(peak_brake,-p.accel)
		if tick==67:turned=rad_to_deg(p.yaw)
		if tick>94:after=minf(after,p.lateral)
	return [p.pos.x,rad_to_deg(p.yaw),front,rear,max_lock,p.speed*3.6,max_side,rad_to_deg(max_slip),turned,after,peak_brake,rad_to_deg(p.wheel_angle)]
func _initialize():
	r=Race.new(load("res://src/course.gd").new())
	r.dynamics.course=Flat.new()
	for k in preload("res://src/spec.gd").NAMES.size():
		for wet in [.0,1.]:
			for kmh in [80.,120.,180.]:
				var straight=run(k,kmh,wet,.0,1.,false)
				check(absf(straight[0])<.19 and straight[5]<kmh-(22. if wet else 30.),"straight stability / braking %d wet %d kmh %d"%[k,wet,kmh])
				for wheel in [false,true]:
					var tag="%d wet%d kmh%d wheel%d"%[k,wet,kmh,int(wheel)]
					var axis=1. if !wheel else (.29 if kmh<100 else .18)
					var coast=run(k,kmh,wet,axis,.0,wheel)
					var stopped=run(k,kmh,wet,axis,1.,wheel)
					var left=run(k,kmh,wet,-axis,1.,wheel)
					var part=run(k,kmh,wet,axis,.52,wheel)
					print("%s path %.3f / %.3f angle %.2f / %.2f lock %.3f brake %.2f side %.2f beta %.2f end %.2f rack %.1f"%[tag,stopped[0],coast[0],stopped[1],coast[1],stopped[4],stopped[10],stopped[6],stopped[7],stopped[5],stopped[11]])
					check(stopped[0]>coast[0]*.43 and left[0]<-coast[0]*.43,"steering line at full brake "+tag)
					check(stopped[8]>coast[8]*.48,"initial response "+tag)
					check(stopped[4]<.25 and left[4]<.25,"ABS front lock "+tag)
					check(stopped[5]<kmh-(15. if wet else 20.),"brake deceleration "+tag)
					check(part[0]>coast[0]*.63 and part[5]<kmh-10.,"partial braking "+tag)
					check(stopped[7]<9. and part[7]<9.,"rear stability "+tag)
					if kmh>=120.:
						var zig=run(k,kmh,wet,axis,1.,wheel,D.ALL_AIDS,.0,true)
						check(zig[8]>2. and zig[9]<-2.5,"change direction with brake held "+tag)
	print("TRAIL BRAKING ",checks," FAILURES ",failures)
	quit(0 if failures.is_empty() else 1)

