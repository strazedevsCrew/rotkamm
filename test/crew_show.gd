extends SceneTree
# Close pictures of the pit crew at chosen times of the service.
# Arguments: folder prefix car times(comma separated) [alps] [hud] [cam=NAME,...]
const VIEWS={
	"game":[],
	"sign":[Vector3(-.4,1.15,-.9),Vector3(1.0,1.15,-3.3),58.],
	"guard":[Vector3(.2,1.3,5.4),Vector3(1.5,.8,3.9),44.],
	"people":[Vector3(-3.9,1.75,-6.4),Vector3(.25,.75,-1.0),44.],
	"back":[Vector3(4.3,1.7,6.0),Vector3(.5,.75,1.2),44.],
	"hero":[Vector3(-3.3,1.25,-2.7),Vector3(-1.5,.85,-1.2),40.],
	"wide":[Vector3(-4.6,1.9,3.9),Vector3(.3,.7,.1),52.],
	"rear":[Vector3(-3.5,1.5,3.5),Vector3(-1.2,.6,1.3),42.],
	"side":[Vector3(-1.5,1.1,4.6),Vector3(-1.5,.7,1.3),38.],
	"front":[Vector3(-3.9,1.3,-3.3),Vector3(-1.3,.65,-1.4),42.],
	"close":[Vector3(-2.3,1.35,-.1),Vector3(-1.4,.75,1.35),50.],
	"shop":[Vector3(-3.6,2.0,-3.4),Vector3(3.6,1.3,1.1),58.],
	"wall":[Vector3(1.4,1.7,-.5),Vector3(4.8,1.5,.3),70.]}
var g
func _initialize():call_deferred("begin")
func begin():
	var args=OS.get_cmdline_user_args()
	var views=["game","rear"]
	for a in args:
		if a.begins_with("cam="):views=Array(a.substr(4).split(","))
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=0 if args.has("alps") else 1
	root.add_child(g)
	Engine.max_fps=30
	g.set_process(false)
	g.set_process_input(false)
	g.select_model(int(args[2]))
	g.mode=1
	g.camera.preset=4
	g.weather.set_instant(0)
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
	for j in 470:
		g.play_frame(1./30.,[.66,.0,.0,false,false])
		if b.working():break
		var first=float(args[3].split(",")[0])
		if first<0. and b.state==b.INBOUND and -sqrt(maxf(0.,b.anchor+b.bay()-p.s)*2./6.3)>=first:break
	g.hud.visible=args.has("hud")
	g.toast_time=.0
	for time in args[3].split(","):
		for step in 900:
			var now=b.clock
			if b.state==b.INBOUND:now=-sqrt(maxf(0.,b.anchor+b.bay()-p.s)*2./6.3)
			elif b.state==b.LEAVING:now=b.TIME+2.4-b.release_time
			if now>=float(time):break
			g.timer+=1./60.
			g.play_frame(1./60.,[.65,.0,.0,false,false])
		g.weather.tick(1./60.,g.camera,0.,g.course.shelter(p.s),true)
		for view in views:
			if view!="game":
				var v=VIEWS[view]
				var f=g.course.frame(b.anchor+b.bay(),b.STALL,.0)
				g.camera.position=f*v[0]
				g.camera.look_at(f*v[1],f.basis.y)
				g.camera.fov=v[2]
			for i in 5:await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(args[0].path_join("%s_%s_%s.png"%[args[1],time,view]))
			print("SHOT ",time," ",view," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	await g.exit_game()
