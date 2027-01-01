extends SceneTree
# Simulated HID axes only. Never open a wheel or send hardware effects.
var g
var tests=0
var failures=[]
func _initialize():call_deferred("begin")
func check(v,why):
	tests+=1
	if !v:
		failures.append(why)
		print("FAIL ",why)
func press(key,down):
	var e=InputEventKey.new()
	e.physical_keycode=key
	e.keycode=key
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func axes(turn,gas,brake):
	var a=roundi(turn*65535.)
	var b=roundi((1.-2.*gas)*65535.)
	var c=roundi((1.-2.*brake)*65535.)
	g.rig.ingest("1|13422|5|7|1|-1|0|0|0|0|%d|%d|%d|0|0|0|0|0|R3 Racing Wheel and Pedals"%[a,b,c],1./60.)
func steer(model,wet,side,wheel):
	var r=g.race
	r.model=model
	r.reset(0,1,1,true)
	var p=r.player
	p.v=120./3.6
	p.gear=3
	p.s=.0
	r.dynamics.place(p)
	var start=p.yaw
	var key=KEY_D if side>0. else KEY_A
	if !wheel:press(KEY_S,true)
	var slip=.0
	var max_ax=.0
	var command=[]
	for tick in 49:
		if tick==6 and !wheel:press(key,true)
		if wheel:axes(side*.19 if tick>=6 else .0,.0,1.)
		command=g.drive_controls()
		r.advance(1./60.,command[0],command[1],command[2],command[3],wet)
		max_ax=maxf(max_ax,-p.accel)
		slip=maxf(slip,maxf(absf(p.slides[0]),absf(p.slides[1])))
	var label="%s %d wet%d %s"%["R3" if wheel else "keys",model,wet,"right" if side>0. else "left"]
	var angle=rad_to_deg(angle_difference(start,p.yaw))*side
	print("CONTROL ",label," yaw %.2f vx %.2f max slip %.3f x%.2f"%( [angle,p.speed*3.6,slip,p.x]))
	check(p.direct_wheel==wheel and command[2]*side>.15 and command[1]>.98,"combined commands "+label)
	check(slip<.2,"front rotation "+label)
	check(p.speed*3.6<103. and max_ax>6.,"actual braking "+label)
	check(angle>6. and p.x*side>.60,"changes direction under hard braking "+label)
	if wheel:axes(.0,.0,.0)
	else:
		press(key,false)
		press(KEY_S,false)
func begin():
	g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.gamepad_id=-1
	g.set_screen("drive")
	for wheel in [false,true]:
		if wheel:
			axes(.0,.0,.0)
			g.rig.begin()
			for v in [Vector3.ZERO,Vector3.LEFT,Vector3.RIGHT,Vector3.UP,Vector3.BACK,Vector3.ZERO]:
				axes(v.x,v.y,v.z)
				g.rig.capture()
			for j in 17:axes(.0,.0,.0)
			check(g.rig.simulated and g.rig.ready and g.rig.gain==0,"MOZA R3 axis path ready, no output")
		for model in preload("res://src/spec.gd").NAMES.size():
			for wet in [.0,1.]:
				for side in [-1.,1.]:steer(model,wet,side,wheel)
	print("CONTROLS ",tests," FAILURES ",failures)
	await g.exit_game()

