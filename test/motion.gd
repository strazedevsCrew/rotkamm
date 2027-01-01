extends SceneTree
# A constant forward velocity must not alternate between zero, one or two
# 120 Hz physics ticks of apparent travel on a nonmatching monitor refresh rate.
var g
var failures=[]
var checked=0
func _initialize():call_deferred("begin")
func check(ok,msg):
	checked+=1
	if !ok:failures.append(msg)
func begin():
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=1
	root.add_child(g)
	# This road fixture expects normal steering immediately after lights-out.
	g.box_start=false
	g.set_process(false)
	g.set_process_input(false)
	g.select_model(3)
	g.mode=1
	g.camera.movement=0
	for cam in [4,0,2]:
		for hz in [60,72,90,120,144,165,240,0]:
			drive(cam,hz)
	print("MOTION TESTS ",checked," FAILURES ",failures)
	await g.exit_game()
func drive(cam:int,hz:int):
	g.camera.preset=cam
	g.start_grid()
	g.screen="drive"
	var p=g.race.player
	p.s=18438.
	p.x=.0
	p.v=42.
	p.gear=3
	p.lap_start=.0
	g.race.dynamics.place(p)
	var total=0.
	var old_camera=Vector3.ZERO
	var old_body=Vector3.ZERO
	var worst=0.
	var worst_car=0.
	var mean=0.
	var count=0
	for j in 122:
		var dt=1./float(hz) if hz>0 else [.0105,.01635,.00589,.01212,.0174,.00965,.021,.0063][j%8]
		total+=dt
		g.play_frame(dt,[.2,.0,.0,false,false])
		if j>26:
			var intended=p.speed*dt
			var err=absf(g.camera.global_position.distance_to(old_camera)/intended-1.)
			worst=maxf(worst,err)
			mean+=err
			worst_car=maxf(worst_car,absf(g.cars[0].global_position.distance_to(old_body)/intended-1.))
			count+=1
		old_camera=g.camera.global_position
		old_body=g.cars[0].global_position
	print("CAM %d %dHz mean %.2f%% peak %.2f%% body %.2f%%"%[cam,hz,100.*mean/count,worst*100.,worst_car*100.])
	check(worst<.055 and mean/count<.016,[cam,hz,"view"])
	check(worst_car<.034,[cam,hz,"body"])
	check(absf(g.race.race_time-floor(total*120.+.000001)/120.)<.00001,[cam,hz,"fixed sim clock"])
	var before=g.camera.global_position
	g.action("recover")
	g.play_frame(1./200.,[.0,.0,.0,false,false])
	var origin=g.course.pos(p.s,p.x,0.)
	check(origin.distance_to(g.cars[0].global_position)<.02 and before.is_finite(),[cam,hz,"reset"])

