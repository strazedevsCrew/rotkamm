extends SceneTree
# GPU and CPU time of a frame in the real window size. Arguments: track model [grid].
# With grid all six cars stand in front of the camera at the start.
func _initialize():call_deferred("begin")
func measure(g,label):
	var view=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view,true)
	for i in 50:await process_frame
	var gpu=[]
	var cpu=[]
	for i in 150:
		await process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view)+RenderingServer.get_frame_setup_time_cpu())
	gpu.sort()
	cpu.sort()
	print("PERF %-26s gpu %.2f ms  cpu %.2f ms"%[label,gpu[75],cpu[75]])
func begin():
	var a=OS.get_cmdline_user_args()
	var g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=int(a[0])
	root.add_child(g)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	g.set_process(false)
	g.select_model(int(a[1]))
	var grid=a.has("grid")
	g.mode=0 if grid else 1
	g.box_start=false
	g.weather.quality=2
	g.weather.configure()
	g.weather.set_instant(0)
	g.camera.preset=4
	g.start_grid(false)
	g.screen="drive"
	g.fade=0.
	var p=g.race.player
	if grid:
		for rain in [0,2]:
			g.weather.set_instant(rain)
			for view in [4,0]:
				g.camera.preset=view
				for i in 30:
					g.play_frame(0.,[0.,0.,0.,false,false])
					await process_frame
				await measure(g,"grid rain %d view %d"%[rain,view])
		return await g.exit_game()
	for s in [900.,2400.]:
		p.s=s
		p.x=0.
		p.v=0.
		g.race.dynamics.place(p)
		for i in 20:
			g.play_frame(1./60.,[0.,0.,0.,false,false])
			g.world.grass.look(g.camera,p.s,1./60.)
			await process_frame
		await measure(g,"%d all"%s)
		g.world.grass.visible=false
		await measure(g,"%d without grass"%s)
		g.world.grass.visible=true
		g.cars[0].cockpit.legs.visible=false
		await measure(g,"%d without legs"%s)
		g.cars[0].cockpit.legs.visible=true
	await g.exit_game()
