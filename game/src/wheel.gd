extends RefCounted

# DirectInput axis order is intentionally never guessed. The SR-P Lite pair
# connected through the R3 may be reversed or assigned different axes by firmware.
const AXES=["X","Y","Z","RX","RY","RZ","S1","S2"]
const TURNS=[360,450,540,600,720,900,1080]
const GAINS=[0,8,14,20,26,32]
const ACTIONS=["shift_up","shift_down","camera","cockpit","rear","hand","reverse","recover","repair","pause","start","weather","pit"]
const LABELS=["Hochschalten","Herunterschalten","Kamera wechseln","Cockpit","Nach hinten sehen","Handbremse","Rückwärtsgang","Wagen zurücksetzen","Reparieren","Pause / Weiter","Rennen starten","Wetter wechseln","Boxenstopp"]
const STEPS=["MITTELSTELLUNG","VOLLER LINKSEINSCHLAG","VOLLER RECHTSEINSCHLAG","GASPEDAL","BREMSPEDAL","RUHESTELLUNG"]
const GUIDE=[
	"Lenkrad mittig halten und beide Pedale loslassen.",
	"Bis zum linken Anschlag drehen und halten.",
	"Bis zum rechten Anschlag drehen und halten.",
	"Mittig lenken und nur das Gas ganz durchtreten.",
	"Gas loslassen und nur die Bremse ganz durchtreten.",
	"Beide Pedale loslassen und das Lenkrad zentrieren."]
var cfg:ConfigFile
var simulated:=false
var available:=false
var focused:=true
var hwnd:=0
var enabled:=true
var status:=0
var scan:=false
var connected:=false
var model:=""
var section:=""
var vendor:=0
var product:=0
var mask:=0
var feedback_status:=0
var pov:=-1
var axes:=PackedFloat32Array([0.,0.,0.,0.,0.,0.,0.,0.])
var buttons=[0,0,0,0]
var edges:Array=[]
var actions:Array=[]
var binds:Dictionary={}
var listening:=""
var calibrated:=false
var ready:=false
var neutral:=.0
var profile:Dictionary={}
var turn_index:=2
var center_zone:=1
var pedal_zone:=2
var gain:=0
var invert:=false
var force:=.0
var previous:=.0
var step:=-1
var note:=""
var rest:=PackedFloat32Array()
var draft:Dictionary={}
var steering:=.0
var throttle:=.0
var brake:=.0
var last_button:=-1
var lost:=false
var invalid_force:=false

func setup(config:ConfigFile,test:bool):
	cfg=config
	simulated=test
	enabled=bool(cfg.get_value("lenkrad","aktiv",true))
	available=ClassDB.class_exists("RotkammWheel") or simulated
	if !test and available and DisplayServer.get_name()!="headless":
		hwnd=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)

func rig_name()->String:
	if vendor==0x346e and (product in [0x05,0x15] or model.to_lower().contains("r3")):return "MOZA R3"
	return model.left(31) if !model.is_empty() else "DirectInput"

func refresh_profile():
	calibrated=false
	ready=false
	neutral=.0
	var candidate=cfg.get_value(section,"achsen",{})
	profile=candidate.duplicate() if candidate is Dictionary else {}
	var mapping=cfg.get_value(section,"tasten",{})
	binds.clear()
	if mapping is Dictionary:
		for key in ACTIONS:
			if mapping.has(key) and mapping[key] is int and mapping[key]>=0 and mapping[key]<=135:
				binds[key]=mapping[key]
	turn_index=clampi(int(cfg.get_value(section,"drehbereich",2)),0,TURNS.size()-1)
	center_zone=clampi(int(cfg.get_value(section,"mitte",1)),0,10)
	pedal_zone=clampi(int(cfg.get_value(section,"pedal",2)),0,12)
	invert=bool(cfg.get_value(section,"umkehren",false))
	calibrated=valid(profile)

func persist():
	if !cfg:return
	cfg.set_value("lenkrad","aktiv",enabled)
	if section=="":return
	if calibrated:cfg.set_value(section,"achsen",profile.duplicate())
	cfg.set_value(section,"tasten",binds.duplicate())
	cfg.set_value(section,"drehbereich",turn_index)
	cfg.set_value(section,"mitte",center_zone)
	cfg.set_value(section,"pedal",pedal_zone)
	cfg.set_value(section,"umkehren",invert)
	# Force output requires explicit opt-in after every launch.

func valid(data:Dictionary)->bool:
	for k in ["axis","gas","stop"]:
		if !(data.get(k) is int) or data[k]<0 or data[k]>7 or !(mask & (1<<data[k])):return false
	if data.axis==data.gas or data.stop==data.gas or data.stop==data.axis:return false
	for k in ["left","right","zero","g0","g1","b0","b1"]:
		if !(data.get(k) is float or data.get(k) is int) or !is_finite(float(data[k])) or absf(data[k])>1.001:return false
	return absf(data.left-data.zero)>.39 and absf(data.right-data.zero)>.39 and (data.left-data.zero)*(data.right-data.zero)<.0 and absf(data.g0-data.g1)>.45 and absf(data.b0-data.b1)>.45

func read_axis(i:int)->float:
	return axes[i] if i>=0 and i<8 and mask&(1<<i) else .0

func capture_axis(exclude:Array)->int:
	var best=-1
	var amount=.398
	for i in 8:
		if i in exclude or !(mask&(1<<i)):continue
		var distance=absf(axes[i]-rest[i])
		if distance>amount:
			best=i
			amount=distance
	return best

func begin():
	note=""
	if !enabled:note="Eingabe zuerst einschalten."
	elif !connected:note="Kein Lenkrad verbunden. USB und PC-Modus prüfen."
	else:
		step=0
		listening=""
		gain=0
		draft={}
		neutral=.0
		ready=false
		zero()

func capture()->bool:
	note=""
	if !connected or step<0:return false
	match step:
		0:rest=axes.duplicate()
		1:
			var id=capture_axis([])
			if id<0:
				note="Weiter nach links drehen und halten."
				return false
			draft={"axis":id,"zero":rest[id],"left":axes[id]}
		2:
			var delta=axes[draft.axis]-draft.zero
			if absf(delta)<=.39 or (draft.left-draft.zero)*delta>=.0:
				note="Den gegenüberliegenden Anschlag halten."
				return false
			draft.right=axes[draft.axis]
		3:
			var id=capture_axis([draft.axis])
			if id<0 or absf(axes[id]-rest[id])<=.45:
				note="Gas ganz treten. Die Bremse bleibt frei."
				return false
			draft.gas=id
			draft.g0=rest[id]
			draft.g1=axes[id]
		4:
			var id=capture_axis([draft.axis,draft.gas])
			if id<0 or absf(axes[id]-rest[id])<=.45:
				note="Bremse ganz treten. Getrennte Pedalachsen prüfen."
				return false
			if absf(axes[draft.gas]-draft.g0)>.19:
				note="Das Gaspedal ganz loslassen."
				return false
			draft.stop=id
			draft.b0=rest[id]
			draft.b1=axes[id]
		5:
			if !valid(draft) or absf(axes[draft.gas]-draft.g0)>.115 or absf(axes[draft.stop]-draft.b0)>.115 or absf(axes[draft.axis]-draft.zero)>.115:
				note="Lenkung und Pedale in die Ausgangslage bringen."
				return false
			profile=draft.duplicate()
			calibrated=true
			ready=false
			neutral=.0
			step=-1
			persist()
			note="Kalibrierung gespeichert."
			return true
	step+=1
	return false

func cancel():
	listening=""
	step=-1
	note=""
	draft={}

func pedal(index:int,low:float,high:float)->float:
	var amount=clampf((axes[index]-low)/(high-low),.0,1.)
	var dz=pedal_zone*.01
	return clampf((amount-dz)/(1.-dz-.008),.0,1.)

func normalize_axes(dt:float):
	if !connected or !enabled or !calibrated or step>=0:
		zero()
		return
	var diff=axes[profile.axis]-profile.zero
	var span=profile.right-profile.zero if diff*(profile.right-profile.zero)>.0 else profile.zero-profile.left
	var x=clampf(diff/span,-1.,1.)
	var dz=center_zone*.01
	steering=signf(x)*clampf((absf(x)-dz)/(1.-dz),.0,1.)
	throttle=pedal(profile.gas,profile.g0,profile.g1)
	brake=pedal(profile.stop,profile.b0,profile.b1)
	if !ready:
		neutral=neutral+dt if throttle<.03 and brake<.03 and absf(steering)<.13 else .0
		ready=neutral>=.175
		previous=steering

func held(code:int)->bool:
	if code<0 or code>135 or !connected:return false
	if code>=128:return pov>=0 and posmod(roundi(pov/4500.),8)==code-128
	return bool(buttons[code>>5]&(1<<(code&31)))

func down(key:String)->bool:
	return ready and binds.has(key) and held(binds[key])

func bind(key:String,id:int):
	for other in binds.keys():
		if binds[other]==id:binds.erase(other)
	if id>=0:binds[key]=id
	else:binds.erase(key)
	listening=""
	note="Zuordnung gespeichert."
	persist()

func keyname(code:int)->String:
	if code<0:return "Frei"
	if code>=128:return ["Oben","Oben rechts","Rechts","Unten rechts","Unten","Unten links","Links","Oben links"][code-128]
	return "Taste %d"%(code+1)

func zero():
	throttle=.0
	brake=.0
	steering=.0
	force=.0

func inactive(code:int):
	status=code
	if connected:
		lost=ready
		note=""
		if step>=0 or listening!="":
			cancel()
			note="Verbindung unterbrochen. Bitte neu beginnen."
	buttons=[0,0,0,0]
	pov=-1
	axes.fill(.0)
	zero()
	ready=false
	neutral=.0
	connected=false
	feedback_status=0

func ingest(packet:String,dt:float):
	edges.clear()
	actions.clear()
	lost=false
	var data=packet.split("|",true,18)
	if data.size()!=19:
		inactive(-1)
		return
	var code=int(data[0])
	if code!=1:
		if code!=2:gain=0
		inactive(code)
		return
	var key="lenkrad_%04x_%04x"%[int(data[1]),int(data[2])]
	var fresh=!connected or section!=key or mask!=int(data[3])
	if section!=key or mask!=int(data[3]):
		gain=0
		cancel()
		mask=int(data[3])
		vendor=int(data[1])
		product=int(data[2])
		section=key
		refresh_profile()
	invalid_force=int(data[4])==3
	status=1
	feedback_status=int(data[4])
	if invalid_force:gain=0
	model=data[18]
	var last_pov=pov
	pov=int(data[5])
	for i in 4:
		var b=int(data[6+i])
		var pressed=b&~buttons[i]
		buttons[i]=b
		if !fresh and pressed:
			for j in 32:
				if pressed&(1<<j):edges.append(i*32+j)
	if !fresh and pov>=0 and last_pov!=pov:edges.append(128+posmod(roundi(pov/4500.),8))
	for i in 8:axes[i]=clampf(int(data[10+i])/65535.,-1.,1.)
	connected=true
	normalize_axes(dt)
	if !edges.is_empty():
		last_button=edges[0]
		if listening!="":bind(listening,last_button)
		elif ready:
			for k in binds:
				if edges.has(binds[k]):actions.append(k)

func feedback(p,driving:bool,dt:float)->int:
	var velocity=(steering-previous)/maxf(.004,dt)
	previous=steering
	if !driving or !ready or p.pit.in_lane() or gain==0 or !p.direct_wheel or p.speed<1.6 or p.invuln>0. or p.damage.repair_left>0. or p.hit>.21 or dt>.085:
		force=.0
		return 0
	var load=clampf(p.feedback*1.16-velocity*.029,-1.,1.)
	var sign_right=signf(profile.right-profile.zero)
	var target=load*sign_right*(-1. if invert else 1.)*smoothstep(1.6,8.5,p.speed)
	force=move_toward(force,target,dt*4.06)
	return roundi(force*GAINS[gain]*100.)

func poll(p,driving:bool,dt:float):
	if simulated:return
	if !available or !hwnd or !focused or !enabled:
		actions.clear()
		return
	var effort=feedback(p,driving,dt)
	var flags=1
	if driving and gain>0 and ready:flags|=2
	if scan:
		flags|=4
		scan=false
	var stored=listening
	var packet=ClassDB.class_call_static("RotkammWheel","sample",hwnd,flags,effort)
	ingest(packet,dt)
	if stored!="" and listening=="" and !binds.has(stored):note="Zuordnung abgebrochen."

func quiet():
	force=.0
	if available and !simulated and hwnd and connected and gain!=0:
		ClassDB.class_call_static("RotkammWheel","sample",hwnd,1,0)

func suspend():
	if available and !simulated and hwnd:ClassDB.class_call_static("RotkammWheel","sample",hwnd,0,0)
	inactive(0)
	actions.clear()

func control(p,base:Array)->Array:
	if p.pedal_mode!=ready:
		p.reverse=false
		p.reverse_t=.0
	p.pedal_mode=ready
	p.direct_wheel=ready and absf(base[2])<.001
	if !ready:return base
	if p.direct_wheel:
		p.rack_limit=deg_to_rad(TURNS[turn_index]*.5)/p.spec.steering_ratio
		base[2]=steering
	base[0]=maxf(throttle,base[0])
	base[1]=maxf(brake,base[1])
	base[3]=down("hand") or base[3]
	base[4]=down("rear") or base[4]
	return base

