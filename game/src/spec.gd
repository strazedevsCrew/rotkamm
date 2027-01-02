extends RefCounted
# Game tuning data in SI units. The six body shells use distinct underpinnings.
const NAMES=["Vela GT","Orsa 8","Kiro RS","MIXAR Vanta 63","LC-GT3","E-Klasse"]
const FILES=["vela","orsa","kiro","vanta","lcgt3","eklasse"]
const LAYOUT=["Mittelmotor   /   Heckantrieb","Frontmotor   /   Heckantrieb","Turbo   /   Allradantrieb","V6 Biturbo   /   Heckantrieb","V8 Frontmotor   /   Heckantrieb","E 220 d Limousine   /   Allradantrieb"]
const TITLE=["VELA  GT","ORSA  8","KIRO  RS","VANTA  63","LC-GT3","E-KLASSE"]
const LC=4
const ROAD=5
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
	mass=[1370.,1520.,1345.,1036.,1336.,1660.][id]
	wb=[2.766,2.857,2.624,2.95,2.7,2.961][id]
	track_w=[1.677,1.661,1.589,1.68,1.695,1.612][id]
	radius=[.353,.353,.331,.355,.3525,.352][id]
	front_radius=.34 if id==LC else radius
	body=[Vector2(1.984,4.573),Vector2(1.964,4.855),Vector2(1.897,4.308),Vector2(2.044,4.914),Vector2(2.048,4.582),Vector2(1.88,4.949)][id]*.5
	cg_height=[.421,.469,.487,.334,.424,.492][id]
	front_fraction=[.432,.522,.569,.451,.521,.531][id]
	front_length=(1.-front_fraction)*wb
	rear_length=front_fraction*wb
	center_offset=front_length-wb*.5+(.125 if id==3 else (-.17 if id==ROAD else .0))
	inertia=mass*[1.45,1.755,1.285,1.527,1.485,1.79][id]
	max_power=[434000.,470000.,359000.,517000.,447000.,452000.][id]
	drive_front=[0.,0.,.397,0.,0.,.38][id]
	# Tyres and downforce follow measured lateral g: GT cars about 1.6 g slow and
	# 2 g at 200 km/h on slicks, the saloon on semi slicks about 1.45 g.
	mu=[1.63,1.60,1.57,1.62,1.65,1.55][id]
	down=[2.35,1.95,2.05,3.60,2.65,.95][id]
	air_drag=[.448,.471,.512,.588,.539,.462][id]
	brake_balance=[.578,.625,.655,.569,.588,.634][id]
	brake_limit=[22.6,21.9,21.5,27.,23.,20.5][id]
	spring=[14.3,12.7,13.8,17.8,14.8,12.3][id]
	front_stiffness=[12.15,12.41,12.62,13.07,12.49,12.43][id]
	rear_stiffness=[16.16,16.33,16.36,17.26,16.51,16.48][id]
	k_under=[.0012,.0014,.0016,.00113,.00132,.0015][id]
	steering_ratio=[12.9,13.5,12.4,11.1,12.2,12.0][id]
	gears=PackedFloat32Array([[0.,22.9,34.,45.,57.7,71.,87.9],[0.,24.6,36.,48.,61.2,73.5,89.3],[0.,20.2,30.,40.1,51.,63.,76.2],[0.,24.4,37.1,50.2,63.,77.,93.4],[0.,22.2,32.1,43.6,55.8,68.1,84.8],[0.,21.9,32.8,44.2,56.2,68.9,83.6]][id])
	engine_limit=[8650.,7940.,8170.,9110.,7930.,6900.][id]
	top=gears[6]*.997

func steering_limit(v:float)->float:
	# Handwheel travel is limited at speed for short keyboard taps, independent of track geometry.
	var speed=absf(v)
	return atan(wb*19.4/(speed*speed+85.))+.041+.003*smoothstep(14.,42.,speed)
