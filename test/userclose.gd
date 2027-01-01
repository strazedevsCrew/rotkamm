extends SceneTree
# Test exit via the same notification as the window button, including the menu.
var g
func _initialize():call_deferred("test_close")
func test_close():
	var spot=ProjectSettings.globalize_path("user://").replace("\\","/")
	if !spot.contains("/work/test/fresh-profile") or DisplayServer.get_name()!="headless":
		quit(1)
		return
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	var args=OS.get_cmdline_user_args()
	if args.has("drive"):
		g.camera.preset=4
		g.start_grid()
	for i in 300:await process_frame
	print("CLOSE ",g.screen," ",g.started," ",g.sfx.playing)
	g.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	print("REQUEST ",g.started," ",g.sfx.playing," ",g.sfx.channels.size())

