extends SceneTree
# Never start an Internet connection in this test.
func _initialize():
	if !ClassDB.class_exists("RotkammTunnel") or !ClassDB.class_has_method("RotkammTunnel","status"):
		print("FAIL missing room transport")
		quit(1)
		return
	for p in [-1,0,9,65536,999999]:
		if ClassDB.class_call_static("RotkammTunnel","status",1,p,0)!="PORT":
			print("FAIL invalid port ",p)
			quit(1)
			return
	var state=ClassDB.class_call_static("RotkammTunnel","status",0,0,0)
	print("TUNNEL OFF ",state)
	quit(0 if state=="OFF" else 1)

