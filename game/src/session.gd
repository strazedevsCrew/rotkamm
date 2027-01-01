extends RefCounted

const Room=preload("res://src/room.gd")
var room=Room.new()
var nickname:="Pilot"
var code:=""
var field:=""
var select_text:=false
var notice:=""
var prev:=-1
var saved:Dictionary={}
var staged:=-1
var warming:=0
var next_send:=.0
var confirm:=false
var loopback:=false
var local_port:=0
var message_time:=.0
var early_end:=-1.

func live()->bool:
	return room.phase==Room.LIVE

func on_track()->int:
	var count=0
	for seat in room.roster.keys():
		var entry=room.roster[seat]
		if seat!=room.me and !entry.bot and entry.live and !entry.done:count+=1
	return count

func show(g):
	prev=room.phase
	confirm=false
	notice=""
	field=""
	g.set_screen("online")
	if !g.testing and !OS.has_feature("editor"):g.updater.check()

func edit(g,e:InputEventKey)->bool:
	if room.phase!=Room.OFF:return false
	if e.ctrl_pressed and e.keycode==KEY_V:
		if field=="":field="room_code"
		input_string(DisplayServer.clipboard_get().strip_edges().left(84),true)
		return true
	if field=="":return false
	if e.keycode==KEY_ESCAPE:
		field=""
	elif e.keycode==KEY_TAB:
		start_field(g,"room_name" if field=="room_code" else "room_code")
	elif e.keycode in [KEY_ENTER,KEY_KP_ENTER]:
		var submit=field=="room_code"
		field=""
		if submit:action(g,"room_join")
		else:
			nickname=Room.clean_name(nickname)
			if nickname=="":nickname="Pilot"
			g.hud.selected="room_host"
			g.save_options()
	elif e.keycode in [KEY_BACKSPACE,KEY_DELETE]:
		if field=="room_name":nickname="" if select_text else nickname.left(-1)
		else:code="" if select_text else code.left(-1)
		select_text=false
	elif e.ctrl_pressed and e.keycode==KEY_A:select_text=true
	elif e.unicode>=32 and e.unicode<=0x10ffff and !e.ctrl_pressed and !e.alt_pressed:input_string(String.chr(e.unicode),false)
	return true

func input_string(s:String,pasted:bool):
	if field=="room_name":
		if select_text or pasted:nickname=""
		for ch in s:
			if ch in Room.NAMES and nickname.length()<14:nickname+=ch
	else:
		if select_text or pasted:code=""
		for ch in s.to_lower():
			if ch in (Room.LABEL+".") and code.length()<84:code+=ch
	select_text=false
	notice=""
	room.problem=""

func start_field(g,k:String):
	field=k
	g.hud.selected=k
	select_text=true

func actions(u=null)->Array:
	if confirm:return ["room_cancel","room_leave"]
	match room.phase:
		Room.OFF:
			var list=["room_host","room_name","room_code","room_paste","room_join","back"]
			if u and u.phase in [u.OFFER,u.LOAD,u.READY,u.FAILED]:list.insert(5,"room_update")
			return list
		Room.LOBBY:return ["room_start" if room.owner else "room_ready","room_copy","room_leave"]
	return ["room_leave"]

func tell(g,t:String):
	notice=t
	message_time=g.timer+3.

func action(g,key:String):
	if key!="room_code" and key!="room_name":field=""
	if key=="room_cancel":
		confirm=false
		g.hud.select_default()
		return
	if key=="room_update":
		if room.phase!=Room.OFF or g.screen!="online":return
		var u=g.updater
		if u.phase==u.LOAD:u.cancel()
		elif u.phase==u.READY:g.install_update()
		else:u.accept()
		return
	if key=="room_leave":
		leave(g)
		return
	if key=="room_again":
		if room.owner and g.screen=="finish":
			if on_track()>0 and g.timer>early_end:early_end=g.timer+4.5
			else:room.lobby_again()
		return
	if g.screen!="online":return
	if room.phase==Room.OFF:
		match key:
			"room_name","room_code":start_field(g,key)
			"room_paste":
				start_field(g,"room_code")
				input_string(DisplayServer.clipboard_get().strip_edges().left(84),true)
			"room_host","room_join":
				nickname=Room.clean_name(nickname)
				if nickname=="":nickname="Pilot"
				g.save_options()
				notice=""
				if key=="room_host":
					room.host_room(nickname,g.model_choice,g.paint_choice,[g.track_choice,g.lap_count,g.weather.weather],loopback and g.testing,g.skill)
				else:room.join_room(code,nickname,g.model_choice,g.paint_choice,local_port if loopback and g.testing else 0)
				g.hud.select_default()
	elif room.phase==Room.LOBBY:
		match key:
			"room_copy":
				DisplayServer.clipboard_set(room.invite)
				tell(g,"Raumcode kopiert.")
			"room_ready":room.ready_up()
			"room_start":
				if !room.prepare():tell(g,"Warte, bis alle Mitspieler bereit sind.")
	g.sfx.cue("select",.25)

func leave(g):
	room.shutdown()
	code=""
	restore(g)
	g.paused=false
	g.inspection=false
	g.debris.visible=true
	g.reset_menu()
	show(g)

func back(g):
	if field!="":
		field=""
		return
	if room.phase==Room.OFF:
		room.problem=""
		code=""
		g.reset_menu()
		return
	if room.phase==Room.LOBBY and room.owner and room.roster.size()>1:
		confirm=!confirm
		g.hud.select_default()
		return
	leave(g)

func restore(g):
	if saved.is_empty():return
	g.mode=saved.mode
	if g.track_choice!=saved.track:g.change_course(saved.track)
	g.weather.set_instant(saved.weather)
	g.lap_count=saved.laps
	g.race.mechanical=saved.mechanical
	g.race.model=g.model_choice
	g.race.reset(g.paint_choice,g.skill,g.lap_count,g.mode==1,g.race.aids)
	saved.clear()
	staged=-1

func stage(g):
	if saved.is_empty():
		saved={"track":g.track_choice,"mode":g.mode,"laps":g.lap_count,"weather":g.weather.weather,"mechanical":g.race.mechanical}
	early_end=-1.
	staged=room.heat
	if g.track_choice!=room.rules[0]:g.change_course(room.rules[0])
	g.mode=0
	g.lap_count=room.rules[1]
	g.weather.set_instant(room.rules[2])
	g.race.mechanical=true
	g.start_grid(true)
	g.set_screen("holding")
	warming=3
	next_send=.0

func tick(g):
	if room.phase==Room.OFF and prev==Room.OFF and staged<0:return
	room.tick()
	if room.phase==Room.OFF and (prev>Room.OFF or staged>=0):
		var why=room.problem
		leave(g)
		room.problem=why
		return
	if room.phase!=prev:
		if room.phase==Room.LOBBY:
			notice=""
			if staged>=0:
				restore(g)
				g.reset_menu()
				show(g)
		g.hud.select_default()
		prev=room.phase
	if room.phase==Room.STAGING:
		if staged!=room.heat:stage(g)
		elif warming>0:
			warming-=1
			if warming==0:room.loaded()
	if !live():return
	if g.screen=="holding":
		g.countdown=maxf(.01,room.left())
		g.set_screen("countdown")
	var running=maxf(.0,-room.left())
	var r=g.race
	var t=running if r.finished and !room.owner else r.race_time
	if !room.impacts.is_empty():
		var before=r.player.s
		var rev=r.player.contact_id
		for batch in room.impacts:r.traffic.apply(r.drivers,batch[1],batch[0],t)
		room.impacts.clear()
		if r.player.contact_id!=rev:
			next_send=.0
			if !r.player.pit.in_lane():r.check_lap(r.player,before,.0)
	for p in r.drivers:
		if !p.remote:continue
		var data=room.roster[p.seat]
		p.retired=!data.live and !data.done
		if p.retired:
			g.cars[p.num].visible=false
			continue
		if room.samples.has(p.seat):r.traffic.sync(p,room.samples[p.seat],t)
		if data.done:
			p.finished=true
			p.finish_time=data.finish
	if r.finished:
		if room.owner and g.screen=="finish":
			# The host is also the steward for all AI cars. Continue the
			# fixed clock behind the results, leaving the winner parked.
			var step=clampf(running-r.race_time,.0,.093)
			r.advance(step,.0,.0,.0,false,clampf((g.weather.wet-.13)/.87,.0,1.))
			r.events.clear()
		r.update_order()

func send_car(g):
	if !live() or g.screen=="countdown" or room.left()>.0:return
	var p=g.race.player
	var current=Room.now()
	var t=g.race.race_time
	if room.owner and !g.race.traffic.pending.is_empty():
		room.send_contacts(t,g.race.traffic.flush())
	if current<next_send and (!p.finished or room.roster[room.me].done):return
	room.publish(p,t)
	if room.owner:
		for d in g.race.drivers:
			if d.bot:room.publish(d,t,d.seat)
	next_send=current+.046

