extends SceneTree
# Started by update_auto.py: the exported game keeps itself up to date without a click.
func _initialize():call_deferred("begin")
func begin():
	var port=OS.get_cmdline_user_args()[0]
	var g=load("res://main.tscn").instantiate()
	g.updater.repository="a/b"
	g.updater.api="http://127.0.0.1:"+port
	g.updater.site="http://127.0.0.1:"+port
	root.add_child(g)
	var u=g.updater
	var t=Time.get_ticks_msec()
	while !u.phase in [u.READY,u.CURRENT,u.FAILED] and Time.get_ticks_msec()-t<70000:await process_frame
	print("RUN ",u.current," newest ",u.latest," phase ",["OFF","CHECK","CURRENT","OFFER","LOAD","UNPACK","READY","FAILED"][u.phase]," ",u.problem," after ",(Time.get_ticks_msec()-t)/1000.," s")
	g.exit_game()
