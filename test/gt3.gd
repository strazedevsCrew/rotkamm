extends SceneTree
# Automated seat, controls, screen placement and menu lifecycle checks.
var g
var checks=0
var failures=[]
func _initialize():call_deferred("begin")
func check(v:bool,msg:String):
	checks+=1
	if !v:
		print("FAIL ",msg)
		failures.append(msg)
func key(code):
	var k=InputEventKey.new()
	k.keycode=code
	k.physical_keycode=code
	k.pressed=true
	g._input(k)
func tick(n:int):
	for j in n:g._process(1./60.)
func begin():
	g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	g.set_process(false)
	g.set_process_input(false)
	var c=g.cars[0].cockpit
	g.mode=1
	g.box_start=false
	for i in [0,1,2,3,0]:
		g.camera.preset=2
		g.select_model(i)
		var ok=true
		for part in ["Lenkrad","Bildschirm","Spiegelglas","Schaltpult","Schaltringe","Instrumente","Gurte","Emblem"+str(i)]:
			check(c.cabin.has_node(part),"part %d/%s"%[i,part])
			ok=ok and c.cabin.has_node(part)
		key(KEY_I)
		tick(2)
		check(g.screen=="cabin" and c.active,"driver equipment preview")
		if !ok or g.screen!="cabin":break
		check(!c.driver.visible and g.camera.preset==2,"hands clear and camera preset retained")
		var rim=c.steering
		check(rim.get_aabb().size.x>.319 and rim.get_aabb().size.x<.39,"GT rim width")
		for nm in ["Lenkrad","Schaltpult","Instrumente"]:
			var part=c.cabin.get_node(nm)
			var found=false
			for j in part.mesh.get_surface_count():
				if part.mesh.surface_get_material(j).resource_name.begins_with("Twill"):
					found=part.get_active_material(j) is ShaderMaterial
			check(found,"woven composite "+nm)
		var badge=c.cabin.get_node("Emblem"+str(i))
		check(badge.visible and badge.transform==rim.transform,"correct car badge")
		for j in 4:
			if j!=i and c.cabin.has_node("Emblem"+str(j)):check(!c.cabin.get_node("Emblem"+str(j)).visible,"hidden other badge")
		var old=g.camera.fov
		var m=InputEventMouseButton.new()
		m.button_index=MOUSE_BUTTON_WHEEL_UP
		m.pressed=true
		g._input(m)
		tick(15)
		check(g.camera.fov<old,"zoom in preview")
		key(KEY_ESCAPE)
		tick(2)
		check(g.screen=="race" and !c.active and g.camera.preset==2,"exit without changing driving view")
		key(KEY_I)
		key(KEY_ENTER)
		check(g.screen=="countdown" and c.active and g.camera.preset==4,"start from seat")
		g.countdown=.0
		tick(4)
		var p=g.race.player
		p.direct_wheel=false
		p.wheel_angle=.0
		c.animate_car(g,.09)
		check(c.driver.is_visible_in_tree() and c.driver.sides.size()==2,"hands visible in normal race")
		check(c.cabin.get_node("Spiegelglas").get_aabb().size.y>.09,"full height rear monitor")
		check(c.cabin.get_node("Bildschirm").get_aabb().size.y>.09,"instrument height")
		var display=c.cabin.get_node("Bildschirm").global_transform
		p.wheel_angle=.077
		c.animate_car(g,.09)
		check(c.angle<-.69 and badge.transform==rim.transform,"badge follows the rotating wheel")
		check(c.cabin.get_node("Bildschirm").global_transform==display,"fixed dashboard while turning")
		p.direct_wheel=true
		c.animate_car(g,.09)
		check(c.driver.visible,"hands hold the real wheel too")
		g.wheel_hands=false
		c.animate_car(g,.09)
		check(!c.driver.visible,"wheel setup keeps the controls clear")
		g.wheel_hands=true
		g.reset_menu()
		await process_frame
	if failures.is_empty():
		key(KEY_I)
		for id in [1,2,3,4,5,0]:
			key(KEY_TAB)
			tick(3)
			check(g.screen=="cabin" and g.model_choice==id and c.active and g.race.player.spec.id==id,"switch car inside "+str(id))
		key(KEY_I)
		check(g.screen=="race" and !c.active,"return to exterior")
	print("GT INTERIOR ",checks," FAILURES ",failures)
	await g.exit_game()
