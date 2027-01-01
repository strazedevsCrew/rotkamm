extends SceneTree
# Ordinary game physics and the same playback used on the two courses.
# Two shots cover a grid departure and the end of the penultimate lap.
const FPS=30
const CUT=138
const END=712
const CORNERS=["VL","VR","HL","HR"]
var g
var dt=1./FPS
var frames=[]
var rest={}
var render=false
var output=""
var stop_frame=-1
var release_frame=-1
func _initialize():call_deferred("begin")

func matrix(tf:Transform3D)->Array:
	var b=tf.basis
	var a=tf.origin
	return [b.x.x,b.y.x,b.z.x,a.x,b.x.y,b.y.y,b.z.y,a.y,b.x.z,b.y.z,b.z.z,a.z]

func remember(p):
	var team=g.world.paddock.crews[0]
	var inv=team.global_transform.affine_inverse()
	var pose={"height":p.pit.height(),"clock":p.pit.clock,"fov":g.camera.fov,"jack":team.jacks[0].visible,"camera":matrix(inv*g.camera.global_transform),"parts":{},"hoses":[]}
	for i in 4:
		var side=CORNERS[i]
		var m=team.mechanics[i]
		for key in ["Schrauber","used","new","hub","rotor"]:
			pose.parts[side+"_"+key]=matrix(inv*m[key].global_transform)
		pose.parts[side+"_Luftheber"]=matrix(inv*team.jacks[i].global_transform)
		# The bones of the skinned mechanic, as the game sets them.
		for n in m.skeleton.get_bone_count():
			pose.parts[side+"_"+m.skeleton.get_bone_name(n)]=matrix(inv*m.skeleton.global_transform*m.skeleton.get_bone_global_pose(n))
			if frames.is_empty() and i==0:rest[m.skeleton.get_bone_name(n)]=matrix(m.skeleton.get_bone_global_rest(n))
		for key in ["p0","p1","p2","p3"]:
			var q=m.hose.get_instance_shader_parameter(key)
			pose.hoses.append([q.x,q.y,q.z])
	frames.append(pose)

func setup_entry():
	g.camera.preset=4
	g.start_grid(false)
	g.set_screen("drive")
	g.countdown=.0
	var r=g.race
	var p=r.player
	var length=g.course.length_m
	r.race_time=1122.
	for d in r.drivers:
		d.lap_start=558.
		d.laps=1
		d.last_lap=550.
		d.fastest=550.
		d.s=length*2.-205.-375.*d.num
		d.x=-.14
		d.heading=.0
		d.v=28.
		d.gear=2
		d.pit.wear=PackedFloat32Array([.537,.484,.559,.574])
		r.dynamics.place(d)
	r.update_order()
	g.camera.previous=-1
	g.camera.head.reset()
	g.camera.chase(g.course,p,dt,false)
	g.fade=1.

func tick(i):
	var r=g.race
	var p=r.player
	var b=p.pit
	var u=Vector3(.88,.0,.0)
	if g.screen=="drive" and !b.in_lane():
		r.plan_ai(p)
		u=r.pilot(p,p.target,p.plan*.92)
	g.timer+=dt
	g.toast_time=maxf(.0,g.toast_time-dt)
	g.play_frame(dt,[u.x,u.y,u.z,false,false])
	var cover=g.course.shelter(p.s)
	g.world.tick(dt)
	g.weather.tick(dt,g.camera,p.speed,cover,true)
	g.weather.track_reflections(g.cars[0].global_position,p.velocity)
	if g.cars[0].cockpit.active:g.weather.lens.visible=false
	g.sfx.mix_car(dt,g.race,g.cars,g.weather.rain,g.screen=="drive",g.screen=="countdown",false,cover)
	g.fade=maxf(.0,g.fade-2.7*dt)
	if i>=CUT-10 and i<CUT:g.fade=smoothstep(CUT-10.,CUT-1.,i)
	if i>=END-24:g.fade=smoothstep(END-24.,END-2.,i)
	g.sfx.amount=.71*(1.-g.fade)
	if b.working():
		if stop_frame<0:
			stop_frame=i
			print("WORK ",i)
		if output!="":remember(p)
	elif b.stops==1 and release_frame<0:
		release_frame=i
		print("RELEASE ",i," restored cockpit ",g.cars[0].in_cabin)

func begin():
	render=DisplayServer.get_name()!="headless"
	var argv=OS.get_cmdline_user_args()
	if !render and !argv.is_empty():output=argv[0]
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=1
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	Engine.max_fps=15 if render else 120
	g.hud.pad=false
	g.sfx.muted=!render
	g.sfx.amount=.71
	g.select_model(3)
	g.set_paint(0)
	g.camera.preset=0
	g.mode=0
	g.lap_count=3
	g.weather.set_instant(0)
	g.start_grid(true)
	g.countdown=1.27
	g.fade=1.
	for i in END:
		if i==CUT:setup_entry()
		tick(i)
		if render:
			# Limit actual GPU work even if Movie Maker ignores the display cap.
			OS.delay_msec(64)
			await process_frame
		elif i%60==0:await process_frame
	if output!="":
		var file=FileAccess.open(output,FileAccess.WRITE)
		file.store_string(JSON.stringify({"fps":FPS,"rest":rest,"frames":frames}))
		file.close()
	print("SERVICE CLIP ",END," frames ",release_frame-stop_frame," stop frames ",g.race.player.pit.stops," credited")
	if stop_frame<0 or abs(release_frame-stop_frame-258)>1 or g.race.player.pit.stops!=1:print("FAIL service clip")
	await g.exit_game()
