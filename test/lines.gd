extends SceneTree
func _initialize():
	var course=load("res://src/course.gd").new()
	var r=load("res://src/race.gd").new(course)
	for choice in [0,1,2]:
		for initial in [-5.64,-5.27,-4.99,-4.44,-.8,-.25,0.,.5]:
			for later in [-5.,-3.68,-2.,-.75,0.,.25]:
				r.reset(0,choice,3,false,true)
				var steering=0.
				var p=r.player
				var time=0.
				var wet=1.
				var pre=0.
				for i in range(413,1250):
					var k=course.bend(p.s+.186*p.v)
					var max_ang=minf(1.44,23.1*r.grip/maxf(1.,p.v))*minf(1.,p.v/10.6)
					var desired=0.
					if p.s<74.:desired=initial
					elif p.s<200.:desired=later
					else:desired=course.line_x(p.s)*.43
					var raw=clampf((k*p.v*.66-3.15*p.heading-.114*(p.x-desired))/maxf(.045,max_ang),-1.,1.)
					if i>=1130:raw=-1.
					if i==1130:pre=p.damage.total
					steering=lerpf(steering,raw,.19)
					if i>863:wet=maxf(.13,wet-.164/60.)
					r.advance(1./60.,1.,0.,steering,false,(wet-.13)/.87)
					if p.hit>0.:
						if pre<.04:print("LINE ",choice," ",initial," ",later," ",i," place ",r.place," damage ",pre," to ",p.damage.total," zone ",p.damage.worst)
						break
	quit()
