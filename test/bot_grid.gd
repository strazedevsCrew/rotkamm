extends SceneTree
# Loopback lobbies. Drive through real seat assignment and loading barriers.
const Room=preload("res://src/room.gd")
const Race=preload("res://src/race.gd")
var h=Room.new()
var humans=[]
var errors=[]
var n=0
func check(b:bool,label:String):
	n+=1
	if !b:
		errors.append(label)
		print("FAIL ",label)
func _initialize():call_deferred("begin")
func until(pred:Callable):
	for j in 160:
		h.tick()
		for q in humans:q.tick()
		if pred.call():return true
		await process_frame
	return false
func join(name:String):
	var q=Room.new()
	q.join_room(h.invite,name,humans.size()%4,1,h.port)
	humans.append(q)
	check(await until(func():return humans.all(func(a):return a.roster.size()==humans.size()+1 and a.phase==Room.LOBBY)),"join fills a bot seat")
	return q
func verify_grid(people:int):
	var preview=h.lineup()
	var names=[]
	var bots=[]
	for j in 6:
		var r=preview[j]
		check(!names.has(r.name.to_lower()),"distinct display names")
		names.append(r.name.to_lower())
		if r.bot:bots.append(j)
		for q in humans:
			var copy=q.lineup()[j]
			check(copy.name==r.name and r.model==copy.model and r.paint==copy.paint and r.bot==copy.bot,"matching previews")
	check(bots.size()==6-people and h.roster.size()==people,"number of actual reservations")
	return bots
func heat():
	var bots=verify_grid(humans.size()+1)
	for q in humans:q.ready_up()
	check(await until(func():return h.can_start()),"all players ready")
	check(h.prepare(),"start")
	check(await until(func():return humans.all(func(q):return q.phase==Room.STAGING)),"all loading")
	for q in humans:q.loaded()
	h.loaded()
	check(await until(func():return h.phase==Room.LIVE and humans.all(func(q):return q.phase==Room.LIVE)),"robots do not hold up the countdown")
	var r=Race.new(load("res://src/course.gd").new())
	r.reset(0,1,3,false)
	r.party(h.roster,0)
	for i in 235:r.advance(.05,.81,.0,.0,false,.0)
	for d in r.drivers:
		check(d.bot==(d.seat in bots) and d.remote==(d.seat>0 and !d.bot),"seat owner identity")
		if !d.bot:continue
		check(!d.pit.in_lane() and d.speed>14. and d.s>12. and d.pit.peak()>.0,"drives onto circuit and wears tyres")
		h.publish(d,11.75,d.seat)
	if !bots.is_empty() and !humans.is_empty():
		var seat=bots[0]
		var bot=r.drivers[seat]
		var client=humans[0]
		check(await until(func():return client.samples.has(seat)),"bot state reaches guest")
		bot.pit.stops=1
		bot.pit.wear.fill(.128)
		bot.damage.zones[9]=.62
		bot.laps=3
		bot.finish_time=331.2
		bot.finished=true
		h.publish(bot,331.22,seat)
		check(await until(func():return humans.all(func(q):return q.roster[seat].done)),"bot classified on every client")
		check(absf(client.roster[seat].finish-331.2)<.01,"shared bot finish time")
		var receiver=r.drivers[1]
		client.present(receiver,seat,331.5,r.dynamics)
		check(receiver.finished and receiver.pit.stops==1 and absf(receiver.damage.zones[9]-.62)<.005 and absf(receiver.pit.peak()-.128)<.005,"tyres and damage sent to clients")
	h.lobby_again()
	check(await until(func():return humans.all(func(q):return q.phase==Room.LOBBY and q.roster.size()==humans.size()+1)),"slots reopen after race")
func begin():
	Engine.max_fps=100
	h.host_room("A. Sato",3,1,[0,3,1],true)
	if !h.has_method("lineup"):
		print("FAIL no bot preview")
		h.shutdown()
		quit(1)
		return
	await heat()
	var gone=await join("S. Kern")
	await join("J. Hahn")
	await join("L. Wolf")
	check(!h.can_start(),"unready real drivers prevent launch")
	var slot=gone.me
	humans.erase(gone)
	gone.shutdown()
	check(await until(func():return !h.roster.has(slot) and humans.all(func(q):return !q.roster.has(slot))),"lobby disconnect")
	check(h.lineup()[slot].bot,"vacant non-contiguous slot returns to AI")
	await heat()
	var next=await join("A. Sato")
	check(next.me==slot,"real person replaces bot in the open box")
	await join("Felix")
	await join("Kay")
	await heat()
	for q in humans:q.shutdown()
	h.shutdown()
	print("BOT GRID ",n," FAILURES ",errors)
	quit(0 if errors.is_empty() else 1)

