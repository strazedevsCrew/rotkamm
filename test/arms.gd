extends SceneTree
# The driver's arms and the steering motion: joints stay connected and inside
# human limits, the hands never leave the rim, paddles follow gear changes and
# the movement is the same at every frame rate.
var g
var failures:=[]
var checks:=0
func check(ok:bool,label:String):
	checks+=1
	if !ok:
		failures.append(label)
		push_error("ARMS "+label)
func _initialize():call_deferred("run")

func settle(c,p,v:float,frames:=90):
	p.wheel_angle=-v/p.spec.steering_ratio
	for i in frames:c.animate_car(g,1./60.)

# From lock to lock with a 1080 degree wheel: hands change over, one always holds.
func regrip(c,d,p,model:int):
	var rate=120.
	var lowest=[1.,1.,1.]
	var fastest=[0.,0.,0.]
	var changes=0
	var twist=0.
	var stretch=0.
	var error=0.
	for step in 3:
		var speed=[1.5,6.,12.][step]
		p.rack_limit=9.4/p.spec.steering_ratio
		p.steer=0.
		for i in 60:c.animate_car(g,1./rate)
		var theta=0.
		var goals=[9.4,-9.4,0.]
		var last=[d.hand_position(0),d.hand_position(1)]
		var slots=[0,0]
		for goal in goals:
			while absf(theta-goal)>.0001:
				theta=move_toward(theta,goal,speed/rate)
				p.steer=-theta/9.4
				c.animate_car(g,1./rate)
				var grip=0.
				for i in 2:
					var a=d.sides[i]
					grip=maxf(grip,1.-a.lift)
					var now=d.hand_position(i)
					fastest[step]=maxf(fastest[step],now.distance_to(last[i])*rate)
					last[i]=now
					twist=maxf(twist,absf(a.twist))
					stretch=maxf(stretch,a.stretch)
					if a.slot!=slots[i]:
						slots[i]=a.slot
						changes+=1
					# A holding hand sits on a grip: the rim turned by half turns.
					if a.held and a.time>=1. and absf(a.at)<2.89:
						var s=-1. if i==0 else 1.
						error=maxf(error,absf(wrapf(a.at-c.angle*s,-PI/2.,PI/2.)))
				lowest[step]=minf(lowest[step],grip)
		var late=0
		while late<240 and (d.sides[0].slot!=0 or d.sides[1].slot!=0 or maxf(d.sides[0].lift,d.sides[1].lift)>.0005):
			c.animate_car(g,1./rate)
			late+=1
		check(late<150,"home within 1.25 s, took %d frames"%late)
		check(d.sides[0].slot==0 and d.sides[1].slot==0 and d.sides[0].lift<.001 and d.sides[1].lift<.001,"both hands home again")
	print("  lock to lock: least grip ",lowest," fastest hand ",fastest," m/s, changes ",changes," twist ",snappedf(rad_to_deg(twist),1.)," shoulder ",snappedf(stretch*1000.,1.)," mm")
	# 1.5 is calm, 6 a fast driver, 12 radians per second more than anyone turns.
	check(lowest.min()>.9,"one hand always on the wheel %d"%model)
	check(fastest[0]<3.5 and fastest[1]<6. and fastest[2]<10.,"no jumping hands")
	check(changes>=24,"hands change over")
	check(error<.002,"hands stay on their grip "+str(error))
	check(twist<deg_to_rad(150.) and stretch<.16,"change over within reach")

# The saloon has a full round rim: both hands shuffle, each on its own side.
func shuffle(c,d,p):
	var ends=[]
	for rate in [30.,60.,144.]:
		for speed in [1.,4.,9.]:
			p.direct_wheel=true
			p.rack_limit=9.4/p.spec.steering_ratio
			p.steer=0.
			for i in 120:c.animate_car(g,1./60.)
			var theta=0.
			var changes=0
			var closed=[true,true]
			var least=2
			var low=0.
			var high=0.
			var quick=0.
			var last=[d.hand_position(0),d.hand_position(1)]
			for goal in [7.5,-7.5,0.]:
				while absf(theta-goal)>.0001:
					theta=move_toward(theta,goal,speed/rate)
					p.steer=-theta/9.4
					c.animate_car(g,1./rate)
					var count=0
					for i in 2:
						var now=d.shuffle.held(i)
						if now:count+=1
						if now and !closed[i]:changes+=1
						closed[i]=now
						low=minf(low,d.sides[i].at)
						high=maxf(high,d.sides[i].at)
						var spot=d.hand_position(i)
						quick=maxf(quick,spot.distance_to(last[i])*rate)
						last[i]=spot
						check(d.sides[i].hand.is_finite(),"finite hand")
					least=mini(least,count)
			for i in roundi(1.3*rate):c.animate_car(g,1./rate)
			check(least>=1,"one hand always on the round rim")
			check(low>-1.75 and high<2.25,"hands stay on their side %.2f %.2f"%[low,high])
			check(changes>=8,"hands take turns, %d"%changes)
			check(quick<[4.,6.,7.5][[1.,4.,9.].find(speed)],"calm hands, %.1f m/s"%quick)
			check(d.shuffle.home(0) and d.shuffle.home(1) and absf(d.sides[0].at)<.01,"both hands home on the spokes")
			ends.append([rate,speed,changes,snappedf(low,.01),snappedf(high,.01),snappedf(quick,.1)])
	for e in ends:print("  round rim: rate, speed, changes, lowest, highest, fastest ",e)
	# One foot works both pedals, and the pedals follow it.
	p.direct_wheel=false
	p.steer=0.
	p.wheel_angle=0.
	var foot=[]
	for press in [[1.,0.],[0.,1.]]:
		p.throttle=press[0]
		p.brake=press[1]
		for i in 60:c.animate_car(g,1./60.)
		foot.append(c.legs.figure.legs[1][2].transform.origin)
		var turned=[c.pedals[0].transform.basis.get_euler().x,c.pedals[1].transform.basis.get_euler().x]
		check((absf(turned[1])>.15 and absf(turned[0])<.01) if press[0]>0. else (absf(turned[0])>.09 and absf(turned[1])<.01),"pedal under the foot "+str(turned))
	check(foot[0].x-foot[1].x>.07,"right foot goes over to the brake")

func run():
	g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	for model in 6:
		g.select_model(model)
		g.mode=1
		g.start_grid()
		g.countdown=0.
		g.screen="drive"
		g.camera.preset=g.ChaseCam.COCKPIT
		var p=g.race.player
		p.direct_wheel=false
		for i in 3:g.play_frame(1./60.,[0.,0.,0.,false,false])
		var c=g.cars[0].cockpit
		var d=c.driver
		p.speed=0.
		p.wobble=0.
		p.lateral=0.
		p.accel=0.
		check(c.active and d.visible and d.sides.size()==2,"arms shown %d"%model)
		if model==5:
			shuffle(c,d,p)
			g.reset_menu()
			continue
		var most_twist=0.
		var most_stretch=0.
		var least=9.
		var hold=[]
		for k in 41:
			settle(c,p,-2.6+.13*k,1 if k else 90)
			for i in 20:c.animate_car(g,1./60.)
			for i in 2:
				var a=d.sides[i]
				var s=-1. if i==0 else 1.
				var skeleton=a.skeleton
				var hand=skeleton.get_bone_global_pose(a.bones.Hand)
				var fore=skeleton.get_bone_global_pose(a.bones.Unterarm)
				var upper=skeleton.get_bone_global_pose(a.bones.Oberarm)
				check(hand.is_finite() and fore.is_finite() and upper.is_finite(),"finite pose")
				# The grip in the frame of the rim must not change with the angle.
				var world=a.root.transform*hand
				var grip=c.steering.transform.affine_inverse()*world
				# The palm may give way around the tube of the rim, up to fourteen degrees.
				var tube=d.TUBE[d.grip]*Vector3(s,1.,1.)/c.steering.basis.get_scale().x
				var back=Basis(Vector3.UP,-a.roll*s)
				check(absf(a.roll)<=.2401,"palm gives way a little")
				grip=Transform3D(back*grip.basis,tube+back*(grip.origin-tube))
				if hold.size()<2:hold.append(grip)
				check(grip.origin.distance_to(hold[i].origin)<.0004 and grip.basis.is_equal_approx(hold[i].basis),"hand fixed to the rim %d"%model)
				check(grip.origin.x*s>.13,"each hand on its own side")
				check(absf(fore.origin.distance_to(hand.origin)-d.LOWER)<.001 and absf(upper.origin.distance_to(fore.origin)-d.UPPER)<.001,"bones keep their length")
				var cuff=skeleton.get_bone_global_pose(a.bones.Elle)
				check(absf(cuff.origin.distance_to(hand.origin)-.06)<.002,"sleeve end stays at the glove")
				var inside=(upper.origin-fore.origin).normalized().dot((hand.origin-fore.origin).normalized())
				least=minf(least,acos(clampf(inside,-1.,1.)))
				most_twist=maxf(most_twist,absf(a.twist))
				most_stretch=maxf(most_stretch,a.stretch)
		print("CAR ",model," twist ",snappedf(rad_to_deg(most_twist),1.)," shoulder ",snappedf(most_stretch*1000.,1.)," mm, elbow least ",snappedf(rad_to_deg(least),1.))
		check(most_twist<deg_to_rad(125.),"forearm roll within reach")
		check(most_stretch<.095,"shoulder within reach")
		check(least>deg_to_rad(38.),"elbow never folds up")
		# Step response of the wheel: quick, no overshoot, no jump.
		settle(c,p,0.)
		var target=.8
		p.wheel_angle=-target/p.spec.steering_ratio
		var t90=-1.
		var top=0.
		var jump=0.
		var last=c.angle
		for i in 120:
			c.animate_car(g,1./120.)
			top=maxf(top,c.angle)
			jump=maxf(jump,absf(c.angle-last))
			last=c.angle
			if t90<0. and c.angle>target*.9:t90=(i+1)/120.
		print("  steering 90% after ",snappedf(t90*1000.,1.)," ms, peak ",snappedf(top/target,.001))
		check(t90>.03 and t90<.16 and top<target*1.02 and absf(c.angle-target)<.004,"steering response")
		check(jump<=13.01/120.,"steering speed limited")
		# The same movement at 30, 60 and 165 frames per second.
		var ends=[]
		for rate in [30.,60.,180.]:
			settle(c,p,0.,120)
			d.breath=0.
			p.wheel_angle=-.9/p.spec.steering_ratio
			for i in roundi(.1*rate):c.animate_car(g,1./rate)
			ends.append([c.angle,d.sides[1].elbow])
		check(absf(ends[0][0]-ends[2][0])<.05 and absf(ends[1][0]-ends[2][0])<.03 and ends[0][1].distance_to(ends[2][1])<.012,"same motion at each frame rate "+str(ends))
		# Gear changes: right paddle up, left paddle down.
		settle(c,p,0.)
		for up in [true,false]:
			p.gear=3
			d.gear=3
			p.gear=4 if up else 2
			var pull=[0.,0.]
			var travel=0.
			for i in 40:
				c.animate_car(g,1./60.)
				for k in 2:pull[k]=maxf(pull[k],d.sides[k].pull)
				travel=maxf(travel,d.sides[1 if up else 0].paddle.position.z)
			check(pull[1 if up else 0]>.9 and pull[0 if up else 1]<.01 and travel>.003,"paddle "+("up" if up else "down")+str(pull))
			check(d.sides[0].pull<.03 and d.sides[1].pull<.03,"finger lets go")
		for k in 2:check(d.sides[k].paddle.mesh.get_surface_count()>0,"separate paddle %d/%d"%[model,k])
		# A real wheel is shown directly and its own hands hold it.
		g.wheel_hands=false
		p.direct_wheel=true
		c.animate_car(g,1./60.)
		check(!d.visible,"no drawn hands when switched off")
		g.wheel_hands=true
		regrip(c,d,p,model)
		p.direct_wheel=false
		g.reset_menu()
	print("ARMS CHECKS ",checks," FAILURES ",failures)
	g.exit_game()
