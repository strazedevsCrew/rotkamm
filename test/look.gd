extends SceneTree
# Pictures of any place. Arguments: PREFIX track model shot shot ...
# shot = name:s:x:ex,ey,ez:lx,ly,lz:fov[:option]   eye and target are metres in the
# course frame at s (right, up, back). Options: dent, hit, drive, cockpit, exit
var g
func _initialize():call_deferred("run")
func v(t:String)->Vector3:
	var a=t.split(",")
	return Vector3(float(a[0]),float(a[1]),float(a[2]))
func run():
	var a=OS.get_cmdline_user_args()
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=int(a[1])
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	g.weather.quality=2
	g.weather.configure()
	g.select_model(int(a[2]))
	g.start_grid()
	g.countdown=0.
	g.screen="drive"
	g.fade=0.
	g.toast_time=0.
	var p=g.race.player
	for text in a.slice(3):
		var t=text.split(":")
		var option=t[6] if t.size()>6 else ""
		p.damage.clear()
		p.s=float(t[1])
		p.x=float(t[2])
		p.heading=0.
		p.v=20. if option!="still" else 0.
		p.side_v=0.
		g.race.dynamics.place(p)
		if option=="dent" or option=="hit":
			var b=p.spec.body
			var hard=10. if option=="dent" else 24.
			p.damage.strike(p.spec,Vector3(-b.x*.75,.5,-b.y),Vector2(.25,.97),hard,3.,true)
			p.damage.cooldown=0.
			p.damage.strike(p.spec,Vector3(b.x,.6,.3),Vector2(-1.,.1),hard*.8,12.,true)
		for i in 24:
			g.play_frame(1./60.,[.2,0.,0.,false,false])
			await process_frame
		p.s=float(t[1])
		p.x=float(t[2])
		p.heading=0.
		p.v=.0
		p.side_v=0.
		g.race.dynamics.place(p)
		g.play_frame(1./600.,[0.,0.,0.,false,false])
		g.hud.visible=false
		g.set_screen("drive")
		var tf=g.course.frame(float(t[1]),0.)
		for i in 26:
			g.camera.global_position=tf*v(t[3])
			g.camera.look_at(tf*v(t[4]),Vector3.UP)
			g.camera.fov=float(t[5])
			g.camera.cull_mask=15
			for car in g.cars:
				if car.pieces.has("Fahrer"):car.pieces.Fahrer.visible=true
			g.world.grass.look(g.camera,float(t[1]),1./60.)
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%s.png"%[a[0],t[0]])
		print("SHOT ",t[0])
	await g.exit_game()
