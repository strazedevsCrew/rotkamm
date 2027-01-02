extends RefCounted

# A car owns its planar world position, world velocity and angular momentum.
# The ribbon is queried for height, surface material and timing only. Steering
# never uses track curvature or the distance to the middle of the road.
const G=9.81
const ABS=1
const TC=2
const ESC=4
const ALL_AIDS=ABS|TC|ESC
const FRONT_INERTIA=1.48
const REAR_INERTIA=1.89
# The rear axle holds on longer than the front one and lets go gradually, and a
# fast car resists sudden yaw. A slide announces itself and can be caught.
const REAR_GRIP=1.115
const REAR_SHAPE=1.27
const YAW_DAMPING=.95
const CORNERS=[Vector2(-1,1),Vector2(1,1),Vector2(-1,-1),Vector2(1,-1)]
var course

func _init(track):
	course=track

func place(p,reset_wheels:=true):
	p.visual_dt=.0
	var spawn=course.frame(p.s,p.x)
	p.pos=Vector2(spawn.origin.x,spawn.origin.z)
	var along=-spawn.basis.z
	p.track_yaw=atan2(along.x,-along.z)
	p.yaw=wrapf(p.track_yaw+p.heading,-PI,PI)
	p.forward=Vector2(sin(p.yaw),-cos(p.yaw))
	p.right=Vector2(-p.forward.y,p.forward.x)
	p.velocity=p.forward*p.v+p.right*p.side_v
	p.speed=p.velocity.length()
	p.long_v=p.v
	if reset_wheels:
		p.wheel_omega.fill(p.v/p.spec.radius)
		p.wheel_omega[0]=p.v/p.spec.front_radius
		p.wheel_omega[1]=p.wheel_omega[0]
		p.wheel_lateral.fill(0.)
		p.wheel_long.fill(0.)
		p.slides.fill(0.)
		p.suspension.fill(0.)
		p.spring_v.fill(0.)
		p.yaw_rate=0.
		p.roll_v=0.
		p.pitch_v=0.
		p.skid=.0
		p.slip=.0
		p.wheel_angle=.0
		p.tc=.0
		p.tc_cut=.0
		p.feedback=.0
		p.abs_active=.0
		p.esc_active=.0
	project(p)
	p.synced=true

func project(p):
	# Orthogonal projection onto the closest section. It never writes pos, yaw or velocity.
	var s=p.s
	for q in 2:
		var r=course.frame(s)
		var fw=-r.basis.z
		var right=r.basis.x
		var h=p.pos-Vector2(r.origin.x,r.origin.z)
		var f=Vector2(fw.x,fw.z)
		var a=Vector2(right.x,right.z)
		var det=f.cross(a)
		var dx=f.cross(h)/det
		var delta=h.cross(a)/(det*clampf(1.-dx*course.bend(s),.52,1.48))
		s+=delta
		p.x=dx
		p.track_yaw=atan2(fw.x,-fw.z)
		p.grade=fw.y
		p.bank=right.y
		if absf(delta)<.00014:break
	p.s=s
	if course.ring:p.bank+=course.carrousel_slope(p.x,course.sample(s,5))
	p.heading=wrapf(p.yaw-p.track_yaw,-PI,PI)
	p.long_v=p.velocity.dot(p.forward)
	p.side_v=p.velocity.dot(p.right)
	p.speed=p.velocity.length()
	p.v=p.speed*(-1. if p.long_v<-.08 else 1.)
	p.slip=atan2(-p.side_v,maxf(2.4,absf(p.long_v)))
	p.along_speed=p.long_v*cos(p.heading)-p.side_v*sin(p.heading)
	p.anchor=Vector4(p.s,p.x,p.v,p.heading)

func changed(p)->bool:
	return !p.synced or absf(p.s-p.anchor.x)>.002 or absf(p.x-p.anchor.y)>.002 or absf(p.v-p.anchor.z)>.002 or absf(wrapf(p.heading-p.anchor.w,-PI,PI))>.0005

func shaft_velocity(p)->float:
	var rear=(p.wheel_omega[2]+p.wheel_omega[3])*.5*p.spec.radius
	var front=(p.wheel_omega[0]+p.wheel_omega[1])*.5*p.spec.front_radius
	return lerpf(rear,front,p.spec.drive_front)

# Paddles request one sequential change. A brief manual override of automatic
# mode ends at the redline, when stopping, or after the last requested shift.
func request_shift(p,direction:int)->int:
	if p.pit.in_lane() or p.reverse or p.gear<1 or p.shift>.0 or p.damage.repair_left>.0 or p.finished:return 0
	var next=p.gear+signi(direction)
	if next<1 or next>6 or next==p.gear:return 0
	if direction<0 and maxf(absf(p.long_v),absf(shaft_velocity(p)))>p.spec.gears[next]*.992:return -1
	p.gear=next
	p.shift=.136
	p.changed_gear=signi(direction)
	p.hold_gear=.0 if p.manual else 3.2
	return 1

func update_engine(p,dt:float,t:float)->float:
	var c=p.spec
	p.shift=maxf(0.,p.shift-dt)
	var old_gear=p.gear
	if p.reverse:
		p.gear=0
	elif !p.reverse and p.gear==0:
		p.gear=1
	if p.hold_gear>0.:
		p.hold_gear=maxf(.0,p.hold_gear-dt)
		if p.reverse or p.long_v<4.2 or p.long_v>c.gears[p.gear]*.983:p.hold_gear=.0
	if !p.manual and p.hold_gear<=.0 and p.gear>0 and p.shift<=0.:
		if p.gear<6 and p.long_v>c.gears[p.gear]*.969:p.gear+=1
		elif p.gear>1 and p.long_v<c.gears[p.gear-1]*.792:p.gear-=1
	if p.gear!=old_gear and old_gear>0:
		p.shift=.136
		p.changed_gear=1 if p.gear>old_gear else -1
	var axle_speed=shaft_velocity(p)
	var gear_speed=c.gears[p.gear] if p.gear else 13.1
	var ratio=absf(lerpf(p.long_v,axle_speed,.963))/gear_speed
	var target_rpm=maxf(930.+t*(1820.+1550.*(1.-smoothstep(.0,7.,p.speed))),ratio*c.engine_limit)
	p.rpm=lerpf(p.rpm,minf(c.engine_limit*1.013,target_rpm),1.-exp(-dt*17.))
	return axle_speed

func limit_drive(p,drive:float,shaft:float,gear_end:float,dt:float)->float:
	# Fuel cut reacts to the driven shaft itself, independently of the filtered
	# display RPM. Predict its next speed using wheel inertia and tyre reaction,
	# so one large engine impulse cannot overshoot the limiter on a wet launch.
	# No wheel speed is clamped here. Left and right wheels can still differ.
	if drive<=.0:return .0
	var direction=-1. if p.reverse else 1.
	var speed=direction*shaft
	if speed<gear_end*.61:return drive
	var f=p.spec.drive_front
	var r=1.-f
	var half_r2=.5*p.spec.radius*p.spec.radius
	var kf=.5*p.spec.front_radius*p.spec.front_radius*f/FRONT_INERTIA
	var kr=half_r2*r/REAR_INERTIA
	var reaction=kf*(p.wheel_long[0]+p.wheel_long[1])+kr*(p.wheel_long[2]+p.wheel_long[3])
	var headroom=(gear_end*1.016-speed)/dt
	var upper=maxf(.0,headroom+direction*reaction)/(kf*f+kr*r)
	return minf(upper,drive*(1.-smoothstep(.996,1.024,speed/gear_end)))

func road_height(offset:float)->float:
	var x=absf(offset)
	if x<6.68:return .0
	if x<6.85:return (x-6.68)*.1412
	if x<7.47:return .024+(x-6.85)*.04355
	if x<7.62:return .051-(x-7.47)*.34
	return -.047*(x-7.62)

func tick(p,dt:float,acc:float,brake:float,axis:float,hand:bool,wet:float,aids:int,mechanical:bool):
	var c=p.spec
	var dmg=p.damage
	var vel=p.speed
	var speed_long=absf(p.long_v)
	var target=clampf(axis,-1.,1.)
	# Preserve small inputs. Releasing the controls only recentres the rack.
	var rate=lerpf(4.57,2.74,smoothstep(3.,43.,vel))
	if absf(target)<absf(p.steer) or p.steer*target<0.:rate=lerpf(8.13,8.95,smoothstep(7.,46.,vel))
	if p.num>0:rate=5.45
	p.steer=move_toward(p.steer,target,rate*dt)
	var limit=c.steering_limit(vel)
	var steering=limit*p.steer*(.638+.362*absf(p.steer))
	if p.direct_wheel:
		# A physical wheel reports a position. Do not feed that position
		# through the keyboard ramp, speed reduction or stick response curve.
		p.steer=target
		p.wheel_angle=lerpf(p.wheel_angle,clampf(p.rack_limit*target,-.573,.573),1.-exp(-dt*118.))
	else:
		p.wheel_angle=lerpf(p.wheel_angle,steering,1.-exp(-dt*(46. if absf(target)<.02 else 36.)))
	var power=clampf(acc,0.,1.)
	var braking=clampf(brake,0.,1.)
	if p.num==0 and !p.pedal_mode:
		if !p.reverse and p.speed<.43 and braking>.4 and power<.1:
			p.reverse_t+=dt
			if p.reverse_t>.385:p.reverse=true
		elif !p.reverse:p.reverse_t=0.
		if p.reverse and power>.1 and p.long_v>-.19:
			p.reverse=false
			p.reverse_t=0.
	if p.reverse and !p.pedal_mode:
		var swap=power
		power=braking
		braking=swap
	p.throttle=power
	p.brake=maxf(braking,.79 if hand else 0.)
	var shaft_speed=update_engine(p,dt,power)
	var ratio=p.rpm/c.engine_limit
	var gear_end=c.gears[p.gear] if p.gear else 13.1
	var drive=c.max_power*1.128/gear_end*(.658+.36*smoothstep(.22,.72,ratio)-.132*smoothstep(.88,1.02,ratio))
	drive*=power*(.154 if p.shift>.045 else 1.)*(1.-smoothstep(.992,1.023,ratio))
	if p.reverse:drive=minf(drive,c.mass*5.45)
	if mechanical:drive*=1.-dmg.power_loss
	if hand:drive*=c.drive_front*.18
	var ground=wet*(1.-course.shelter(p.s))
	var road=course.profile(p.s)
	# Rain tyres: a wet road costs about a fifth, standing water at speed a little more.
	var hydro=ground*ground*smoothstep(36.,80.,vel)*.05
	var surface=c.mu*(1.-ground*.19-hydro)
	var cg=c.cg_height
	var mass=c.mass
	var f_total=mass*G+vel*vel*c.down
	var long_shift=clampf(mass*cg*p.accel/c.wb,-mass*3.6,mass*2.14)
	var lat_shift=clampf(mass*cg*p.lateral/c.track_w,-mass*4.9,mass*4.9)
	var front_normal=clampf(mass*G*c.front_fraction+vel*vel*c.down*.388-long_shift,f_total*.18,f_total*.8)
	var rear_normal=f_total-front_normal
	var torque_share=c.drive_front
	var effective=1.-dmg.grip_loss if mechanical else 1.
	var fx=.0
	var fy=.0
	var torque=.0
	var skid=.0
	var skid_drive=.0
	var kerbs=.0
	var front_height=.0
	var rear_height=.0
	var left_height=.0
	var right_height=.0
	var axle_h=.0
	var gravity_x=-G*(p.grade*cos(p.heading)+p.bank*sin(p.heading))
	var gravity_y=-G*(p.bank*cos(p.heading)-p.grade*sin(p.heading))
	var tc_on=(aids&TC)!=0 and !hand and power>.01
	var drive_slip=maxf(absf(p.slides[2]),absf(p.slides[3]))
	if torque_share>.0:drive_slip=maxf(drive_slip,maxf(absf(p.slides[0]),absf(p.slides[1])))
	var tc=clampf(maxf(drive_slip-.094,absf(p.slip)*.823-.055)*4.16,.0,.84)
	p.tc_cut=lerpf(p.tc_cut,tc,1.-exp(-dt*(36. if tc>p.tc_cut else 15.))) if tc_on else 0.
	p.tc=p.tc_cut
	drive*=1.-p.tc_cut
	drive=limit_drive(p,drive,shaft_speed,gear_end,dt)
	if p.reverse:drive=-drive
	p.abs_active=move_toward(p.abs_active,.0,dt*6.4) if (aids&ABS)!=0 else .0
	var brake_torque=mass*c.brake_limit*braking*.5
	var yaw=p.yaw_rate
	var fwd=p.long_v
	var side=p.side_v
	var hsin=sin(p.heading)
	var hcos=cos(p.heading)
	var aligning=.0
	for i in 4:
		var front=i<2
		var sign_x=-1. if (i%2)==0 else 1.
		var ahead=c.front_length if front else -c.rear_length
		var arm=c.track_w*.5*sign_x
		var offset=p.x+arm*hcos+(ahead-c.center_offset)*hsin
		var edge=absf(offset)-road.x
		var strength=road.y if offset<.0 else road.z
		var curb=edge>.0 and edge<.94 and strength>.1
		var grass=edge>.12+strength*.82
		var h=road_height(6.68+minf(.94,edge))*strength if curb else (-minf(.048,edge*.028) if grass else .0)
		var rattle=sin((p.s+ahead)*12.56)*minf(1.,vel*.071)*strength if curb else 0.
		if road.w>.0 and offset<.15:
			rattle+=road.w*.49*minf(1.,vel*.081)*sin((p.s+ahead)*2.09)
		if grass:rattle=sin((p.s+ahead)*4.71+offset)*.74*minf(1.,vel*.081)
		h+=rattle*.00375
		p.spring_v[i]+=(h-p.suspension[i])*dt*1650.-p.spring_v[i]*dt*39.
		p.suspension[i]+=p.spring_v[i]*dt
		if front:front_height+=h
		else:rear_height+=h
		if sign_x<0.:left_height+=h
		else:right_height+=h
		kerbs+=absf(rattle)
		axle_h+=h
		var normal=front_normal*.5 if front else rear_normal*.5
		normal-=sign_x*lat_shift*((c.front_fraction+.041) if front else (.959-c.front_fraction))
		normal+=clampf((h-p.suspension[i])*60400.+p.spring_v[i]*347.,-1480.,1820.)
		normal=clampf(normal,25.,mass*6.13)
		p.loads[i]=normal
		var tire_mu=surface*(1.-.075*(normal/(mass*G*.25)-1.))
		if !front:tire_mu*=REAR_GRIP
		if grass:tire_mu*=.57-.15*ground
		elif curb:tire_mu*=.90-.122*ground
		var max_force=normal*tire_mu*effective*p.pit.grip(i)
		var delta=0.
		if front:
			delta=atan2(tan(p.wheel_angle),1.-arm*tan(p.wheel_angle)/c.wb)
		if mechanical:
			delta+=dmg.toe[i]
			max_force*=1.-.22*dmg.wheel[i]
		p.road_angles[i]=delta
		var cs=cos(delta)
		var sn=sin(delta)
		var longitudinal=fwd-yaw*arm
		var lateral=side+yaw*ahead
		var vx=longitudinal*cs+lateral*sn
		var vy=lateral*cs-longitudinal*sn
		var alpha=atan2(vy,maxf(3.96,absf(vx)))
		var lateral_law=-sin((1.477 if front else REAR_SHAPE)*atan(alpha*(c.front_stiffness if front else c.rear_stiffness)))
		var traction=drive*(torque_share if front else (1.-torque_share))*.5
		# Predict the tyre's remaining longitudinal capacity rather than
		# waiting for a full frame of wheelspin at corner exit.
		if tc_on and absf(traction)>1.:
			var capacity=max_force*.99*sqrt(maxf(.018,1.-.988*lateral_law*lateral_law))
			if absf(traction)>capacity:
				p.tc=maxf(p.tc,1.-(1.-p.tc_cut)*capacity/absf(traction))
				traction=signf(traction)*capacity
		var resistance=.0131*normal*(1.+(.74 if curb else .0))
		if grass:resistance+=normal*.062
		if mechanical:resistance+=normal*dmg.wheel[i]*.024
		if power<.04 and !front and speed_long>1.:resistance+=mass*(.086+.173*ratio)
		var brake_force=brake_torque*(c.brake_balance if front else 1.-c.brake_balance)+resistance
		# ABS budgets the remaining braking torque at each contact patch.
		# Reduce pressure as the tyre builds cornering force. The unloading
		# rear axle keeps a larger lateral reserve for stability.
		var regulating=(aids&ABS)!=0 and !hand and braking>.001 and vel>3.
		if regulating:
			var reserve=.55 if front else .89
			var brake_max=max_force*.949*sqrt(1.-reserve*lateral_law*lateral_law)
			if brake_force>brake_max:
				brake_force=brake_max
				p.abs_active=1.
		if hand and !front:brake_force+=mass*17.9
		var radius=c.front_radius if front else c.radius
		var mom=FRONT_INERTIA if front else REAR_INERTIA
		var w=p.wheel_omega[i]
		var lock=clampf((p.wheel_omega[i^1]-w)*(3.1 if front else 6.27),-333.,333.)
		lock*=torque_share if front else 1.-torque_share
		var free=w+(traction*radius+lock)*dt/mom
		free=move_toward(free,.0,brake_force*radius*dt/mom)
		# Implicit wheel/tyre coupling avoids oscillation when launching at zero speed.
		var compliance=maxf(2.21,absf(vx))/(max_force*14.77)
		var free_force=(free*radius-vx)/(dt*radius*radius/mom+compliance)
		var requested_x=clampf(free_force,-max_force,max_force)
		var requested_y=max_force*lateral_law
		if regulating and requested_x*vx<.0:
			# Use the actual longitudinal reaction from the wheel solve. If
			# combined scaling cuts this reaction below the ABS torque every
			# tick, the wheel can lock even with ABS active.
			var lateral_room=sqrt(maxf(.0,max_force*max_force-requested_x*requested_x))
			requested_y=clampf(requested_y,-lateral_room,lateral_room)
		var combined=sqrt(requested_x*requested_x+requested_y*requested_y)
		var scale=minf(1.,max_force/maxf(1.,combined))
		var tx=requested_x*scale
		var ty=requested_y*scale
		var lockup=hand and !front
		var spin=free-tx*radius*dt/mom
		if brake_force>absf(traction) and absf(free)<.001 and brake_force>absf(tx):
			spin=.0
		if lockup:spin=.0
		var wheel_slip=(spin*radius-vx)/maxf(4.2,absf(vx))
		if lockup:
			tx=-max_force*.74*vx/maxf(3.1,sqrt(vx*vx+vy*vy))
			ty=-max_force*.73*vy/maxf(3.1,sqrt(vx*vx+vy*vy))
		elif absf(wheel_slip)>.15:
			var slide=smoothstep(.15,.83,absf(wheel_slip))
			ty*=1.-slide*.73
			tx*=1.-slide*.17
		p.slides[i]=wheel_slip
		p.wheel_omega[i]=clampf(spin,-125.,288.)
		p.wheel_spin[i]=fposmod(p.wheel_spin[i]+p.wheel_omega[i]*dt,TAU)
		var response=1.-exp(-dt*maxf(29.,absf(vx)*3.23))
		p.wheel_lateral[i]=lerpf(p.wheel_lateral[i],ty,response)
		if front:aligning-=p.wheel_lateral[i]*(1.-.77*smoothstep(.055,.223,absf(alpha)))
		p.wheel_long[i]=tx
		var f_long=cs*tx-sn*p.wheel_lateral[i]
		var f_lat=sn*tx+cs*p.wheel_lateral[i]
		fx+=f_long
		fy+=f_lat
		torque+=ahead*f_lat-arm*f_long
		var local_skid=maxf(smoothstep(.097,.284,absf(alpha)),smoothstep(.1,.54,absf(wheel_slip)))
		p.tyre_skid[i]=local_skid*smoothstep(1.3,7.9,maxf(vel,absf(spin*radius)))
		skid=maxf(skid,p.tyre_skid[i])
		if !front:skid_drive=maxf(skid_drive,p.tyre_skid[i])
	var drag=c.air_drag*(1.-.29*p.draft)
	if mechanical:drag*=1.+dmg.drag
	fx-=drag*vel*fwd
	fy-=1.171*vel*side
	if !hand:torque-=c.inertia*yaw*YAW_DAMPING*smoothstep(12.,45.,speed_long)
	# Stability control compares vehicle slip and steering input only. No path target.
	p.esc_active=.0
	p.feedback=clampf(aligning/(mass*G*c.front_fraction*surface),-1.,1.)
	if (aids&ESC)!=0 and !hand and speed_long>6.:
		var available=f_total*surface/(mass*speed_long)
		var rate_target=clampf(tan(p.wheel_angle)*fwd/c.wb,-available,available)
		var error=yaw-rate_target
		var esc=smoothstep(.04,.137,absf(p.slip))
		# As the driver unwinds the steering after a fast manoeuvre, the
		# residual slip angle should fall instead of feeding another swing.
		# Apply limited yaw damping only with stability control switched on.
		var unwind=smoothstep(22.,39.,speed_long)*(1.-smoothstep(.007,.042,absf(p.wheel_angle)))
		var balance=unwind*smoothstep(.006,.046,absf(p.slip))
		var demand=(error*3.1+p.slip*6.4)*esc+(yaw*3.1+p.slip*15.25)*balance
		var correction=clampf(demand*c.inertia,-5380.,5380.)
		p.esc_active=absf(correction)/6400.
		torque-=correction
	var ax=fx/mass+gravity_x
	var ay=fy/mass+gravity_y
	p.velocity+=(p.forward*ax+p.right*ay)*dt
	p.yaw_rate=clampf(p.yaw_rate+torque/c.inertia*dt,-5.7,5.7)
	if power<.005 and vel<.39:
		if braking>.04 or hand or vel<.063:
			p.velocity=p.velocity.move_toward(Vector2.ZERO,dt*12.7)
			p.yaw_rate=move_toward(p.yaw_rate,0.,dt*5.3)
			if p.velocity.length()<.05:p.wheel_omega.fill(0.)
	if p.velocity.length_squared()>10100.:p.velocity=p.velocity.limit_length(100.)
	var old_front=p.forward
	p.yaw=wrapf(p.yaw+p.yaw_rate*dt,-PI,PI)
	p.forward=Vector2(sin(p.yaw),-cos(p.yaw))
	p.right=Vector2(-p.forward.y,p.forward.x)
	p.pos+=p.velocity*dt+(p.forward-old_front)*c.center_offset
	p.accel=lerpf(p.accel,clampf(ax,-27.,16.),1.-exp(-dt*12.4))
	p.lateral=lerpf(p.lateral,clampf(ay,-27.,27.),1.-exp(-dt*13.9))
	p.skid=lerpf(p.skid,skid,1.-exp(-dt*18.))
	p.rear_skid=lerpf(p.rear_skid,skid_drive,1.-exp(-dt*19.))
	p.spin=p.wheel_spin[2]
	var spring=c.spring
	var pitch_target=p.accel*.00214+(front_height-rear_height)*.29/c.wb
	var roll_target=p.lateral*.00327+(right_height-left_height)*.28/c.track_w
	p.pitch_v+=((pitch_target-p.pitch)*spring*spring-p.pitch_v*spring*1.37)*dt
	p.roll_v+=((roll_target-p.roll)*spring*spring-p.roll_v*spring*1.29)*dt
	p.roll=clampf(p.roll+p.roll_v*dt,-.103,.103)
	p.pitch=clampf(p.pitch+p.pitch_v*dt,-.084,.084)
	p.bounce=lerpf(p.bounce,axle_h*.25-vel*vel*.00000355,1.-exp(-dt*14.))
	p.wobble=lerpf(p.wobble,minf(1.,kerbs*.68),1.-exp(-dt*32.))
	project(p)

