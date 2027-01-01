extends SceneTree
func _initialize():
	print("STATIC ",ClassDB.has_method("class_call_static")," ",ClassDB.class_exists("RotkammWheel"))
	if ClassDB.class_exists("RotkammWheel"):
		var hwnd=0 if DisplayServer.get_name()=="headless" else DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
		for j in 3:
			var s=ClassDB.class_call_static("RotkammWheel","sample",hwnd,1 if j<2 else 0,0)
			print("SAMPLE ",s)
	quit()
