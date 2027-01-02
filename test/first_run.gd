extends SceneTree
var g
var failures=[]
func _initialize():call_deferred("test")
func press(code,down):
	var e=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func tap(code):
	press(code,true)
	press(code,false)
func verify(cond,tag):
	print("OK " if cond else "FAIL ",tag)
	if !cond:failures.append(tag)
func test():
	var spot=ProjectSettings.globalize_path("user://").replace("\\","/")
	var resume=OS.get_cmdline_user_args().has("resume")
	print("Checking ",spot," fresh ",!resume)
	if !spot.contains("/work/test/fresh-profile") or resume!=FileAccess.file_exists("user://rotkamm.cfg"):
		print("Invalid local profile")
		quit(1)
		return
	g=load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 12:await process_frame
	verify(g.screen=="race" and g.started and !g.testing,"Regular menu")
	verify(g.model_choice==3 and g.paint_choice==0 and g.cars[0].cockpit.prototype,"Works Vanta 63")
	verify(g.camera.movement==2 and !g.race.brake_help and g.race.mechanical,"Normal head motion, brake assistance off, damage on")
	if !resume:
		verify(g.camera.preset==0 and g.weather.fog_level==1 and g.weather.weather==0,"Default exterior view, fog by weather and sun")
		tap(KEY_V)
		tap(KEY_T)
		g.action("fog")
	verify(g.camera.preset==4 and g.weather.fog_level==2 and g.weather.weather==1,"Light fog, rain and cockpit")
	tap(KEY_ENTER)
	for i in 4:await process_frame
	verify(g.screen=="countdown" and g.cars[0].cockpit.active and g.cars[0].cockpit.prototype,"Vanta cockpit on grid")
	verify(g.race.player.pit.enabled and g.race.player.pit.in_lane() and g.race.player.x>15.,"default starting bay")
	press(KEY_W,true)
	for i in 950:
		await process_frame
		if g.screen=="drive" and g.race.race_time>1.3:break
	print("State ",g.screen," speed ",g.race.player.v," fog ",g.weather.fog_level," rain ",g.weather.rain," active seconds ",g.race.race_time)
	verify(g.screen=="drive" and g.race.player.v>0.1 and g.weather.rain>.01,"Drivers move on green in rain")
	press(KEY_W,false)
	tap(KEY_ESCAPE)
	await process_frame
	verify(g.screen=="pause","Pause")
	print("PROFILE FAILURES ",failures)
	g.exit_game()

