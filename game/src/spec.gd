extends RefCounted
# Game tuning data in SI units. The five body shells use distinct underpinnings.
const NAMES=["Vela GT","Orsa 8","Kiro RS","MIXAR Vanta 63","LC-GT3"]
const FILES=["vela","orsa","kiro","vanta","lcgt3"]
const LAYOUT=["Mittelmotor   /   Heckantrieb","Frontmotor   /   Heckantrieb","Turbo   /   Allradantrieb","V6 Biturbo   /   Heckantrieb","V8 Frontmotor   /   Heckantrieb"]
const TITLE=["VELA  GT","ORSA  8","KIRO  RS","VANTA  63","LC-GT3"]
const LC=4
var id:int
var mass:float
var wb:float
var track_w:float
var front_fraction:float
var radius:float
var front_radius:float
var body:Vector2
var inertia:float
var cg_height:float
var front_length:float
var rear_length:float
var center_offset:float
var max_power:float
var drive_front:float
var steering_ratio:float
var mu:float
var down:float
var air_drag:float
var brake_balance:float
var brake_limit:float
var spring:float
var gears:PackedFloat32Array
var engine_limit:float
var front_stiffness:float
var rear_stiffness:float
var k_under:float
var top:float
func _init(type:int=0):
	id=clampi(type,0,NAMES.size()-1)
	mass=[1370.,1520.,1345.,1036.,1336.][id]
	wb=[2.766,2.857,2.624,2.95,2.7][id]
	track_w=[1.677,1.661,1.589,1.68,1.695][id]
	radius=[.353,.353,.331,.355,.3525][id]
	front_radius=.34 if id==LC else radius
	body=[Vector2(1.984,4.573),Vector2(1.964,4.855),Vector2(1.897,4.308),Vector2(2.044,4.914),Vector2(2.048,4.582)][id]*.5
	cg_height=[.421,.469,.487,.334,.424][id]
	front_fraction=[.432,.522,.569,.451,.521][id]
	front_length=(1.-front_fraction)*wb
	rear_length=front_fraction*wb
	center_offset=front_length-wb*.5+(.125 if id==3 else .0)
	inertia=mass*[1.45,1.755,1.285,1.527,1.485][id]
	max_power=[434000.,470000.,359000.,517000.,447000.][id]
	drive_front=[0.,0.,.397,0.,0.][id]
	mu=[1.361,1.327,1.299,1.457,1.382][id]
	down=[1.198,.791,.887,2.344,1.453][id]
	air_drag=[.448,.471,.512,.588,.539][id]
	brake_balance=[.578,.625,.655,.569,.588][id]
	brake_limit=[17.6,17.4,16.9,21.6,17.9][id]
	spring=[14.3,12.7,13.8,17.8,14.8][id]
	front_stiffness=[12.15,12.41,12.62,13.07,12.49][id]
	rear_stiffness=[16.16,16.33,16.36,17.26,16.51][id]
	k_under=[.0012,.0014,.0016,.00113,.00132][id]
	steering_ratio=[12.9,13.5,12.4,11.1,12.2][id]
	gears=PackedFloat32Array([[0.,22.9,34.,45.,57.7,71.,87.9],[0.,24.6,36.,48.,61.2,73.5,89.3],[0.,20.2,30.,40.1,51.,63.,76.2],[0.,24.4,37.1,50.2,63.,77.,93.4],[0.,22.2,32.1,43.6,55.8,68.1,84.8]][id])
	engine_limit=[8650.,7940.,8170.,9110.,7930.][id]
	top=gears[6]*.997

func steering_limit(v:float)->float:
	# Handwheel travel is limited at speed for short keyboard taps, independent of track geometry.
	var speed=absf(v)
	return atan(wb*16.76/(speed*speed+85.))+.041+.003*smoothstep(14.,42.,speed)
