extends RefCounted

# How two hands turn the wheel of the saloon. Each hand carries the wheel through a comfortable
# range on its own side. Then it lets go, swings back and takes a new hold while the
# other one keeps turning. Back at the centre both return to the spokes. Every hand
# is seen as a right hand: positive angles carry it up and over the wheel.
const UP=1.42
const DOWN=-1.02
# Further than this the rim slips through a loosened hand.
const LAST_UP=1.72
const LAST_DOWN=-1.60
const SALOON_RATIO=16.4
var hands:=[]
var last:=0.
var speed:=0.
var count_taken:=0

func _init():
	for i in 2:hands.append({})
	reset()

func reset(angle:=0.):
	last=angle
	speed=0.
	for i in 2:
		hands[i]={"at":angle*(-1. if i==0 else 1.),"mark":0.,"lift":0.,"time":1.,"span":.2,"from":0.,"way":0.,"slip":0.,"calm":0.,"squeeze":0.,"mood":0.}

func advance(angle:float,dt:float):
	if dt<=0.:return
	# Short steps: the change of hands must not depend on the picture rate.
	var count=maxi(1,ceili(dt*120.))
	var h=dt/float(count)
	var start=last
	var rate=clampf((angle-start)/dt,-16.,16.)
	for j in count:
		last=lerpf(start,angle,float(j+1)/count)
		speed=lerpf(speed,rate,1.-exp(-h*24.))
		for i in 2:
			var s=-1. if i==0 else 1.
			step(hands[i],hands[1-i],last*s,speed*s,h)

func step(a:Dictionary,other:Dictionary,turn:float,v:float,dt:float):
	a.squeeze=maxf(0.,a.squeeze-dt*4.5)
	a.slip=maxf(0.,a.slip-dt*5.)
	a.calm=a.calm+dt if absf(v)<.7 else 0.
	if a.time<1.:
		a.time=minf(1.,a.time+dt/a.span)
		# The opening hand still follows the rim for a moment.
		a.from=clampf(a.from+v*dt*maxf(0.,1.-a.time*3.5),LAST_DOWN,LAST_UP)
		var k=clampf((a.time-.10)/.84,0.,1.)
		k=k*k*k*(10.-15.*k+6.*k*k)
		# The wheel may turn back meanwhile. The hand then takes the rim where it can reach it.
		var goal=turn-a.mark
		if goal>UP-.12 or goal<DOWN+.12:a.mark=turn-clampf(goal,DOWN+.12,UP-.12)
		a.at=lerpf(a.from,turn-a.mark,k)
		# The hand peels off quickly and settles slowly.
		a.lift=pow(sin(PI*pow(a.time,.74)),1.25)*a.way
		if a.time>=1.:
			a.lift=0.
			a.squeeze=1.
		return
	a.at=turn-a.mark
	if a.at>LAST_UP or a.at<LAST_DOWN:
		a.at=clampf(a.at,LAST_DOWN,LAST_UP)
		a.mark=turn-a.at
		a.slip=1.
	a.lift=0.
	if other.time>=1.:
		var ahead=turn+v*.16
		var early=clampf(v*.045,-.35,.35)
		var out=a.at+early>UP and v>-.4 or a.at+early<DOWN and v<.4
		var near=ahead>DOWN*.80 and ahead<UP*.72
		var home=a.mark!=0. and near and (a.calm>.20 or absf(ahead)<absf(turn) and absf(turn)<.95)
		if home or out and absf(v)>.25:take(a,turn,v,home or near)

func take(a:Dictionary,turn:float,v:float,home:bool):
	# No two changes are alike: reach and pace vary a little from one to the next.
	count_taken+=1
	a.mood=fposmod(sin(count_taken*12.9898)*43758.5453,1.)*2.-1.
	a.span=clampf((.42-.016*absf(v))*(1.+.13*a.mood),.245,.44)
	a.from=a.at
	a.time=0.
	if home:a.mark=0.
	else:
		# A hand going over the top takes the rim low again, one going down takes it high.
		var goal=(-.42 if a.at>0. else .86)+.11*a.mood
		a.mark=turn+v*a.span-goal
	a.way=clampf(.38+.45*absf(turn-a.mark-a.from),.38,1.)

# One hand at least is closed around the rim.
func held(i:int)->bool:return hands[i].time>=1.
func home(i:int)->bool:return hands[i].mark==0. and hands[i].time>=1.

# How far the steering wheel is turned. A short race yoke has less travel at large
# road-wheel angles, the saloon shows its full travel up to the stop.
static func turn_of(p)->float:
	if p.direct_wheel:return -p.steer*p.rack_limit*p.spec.steering_ratio
	# The saloon turns its wheel like the real car, almost one and a half times round to each side.
	var saloon=p.spec.id==5
	var a:float=-p.wheel_angle*(SALOON_RATIO if saloon else p.spec.steering_ratio)
	var free=6.4 if saloon else .961
	var more=2.3 if saloon else .865
	return a if absf(a)<=free else signf(a)*(free+more*tanh((absf(a)-free)/more))
