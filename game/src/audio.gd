extends Node
const ENGINES=["v10","v8","t4","v6","lc","r6"]
const PERIODS=[6080,4640,3520,2720,2080,1600,1280,960,800,640]
const LOOPS=["air","rain","spray","skid","rumble","boost","rattle","road","grass","rail","roof","body","gears"]
const EVENTS=["select","accept","tick","go","shift","impact","scrape","valve","shards","gun_off","gun_on","jack","hub","tyre_drop","crack0","crack1","crack2"]
const TOOL_EVENTS=[[1.07,"gun_off",.37],[3.32,"tyre_drop",.39],[5.49,"hub",.51],[5.88,"gun_on",.38]]

# One polyphonic playback per car. Keep silent layers on the same crank
# clock, even across a downshift. No stream swaps at RPM boundaries.
class MotorBank:
	var player
	var playback:AudioStreamPlaybackPolyphonic
	var voices:=PackedInt64Array()
	var levels:=PackedFloat32Array()
	var model:=-1
	var load_factor:=0.
	var step:=0.
	var last_range:=-1.
	var doppler:=1.
	var quantum:=AudioServer.get_mix_rate()/48000./8192.
	var offset:int

	func _init(node,slot:int):
		offset=slot
		player=node
		player.bus=&"Exterior"
		player.volume_db=-80.
		var poly=AudioStreamPolyphonic.new()
		poly.polyphony=PERIODS.size()*2
		player.stream=poly
		levels.resize(poly.polyphony)
		player.play()

	# Integer increments on the PCM mixer grid, common divisor 160.
	func crank_step(rpm:float)->float:
		return quantum*roundf(rpm*160./(5760000.*quantum))/160.

	# Allow for rounding to the common PCM clock as well as shaft ripple.
	func running_rpm(rpm:float,time:float)->float:
		var margin:=maxf(.0,.00349*rpm-18000.*quantum)
		var t:=time+offset*2.35
		var ripple:=.68*sin(.93*t)+.22*sin(1.48*t)+.10*sin(4.31*t)
		return rpm+minf(.0028*rpm,margin)*ripple

	func start(kind:int,samples:Array):
		player.volume_db=-80.
		if playback:
			player.stop()
			player.play()
		playback=player.get_stream_playback()
		voices.clear()
		levels.fill(0.)
		step=crank_step(1000.)
		model=kind
		load_factor=0.
		last_range=-1.
		doppler=1.
		# Start every layer with the same integral crank increment.
		AudioServer.lock()
		for i in samples.size():
			var period:int=PERIODS[i>>1]
			voices.append(playback.play_stream(samples[i],offset*period/48000.,-80.,period*step+quantum*.1))
		AudioServer.unlock()

	func adjust(i:int,a:float):
		if levels[i]==a:return
		levels[i]=a
		playback.set_stream_volume(voices[i],linear_to_db(maxf(.0001,a)))

	func mix(rpm:float,gas:float,slew:float,amp:float):
		load_factor=lerpf(load_factor,gas,slew)
		var k:=0
		while k<PERIODS.size()-2 and rpm*PERIODS[k+1]>5760000.:k+=1
		var lo:=5760000./float(PERIODS[k])
		var hi:=5760000./float(PERIODS[k+1])
		var a:=smoothstep(lo,hi,rpm)
		var b:=smoothstep(0.,1.,load_factor)
		# Equal power with compensation for shared coherent firing orders.
		var x:=sqrt(1.-a)
		var y:=sqrt(a)
		var c:=sqrt(1.-b)
		var p:=sqrt(b)
		var scale:=1./sqrt((1.+1.36*x*y)*(1.+1.36*c*p))
		k*=2
		var pitch:=crank_step(rpm*doppler)
		if pitch!=step:
			step=pitch
			AudioServer.lock()
			for i in PERIODS.size():
				var rate:float=step*PERIODS[i]+quantum*.1
				playback.set_stream_pitch_scale(voices[i*2],rate)
				playback.set_stream_pitch_scale(voices[i*2+1],rate)
			AudioServer.unlock()
		for i in levels.size():
			if i<k or i>k+3:
				if levels[i]>0.:adjust(i,.0)
		adjust(k,scale*x*c)
		adjust(k+1,scale*x*p)
		adjust(k+2,scale*y*c)
		adjust(k+3,scale*y*p)
		player.volume_db=linear_to_db(maxf(.0001,amp))

var channels:Dictionary={}
var clips:Dictionary={}
var noise_players:Array=[]
var rivals:Array=[]
var engine:MotorBank
var engine_pitch:=1170.
var motor:=0.
var amount:=.75:
	set(value):
		amount=clampf(value,0.,1.)
		update_mix()
var muted:=false:
	set(value):
		muted=value
		update_mix()
var playing:=true
var current_model:=-1
var throttle_old:=0.
var spool:=0.
var motor_samples:Array=[]
var tool_clock:=-1.
var mix_bus:=-1
var drive_bus:=-1
var exterior:=-1
var glass_model:=-1
var interior:=false
var paused:=false
var flutter:=0.
var cut_clock:=0.
var lifted:=false
var crack:=0

func update_mix():
	if mix_bus<0:return
	AudioServer.set_bus_mute(mix_bus,muted or amount<=0.)
	AudioServer.set_bus_volume_db(mix_bus,linear_to_db(maxf(.0001,amount*.83)))

func setup():
	mix_bus=AudioServer.get_bus_index(&"Mix")
	drive_bus=AudioServer.get_bus_index(&"Drive")
	exterior=AudioServer.get_bus_index(&"Exterior")
	update_mix()
	AudioServer.set_bus_mute(drive_bus,false)
	AudioServer.set_bus_effect_enabled(exterior,0,false)
	for prefix in ENGINES:
		var bank=[]
		for period in PERIODS:
			for state in ["coast","pull"]:
				bank.append(loop_clip("%s_%d_%s"%[prefix,roundi(5760000./period),state]))
		motor_samples.append(bank)
	for key in LOOPS:
		var p=AudioStreamPlayer.new()
		p.stream=loop_clip(key)
		p.volume_db=-80.
		p.bus=&"Drive" if key in ["gears","roof","body","road"] else &"Exterior"
		add_child(p)
		channels[key]=p
		p.play()
	for id in EVENTS:
		clips[id]=load("res://assets/audio/"+id+".wav")
	for i in 12:
		var s=AudioStreamPlayer.new()
		add_child(s)
		noise_players.append(s)
	var source=AudioStreamPlayer.new()
	add_child(source)
	engine=MotorBank.new(source,0)
	for i in range(1,6):
		var r=AudioStreamPlayer3D.new()
		r.unit_size=13.
		r.max_distance=155.
		r.attenuation_filter_cutoff_hz=5700.
		r.max_db=-9.
		add_child(r)
		rivals.append(MotorBank.new(r,i))

func loop_clip(id:String):
	var sample=load("res://assets/audio/"+id+".wav")
	sample.loop_mode=AudioStreamWAV.LOOP_FORWARD
	sample.loop_begin=0
	sample.loop_end=roundi(sample.get_length()*sample.mix_rate)
	return sample

func tune(model:int):
	current_model=model
	throttle_old=.0
	spool=.0
	motor=.0
	lifted=false
	engine_pitch=1120.
	engine.start(model,motor_samples[model])

func gain(amp:float=1.)->float:
	if muted or amount<=0.:return -80.
	return linear_to_db(maxf(.0001,amp*amount*.83))

func cue(s:String,amplitude:float=1.,rate:float=1.):
	if muted or amount<=0. or !playing:return
	var p=noise_players.pop_front()
	p.stop()
	p.stream=clips[s]
	p.bus=&"Mix"
	if s in ["valve","impact","scrape","shards","crack0","crack1","crack2"]:p.bus=&"Exterior"
	if s=="shift":
		p.bus=&"Drive"
		if current_model==5:amplitude*=.23
	p.volume_db=linear_to_db(maxf(.0001,amplitude))
	p.pitch_scale=rate
	p.play()
	noise_players.append(p)

func set_vol(key:String,amp:float,pitch:float):
	var play=channels[key]
	if amp<=.0001 and play.volume_db<=-80.:return
	play.volume_db=linear_to_db(maxf(.0001,amp))
	play.pitch_scale=clampf(pitch,.15,3.8)

func mix_tools(b,live:bool):
	if !b.working():
		tool_clock=-1.
		return
	var t=b.clock
	if t<tool_clock:tool_clock=-1.
	if live and t>tool_clock:
		if tool_clock<.265 and t>=.265:cue("jack",.61,1.)
		for i in 4:
			var offset=b.offset(i)
			for event in TOOL_EVENTS:
				var when=offset+event[0]
				if tool_clock<when and when<=t:
					cue(event[1],event[2]*(.66 if i%2 else 1.),.96+.043*i)
		if tool_clock<7.21 and t>=7.21:cue("jack",.63,.88)
	tool_clock=t

func mix_car(dt:float,race,cars:Array,wet:float,live:bool,countdown:bool,stopped:bool,covered:float):
	if !playing:return
	var d=race.player
	if paused!=stopped:
		paused=stopped
		AudioServer.set_bus_mute(drive_bus,paused)
		if paused:
			for p in noise_players:p.stop()
	if paused:return
	mix_tools(d.pit,live)
	if current_model!=race.model:tune(race.model)
	var road:=current_model==5
	var changed:bool=interior!=cars[0].in_cabin
	if changed:
		interior=cars[0].in_cabin
		AudioServer.set_bus_effect_enabled(exterior,0,interior)
	if interior and (changed or glass_model!=current_model):
		glass_model=current_model
		var filter=AudioServer.get_bus_effect(exterior,0)
		filter.cutoff_hz=1060. if road else 3250.
	var target:float=d.rpm if live else (d.launch if countdown else 1000.)
	var rpm:=clampf(target,928.,9300.)
	var gas:float=d.throttle if live else (smoothstep(1100.,4600.,rpm) if countdown else .0)
	var limit:float=d.spec.engine_limit
	var cut:bool=live and d.shift>.045
	if live and rpm>limit*.996 and gas>.65:
		cut_clock=fmod(cut_clock+dt,.083)
		cut=cut or cut_clock<.038
	else:cut_clock=.0
	var slew:=1.-exp(-dt*13.)
	engine_pitch=lerpf(engine_pitch,rpm,1.-exp(-dt*26.))
	flutter+=dt
	var pitch:=engine.running_rpm(engine_pitch,flutter)
	var breath:=.015*sin(flutter*2.83)+.011*sin(flutter*5.77)+.009*sin(flutter*9.29)
	var power:float=(.39+.32*gas+.12*rpm/limit) if live else (.38 if countdown else .104)
	if road:power*=.28 if interior else .61
	elif interior:power*=.91
	if d.pit.working():power*=.37
	motor=lerpf(motor,power,1.-exp(-dt*15.))
	engine.mix(pitch,.0 if cut else gas,slew,motor*(.33 if cut else 1.)*(1.+covered*.14)*(1.+breath))
	var active:=1. if live else .0
	var insulation:=.38 if interior and road else 1.
	if gas>.67 and rpm>limit*.59:lifted=true
	if lifted and gas<.23:
		if live and rpm>limit*.48:
			crack=(crack+1)%3
			cue("crack%d"%crack,(.055 if road else .49)*rpm/limit,.86+.083*crack)
		lifted=false
	if current_model in [2,3,5] and live:
		if throttle_old>=.32 and gas<.32 and spool>.4:
			cue("valve",(.14 if road else .38)*spool,1.091-.164*spool)
		spool=lerpf(spool,gas*smoothstep(1700.,5050.,rpm),1.-exp(-dt*5.7))
	else:spool=.0
	throttle_old=gas
	set_vol("boost",spool*(.064 if road else .168)*insulation,.55+.81*spool)
	var v:float=d.speed
	var air:float=cars[0].airborne
	var mesh:float=v/maxf(13.,d.spec.gears[d.gear])*limit/60.*(12.+d.gear)
	set_vol("gears",active*smoothstep(2.,16.,v)*(.108+.082*gas) if interior and !road else .0,mesh/800.)
	set_vol("body",motor*(.21+.18*gas) if interior else .0,.53+rpm*.000124)
	set_vol("air",active*minf(1.3,pow(air/67.,1.62))*(.21 if interior else .34)*insulation*(1.-d.draft*.15),.651+air*.0097)
	set_vol("road",active*minf(1.,v/48.)*(.29 if interior else .174)*(1.+wet*.38)*insulation,.54+v*.011)
	var damage:=.0
	if race.mechanical:
		for wheel in d.damage.wheel:damage=maxf(damage,wheel)
	set_vol("rattle",active*minf(1.,v/17.)*damage*.312,v/(d.spec.radius*TAU*12.4))
	var rain:=wet*(1.-covered*.88)*(1. if live or countdown else .22)
	set_vol("rain",rain*(.07 if interior else .28),1.)
	set_vol("roof",rain*(.12 if road else .32) if interior else .0,1.+v*.0013)
	set_vol("spray",rain*active*minf(1.,v*.026)*.34*insulation,.817+v*.0055)
	set_vol("skid",active*d.skid**1.25*.43*(1.-.56*wet)*insulation,.64+.63*d.skid+v*.0023)
	var profile:Vector4=race.course.profile(d.s)
	var edge:float=absf(d.x)+d.spec.track_w*.5-profile.x
	var curb:float=profile.y if d.x<.0 else profile.z
	var grass:=smoothstep(.0,.32,edge-.12-curb*.82)
	var contact:=active*absf(d.wobble)*insulation
	set_vol("grass",contact*grass*.55,.6+v*.013)
	set_vol("rumble",contact*(1.-grass)*.54,.48+v*.021)
	var scrape:=.0
	if edge>0. and d.hit>0.:
		var reach:float=absf(d.x)+d.spec.body.x*absf(cos(d.heading))+d.spec.body.y*absf(sin(d.heading))
		scrape=smoothstep(-.13,.0,reach-race.course.rail(d.s,signf(d.x)))*minf(1.,v*.046)
	set_vol("rail",active*scrape*.48,.71+v*.009)
	mix_rivals(dt,race,cars,live,countdown,slew,insulation)

func mix_rivals(dt:float,race,cars:Array,live:bool,countdown:bool,slew:float,insulation:float):
	var camera=get_viewport().get_camera_3d()
	var ear:Vector3=camera.global_position if camera else cars[0].global_position
	for j in rivals.size():
		var r:MotorBank=rivals[j]
		var i:=j+1
		if i>=race.drivers.size() or !(live or countdown) or !cars[i].visible or race.drivers[i].retired:
			r.player.volume_db=-80.
			r.last_range=-1.
			continue
		var alt=race.drivers[i]
		var kind:int=alt.spec.id
		if r.model!=kind:r.start(kind,motor_samples[kind])
		var pos:Vector3=cars[i].global_position
		r.player.global_position=pos
		# Listener-relative speed includes camera motion. Reject cuts/teleports.
		var distance:=pos.distance_to(ear)
		var radial:=(distance-r.last_range)/maxf(.001,dt) if r.last_range>=0. else .0
		if absf(radial)>190.:radial=.0
		r.last_range=distance
		r.doppler=lerpf(r.doppler,clampf(343./(343.+radial),.69,1.52),slew)
		var gas:float=alt.throttle if live else .24
		var level:float=(.19+.14*gas if live else .093)*insulation
		if kind==5:level*=.59
		if alt.shift>.045:level*=.4
		var rpm:=clampf(alt.rpm if live else alt.launch,928.,9300.)
		level*=1.+.017*sin(flutter*3.1+i)+.012*sin(flutter*7.9+2.*i)
		r.mix(r.running_rpm(rpm,flutter),gas,slew,level)

func stop_all():
	playing=false
	for player in get_children():
		player.stop()
		player.stream=null
	channels.clear()
	noise_players.clear()
	clips.clear()
	motor_samples.clear()
	rivals.clear()
	engine=null

func _exit_tree():
	if playing:stop_all()
