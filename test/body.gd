extends SceneTree
func _initialize():call_deferred("begin")
func begin():
	var car=load("res://src/vehicle.gd").new()
	root.add_child(car)
	car.build(0)
	var race=load("res://src/race.gd").new(load("res://src/course.gd").new())
	for k in preload("res://src/spec.gd").NAMES.size():
		race.model=k
		race.reset(0,1,1,true)
		var d=race.player
		car.set_model(k)
		car.still()
		print("CAR ",k," pieces ",car.pieces.size()," shapes ",car.deforms.size()," paints ",car.paint," lamps ",car.light_sources.size()," wheels ",car.wheel_base)
		car.follow(d,race.course,1.,.0,1.)
		d.damage.strike(d.spec,Vector3(-.69,.418,-2.324),Vector2(.23,.91),18.,4.6,true)
		car.follow(d,race.course,.0,.0,1.3)
		print("DAMAGED ",d.damage.count," removed ",car.torn.keys())
		car.sync_damage(null)
	quit()
