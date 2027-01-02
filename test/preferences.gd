extends SceneTree
# Only run in an isolated profile using a disposable APPDATA and LOCALAPPDATA.
var g
var failures=[]
var checked:=0
func _initialize():call_deferred("test")
func verify(value,note):
	checked+=1
	print("OK " if value else "FAIL ",note)
	if !value:failures.append(note)
func test():
	var spot=ProjectSettings.globalize_path("user://").replace("\\","/")
	var resume=OS.get_cmdline_user_args().has("resume")
	if DisplayServer.get_name()!="headless" or !spot.contains("/work/test/fresh-profile") or resume!=FileAccess.file_exists("user://rotkamm.cfg"):
		print("Invalid local profile")
		quit(1)
		return
	if !resume:
		var old=ConfigFile.new()
		for item in [["modell",2],["wetter",1],["nebel",2],["bestzeit",101.68],["runden",5],["fahrhilfe",false],["kurvenbremse",true],["vollbild",false]]:
			old.set_value("spiel",item[0],item[1])
		verify(old.save("user://rotkamm.cfg")==OK,"legacy save")
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 4:await process_frame
	verify(g.started and !g.testing and g.model_choice==2 and g.race.brake_help,"original model and brake settings")
	verify(g.weather.weather==1 and g.weather.fog_level==1,"weather, and the fog of old versions is reset")
	verify(g.resolution==(1080 if resume else 0) and g.weather.render_height==g.resolution,"resolution from profile")
	if !resume:
		verify(g.course.ring and g.lap_count==1 and g.record==999999.,"new ring is default with its own record")
		verify(g.race.aids==0,"legacy grouped aids disabled")
		verify(g.box_start,"legacy profiles begin in box")
		g.net.nickname="KIRA"
		g.net.code="local-return-test.02468ace13579bdf2468"
		g.set_resolution(900)
		g.action("resolution")
		g.action("pit")
		g.action("manual")
		g.action("abs")
		g.action("esc")
		g.action("laps")
		g.record=588.732
		await g.swap_track()
		verify(!g.course.ring and g.record==101.68 and g.lap_count==5,"original Silbersee data restored")
		g.action("laps")
		g.record=99.145
		g.action("wheel")
		g.action("rig_toggle")
		g.back()
	verify(!g.course.ring and g.lap_count==1 and g.record==99.145,"Silbersee preferences")
	verify(!g.rig.enabled,"manual wheel override")
	verify(!g.box_start and g.net.nickname=="KIRA","save start mode and nickname")
	verify(!FileAccess.get_file_as_string("user://rotkamm.cfg").contains("02468ace13579bdf2468"),"no invite saved")
	verify(g.manual_gears,"transmission mode retained")
	await g.swap_track()
	verify(g.course.ring and g.lap_count==3 and g.record==588.732,"Nordschleife preferences")
	verify(g.race.aid_enabled("abs") and g.race.aid_enabled("esc") and !g.race.aid_enabled("tc"),"independent driver aids survive swap")
	await g.swap_track()
	verify(!g.course.ring and g.record==99.145 and g.lap_count==1,"back to Silbersee")
	print("PREFERENCES TESTS ",checked," FAILURES ",failures)
	await g.exit_game()

