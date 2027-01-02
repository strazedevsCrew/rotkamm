extends SceneTree
const Sound=preload("res://src/audio.gd")
const Race=preload("res://src/race.gd")
const Course=preload("res://src/course.gd")
class Car extends Node3D:
	var in_cabin:=false
	var airborne:=0.
class Recorder extends Sound:
	var events:Array=[]
	func cue(id:String,amplitude:float=1.,rate:float=1.):
		super.cue(id,amplitude,rate)
		if !muted:events.append([id,db_to_linear(noise_players.back().volume_db),rate])

var checks:=0
var failures=[]
var sound=Recorder.new()
var race=Race.new(Course.new())
var cars:Array=[]

func _initialize():call_deferred("begin")
func check(ok:bool,msg:String):
	checks+=1
	if !ok:failures.append(msg)

func tick(n:int=1,paused:bool=false):
	for i in n:sound.mix_car(1./60.,race,cars,.4,true,false,paused,0.)

func begin():
	root.add_child(sound)
	for i in 6:
		var car=Car.new()
		root.add_child(car)
		cars.append(car)
		car.position=Vector3(i*9.,0.,0.)
	sound.setup()
	await physics_frame
	await process_frame
	check(sound.playing and sound.channels.size()==Sound.LOOPS.size(),"load")
	check(sound.clips.size()==Sound.EVENTS.size() and !sound.clips.values().has(null),"events")
	var limiter=AudioServer.get_bus_effect(0,0)
	check(limiter is AudioEffectHardLimiter and limiter.ceiling_db<=-1.,"limiter")
	check_pitch()
	for bank in sound.motor_samples:
		check(bank.size()==20,"bank")
		for clip in bank:
			check(clip.mix_rate==48000 and clip.get_length()>=2.5 and clip.format==AudioStreamWAV.FORMAT_16_BITS and clip.loop_mode==AudioStreamWAV.LOOP_FORWARD,"PCM "+clip.resource_path)
	if "--probe" in OS.get_cmdline_user_args():
		await trace()
	else:
		await exercise()
		await capture_motor()
	await process_frame
	await physics_frame
	await process_frame
	check(sound.engine.playback.is_stream_playing(sound.engine.voices[0]),"silent voice")
	var playback=weakref(sound.engine.playback)
	sound.stop_all()
	check(!sound.playing and sound.channels.is_empty() and sound.clips.is_empty() and sound.rivals.is_empty() and sound.motor_samples.is_empty(),"stop")
	for node in sound.get_children():check(!node.playing and !node.stream,"released")
	sound.queue_free()
	for car in cars:car.queue_free()
	await process_frame
	OS.delay_msec(160)
	await create_timer(.23).timeout
	check(!playback.get_ref(),"free playback")
	print("SOUND TESTS ",checks," FAILURES ",failures)
	quit(0 if failures.is_empty() else 1)

# Include pitch quantization in the steady-state bound. No relative motion.
func check_pitch():
	var worst:=0.
	for bank in [sound.engine]+sound.rivals:
		for i in 900:
			var rpm:=928.+fmod(37.17*i,8372.)
			var commanded:float=bank.running_rpm(rpm,i*.119)
			var actual:float=bank.crank_step(commanded)*5760000.
			worst=maxf(worst,absf(actual/rpm-1.))
	print("SOUND PITCH max %.4f%%"%(worst*100.))
	check(worst<=.0035,"shaft ripple incl. quantization")

func exercise():
	for j in 6:
		race.model=j
		race.reset(0,1,1,false)
		var d=race.player
		d.rpm=4020.
		d.speed=37.
		d.throttle=.5
		tick(40)
		var count:=0
		for a in sound.engine.levels:
			if a>.01:count+=1
		check(count==4 and absf(sound.engine.load_factor-.5)<.001,"blend")
		check(sound.engine.model==j and sound.engine.playback.is_stream_playing(sound.engine.voices[11]),"model")
		for i in 5:
			var r=sound.rivals[i]
			check(r.model==race.drivers[i+1].spec.id and r.player.max_distance>100. and r.voices.size()==20,"opponents")
	var rival=sound.rivals[0]
	cars[1].position.x-=1.
	tick()
	check(rival.doppler>1. and rival.player.global_position==cars[1].global_position,"approach")
	cars[1].visible=false
	tick()
	check(rival.player.volume_db<=-80.,"hidden")
	cars[1].visible=true
	race.drivers[1].spec=Race.Spec.new(4)
	tick()
	check(rival.model==4,"network model")
	sound.muted=true
	tick()
	check(sound.gain()==-80. and AudioServer.is_bus_mute(sound.mix_bus),"mute")
	sound.muted=false
	sound.amount=.32
	check(absf(AudioServer.get_bus_volume_db(sound.mix_bus)-sound.gain())<.001,"volume")
	sound.amount=.0
	check(AudioServer.is_bus_mute(sound.mix_bus),"silent")
	sound.amount=1.
	cars[0].in_cabin=true
	tick()
	check(AudioServer.is_bus_effect_enabled(sound.exterior,0) and AudioServer.get_bus_effect(sound.exterior,0).cutoff_hz<1200.,"saloon")
	var d=race.player
	d.throttle=1.
	d.rpm=6650.
	tick(42)
	d.throttle=0.
	tick()
	check(sound.events.any(func(e):return e[0]=="valve") and sound.events.any(func(e):return e[0].begins_with("crack")),"lift")
	var before=sound.engine.step
	tick(5,true)
	check(AudioServer.is_bus_mute(sound.drive_bus) and sound.engine.step==before,"pause")
	sound.cue("accept")
	check(sound.noise_players.back().bus==&"Mix","paused UI")
	tick()
	check(!AudioServer.is_bus_mute(sound.drive_bus),"resume")
	var level=sound.motor
	d.shift=.13
	tick()
	check(db_to_linear(sound.engine.player.volume_db)<.45*level,"torque cut")
	d.shift=.0
	d.skid=.25
	tick()
	var pitch=sound.channels.skid.pitch_scale
	var volume=sound.channels.skid.volume_db
	d.skid=.9
	tick()
	check(sound.channels.skid.pitch_scale>pitch and sound.channels.skid.volume_db>volume,"slip")
	check(sound.channels.roof.volume_db> -80. and sound.channels.gears.volume_db<=-80.,"saloon roof")
	race.model=4
	race.reset(0,1,1,false)
	race.player.speed=41.
	tick(5)
	check(sound.channels.gears.volume_db> -80. and AudioServer.get_bus_effect(sound.exterior,0).cutoff_hz>3000.,"GT cabin")
	race.player.gear=3
	var first=sound.channels.gears.pitch_scale
	tick()
	check(sound.channels.gears.pitch_scale<first,"gear ratio")
	var measures=[]
	for j in 40:
		await process_frame
		var start=Time.get_ticks_usec()
		for i in 30:
			for driver in race.drivers:
				driver.rpm=1700.+163.*i
				driver.throttle=i/30.
			tick()
		measures.append((Time.get_ticks_usec()-start)/30.)
	measures.sort()
	print("SOUND MAIN THREAD us/frame median %.2f p95 %.2f max %.2f"%[measures[20],measures[37],measures[-1]])
	check(measures[37]<300.,"frame time")

func capture_motor():
	var tap=AudioEffectCapture.new()
	tap.buffer_length=.6
	AudioServer.add_bus_effect(sound.exterior,tap)
	sound.tune(3)
	for other in sound.rivals:other.player.volume_db=-80.
	for p in sound.channels.values():p.volume_db=-80.
	for p in sound.noise_players:p.stop()
	sound.engine.mix(3600.,1.,1.,.7)
	await create_timer(.11).timeout
	tap.clear_buffer()
	await create_timer(.34).timeout
	var samples=tap.get_buffer(tap.get_frames_available())
	var re:=.0
	var im:=.0
	var peak:=.0
	for i in samples.size():
		var a:=TAU*180.*i/AudioServer.get_mix_rate()
		re+=cos(a)*samples[i].x
		im+=sin(a)*samples[i].x
		peak=maxf(peak,absf(samples[i].x))
	print("SOUND BUS ",samples.size()," frames peak ",peak," fire ",Vector2(re,im).length()/maxi(1,samples.size()))
	check(peak>.03 and peak<1. and Vector2(re,im).length()>.008*samples.size(),"3600 rpm on bus")
	# Isolate one near-field opponent on the same bus.
	sound.engine.player.volume_db=-80.
	var camera=Camera3D.new()
	root.add_child(camera)
	var r=sound.rivals[0]
	r.player.global_position=Vector3(0.,0.,-5.)
	r.mix(4500.,.85,1.,.35)
	await create_timer(.11).timeout
	tap.clear_buffer()
	await create_timer(.18).timeout
	var stereo=tap.get_buffer(tap.get_frames_available())
	var rms:=.0
	for v in stereo:rms+=v.length_squared()
	print("SOUND 3D RMS ",sqrt(rms/maxi(1,stereo.size())))
	check(rms>.00001*stereo.size(),"3D output")
	camera.queue_free()
	AudioServer.remove_bus_effect(sound.exterior,1)
	AudioServer.add_bus_effect(0,tap)
	# Exercise the limiter with a deliberately excessive engine input.
	sound.engine.player.volume_db=20.
	await create_timer(.11).timeout
	tap.clear_buffer()
	await create_timer(.16).timeout
	var maximum:=.0
	for v in tap.get_buffer(tap.get_frames_available()):maximum=maxf(maximum,absf(v.x))
	print("SOUND MASTER peak dBFS ",linear_to_db(maximum))
	check(maximum>.65 and linear_to_db(maximum)<=-1.,"master ceiling")
	sound.muted=true
	await create_timer(.12).timeout
	tap.clear_buffer()
	await create_timer(.16).timeout
	maximum=.0
	for v in tap.get_buffer(tap.get_frames_available()):maximum=maxf(maximum,absf(v.x))
	check(maximum<.00001,"mute all outputs")
	sound.engine.player.volume_db=-80.
	sound.muted=false
	AudioServer.remove_bus_effect(0,1)

# Send actual playback controls to the NumPy renderer, without test hooks in game.
func trace():
	sound.amount=1.
	var file=FileAccess.open("user://controls.jsonl",FileAccess.WRITE)
	file.store_line(JSON.stringify([Sound.ENGINES,Sound.PERIODS,Sound.LOOPS,sound.gain()]))
	for model in 6:
		race.model=model
		race.reset(0,1,1,true)
		var d=race.player
		sound.tune(model)
		sound.flutter=.0

		var limit:float=d.spec.engine_limit
		for i in 1140:
			if i%60==0:await process_frame
			var t:=i/60.
			var gas:=smoothstep(.15,.55,t)
			var rpm:=lerpf(960.,limit*.97,clampf((t-.18)/2.32,0.,1.))
			if i==150 or i==270:
				d.shift=.136
				d.gear+=1
				sound.cue("shift",.272)
			if i>=150:rpm=limit*lerpf(.67,.97,clampf((t-2.5)/2.,0.,1.))
			if i>=270:rpm=limit*lerpf(.74,1.008,clampf((t-4.5)/1.8,0.,1.))
			if i>=396:
				gas=.0
				rpm=lerpf(limit,3600.,clampf((t-6.6)/1.8,0.,1.))
			if i>=510:gas=smoothstep(8.5,8.9,t)
			d.throttle=gas
			d.rpm=rpm
			d.speed=lerpf(0.,53.,minf(1.,t/6.6)) if i<396 else lerpf(53.,30.,clampf((t-6.6)/1.8,0.,1.))
			cars[0].airborne=d.speed
			sound.mix_car(1./60.,race,cars,0.,true,false,false,.0)
			var bank=sound.engine
			var row=[bank.step,db_to_linear(bank.player.volume_db),Array(bank.levels),sound.events]
			for key in Sound.LOOPS:
				var p=sound.channels[key]
				row.append([db_to_linear(p.volume_db),p.pitch_scale])
			file.store_line(JSON.stringify(row,"",false,true))
			sound.events=[]
			d.shift=maxf(.0,d.shift-1./60.)
		var sweep=[]
		for j in 9:
			for i in 11:
				var rpm=lerpf(5760000./Sound.PERIODS[j],5760000./Sound.PERIODS[j+1],i*.1)
				for throttle in [0.,.5,1.]:
					sound.engine.mix(rpm,throttle,1.,1.)
					sweep.append(Array(sound.engine.levels))
		file.store_line(JSON.stringify(sweep))
	file.close()
