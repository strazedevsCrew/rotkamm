extends SceneTree
func _initialize():
	call_deferred("test")
func test():
	var rootdir=ProjectSettings.globalize_path("user://").replace("\\","/")
	var expected=OS.get_cmdline_user_args()[0].replace("\\","/")
	if !rootdir.to_lower().begins_with(expected.to_lower()):
		print("SKIP unrelated settings location ",rootdir)
		quit(2)
		return
	print("Isolated profile ",rootdir)
	var g=load("res://main.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.action("weather")
	g.set_paint(2)
	g.action("assist")
	g.action("camera")
	g.action("laps",-1)
	g.record=75.456
	g.save_options()
	var saved=[g.weather.weather,g.paint_choice,g.assist,g.lap_count,g.record]
	g.weather.weather=0
	g.assist=true
	g.record=999999.
	g.paint_choice=0
	g.lap_count=5
	g.options.clear()
	g.load_options()
	var result=[g.weather.weather,g.paint_choice,g.assist,g.lap_count,g.record]
	print("Persistence ",result," equals ",saved," ",result==saved)
	print("User ",rootdir," use ",g.sfx.amount)
	g.exit_game()
