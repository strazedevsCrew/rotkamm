extends SceneTree
# Controlled crash scenarios. All contact geometry is resolved by the game's race code.
var failures=[]
var checks:=0
var full:=false
var g
var capdir=""
func _initialize():call_deferred("start")
func check(test,note):
	checks+=1
	if !test:failures.append(note)
	print("OK " if test else "FAIL ",note)
func frame(n:=2):
	for i in n:
		g._process(1./60.)
		await process_frame
func snap(name):
	if full:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(capdir+"/test_"+name+".png")
func key(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=true
	g._input(e)
# Click the middle of the field the interface offers for this action.
func press(name_,dir:=1):
	g.hud.queue_redraw()
	await process_frame
	await process_frame
	for hit in g.hud.hits:
		if hit[1]==name_ and hit[2]==dir:
			var c=hit[0].get_center()
			point(c.x,c.y)
			return
	check(false,"no field for "+name_)
func point(x,y):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	e.position=Vector2(x,y)*g.hud.s+g.hud.shift
	g._input(e)
	e.pressed=false
	g._input(e)
func start():
	full=DisplayServer.get_name()!="headless"
	var params=OS.get_cmdline_user_args()
	capdir=params[0] if params.size()>0 else ProjectSettings.globalize_path("res://../captures")
	DirAccess.make_dir_recursive_absolute(capdir)
	g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	# This road fixture expects normal steering immediately after lights-out.
	g.box_start=false
	g.set_process(false)
	g.set_process_input(false)
	var r=g.race
	var car=g.cars[0]
	var cab=car.cockpit
	await frame(32)
	var channels={}
	for pair in car.deforms:
		for id in pair[1]:channels[id]=true
	check(channels.size()==32 and !channels.has(-1) and cab.hood.get_blend_shape_count()>=8,"all 32 Blender channels bound by name")
	for n in ["TuerL","Haube","LichtVL","RadHL","Fluegel","FensterR","SchuerzeH","SpiegelR"]:
		check(n in car.pieces and car.pieces[n].get_blend_shape_count()>0,n+" has independent deformation")
	if full:await press("cockpit")
	else:key(KEY_V)
	check(g.camera.preset==4,"preselect cockpit from menu")
	g.mode=1
	g.start_grid()
	g.countdown=.01
	await frame(32)
	var p=r.player
	check(g.screen=="drive" and cab.active,"cockpit enters the race")
	var x=p.x
	p.v=34.
	p.s=112.
	p.lap_start=1.5
	r.race_time=6.
	await frame(8)
	await snap("cockpit")
	for i in 11:
		g.play_frame(1./60.,[1.,0.,.77,false,false])
		await process_frame
	check(cab.angle<-.08 and absf(p.x-x)>.01,"steering wheel follows input")
	if full:check(cab.lcd_face.speed>100 and cab.mirror_cam.current and cab.mirror_cam.global_position.distance_to(car.global_position)>2.,"live display and rear camera")
	p.v=0.
	p.heading=.0
	p.side_v=.0
	r.dynamics.place(p)
	key(KEY_T)
	await frame(45)
	var blade=cab.wiper.basis
	await frame(18)
	check(cab.glass.visible and !cab.wiper.basis.is_equal_approx(blade) and !g.weather.lens.visible,"rain reaches glass and drives the wiper")
	await snap("cockpit_rain")
	g.weather.set_instant(0)
	g.weather.view_wet=.0
	await frame(67)
	check(is_zero_approx(cab.sweep),"wiper parks on dry windshield")
	p.s=34.
	p.x=-6.33
	p.side_v=.0
	p.heading=-.451
	p.v=51.
	p.contact_cd=0.
	p.damage.cooldown=.0
	await frame(3)
	var d=p.damage
	print("WALL ZONES ",d.zones)
	check(d.zones[0]>.43 and d.zones[2]>.18 and d.zones[1]<.02 and d.zones[3]<.02,"left-hand guardrail damages left panels")
	check(cab.glass.visible and d.lamps<.95,"severe impact cracks glass and affects headlights")
	check(d.grip_loss>.0 and d.power_loss>.0 and d.drag>.0,"mechanical consequences")
	if full:
		check(is_equal_approx(car.pieces.Haube.get_blend_shape_value(0),d.zones[0]) and is_equal_approx(cab.hood.get_blend_shape_value(0),d.zones[0]),"exterior and interior deformation sync")
	check(car.pieces.Haube.material_overlay==car.scuffs and car.pieces.Haube.visible and car.pieces.TuerL.material_overlay==car.scuffs,"contact wear on the shared hood and left door")
	check(!car.pieces.LichtVL.visible and car.pieces.LichtVR.visible and d.zones[28]>.91,"individual lamp failure")
	check(car.headlamp_pair[0].light_energy<.008 and car.headlamp_pair[1].light_energy>.13,"damaged lamp extinguishes only its own beam")
	check(d.count>=6 and g.debris.loose.size()>0,"impact propagates and spawns fragments")
	await snap("cockpit_hit")
	key(KEY_R)
	var old=d.zones.duplicate()
	await frame(2)
	check(d.zones==old and p.v==0.,"recovery preserves damage")
	key(KEY_ESCAPE)
	await frame(4)
	await snap("damage_menu")
	if full:await press("inspect")
	else:g.action("inspect")
	var frozen=r.race_time
	await frame(11)
	check(g.screen=="inspect" and !cab.active and g.paused and frozen==r.race_time,"3D inspection freezes race")
	var prev_page=g.damage_page
	for n in 8:key(KEY_TAB)
	check(g.damage_page==prev_page and g.race.race_time==frozen,"all eight inspection groups are reachable")
	var yaw=g.camera.menu_orbit
	key(KEY_D)
	check(!is_equal_approx(g.camera.menu_orbit,yaw),"inspection rotates")
	await snap("damage_detail")
	key(KEY_ESCAPE)
	await frame(2)
	check(g.screen=="pause" and cab.active and g.paused and d.zones==old,"return to cockpit pause")
	key(KEY_F2)
	await frame(2)
	if full:
		await press("page_1")
		await press("mechanical")
	else:g.action("mechanical")
	check(!r.mechanical and d.zones==old,"disable mechanical effect only")
	key(KEY_F2)
	key(KEY_F)
	await frame(31)
	check(g.screen=="drive" and d.repair_left>1.92 and p.v==0. and r.race_time>frozen,"timed service costs race time")
	key(KEY_V)
	check(g.camera.preset==0 and g.toast_time<=0.,"camera change cannot cover service countdown")
	await frame(2)
	await snap("repair")
	key(KEY_F)
	key(KEY_R)
	await frame(16)
	check(d.repair_left<1.75 and d.repair_left>1.65,"repeated service key and recovery cannot cancel timer")
	for i in 111:g.play_frame(1./60.,[1.,0.,.0,false,false])
	key(KEY_V)
	await frame(4)
	check(d.total==.0 and car.pieces.Haube.material_overlay==null and cab.active and !cab.glass.visible and p.v>.0,"repair restores body, glass and engine after re-entering cockpit")
	if full:check(is_zero_approx(car.pieces.Haube.get_blend_shape_value(0)) and is_zero_approx(cab.hood.get_blend_shape_value(0)),"damaged vertices return to rest")
	g.mode=0
	g.camera.preset=0
	g.start_grid()
	g.countdown=.0
	await frame(3)
	p=r.player
	var other=r.drivers[1]
	p.s=34.
	other.s=38.57
	p.x=-.489
	other.x=.496
	p.v=46.
	other.v=16.
	r.collide(p,other)
	print("TWO CAR ZONES ",p.damage.zones," / ",other.damage.zones)
	check(p.damage.zones[1]>p.damage.zones[0] and p.damage.zones[4]==0.,"offset impact crushes correct front corner")
	check(other.damage.zones[4]>other.damage.zones[5] and other.damage.zones[0]==0.,"opponent receives complementary rear deformation")
	check(absf(p.yaw_rate)>.24 and absf(other.yaw_rate)>.24,"off-centre contact gives both cars angular momentum")
	await frame(4)
	check(g.cars[1].pieces.Heckklappe.material_overlay!=null,"AI damage reaches rendered car")
	await snap("contact")
	var right=r.drivers[3]
	var near=r.drivers[4]
	right.s=73.
	near.s=73.12
	right.x=-.86
	near.x=.94
	right.heading=.0
	right.side_v=8.5
	near.side_v=-4.53
	right.v=34.
	near.v=34.
	r.collide(right,near)
	print("SIDE ",right.damage.zones[3]," ",near.damage.zones[2])
	check(right.damage.zones[3]>.12 and near.damage.zones[2]>.12 and right.damage.zones[1]==.0,"side contact damages opposing doors")
	key(KEY_F)
	var start_s=other.s
	await frame(36)
	check(other.s>start_s+2. and p.damage.repair_left>1.7,"opponents continue during repair")
	g.start_grid()
	await frame(3)
	var reset=true
	for i in 6:reset=reset and r.drivers[i].damage.peak==.0 and g.cars[i].pieces.Haube.material_overlay==null
	check(reset,"new race starts with six undamaged cars")
	key(KEY_ESCAPE)
	g.action("home")
	await frame(2)
	check(!car.cockpit.active and car.car.visible and !g.paused and g.screen=="race","return to menu always restores exterior")
	r.mechanical=true
	for model in preload("res://src/spec.gd").NAMES.size():
		g.mode=1
		g.select_model(model)
		g.start_grid()
		g.countdown=.0
		await frame(4)
		g.fade=.0
		d=r.player.damage
		p=r.player
		var m=p.spec
		var z=m.NAMES[model]
		check(car.model==model and absf(car.wheels[2].position.z-car.wheels[0].position.z-m.wb)<.004,z+" wheelbase matches physics")
		d.strike(m,Vector3(m.body.x,.389,car.wheel_base[1].z),Vector2.RIGHT,15.,8.5,true)
		await frame(3)
		check(d.wheel[1]>.4 and d.wheel[0]<.023 and d.toe[1]<-.003 and p.road_angles[1]<-.002,z+" independent damaged front right alignment")
		r.mechanical=false
		await frame(3)
		check(absf(p.road_angles[1])<.001 and d.wheel[1]>.4,z+" switch preserves the dent but clears steering pull")
		r.mechanical=true
		d.clear()
		await frame(2)
		d.strike(m,Vector3(-m.body.x,.787,-.377),Vector2.LEFT,24.,.0,true)
		await frame(3)
		check(!car.pieces.SpiegelL.visible and car.pieces.SpiegelR.visible and !cab.cabin.get_node("Spiegelrahmen").visible and cab.cabin.get_node("SpiegelrahmenR").visible,z+" mirror detaches on the struck side")
		d.clear()
		await frame(3)
		var rear=model in [0,3]
		d.strike(m,Vector3(.0,.48,m.body.y if rear else -m.body.y),Vector2(0.,-1. if rear else 1.),24.,.0,true)
		await frame(5)
		check(car.steam.emitting and ((car.steam.position.z>0.)==rear),z+" smoke from correct engine bay")
		check(g.debris.freed>0 and car.torn.has("SchuerzeH" if rear else "SchuerzeV"),z+" structural cover threshold reached")
		key(KEY_ESCAPE)
		g.action("inspect")
		g.camera.menu_orbit=1.742 if rear else .09
		await frame(9)
		await snap("crush"+str(model))
		key(KEY_ESCAPE)
		g.action("home")
		await frame(3)
		check(!car.damage_state and car.torn.is_empty() and !car.steam.emitting and g.debris.loose.is_empty(),z+" no damage state is carried into next race")
	print("TESTS ",checks," FAILURES ",failures)
	g.exit_game()
