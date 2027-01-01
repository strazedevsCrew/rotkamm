extends Node
const ENGINES=["v10","v8","t4","v6","v8","r6"]
const BASE=[1120.,2680.,4630.,7080.]
var channels:Dictionary={}
var clips:Dictionary={}
var noise_players:Array=[]
var rivals:Array=[]
var engine_pitch:=1170.
var motor:=0.
var amount:=.75
var muted:=false
var playing:=true
var current_model:=-1
var throttle_old:=0.
var spool:=0.
var motor_samples={}
var tool_clock:=-1.
const TOOL_EVENTS=[[1.07,"gun_off",.37],[3.32,"tyre_drop",.39],[5.49,"hub",.51],[5.88,"gun_on",.38]]

func setup():
	for prefix in ENGINES:
		for rpm in BASE:
			var id=prefix+"_"+str(int(rpm))
			if !motor_samples.has(id):motor_samples[id]=loop_clip(id)
	for key in ["v8_1120","v8_2680","v8_4630","v8_7080","air","rain","spray","skid","rumble","boost","rattle"]:
		var sample=motor_samples[key] if motor_samples.has(key) else loop_clip(key)
		var p=AudioStreamPlayer.new()
		p.stream=sample
		p.volume_db=-80.
		add_child(p)
		channels[key]=p
		p.play()
	for id in ["select","accept","tick","go","shift","impact","scrape","valve","shards","gun_off","gun_on","jack","hub","tyre_drop"]:
		clips[id]=load("res://assets/audio/"+id+".wav")
	for i in 8:
		var s=AudioStreamPlayer.new()
		add_child(s)
		noise_players.append(s)
	for i in range(1,6):
		var r=AudioStreamPlayer3D.new()
		r.stream=channels["v8_4630"].stream
		r.volume_db=-70.
		r.unit_size=8.91
		r.max_distance=58.
		r.attenuation_filter_cutoff_hz=5700.
		r.max_db=-12.
		add_child(r)
		r.play(i*.121)
		rivals.append(r)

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
	for k in BASE:
		var player=channels["v8_"+str(int(k))]
		player.stream=motor_samples[ENGINES[model]+"_"+str(int(k))]
		player.volume_db=-80.
		player.play()
	for i in rivals.size():
		var r=rivals[i]
		r.stream=motor_samples[ENGINES[posmod(model+i+1,ENGINES.size())]+"_4630"]
		r.volume_db=-80.
		r.play(i*.109)

func gain(amp:float=1.)->float:
	if muted or amount<=0.:return -80.
	return linear_to_db(maxf(.0001,amp*amount*.83))

func cue(s:String,amplitude:float=1.,rate:float=1.):
	if muted or amount<=0.:return
	var p=noise_players.pop_front()
	p.stop()
	p.stream=clips[s]
	p.volume_db=gain(amplitude)
	p.pitch_scale=rate
	p.play()
	noise_players.append(p)

func set_vol(key:String,amp:float,pitch:float):
	var play=channels[key]
	play.volume_db=gain(amp)
	play.pitch_scale=clampf(pitch,.351,2.1)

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
	var d=race.player
	mix_tools(d.pit,live)
	var v=d.speed
	if current_model!=race.model:tune(race.model)
	var cabin=cars[0].in_cabin
	var target=d.rpm if live else (d.launch if countdown else 1120.)
	engine_pitch=lerpf(engine_pitch,clampf(target,928.,8720.),1.-exp(-dt*21.))
	var power=(.362+.19*d.throttle+v*.0006) if live else (.114 if !countdown else .294)
	if d.pit.working():power*=.47
	if stopped:power=.024
	if d.shift>.056:power*=.53
	motor=lerpf(motor,power,1.-exp(-dt*12.))
	var strengths=[0.,0.,0.,0.]
	if engine_pitch<=BASE[0]:strengths[0]=1.
	elif engine_pitch>=BASE[-1]:strengths[-1]=1.
	else:
		for i in 3:
			if engine_pitch>=BASE[i] and engine_pitch<BASE[i+1]:
				var f=(engine_pitch-BASE[i])/(BASE[i+1]-BASE[i])
				strengths[i]=sqrt(1.-f)
				strengths[i+1]=sqrt(f)
	for i in 4:
		set_vol("v8_"+str(int(BASE[i])),motor*strengths[i]*(1.+covered*.174),engine_pitch/BASE[i])
	var active=1. if live else .0
	var air=cars[0].airborne
	var wind_gain=.297 if cabin else .433
	set_vol("air",active*minf(1.,pow(air/58.,1.45))*wind_gain*(1.-d.draft*.15),.651+air*.0097)
	if current_model in [2,3,5] and live:
		if throttle_old>.739 and d.throttle<.19 and spool>.51:cue("valve",.36*spool,1.091-.164*spool)
		spool=lerpf(spool,d.throttle*smoothstep(1800.,5450.,d.rpm),1.-exp(-dt*5.7))
	else:spool=.0
	throttle_old=d.throttle
	set_vol("boost",active*spool*.164,.611+.661*spool)
	var wobble=.0
	if race.mechanical:
		for amount_at_wheel in d.damage.wheel:wobble=maxf(wobble,amount_at_wheel)
	set_vol("rattle",active*minf(1.,v/17.)*wobble*.312,clampf(v/(d.spec.radius*TAU*12.5),.391,2.1))
	set_vol("rain",wet*(.087 if stopped else .361)*(1.-covered*.8),1.)
	set_vol("spray",wet*active*(1.-covered)*minf(1.,v*.026)*.42,.817+v*.0055)
	set_vol("skid",active*d.skid*.279*(1.-.6*wet),.858+v*.0041)
	set_vol("rumble",active*absf(d.wobble)*.467,.61+v*.013)
	for j in 5:
		var r=rivals[j]
		if j+1>=race.drivers.size() or !(live or countdown):
			r.volume_db=-80.
			continue
		var alt=race.drivers[j+1]
		if !cars[j+1].visible or alt.retired:
			r.volume_db=-80.
			continue
		r.position=cars[j+1].global_position
		r.volume_db=gain(.139 if live else .045)
		r.pitch_scale=clampf((alt.rpm+105.*j)/4630.,.32,1.96)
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

func _exit_tree():
	if playing:stop_all()
