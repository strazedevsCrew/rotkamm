extends SceneTree
# Feed native Godot input events into the input queue; no operating system input is sent.
var g
var failures=[]
var testnum=0
func _initialize():
	call_deferred("test")
func press(code,down=true):
	var e=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func tap(code):
	press(code)
	press(code,false)
func verify(condition,message):
	testnum+=1
	print(("OK " if condition else "FAIL "),message)
	if !condition:failures.append(message)
func test():
	var isolated=ProjectSettings.globalize_path("user://").replace("\\","/").contains("/work/godot-data/")
	g=load("res://main.tscn").instantiate()
	g.testing=!isolated
	root.add_child(g)
	# This road fixture expects normal steering immediately after lights-out.
	g.box_start=false
	await process_frame
	g.gamepad_id=-1
	g.sfx.muted=true
	g.lap_count=1
	g.mode=0
	g.weather.set_instant(0)
	g.camera.preset=0
	print("INPUT TEST isolated ",isolated," start ",g.screen)
	for i in 12:await process_frame
	var model_before=g.model_choice
	tap(KEY_TAB)
	verify(g.model_choice==posmod(model_before+1,preload("res://src/spec.gd").NAMES.size()),"Tab picks next car")
	var initial_fog=g.weather.fog_level
	tap(KEY_N)
	verify(g.weather.fog_level==posmod(initial_fog+1,4),"N changes the fog preset")
	tap(KEY_ENTER)
	await process_frame
	verify(g.screen=="countdown","Enter starts race")
	g.countdown=.001
	press(KEY_W)
	for i in 8:await process_frame
	verify(g.drive_controls()[0]>.98,"W held accelerate")
	verify(g.race.player.v>0. and g.screen=="drive","car in motion")
	press(KEY_A)
	await process_frame
	verify(g.drive_controls()[2]<-.98,"A left")
	press(KEY_A,false)
	press(KEY_D)
	await process_frame
	verify(g.drive_controls()[2]>.98,"D right")
	press(KEY_D,false)
	press(KEY_W,false)
	press(KEY_S)
	await process_frame
	verify(g.drive_controls()[1]>.98,"S brake")
	press(KEY_S,false)
	press(KEY_SPACE)
	press(KEY_Q)
	await process_frame
	verify(g.drive_controls()[3] and g.drive_controls()[4],"Space and Q")
	press(KEY_Q,false)
	press(KEY_SPACE,false)
	press(KEY_UP)
	press(KEY_LEFT)
	await process_frame
	verify(g.drive_controls()[0]>.9 and g.drive_controls()[2]<-.98,"arrows accelerate left")
	press(KEY_UP,false)
	press(KEY_LEFT,false)
	press(KEY_DOWN)
	press(KEY_RIGHT)
	await process_frame
	verify(g.drive_controls()[1]>.9 and g.drive_controls()[2]>.98,"arrows brake right")
	press(KEY_DOWN,false)
	press(KEY_RIGHT,false)
	tap(KEY_C)
	verify(g.camera.preset==1,"C camera")
	tap(KEY_V)
	for i in 3:await process_frame
	verify(g.camera.preset==4 and g.cars[0].cockpit.active,"V enters cockpit")
	press(KEY_Q)
	for i in 3:await process_frame
	verify(g.camera.rear_view and !g.cars[0].cockpit.active,"Q shows rear camera")
	press(KEY_Q,false)
	for i in 3:await process_frame
	verify(!g.camera.rear_view and g.cars[0].cockpit.active,"release Q restores cockpit")
	tap(KEY_V)
	verify(g.camera.preset==1,"V returns to previous camera")
	tap(KEY_T)
	verify(g.weather.weather==1,"T weather")
	tap(KEY_R)
	verify(g.race.player.invuln>0.,"R recovery")
	g.race.player.damage.strike(g.race.player.spec,Vector3(.826,.49,-2.14),Vector2(.6,.8),12.,22.,true)
	tap(KEY_ESCAPE)
	await process_frame
	verify(g.paused and g.screen=="pause","Esc pause")
	tap(KEY_DOWN)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	await process_frame
	verify(g.screen=="inspect","keyboard selects vehicle condition")
	var region=g.damage_page
	tap(KEY_TAB)
	verify(g.damage_page==posmod(region+1,8),"Tab changes inspected part group")
	tap(KEY_ESCAPE)
	tap(KEY_F)
	await process_frame
	verify(g.screen=="drive" and g.race.player.damage.repair_left>1.8,"F starts service")
	tap(KEY_ESCAPE)
	tap(KEY_F2)
	await process_frame
	verify(g.screen=="graphics","F2 graphics")
	tap(KEY_ESCAPE)
	tap(KEY_P)
	await process_frame
	verify(!g.paused and g.screen=="drive","P resume")
	tap(KEY_F1)
	verify(g.screen=="help","F1 help")
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	tap(KEY_M)
	verify(!g.sfx.muted,"M switches sound")
	tap(KEY_M)
	var b=InputEventJoypadButton.new()
	b.device=0
	b.button_index=JOY_BUTTON_START
	b.pressed=true
	Input.parse_input_event(b);Input.flush_buffered_events()
	await process_frame
	verify(g.screen=="pause","controller Start event")
	if isolated:
		g.paint_choice=4
		g.weather.fog_level=3
		g.camera.movement=1
		g.action("hands")
		g.camera.preset=4
		g.race.mechanical=false
		g.race.set_aid("tc",false)
		g.race.set_aid("esc",false)
		g.race.set_aid("abs",true)
		g.record=75.456
		g.save_options()
		g.record=999999.
		g.weather.fog_level=0
		g.camera.movement=0
		g.wheel_hands=true
		g.paint_choice=0
		g.camera.preset=0
		g.race.mechanical=true
		g.race.aids=g.race.Dynamics.ALL_AIDS
		g.options.clear()
		g.load_options()
		verify(g.record==75.456 and g.paint_choice==4,"settings and lap record persist")
		verify(g.race.aids==g.race.Dynamics.ABS,"only ABS remains enabled after reload")
		verify(g.camera.preset==4 and !g.race.mechanical,"cockpit and damage settings persist")
		verify(g.weather.fog_level==3 and g.camera.movement==1,"fog and camera spring strength persist")
		verify(!g.wheel_hands,"hands with a real wheel stay switched off")
	print("TESTS ",testnum," FAILURES ",failures)
	for i in 18:await process_frame
	g.exit_game()
