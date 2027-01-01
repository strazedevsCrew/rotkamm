extends SceneTree
# Coordinates for all six drivers, with binary32 wire time, arbitrary render
# times, delayed snapshots, a stall and a service. No network connection.
const Wire=preload("res://src/network_car.gd")
const Course=preload("res://src/course.gd")
const Race=preload("res://src/race.gd")
var checked=0
var problems=[]
func check(ok,msg):
	checked+=1
	if !ok and problems.size()<8:problems.append(msg)
func _initialize():
	var r=Race.new(Course.new(1))
	r.reset(0,1,5,false)
	r.begin_pits(false)
	var d=r.player
	d.v=22.
	d.gear=2
	var samples={}
	for i in 6:
		for t in [.13,1.35,2.1,70.267,871.79,1999.681,3158.71,8600.9,43126.589]:
			d.s=370.+float(i)*16.+t*.08
			d.x=sin(t)*2.
			var item=Wire.pack(d,i,7,t)
			check(Wire.valid(item,7,5),"valid data across long races")
			check(!Wire.valid(item,8,5),"other race ignored")
			check(Wire.keep(samples,item),"increasing time")
			check(!Wire.keep(samples,item),"duplicate timestamp")
			var receiver=r.drivers[(i+1)%6]
			Wire.present(receiver,samples[i],t+Wire.BUFFER,r.dynamics)
			check(absf(receiver.s-item[4])<.045 and absf(receiver.x-item[5])<.03,"snapshot at "+str(t))
	# A brief network delay should be hidden by interpolation. After that
	# prediction is bounded and cars under repair or on jacks stay put.
	samples.clear()
	d.s=884.
	d.x=.0
	d.v=23.
	d.heading=.0
	d.gear=3
	var first=Wire.pack(d,3,7,1.)
	d.s+=d.v*.05
	d.wheel_spin[2]=6.18
	var second=Wire.pack(d,3,7,1.05)
	var ghost=r.drivers[3]
	Wire.present(ghost,[first,second],1.025+Wire.BUFFER,r.dynamics)
	check(absf(ghost.s-884.575)<.035,"interpolation")
	Wire.present(ghost,[first,second],2.65,r.dynamics)
	check(ghost.s<887.53 and ghost.s>887.3,"bounded prediction")
	for i in 4:
		d.pit.state=d.pit.WORK
		d.pit.clock=3.5+i*.1
		var point=Wire.pack(d,1,7,2000.)
		Wire.present(ghost,[point],2001.,r.dynamics)
		check(ghost.pit.working() and absf(ghost.s-d.s)<.04 and ghost.pit.clock<=d.pit.clock+.131,"stationary service")
	var finish=Wire.pack(d,1,7,2000.)
	finish[15]=5
	finish[18]=1999.
	check(!Wire.valid(finish,7,5),"no finish without mandatory stop")
	finish[22]=1
	check(Wire.valid(finish,7,5),"finish after mandatory stop")
	print("NETWORK GRID ",checked," FAILURES ",problems)
	quit(0 if problems.is_empty() else 1)
