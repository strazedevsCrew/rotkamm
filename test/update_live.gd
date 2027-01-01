extends SceneTree
# Real exchange of a running program: suite.py does not start this one, update_live.py does.
func _initialize():call_deferred("begin")
func begin():
	var port=OS.get_cmdline_user_args()[0]
	var g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	var u=g.updater
	u.repository="a/b"
	u.current="1.0.0"
	u.api="http://127.0.0.1:"+port
	u.site="http://127.0.0.1:"+port
	g.net.show(g)
	u.check(true)
	var t=Time.get_ticks_msec()
	while u.phase==u.CHECK:await process_frame
	print("OFFER ",u.phase==u.OFFER," ",u.latest)
	g.action("room_update")
	var worst=0
	while u.busy():
		var a=Time.get_ticks_usec()
		await process_frame
		worst=maxi(worst,Time.get_ticks_usec()-a)
	print("READY ",u.phase==u.READY," ",u.problem," seconds ",(Time.get_ticks_msec()-t)/1000.," worst frame ms ",worst/1000)
	g.testing=false
	g.action("room_update")
	print("SWAPPED ",!g.started," ",u.problem)
