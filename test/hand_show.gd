extends SceneTree
# Pictures of the driver's hands: every car, steering angle and a close view.
# Arguments: PNG prefix, cars "0,3,4", angles in radians "0,.9,-1.6", then for a
# close view fov, eye x y z and target x from the wheel centre, "pull" for both paddles
var g
func _initialize():call_deferred("run")
func run():
	var a=OS.get_cmdline_user_args()
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=0
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	for model in a[1].split(","):
		g.select_model(int(model))
		g.start_grid()
		g.countdown=.0
		g.screen="drive"
		g.fade=.0
		g.toast_time=.0
		var p=g.race.player
		p.s=120.
		p.x=0.
		p.v=18.
		g.race.dynamics.place(p)
		for i in 20:
			g.play_frame(1./60.,[.3,.0,.0,false,false])
			await process_frame
		g.camera.preset=g.ChaseCam.COCKPIT
		for i in 12:
			g.play_frame(1./60.,[.3,.0,.0,false,false])
			await process_frame
		var c=g.cars[0].cockpit
		for v in a[2].split(","):
			# Angles beyond the keyboard range come from a real wheel.
			p.direct_wheel=absf(float(v))>1.8
			p.rack_limit=9.4/p.spec.steering_ratio if p.direct_wheel else .47
			p.steer=-float(v)/9.4
			p.wheel_angle=-float(v)/p.spec.steering_ratio
			for i in 50:
				if a.size()>8 and a[8]=="pull":
					for side in c.driver.sides:side.shift=.05
				c.animate_car(g,1./60.)
				if a.size()>3:
					var m=c.steering.global_transform.origin
					g.camera.global_position=m+c.global_basis*Vector3(float(a[4]),float(a[5]),float(a[6]))
					g.camera.look_at(m+c.global_basis*Vector3(float(a[7]),0.,0.),c.global_basis.y)
					g.camera.fov=float(a[3])
				await process_frame
			g.hud.visible=false
			await RenderingServer.frame_post_draw
			var f="%s_%s_%s.png"%[a[0],model,v]
			root.get_texture().get_image().save_png(f)
			print("SHOT ",f)
			g.hud.visible=true
		g.reset_menu()
	await g.exit_game()
