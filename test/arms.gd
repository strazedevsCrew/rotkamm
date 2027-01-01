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

func run():
	g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	for model in 5:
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
		p.direct_wheel=true
		c.animate_car(g,1./60.)
		check(!d.visible,"no drawn hands with a real wheel")
		p.direct_wheel=false
		g.reset_menu()
	print("ARMS CHECKS ",checks," FAILURES ",failures)
	g.exit_game()
