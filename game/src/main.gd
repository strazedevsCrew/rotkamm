extends Node3D
const Wheel=preload("res://src/wheel.gd")
const Course=preload("res://src/course.gd")
const Spec=preload("res://src/spec.gd")
const Debris=preload("res://src/debris.gd")
const Race=preload("res://src/race.gd")
const Vehicle=preload("res://src/vehicle.gd")
const Eifel=preload("res://src/eifel.gd")
const AlpineValley=preload("res://src/world.gd")
const Weather=preload("res://src/weather.gd")
const ChaseCam=preload("res://src/chase.gd")
const Instruments=preload("res://src/ui.gd")
const Sound=preload("res://src/audio.gd")
const SkidSystem=preload("res://src/skids.gd")
const LAP_OPTIONS=[1,3,5]
const CONFIG="user://rotkamm.cfg"
var track_choice:=0
var course
var world
var weather
var race
var cars:Array=[]
var camera
var sfx
var hud
var model_choice:=0
var damage_page:=0
var debris
var skids
var beauty_fill
var mode:=0
var net=preload("res://src/session.gd").new()
var box_start:=true
var skill:=1
var lap_count:=3
var manual_gears:=false
var wheel_hands:=true
var auto_update:=true
var paint_choice:=0
var fullscreen:=false
# Pictures per second: now, over the last drive, and whether they are shown.
var rate:=0.
var drive_rate:=0.
var show_rate:=false
const HEIGHTS=[720,810,900,1080,1260,1440,1620,1800,2160]
var resolution:=0
var record:=999999.
var record_broken:=false
var options:=ConfigFile.new()
var screen:="race"
var parent_screen:="race"
var interrupted:="drive"
var paused:=false
var last_camera:=0
var saved_paint:=-1
var timer:=0.
var toast:=""
var toast_time:=0.
var fade:=1.
var countdown:=3.
var before_count:=4
var result_time:=0.
var clock_tick:=0.
var testing:=false
var started:=false
var scratch_delta:=0.
var rig=Wheel.new()
var gamepad_id:=-1
var rig_reminder:=false
var pad_idle:=0.
var manual_rear:=false
var menu_drag:=false
var prev_mouse:=Vector2.ZERO
var finish_wait:=0.
var changing_state:=false
var render_fps:=0.
var inspection:=false
var saved_rear:=false
var updater=preload("res://src/update.gd").new()

func _ready():
	Engine.max_fps=144
	get_tree().auto_accept_quit=false
	get_window().min_size=Vector2i(848,477)
	if !testing:
		options.load(CONFIG)
		track_choice=clampi(int(v("strecke",1)),0,1)
	course=Course.new(track_choice)
	race=Race.new(course)
	sfx=Sound.new()
	add_child(sfx)
	sfx.setup()
	weather=Weather.new()
	add_child(weather)
	weather.init()
	weather.place_fog(course)
	camera=ChaseCam.new()
	add_child(camera)
	beauty_fill=DirectionalLight3D.new()
	beauty_fill.name="Lacklicht"
	beauty_fill.sky_mode=DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	beauty_fill.light_cull_mask=2
	beauty_fill.light_color=Color("f6f7ff")
	beauty_fill.light_energy=.72
	beauty_fill.light_volumetric_fog_energy=.0
	beauty_fill.light_specular=.42
	add_child(beauty_fill)
	load_options()
	world=Eifel.new() if course.ring else AlpineValley.new()
	add_child(world)
	world.init(course,weather)
	debris=Debris.new()
	add_child(debris)
	debris.init(course)
	for i in 6:
		var obj=Vehicle.new()
		obj.name="Rennwagen_%02d"%(6 if i==0 else i)
		add_child(obj)
		obj.debris=debris
		obj.build(i)
		cars.append(obj)
	camera.interior=cars[0].cockpit
	skids=SkidSystem.new()
	add_child(skids)
	var drops=CanvasLayer.new()
	drops.layer=2
	add_child(drops)
	weather.attach_lens(drops)
	var overlay=CanvasLayer.new()
	overlay.layer=4
	add_child(overlay)
	add_child(updater)
	if !testing and !OS.has_feature("editor"):updater.tidy()
	hud=Instruments.new()
	overlay.add_child(hud)
	hud.begin(self)
	rig.setup(options,testing)
	joy_changed(0,true)
	Input.joy_connection_changed.connect(joy_changed)
	reset_menu()
	if !testing:set_fullscreen(fullscreen)
	get_window().size_changed.connect(weather.scale_view)
	weather.retrace()
	started=true
	if !testing and !OS.has_feature("editor"):
		updater.automatic=auto_update
		updater.check()
	print("ROTKAMM | ",RenderingServer.get_video_adapter_name()," | ",RenderingServer.get_current_rendering_method())

func wheel_device(id:int)->bool:
	var n=Input.get_joy_name(id).to_lower()
	var guid=Input.get_joy_guid(id).to_lower()
	return n.contains("wheel") or n.contains("moza") or n.contains("lenkrad") or guid.substr(8,4)=="6e34"

func joy_changed(_device:int,_connected:bool):
	gamepad_id=-1
	for id in Input.get_connected_joypads():
		if Input.is_joy_known(id) and !wheel_device(id):
			gamepad_id=id
			break

func v(key:String,default_value):
	return options.get_value("spiel",key,default_value)

func load_options():
	if started and !testing:options.load(CONFIG)
	mode=clampi(int(v("modus",0)),0,1)
	box_start=bool(v("boxenstart",true))
	net.nickname=net.Room.clean_name(str(v("fahrername","Pilot")))
	if net.nickname=="":net.nickname="Pilot"
	skill=clampi(int(v("gegner",1)),0,2)
	paint_choice=clampi(int(v("lack",0)),0,Race.PAINT.size()-1)
	# Older profiles stored the three independent systems as a single switch.
	var old_aids=bool(v("fahrhilfe",true))
	for key in Race.AIDS:race.set_aid(key,bool(v(key,old_aids)))
	model_choice=clampi(int(v("modell",0 if testing else 3)),0,Spec.NAMES.size()-1)
	race.model=model_choice
	race.brake_help=bool(v("kurvenbremse",false))
	manual_gears=bool(v("manuell",false))
	if race.player:race.player.manual=manual_gears
	load_times()
	weather.fog_level=clampi(int(v("nebelstufe",1)),0,Weather.FOG.size()-1)
	camera.movement=clampi(int(v("kopfbewegung",2)),0,ChaseCam.MOTION.size()-1)
	wheel_hands=bool(v("haende",true))
	auto_update=bool(v("updates",true))
	weather.quality=clampi(int(v("qualitaet",1)),0,2)
	for key in ["gi","ssr","shadows","clouds","bloom"]:
		weather.set(key,bool(v(key,true)))
	# Cards that can trace rays start with them, slower settings with fewer.
	weather.rays=clampi(int(v("strahlen",0 if testing or !weather.rays_possible() else [0,2,3][weather.quality])),0,3)
	resolution=maxi(0,int(v("aufloesung",0)))
	if !resolution in resolutions():resolution=0
	weather.render_height=resolution
	weather.steady=int(v("bildrate",60))
	if !weather.steady in Weather.RATES:weather.steady=60
	# Start where the last drive ended, so nothing has to be changed on the road.
	weather.share=clampf(float(v("bildanteil",1.)),.3,1.) if weather.steady else 1.
	show_rate=bool(v("bildrate_zeigen",false))
	weather.configure()
	weather.set_instant(clampi(int(v("wetter",0)),0,2))
	camera.preset=clampi(int(v("kamera",0)),0,ChaseCam.MODES.size()-1)
	race.mechanical=bool(v("schadensfolgen",true))
	fullscreen=bool(v("vollbild",!OS.has_feature("editor") and !testing))
	sfx.amount=clampf(float(v("lautstaerke",.7)),0.,1.)
	sfx.muted=bool(v("stumm",false)) or testing

func load_times():
	lap_count=int(v("runden_ring" if course.ring else "runden",1 if course.ring else 3))
	if !LAP_OPTIONS.has(lap_count):lap_count=1 if course.ring else 3
	record=float(v("bestzeit_ring" if course.ring else "bestzeit",999999.))
	if !is_finite(record) or record<29.:record=999999.

func swap_track():
	if changing_state or screen!="race":return
	save_options()
	changing_state=true
	hud.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	change_course(1-track_choice)
	parked()
	changing_state=false
	fade=.64
	save_options()

func change_course(next_track:int):
	track_choice=next_track
	world.free()
	course=Course.new(track_choice)
	var next=Race.new(course)
	next.aids=race.aids
	next.brake_help=race.brake_help
	next.mechanical=race.mechanical
	next.model=model_choice
	race=next
	load_times()
	debris.clear()
	debris.course=course
	weather.place_fog(course)
	world=Eifel.new() if course.ring else AlpineValley.new()
	add_child(world)
	world.init(course,weather)
	weather.retrace()
	hud.map_prepare()
	hud.hover=""

func save_options():
	if testing or !started or !net.saved.is_empty():return
	var data={"manuell":manual_gears,"nebelstufe":weather.fog_level,"kopfbewegung":camera.movement,"haende":wheel_hands,"updates":auto_update,"modell":model_choice,"kurvenbremse":race.brake_help,"modus":mode,"gegner":skill,"lack":paint_choice,
		"strecke":track_choice,"qualitaet":weather.quality,"kamera":camera.preset,
		"wetter":weather.weather,"lautstaerke":sfx.amount,"stumm":sfx.muted,
		"vollbild":fullscreen,"aufloesung":resolution,"bildrate":weather.steady,"bildrate_zeigen":show_rate,"bildanteil":weather.share,"schadensfolgen":race.mechanical}
	data["boxenstart"]=box_start
	data["fahrername"]=net.nickname
	data["bestzeit_ring" if course.ring else "bestzeit"]=record
	data["runden_ring" if course.ring else "runden"]=lap_count
	for k in data:options.set_value("spiel",k,data[k])
	for k in Race.AIDS:options.set_value("spiel",k,race.aid_enabled(k))
	for key in ["gi","ssr","shadows","clouds","bloom"]:
		options.set_value("spiel",key,weather.get(key))
	options.set_value("spiel","strahlen",weather.rays)
	rig.persist()
	var result=options.save(CONFIG)
	if result!=OK:push_warning("Die Einstellungen konnten nicht gespeichert werden.")

func set_fullscreen(value:bool):
	fullscreen=value
	if testing:return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
	if !value:fit_window()

func display_size()->Vector2i:
	var area=DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	return area if area.y>=480 else Vector2i(1920,1080)

func picture_size(height:int)->Vector2i:
	# Same proportions as the monitor, so nothing is stretched or cut off.
	var area=display_size()
	return area if height==area.y else Vector2i(roundi(height*float(area.x)/area.y*.5)*2,height)

func resolutions()->Array:
	# 0 is automatic. The list ends with the monitor's own resolution.
	var native=display_size().y
	var list=[0]
	for height in HEIGHTS:
		if height<native:list.append(height)
	list.append(native)
	# Above the size of the screen every pixel is the mean of several samples.
	list.append(int(native*1.5))
	return list

func resolution_name()->String:
	if resolution==0:return "Automatisch"
	var area=picture_size(resolution)
	return "%d × %d"%[area.x,area.y]

func rendered_size()->Vector2i:
	return Vector2i((Vector2(get_window().size)*get_viewport().scaling_3d_scale).round())

func fit_window():
	# A window takes the chosen size as far as the desktop leaves room for it.
	if testing or fullscreen:return
	var id=DisplayServer.window_get_current_screen()
	var free=DisplayServer.screen_get_usable_rect(id)
	var border=DisplayServer.window_get_size_with_decorations()-DisplayServer.window_get_size()
	var room=Vector2(free.size-border)
	var want=Vector2(picture_size(resolution)) if resolution>0 else Vector2(1440,810)
	want*=minf(1.,minf(room.x/want.x,room.y/want.y))
	DisplayServer.window_set_size(Vector2i(want))
	DisplayServer.window_set_position(free.position+(free.size-Vector2i(want)-border)/2+Vector2i(border.x/2,maxi(0,border.y-border.x/2)))

func set_resolution(height:int):
	resolution=height if height in resolutions() else 0
	weather.render_height=resolution
	weather.share=1.
	fit_window()
	weather.scale_view()

func set_screen(next:String):
	if screen=="drive" and next!="drive":rig.quiet()
	screen=next
	hud.select_default()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	Input.mouse_mode=Input.MOUSE_MODE_HIDDEN if next in ["countdown","drive"] else Input.MOUSE_MODE_VISIBLE
	menu_drag=false

func parked():
	world.paddock.clear()
	debris.clear()
	cars[0].set_model(model_choice)
	beauty_fill.visible=true
	cars[0].visible=true
	cars[0].still()
	cars[0].paint_car(Race.swatch(model_choice,paint_choice))
	for i in range(1,cars.size()):cars[i].visible=false
	camera.menu_orbit=0.
	camera.menu(course,cars[0],0.)
	skids.clear()

func reset_menu():
	paused=false
	inspection=false
	cars[0].sync_damage(null)
	world.set_lights(0)
	set_screen("race")
	parent_screen="race"
	toast_time=0.
	parked()

func set_paint(index:int):
	paint_choice=posmod(index,Race.PAINT.size())
	cars[0].paint_car(Race.swatch(model_choice,paint_choice))
	sfx.cue("select",.31)
	save_options()

func preview_seat(reset:=false):
	race.reset(paint_choice,skill,lap_count,true,race.aids)
	race.player.rpm=1170.
	race.player.gear=1
	cars[0].sync_damage(null)
	cars[0].set_interior(true,self,.0)
	camera.seat_view(.0,reset)

func select_model(index:int):
	if screen not in ["race","cabin"]:return
	model_choice=posmod(index,Spec.NAMES.size())
	race.model=model_choice
	cars[0].set_model(model_choice)
	cars[0].still()
	cars[0].paint_car(Race.swatch(model_choice,paint_choice))
	if screen=="cabin":preview_seat()
	save_options()

func announce(t:String,seconds:float=1.6):
	toast=t
	toast_time=seconds

func start_grid(bays:bool=box_start):
	world.paddock.clear()
	beauty_fill.visible=false
	inspection=false
	paused=false
	manual_rear=false
	toast_time=0.
	record_broken=false
	countdown=3.12
	before_count=4
	debris.clear()
	race.model=model_choice
	race.reset(paint_choice,skill,lap_count,mode==1,race.aids)
	if net.room.active():
		race.difficulty=net.room.level
		race.party(net.room.roster,net.room.me)
	else:race.begin_pits(bays)
	race.player.manual=manual_gears
	set_screen("countdown")
	clock_tick=0.
	for i in cars.size():
		var car=cars[i]
		car.visible=i<race.drivers.size()
		if car.visible:
			var d=race.drivers[i]
			d.brake=1.
			d.launch=1280.
			car.paint_car(d.paint)
			car.follow(d,course,weather.rain,.0,0.)
	camera.previous=-1
	world.paddock.update(cars,race.drivers,screen=="countdown" or (paused and interrupted=="countdown"))
	cars[0].set_interior(camera.preset==ChaseCam.COCKPIT,self,.0)
	camera.chase(course,race.player,0.,false)
	world.set_lights(0)
	skids.clear()
	fade=.64
	save_options()

func sim_active()->bool:
	return screen in ["drive","countdown"]

func do_pause():
	if !sim_active():return
	interrupted=screen
	paused=true
	for car in cars:
		for particle in car.rear_spray+car.smoke+[car.steam,car.sparks]:particle.emitting=false
	set_screen("pause")

func inspect_car():
	if screen!="pause" or race.player.pit.working():return
	inspection=true
	saved_rear=camera.rear_view
	beauty_fill.visible=true
	cars[0].still()
	for i in range(1,cars.size()):cars[i].visible=false
	debris.visible=false
	var damage=race.player.damage
	damage_page=0
	var last=damage.last_point
	if damage.peak>.001:
		camera.menu_orbit=atan2(-last.x,-last.z)-.667
		if absf(last.z)>1.34 and absf(last.x)>.425:
			camera.menu_orbit=atan2(-last.x*1.67,-last.z)-.667
		for i in damage.REGIONS.size():
			if damage.worst in damage.REGIONS[i]:damage_page=i
	else:camera.menu_orbit=.118
	camera.menu(course,cars[0],.0)
	set_screen("inspect")

func close_inspection():
	debris.visible=true
	inspection=false
	beauty_fill.visible=false
	var p=race.player
	for i in race.drivers.size():
		var d=race.drivers[i]
		if d.retired or (net.live() and d.finished) or d.stale(race.race_time-.3):
			cars[i].visible=false
			continue
		cars[i].follow(d,course,weather.rain,absf(race.dist(p,d)),timer)
	world.paddock.update(cars,race.drivers,screen=="countdown" or (paused and interrupted=="countdown"))
	cars[0].set_interior(camera.preset==ChaseCam.COCKPIT and !saved_rear and !p.pit.working(),self,.0)
	camera.previous=-1
	camera.chase(course,p,.0,saved_rear)
	set_screen("pause")

func back():
	match screen:
		"online":net.back(self)
		"holding":net.leave(self)
		"race":set_screen("quit")
		"cabin":reset_menu()
		"inspect":close_inspection()
		"wheel","bindings":
			if rig.step>=0 or rig.listening!="":
				rig.cancel()
				hud.select_default()
			elif screen=="bindings":
				rig.cancel()
				set_screen("wheel")
			else:
				rig.cancel()
				set_screen(parent_screen)
			save_options()
		"graphics","help":set_screen(parent_screen)
		"pause":
			paused=false
			set_screen(interrupted)
		"quit":set_screen("race")
		"finish":
			if net.live():
				if net.room.owner:net.action(self,"room_again")
				else:net.leave(self)
			else:reset_menu()
		"drive","countdown":do_pause()

func wheel_action(key:String,inc:int):
	if key=="wheel":
		if sim_active():do_pause()
		if screen in ["race","pause","graphics","help"]:
			if screen in ["race","pause"]:parent_screen=screen
			rig.cancel()
			set_screen("wheel")
		return
	if key=="reverse":
		if screen!="drive" or !rig.ready:return
		var p=race.player
		if p.pit.in_lane():return
		if p.speed>1. or rig.throttle>.055:
			announce("Erst anhalten und Gas loslassen")
			return
		p.reverse=!p.reverse
		p.reverse_t=.0
		announce("Rückwärtsgang" if p.reverse else "Vorwärtsgang",1.17)
		return
	if !screen in ["wheel","bindings"]:return
	if rig.step>=0 and key!="rig_calibrate":return
	rig.note=""
	match key:
		"rig_toggle":
			rig.enabled=!rig.enabled
			if !rig.enabled:
				rig.suspend()
				rig.gain=0
			else:rig.scan=true
		"rig_calibrate":
			if rig.step<0:rig.begin()
			else:rig.capture()
			hud.selected="rig_calibrate"
		"rig_scan":
			rig.scan=true
			rig.note="Suche nach Lenkrädern …"
		"rig_lock":rig.turn_index=posmod(rig.turn_index+inc,Wheel.TURNS.size())
		"rig_center":rig.center_zone=clampi(rig.center_zone+inc,0,10)
		"rig_pedal":rig.pedal_zone=clampi(rig.pedal_zone+inc,0,12)
		"rig_ff":
			if !rig.connected or !rig.calibrated:rig.note="Zuerst ein Lenkrad kalibrieren."
			elif !rig.feedback_status:rig.note="Der Treiber meldet kein Force Feedback."
			else:
				rig.gain=clampi(rig.gain+inc,0,Wheel.GAINS.size()-1)
				rig.invalid_force=false
		"rig_direction":rig.invert=!rig.invert
		"rig_bindings":set_screen("bindings")
		_:
			if key.begins_with("rig_key_"):
				var id=key.trim_prefix("rig_key_")
				if !(id in Wheel.ACTIONS):return
				if inc<0:rig.bind(id,-1)
				elif !rig.connected:rig.note="Lenkrad verbinden, dann eine Taste wählen."
				else:
					rig.listening=id
					hud.selected=key
	rig.persist()
	save_options()

func wheel_buttons():
	if rig.lost and sim_active():
		do_pause()
		rig_reminder=true
	# Consume the disconnect once even if disabled polling produces no further samples.
	rig.lost=false
	if rig.ready or !rig.enabled:rig_reminder=false
	if screen=="bindings" and rig.note=="Zuordnung gespeichert.":
		save_options()
		rig.note="Taste zugeordnet."
	if screen=="wheel" and rig.note=="Suche nach Lenkrädern …":rig.note="" if rig.connected else "Warte auf ein USB-Lenkrad im PC-Modus."
	for item in rig.actions:
		if item=="start" and screen=="race":action("start")
		elif item=="pause" and screen in ["drive","countdown","pause"]:back()
		elif sim_active() and item in ["recover","repair","camera","cockpit","weather","reverse","shift_up","shift_down","pit"]:action(item)
	rig.actions.clear()

func action(key:String,inc:int=1):
	if changing_state:return
	if key=="lc_credit" and screen=="help":
		if !testing:OS.shell_open("https://librecorsa.org")
		return
	if key=="cabin" and screen in ["race","cabin"]:
		if screen=="cabin":reset_menu()
		else:
			set_screen("cabin")
			preview_seat(true)
		sfx.cue("select",.31)
		return
	if key=="seat_center" and screen=="cabin":
		camera.seat_view(.0,true)
		return
	if key=="seat_start" and screen=="cabin":
		if camera.preset!=ChaseCam.COCKPIT:last_camera=camera.preset
		camera.preset=ChaseCam.COCKPIT
		start_grid()
		return
	if key=="update" and screen=="race":
		if updater.press():install_update()
		return
	if key=="online" and screen=="race":
		net.show(self)
		return
	if key.begins_with("room_"):
		net.action(self,key)
		return
	if screen=="online" and !key in ["back","fullscreen"]:return
	if net.room.active() and key in ["start","restart","home","weather","track","settings","wheel","inspect","help","quit"]:return
	if key=="pit":
		if screen=="drive":
			var b=race.player.pit
			if b.in_lane():announce("Boxenassistent aktiv")
			elif b.too_late(race.player,course.length_m) and race.player.lap_start>=.0 and race.player.laps+1>=lap_count:announce("Letzte Boxeneinfahrt passiert")
			elif b.forced(race.player,lap_count):announce("Reifenwechsel am Rundenende")
			else:announce("Boxenstopp vorgemerkt" if b.toggle() else "Boxenstopp abgewählt")
		elif screen=="race":
			box_start=!box_start
			save_options()
		return
	if key in ["recover","repair","shift_up","shift_down"] and screen in ["drive","countdown","pause"] and race.player.pit.in_lane():
		if screen=="drive" and !race.player.pit.working():announce("Nach der Boxenausfahrt verfügbar",1.24)
		return
	if key in ["shift_up","shift_down"]:
		if screen=="drive" and race.dynamics.request_shift(race.player,1 if key=="shift_up" else -1)<0:
			announce("Drehzahl zu hoch zum Herunterschalten",1.14)
		return
	if key.begins_with("page") and screen=="graphics":
		hud.page=int(key.substr(5)) if key!="page" else posmod(hud.page+inc,hud.PAGES.size())
		hud.selected=hud.available()[0]
		sfx.cue("select",.25)
		return
	if screen=="cabin" and key in ["wheel","help","settings"]:return
	if key in ["reverse","wheel"] or key.begins_with("rig_"):
		wheel_action(key,inc)
		sfx.cue("select",.25)
		return
	var adjust=key in Race.AIDS or key in ["fog","motion","hands","updates","model","manual","brake_help","parts","mechanical","mode","laps","skill","weather","volume","quality","rays","paint","shadows","gi","ssr","bloom","clouds","volume_toggle","fullscreen","resolution","steady","show_rate"]
	match key:
		"start","restart":start_grid()
		"track":swap_track()
		"inspect":inspect_car()
		"model":select_model(model_choice+inc)
		"brake_help":race.brake_help=!race.brake_help
		"manual":
			manual_gears=!manual_gears
			if race.player:
				race.player.manual=manual_gears
				race.player.hold_gear=.0
		"parts":
			damage_page=posmod(damage_page+inc,8)
			camera.menu_orbit=[.16,-1.47,.894,-2.244,1.708,-3.251,-.679,2.44][damage_page]
		"rotate":camera.menu_orbit-=inc*.3927
		"mechanical":race.mechanical=!race.mechanical
		"repair":
			if screen=="inspect":close_inspection()
			if screen=="pause" and interrupted=="drive":back()
			if screen=="drive" and race.player.damage.repair_left<=0.:
				if race.repair():
					camera.previous=-1
					skids.previous.clear()
					toast_time=0.
				else:announce("Wagen unbeschädigt",1.24)
		"paint":set_paint(paint_choice+inc)
		"mode":mode=posmod(mode+inc,2)
		"weather":
			weather.weather=posmod(weather.weather+inc,3)
			if sim_active():announce("Wetter   /   "+hud.WEATHERS[weather.weather])
		"fog":
			weather.fog_level=posmod(weather.fog_level+inc,Weather.FOG.size())
			weather.configure_fog()
			if sim_active():announce("Nebel   /   "+Weather.FOG[weather.fog_level])
		"hands":wheel_hands=!wheel_hands
		"updates":
			auto_update=!auto_update
			if !testing and !OS.has_feature("editor"):updater.automatic=auto_update
		"motion":
			camera.movement=posmod(camera.movement+inc,ChaseCam.MOTION.size())
			camera.head.reset()
		"skill":
			if mode==0:skill=posmod(skill+inc,3)
		"laps":lap_count=LAP_OPTIONS[posmod(LAP_OPTIONS.find(lap_count)+inc,3)]
		"settings","help":
			if sim_active():do_pause()
			if screen in ["race","pause"]:
				parent_screen=screen
				set_screen("graphics" if key=="settings" else "help")
		"quality":
			weather.quality=posmod(weather.quality+inc,3)
			weather.configure()
		"steady":weather.set_steady(Weather.RATES[posmod(Weather.RATES.find(weather.steady)+inc,Weather.RATES.size())])
		"show_rate":show_rate=!show_rate
		"rays":
			if weather.rays_possible():
				weather.rays=posmod(weather.rays+inc,weather.RAYS.size())
				weather.configure()
		"gi","ssr","shadows","clouds","bloom":
			weather.set(key,!weather.get(key))
			weather.configure()
		"abs","tc","esc":
			race.set_aid(key,!race.aid_enabled(key))
		"volume":
			sfx.muted=false
			sfx.amount=clampf(snappedf(sfx.amount+.1*inc,.1),0.,1.)
		"volume_toggle":
			if sfx.amount<=0.:
				sfx.amount=.5
				sfx.muted=false
			else:sfx.muted=!sfx.muted
			if sim_active():announce("Ton aus" if sfx.muted else "Ton an")
		"fullscreen":set_fullscreen(!fullscreen)
		"resolution":
			var list=resolutions()
			set_resolution(list[posmod(list.find(resolution)+inc,list.size())])
		"back","resume","cancel":back()
		"pause":do_pause()
		"home":reset_menu()
		"quit":set_screen("quit")
		"exit":
			exit_game()
			return
		"recover":
			if screen=="drive":
				race.recover()
				camera.previous=-1
				skids.previous.clear()
		"camera","cockpit":
			if sim_active():
				if key=="cockpit":
					if camera.preset==ChaseCam.COCKPIT:camera.preset=last_camera
					else:
						last_camera=camera.preset
						camera.preset=ChaseCam.COCKPIT
				else:
					if camera.preset!=ChaseCam.COCKPIT:last_camera=camera.preset
					camera.preset=posmod(camera.preset+1,ChaseCam.MODES.size())
				if race.player.damage.repair_left<=0.:
					announce(camera.MODES[camera.preset],1.3)
			elif screen=="race" and key=="camera":set_paint(paint_choice+1)
			elif screen=="race" and key=="cockpit":
				camera.preset=ChaseCam.COCKPIT if camera.preset!=ChaseCam.COCKPIT else 0
	sfx.cue("select" if adjust else "accept",.255 if adjust else .412)
	save_options()

func turn_selected(dir:int):
	if screen=="inspect":
		action("rotate",dir)
	elif screen in ["wheel","bindings"] and (hud.selected.begins_with("rig_key_") or hud.selected in ["rig_lock","rig_center","rig_pedal","rig_ff","rig_direction","rig_toggle"]):
		hud.use_selected(dir)
	elif hud.selected in Race.AIDS or hud.selected in ["track","fog","motion","hands","updates","model","manual","brake_help","mode","weather","skill","laps","paint","quality","rays","volume","gi","ssr","bloom","shadows","clouds","fullscreen","resolution","mechanical","steady","show_rate"]:
		hud.use_selected(dir)
	else:hud.navigate(dir)

func _input(e):
	if !started or changing_state:return
	if e is InputEventMouseMotion:
		if menu_drag and screen=="cabin":
			var pan=camera.seat_pan-e.relative*camera.fov*.016/maxf(260.,get_viewport().get_visible_rect().size.y)
			camera.seat_pan=pan.clamp(Vector2(-.61,-.37),Vector2(.86,.61))
		elif menu_drag and screen=="inspect":camera.menu_orbit-=e.relative.x*.006
		elif menu_drag and screen=="race":
			camera.menu_orbit=clampf(camera.menu_orbit-e.relative.x*.006,-1.47,2.214)
		elif !sim_active():
			hud.pad=false
			hud.pointer(e.position,false)
		elif e.relative.length()>2.:
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			pad_idle=1.54
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT and !e.pressed:menu_drag=false
		if e.pressed:
			hud.pad=false
			if screen=="cabin" and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				camera.seat_fov=clampf(camera.seat_fov+(-4. if e.button_index==MOUSE_BUTTON_WHEEL_UP else 4.),19.,65.)
				return
			hud.pointer(e.position,true,e.button_index)
			if screen=="cabin" and e.button_index==MOUSE_BUTTON_LEFT and hud.hover=="":menu_drag=true
			if e.button_index==MOUSE_BUTTON_LEFT and hud.hover=="" and screen in ["race","inspect"] and hud.mouse_at.x>566.:
				menu_drag=true
	elif e is InputEventKey and e.pressed and !e.echo:
		hud.pad=false
		var code=e.keycode
		if screen=="online" and net.edit(self,e):return
		if code==KEY_I and screen in ["race","cabin"]:action("cabin")
		elif code in [KEY_0,KEY_KP_0] and screen=="cabin":action("seat_center")
		elif code==KEY_F4 and screen=="race":action("online")
		elif code==KEY_U and screen=="race":action("update")
		elif code==KEY_B and screen in ["race","drive"]:action("pit")
		elif code==KEY_F11:action("fullscreen")
		elif code==KEY_M:action("volume_toggle")
		elif code==KEY_ESCAPE:back()
		elif code==KEY_P and screen in ["drive","countdown","pause"]:back()
		elif code==KEY_F3:
			if screen in ["wheel","bindings"]:back()
			else:action("wheel")
		elif code==KEY_DELETE and screen=="bindings" and hud.selected.begins_with("rig_key_"):action(hud.selected,-1)
		elif code==KEY_G and screen=="drive" and rig.ready:action("reverse")
		elif code==KEY_F1:
			if screen=="help":back()
			else:action("help")
		elif code==KEY_F2:
			if screen=="graphics":back()
			else:action("settings")
		elif code==KEY_K and screen=="race":action("track")
		elif code==KEY_TAB and screen in ["race","cabin"]:action("model",-1 if e.shift_pressed else 1)
		elif code==KEY_TAB and screen=="graphics":action("page",-1 if e.shift_pressed else 1)
		elif code==KEY_TAB and screen=="inspect":action("parts",-1 if e.shift_pressed else 1)
		elif code==KEY_C:action("camera")
		elif code==KEY_V and screen in ["drive","countdown","race"]:action("cockpit")
		elif code==KEY_F and screen in ["drive","pause","inspect"] and (sim_active() or interrupted=="drive" and race.player.damage.peak>.0):action("repair")
		elif code==KEY_T and screen in ["drive","race","pause","countdown"]:action("weather")
		elif sim_active():
			if code==KEY_R:action("recover")
			elif code==KEY_E:action("shift_up")
			elif code==KEY_X:action("shift_down")
		else:
			if code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
				if screen=="race" and hud.selected in ["model","mode","weather","laps","skill","paint"]:action("start")
				else:hud.use_selected()
			elif code in [KEY_UP,KEY_W]:hud.navigate(-1)
			elif code in [KEY_DOWN,KEY_S]:hud.navigate(1)
			elif code in [KEY_LEFT,KEY_A]:turn_selected(-1)
			elif code in [KEY_RIGHT,KEY_D]:turn_selected(1)
	elif e is InputEventJoypadButton and e.pressed:
		if wheel_device(e.device) or ((rig.connected or !rig.enabled) and !Input.is_joy_known(e.device)):return
		gamepad_id=e.device
		hud.pad=true
		var b=e.button_index
		if b==JOY_BUTTON_START:
			if screen=="race":action("start")
			else:back()
		elif sim_active():
			if b==JOY_BUTTON_BACK:action("pit")
			elif b==JOY_BUTTON_Y:action("camera")
			elif b==JOY_BUTTON_X:action("recover")
			elif b==JOY_BUTTON_RIGHT_SHOULDER:action("weather")
			elif b==JOY_BUTTON_DPAD_UP:action("cockpit")
			elif b==JOY_BUTTON_DPAD_DOWN:action("repair")
			elif b==JOY_BUTTON_DPAD_RIGHT:action("shift_up")
			elif b==JOY_BUTTON_DPAD_LEFT:action("shift_down")
		else:
			if b==JOY_BUTTON_B:back()
			elif b==JOY_BUTTON_A:hud.use_selected()
			elif b==JOY_BUTTON_DPAD_UP:hud.navigate(-1)
			elif b==JOY_BUTTON_DPAD_DOWN:hud.navigate(1)
			elif b==JOY_BUTTON_DPAD_LEFT:turn_selected(-1)
			elif b==JOY_BUTTON_DPAD_RIGHT:turn_selected(1)
			elif b==JOY_BUTTON_RIGHT_SHOULDER and screen=="race":action("paint")
			elif b==JOY_BUTTON_LEFT_SHOULDER and screen=="race":action("paint",-1)
			elif b==JOY_BUTTON_BACK and screen=="race":action("track")
			elif b==JOY_BUTTON_LEFT_STICK and screen=="race":action("cockpit")
			elif b==JOY_BUTTON_RIGHT_STICK and screen in ["race","cabin"]:action("model")
			elif b==JOY_BUTTON_RIGHT_SHOULDER and screen=="inspect":action("parts")
			elif b==JOY_BUTTON_LEFT_SHOULDER and screen=="inspect":action("parts",-1)
			elif b==JOY_BUTTON_RIGHT_SHOULDER and screen=="graphics":action("page")
			elif b==JOY_BUTTON_LEFT_SHOULDER and screen=="graphics":action("page",-1)
			elif b==JOY_BUTTON_Y:action("settings")
			elif b==JOY_BUTTON_X:action("help")

func drive_controls()->Array:
	var throttle=1. if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) else 0.
	var brake=1. if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) else 0.
	var axis=0.
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):axis-=1.
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):axis+=1.
	var hand=Input.is_key_pressed(KEY_SPACE)
	var rear=Input.is_physical_key_pressed(KEY_Q)
	if gamepad_id>=0:
		var turn=Input.get_joy_axis(gamepad_id,JOY_AXIS_LEFT_X)
		if absf(turn)>.124 and is_zero_approx(axis):
			axis=signf(turn)*pow(clampf((absf(turn)-.124)/.876,0.,1.),1.19)
		throttle=maxf(throttle,Input.get_joy_axis(gamepad_id,JOY_AXIS_TRIGGER_RIGHT))
		brake=maxf(brake,Input.get_joy_axis(gamepad_id,JOY_AXIS_TRIGGER_LEFT))
		hand=hand or Input.is_joy_button_pressed(gamepad_id,JOY_BUTTON_A)
		rear=rear or Input.is_joy_button_pressed(gamepad_id,JOY_BUTTON_LEFT_SHOULDER)
	return rig.control(race.player,[throttle,brake,axis,hand,rear])

func _notification(what):
	if started and !testing:
		if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
			rig.focused=false
			rig.suspend()
			if sim_active():do_pause()
		elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
			rig.focused=true
			rig.scan=true
	if what==NOTIFICATION_WM_CLOSE_REQUEST and started:exit_game()

func install_update():
	# The program file is exchanged here. Leave at once without loading anything.
	save_options()
	if !updater.swap():return
	net.room.shutdown()
	rig.suspend()
	started=false
	if testing:return
	OS.create_process(updater.folder.path_join(updater.PROGRAM),[])
	get_tree().quit()

func exit_game():
	if !started:return
	save_options()
	net.room.shutdown()
	rig.suspend()
	started=false
	# Drop render layers before removing their instances and spatial lights.
	for car in cars:
		car.visible=false
		for beam in car.headlamp_pair:beam.visible=false
		car.glow.visible=false
		if car.cockpit:car.cockpit.pad_light.visible=false
	debris.clear()
	weather.probe.visible=false
	world.probe.visible=false
	# Release secondary render passes while all their mesh owners still exist.
	for item in cars:
		item.sync_damage(null)
		if item.cockpit:item.cockpit.hide_display()
	sfx.stop_all()
	var stopped_at=Time.get_ticks_msec()
	await get_tree().process_frame
	if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
	await get_tree().create_timer(.184,true,false,true).timeout
	# A fixed-FPS run advances its timers faster than the mixer thread.
	# Allow the mixer to release queued samples before tearing down the tree.
	var pending=150-(Time.get_ticks_msec()-stopped_at)
	if pending>0:OS.delay_msec(pending)
	# A loaded update goes in now. Nothing may be read from the old package after this.
	if updater.phase==updater.READY:updater.swap()
	get_tree().quit()

func dispatch_events():
	for event in race.events:
		match event[0]:
			"wall","rival","contact":
				var receiver=race.drivers[event[3]]
				cars[receiver.num].impact(event[2],event[1],receiver)
				if receiver.num==0:
					sfx.cue("impact",minf(.869,event[1]*.845+.13),1. if event[0]=="wall" else 1.17)
					if event[5]>9.:sfx.cue("scrape",minf(.519,event[5]*.018),.853+.411*event[1])
					if event[4]>9.6:sfx.cue("shards",.486*event[1],1.247-.224*event[1])
					if receiver.damage.last_shock>4.5 and toast_time<.45:
						announce(receiver.damage.NAMES[receiver.damage.worst]+"   ·   "+str(roundi(100.*receiver.damage.peak))+" %",1.3)
			"tyres":
				announce("Vier frische Reifen   /   Freigabe",1.82)
				sfx.cue("go",.4,1.14)
			"service":
				announce("Wagen repariert",1.42)
				sfx.cue("go",.38,1.2)
			"shift":sfx.cue("shift",.272,1. if event[1] else 1.261)
			"lap":
				if event[1]<record and !net.live():
					record=event[1]
					record_broken=true
					save_options()
					announce("Neue Bestzeit    "+hud.time_value(record),3.)
				else:announce("Runde    "+hud.time_value(event[1]),2.62)
				sfx.cue("go",.24,.878)
			"finish":
				result_time=0.
				result_screen()
	race.events.clear()

func result_screen():
	paused=false
	set_screen("finish")
	world.set_lights(0)
	fade=.65
	parked()
	save_options()

func play_frame(delta:float,controls:Array):
	var p=race.player
	clock_tick+=delta
	debris.tick(delta,timer,weather.rain)
	if screen=="countdown" or (net.live() and paused and interrupted=="countdown"):
		countdown=net.room.left() if net.live() else countdown-delta
		var count=clampi(ceili(countdown),0,3)
		p.launch=lerpf(p.launch,(6130.+sin(timer*47.)*513.) if controls[0]>.2 else 1230.,1.-exp(-delta*7.))
		if count!=before_count:
			before_count=count
			world.set_lights((4-count)*2-1 if count>0 else 6)
			sfx.cue("tick" if count>0 else "go",.54)
		if countdown<=0.:
			if !paused:set_screen("drive")
			else:interrupted="drive"
			race.player.rpm=p.launch
	else:
		var step=delta
		if net.live():step=clampf(-net.room.left()-race.race_time,0.,minf(.093,delta*1.26))
		race.advance(step,controls[0],controls[1],controls[2],controls[3],clampf((weather.wet-.13)/.87,.0,1.))
		if race.race_time>1.91:world.set_lights(0)
		if !p.pit.in_lane():skids.record(p,course,weather.rain)
		else:skids.previous.clear()
		dispatch_events()
		if !sim_active() and !(net.live() and paused):return
	for i in race.drivers.size():
		var d=race.drivers[i]
		if d.retired or (net.live() and d.finished) or d.stale(race.race_time-.3):
			cars[i].visible=false
			continue
		cars[i].follow(d,course,weather.rain,absf(race.dist(p,d)),timer)
	cars[0].set_interior(camera.preset==ChaseCam.COCKPIT and !controls[4] and !p.pit.working(),self,delta)
	world.paddock.update(cars,race.drivers,screen=="countdown" or (paused and interrupted=="countdown"))
	camera.chase(course,p,delta,controls[4])

func _process(delta:float):
	if !started:return
	var dt=minf(.1,delta)
	net.tick(self)
	rig.poll(race.player,screen=="drive",dt)
	wheel_buttons()
	timer+=dt
	if delta>0.:rate=lerpf(rate if rate>0. else 1./delta,1./delta,minf(1.,delta*3.))
	if screen=="drive" and race.race_time>3.:drive_rate=rate if race.race_time<4. else lerpf(drive_rate,rate,minf(1.,delta*.05))
	weather.hold_rate(delta,sim_active() and !testing)
	fade=maxf(0.,fade-dt*2.7)
	toast_time=maxf(0.,toast_time-dt)
	if sim_active():
		pad_idle-=dt
		if pad_idle<0. and Input.mouse_mode!=Input.MOUSE_MODE_HIDDEN:Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
		play_frame(dt,drive_controls())
	elif net.live() and paused:
		play_frame(dt,[.0,1. if race.player.v>1. else .0,.0,false,false])
	elif screen=="cabin":
		cars[0].set_interior(true,self,dt)
		camera.seat_view(dt)
	elif screen=="holding":pass
	elif !paused or inspection:
		camera.menu(course,cars[0],dt)
		var beam=Vector3(camera.basis.z.x,.74,camera.basis.z.z)
		beauty_fill.look_at(-beam.normalized(),Vector3.UP)
		cars[0].set_lighting(.0,weather.rain,.0)
	net.send_car(self)
	var running=sim_active() or paused and !inspection or screen=="holding"
	var cover=course.shelter(race.player.s) if running else .0
	world.tick(dt if !paused or net.live() else 0.)
	world.grass.look(camera,race.player.s if running or paused else course.show_at,dt)
	weather.tick(dt,camera,race.player.speed if sim_active() else .0,cover,running)
	weather.track_reflections(cars[0].global_position,race.player.velocity if running else Vector2.ZERO)
	if cars[0].cockpit.active:weather.lens.visible=false
	sfx.mix_car(dt,race,cars,weather.rain,screen=="drive",screen=="countdown",paused,cover)
