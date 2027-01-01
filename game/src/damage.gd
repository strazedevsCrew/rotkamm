extends RefCounted

# Damage channels are addressed by name by the Blender parts, not by mesh order.
const SHAPES=["Front_L","Front_R","Seite_L","Seite_R","Heck_L","Heck_R","Bug","Diffusor","Haube","Heckklappe","Kotfluegel_L","Kotfluegel_R","Schulter_L","Schulter_R","Scheibe_L","Scheibe_R","Fenster_L","Fenster_R","Spiegel_L","Spiegel_R","Fluegel","Heckglas","RadVL","RadVR","RadHL","RadHR","Schweller_L","Schweller_R","LichtVL","LichtVR","LichtHL","LichtHR"]
const NAMES=["Front links","Front rechts","Linke Tür","Rechte Tür","Heck links","Heck rechts","Frontschürze","Heckschürze","Motorhaube","Heckklappe","Kotflügel VL","Kotflügel VR","Seitenteil HL","Seitenteil HR","Frontscheibe L","Frontscheibe R","Seitenfenster L","Seitenfenster R","Spiegel links","Spiegel rechts","Heckspoiler","Heckscheibe","Rad VL","Rad VR","Rad HL","Rad HR","Schweller L","Schweller R","Scheinwerfer L","Scheinwerfer R","Rücklicht L","Rücklicht R"]
const REGIONS=[[0,10,14,18,22,28],[1,11,15,19,23,29],[2,16,26],[3,17,27],[4,12,24,30],[5,13,25,31],[6,8],[7,9,20,21]]
const SERVICE_TIME=2.5
var zones:=PackedFloat32Array()
var regional:=PackedFloat32Array()
var toe:=PackedFloat32Array([0.,0.,0.,0.])
var wheel:=PackedFloat32Array([0.,0.,0.,0.])
var contact_points:Array=[]
var contact_dirs:Array=[]
var revision:=0
var peak:=0.
var total:=0.
var power_loss:=0.
var grip_loss:=0.
var drag:=0.
var lamps:=1.
var worst:=0
var repair_left:=0.
var cooldown:=0.
var scrape_time:=0.
var last_point:=Vector3.ZERO
var last_end:=0
var last_side:=0
var last_shock:=0.
var breaks:=0
var count:=0
var model:=0

func _init():
	zones.resize(SHAPES.size())
	regional.resize(REGIONS.size())

func refresh():
	for i in REGIONS.size():
		var m:=0.
		for index in REGIONS[i]:m=maxf(m,zones[index])
		regional[i]=m
	peak=.0
	worst=0
	count=0
	var sum=0.
	for i in zones.size():
		sum+=zones[i]
		if zones[i]>peak:
			peak=zones[i]
			worst=i
		if zones[i]>.013:count+=1
	total=minf(1.,peak*.442+sum*.031+zones[8]*.058+zones[9]*.047)
	var motor=zones[9] if model in [0,3] else zones[8]
	var f=maxf(zones[6],maxf(zones[0],zones[1]))
	var r=maxf(zones[7],maxf(zones[4],zones[5]))
	var suspension=0.
	for i in 4:
		wheel[i]=zones[i+22]
		var side=1. if i%2==0 else -1.
		toe[i]=side*smoothstep(.3,.98,wheel[i])*(.026 if i<2 else .011)
		suspension=maxf(suspension,wheel[i])
	power_loss=.14*motor+.04*f+.025*r
	grip_loss=.045*suspension+.045*zones[20]+.012*r
	drag=.07*f+.12*r+.07*zones[8]+.03*maxf(zones[2],zones[3])
	lamps=1.-.425*(smoothstep(.26,.86,zones[28])+smoothstep(.26,.86,zones[29]))
	revision+=1

func clear():
	zones.fill(0.)
	contact_points.clear()
	contact_dirs.clear()
	repair_left=.0
	cooldown=.0
	scrape_time=.0
	breaks=0
	last_shock=.0
	refresh()

func add(index:int,how_much:float):
	if how_much<=.011:return
	var old=zones[index]
	zones[index]=clampf(old+how_much*(1.-old*.62),.0,1.)

func strike(spec,point:Vector3,direction:Vector2,speed:float,tangential:float,wall:bool)->bool:
	if repair_left>.0:return false
	model=spec.id
	if speed<.82 and tangential<4.2:return false
	var x=clampf(point.x/spec.body.x,-1.,1.)
	var fore=clampf(-point.z/spec.body.y,-1.,1.)
	if cooldown>0. and last_point.distance_to(point)<1.07 and speed<maxf(2.8,last_shock*1.58):
		return false
	if cooldown>.11 and speed<1.27:return false
	var side=1 if x>=0. else 0
	var rear=fore<0.
	var end=4 if rear else 0
	var mid=7 if rear else 6
	var corner=absf(fore)
	var lat=absf(x)
	var transverse=absf(direction.x)
	var center=1.-smoothstep(.06,.753,lat)
	var nose=smoothstep(.52,.98,corner)
	var shunt=1.-transverse
	var scrape=clampf(tangential/48.,0.,1.)
	# A touch leaves a scratch, a real crash bends metal. Damage grows faster
	# than the speed of the impact, as the energy does.
	var severity=clampf(pow(maxf(.0,speed-.23)/23.,1.3),.0,1.1)
	var strike_force=clampf(severity+.04*scrape+(.022 if wall else .010),.014,1.1)
	var panel=clampf(severity*.91+scrape*.085,.0,1.02)
	var intrusion=smoothstep(.17,1.18,strike_force)
	var strong=smoothstep(.28,1.06,strike_force)
	var flank=transverse*smoothstep(.25,.91,lat)
	if speed<.92:
		if scrape_time>.0:return false
		scrape_time=.462
		strike_force*=.49
	var high=smoothstep(.18,.92,corner)
	var zone=side+end
	# Local crushing spreads into adjacent structures only with increased intrusion.
	if corner>.35:
		add(zone,strike_force*high*(.59+.51*lat))
		add(end+1-side,strike_force*.61*center*high)
		add(mid,strike_force*nose*(.38+.71*center+.22*shunt))
		add(9 if rear else 8,nose*(strong*(.34+.63*center)+.204*strike_force))
		add((12 if rear else 10)+side,panel*(.846*high+.473*flank)*(.47+.62*lat))
		add((12 if rear else 10)+1-side,panel*.36*high*center)
		add((30 if rear else 28)+side,nose*strike_force*(.511+.686*lat))
		add((30 if rear else 28)+1-side,nose*strike_force*.658*center)
		if rear:
			add(20,strong*high*(.61+.458*shunt))
			add(21,high*intrusion*.722)
		else:
			add(14+side,strong*high*(.853+.243*shunt))
			add(15-side,strong*high*(.133+.469*center))
	var door=flank*(1.-smoothstep(.12,.693,corner))
	var side_stress=clampf(door+.48*flank*high,.0,1.)
	add(2+side,panel*side_stress)
	add(26+side,panel*(door*.84+.324*flank))
	add(16+side,strong*door*.91)
	var near_mirror=1.-smoothstep(.13,.78,absf(fore-.21))
	add(18+side,(panel*1.28+.134*scrape)*flank*maxf(near_mirror,.3 if wall else .0))
	var axle=spec.wb*.5/spec.body.y
	var dist_to_wheel=absf(corner-axle)
	var rim=1.-smoothstep(.048,.385,dist_to_wheel)
	add((24 if rear else 22)+side,lat*(.933*rim*flank*panel+.42*nose*intrusion))
	if wall and flank>.36:
		# A grazing barrier leaves a travelling side scrape along the direction of motion.
		add(2+side,flank*scrape*.143)
		add(26+side,flank*scrape*.13)
		add(18+side,flank*scrape*.347)
		if corner>.47:
			add((0 if rear else 4)+side,flank*scrape*.077)
	if speed>23. and shunt>.52:
		add(9 if rear else 8,.21)
		add(21 if rear else 14+side,.156)
	last_point=point
	last_end=end
	last_side=side
	last_shock=speed
	cooldown=.219
	contact_points.push_front(Vector4(point.x,point.y,point.z,minf(1.,panel)))
	contact_dirs.push_front(Vector3(direction.x,.0,-direction.y).normalized())
	if contact_points.size()>10:
		contact_points.pop_back()
		contact_dirs.pop_back()
	refresh()
	return true
