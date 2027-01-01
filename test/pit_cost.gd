extends SceneTree
# Frame time of one complete tyre change as the player sees it.
var g
func _initialize():call_deferred("begin")
func begin():
	g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=1
	root.add_child(g)
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	g.set_process(false)
	g.set_process_input(false)
	for model in [3,4]:
		g.select_model(model)
		g.mode=1
		g.camera.preset=4
		g.start_grid(false)
		g.screen="drive"
		var p=g.race.player
		var b=p.pit
		p.s=g.course.length_m-205.
		p.x=-1.
		p.lap_start=.0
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
		for i in 20:await process_frame
		var times=[]
		var cpu=0
		while b.working():
			var t=Time.get_ticks_usec()
			g.play_frame(1./60.,[.65,.0,.0,false,false])
			cpu+=Time.get_ticks_usec()-t
			await process_frame
			times.append(Time.get_ticks_usec()-t)
		times.sort()
		var sum=0.
		for t in times:sum+=t
		print("PIT COST model %d frames %d mean %.1f fps, slowest 1%% %.1f ms, script %.2f ms"%[model,times.size(),times.size()*1e6/sum,times[int(times.size()*.99)]/1000.,cpu/1000./times.size()])
		g.reset_menu()
	await g.exit_game()
