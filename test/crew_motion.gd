extends SceneTree
# The pit crew moves like people: no limb is stretched, feet neither slide nor
# sink, nothing jumps, and nobody stands in the way of the car.
# Argument: car model, default 3.
var fails={}
var worst={}
func note(key:String,value:float,limit:float,when:float,who:String):
	if value>worst.get(key,[-1.])[0]:worst[key]=[snappedf(value,.001),snappedf(when,.02),who]
	if value>limit:fails[key]=fails.get(key,0)+1
func _initialize():call_deferred("begin")
func begin():
	var args=OS.get_cmdline_user_args()
	var model=int(args[0]) if args.size() else 3
	var g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=1
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.select_model(model)
	g.mode=1
	g.camera.preset=4
	g.start_grid(false)
	g.screen="drive"
	var p=g.race.player
	var b=p.pit
	p.s=g.course.length_m-205.
	p.lap_start=.0
	p.x=-1.
	p.v=24.
	p.gear=2
	g.race.dynamics.place(p)
	g.race.race_time=465.
	g.fade=.0
	g.action("pit")
	b.wear.fill(.71)
	var car=g.cars[0]
	var last={}
	var frames=0
	var states={}
	var dt=1./60.
	for k in 2400:
		g.timer+=dt
		g.play_frame(dt,[.65,.0,.0,false,false])
		if b.state==b.ROAD and frames>0:break
		if !g.world.paddock.crews.has(0) or !g.world.paddock.crews[0].visible:
			last={}
			continue
		var crew=g.world.paddock.crews[0]
		frames+=1
		states[b.state]=states.get(b.state,0)+1
		var t=b.clock if b.state!=b.LEAVING else b.TIME+2.4-b.release_time
		var local=crew.global_transform.affine_inverse()*car.global_transform
		var inv=local.affine_inverse()
		for i in 6:
			var m=crew.mechanics[i] if i<4 else crew.helpers[i-4]
			var who=str(i)
			for j in 2:
				note("arm stretched",absf(m.arms[j][0].basis.y.length()-1.),.012,t,who)
				note("forearm stretched",absf(m.arms[j][1].basis.y.length()-1.),.012,t,who)
				note("thigh stretched",absf(m.legs[j][0].basis.y.length()-1.),.02,t,who)
				note("shin stretched",absf(m.legs[j][1].basis.y.length()-1.),.02,t,who)
				note("foot in the ground",.085-m.legs[j][2].position.y,.01,t,who)
				var a=m.legs[j][2].position
				var key=who+"f"+str(j)
				if last.has(key):
					var v=a-last[key]
					if a.y<.094 and last[key].y<.094:note("foot slides",Vector2(v.x,v.z).length()/dt,1.3,t,who)
				last[key]=a
			for part in [["hand 0",m.arms[0][2],8.],["hand 1",m.arms[1][2],8.],["head",m.Kopf,3.2],["hips",m.Becken,3.]]:
				var q=part[1].transform
				var key=who+part[0]
				if last.has(key):
					note(part[0]+" speed",(q.origin-last[key].origin).length()/dt,part[2],t,who)
					note(part[0]+" turn",q.basis.orthonormalized().get_rotation_quaternion().angle_to(last[key].basis.orthonormalized().get_rotation_quaternion())/dt,24. if part[0].begins_with("hand") else 9.,t,who)
				last[key]=q
			# The car passes by, nobody is inside its outline.
			if !b.working():
				for spot in [m.Becken.position,m.legs[0][2].position,m.legs[1][2].position]:
					var c=inv*spot
					note("person inside the car",minf(1.02-absf(c.x),2.35-absf(c.z)),-.05,t,who)
		if !b.working():
			for i in 4:
				for part in [crew.mechanics[i].new,crew.mechanics[i].used]:
					if part.visible:
						var c=inv*part.position
						note("wheel inside the car",minf(1.02-absf(c.x)+.15,2.35-absf(c.z)),.05,t,str(i))
	if states.size()!=3:fails["states seen "+str(states)]=1
	for key in worst:print("  ",key," ",worst[key],"  OVER" if fails.has(key) else "")
	print("CREW MOTION ",model," ",frames," FRAMES FAILURES ",fails.keys())
	await g.exit_game()
