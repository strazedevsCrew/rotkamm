extends Control
# Instrument cluster of the E-Klasse. Blue theme with the gear in the middle,
# engine speed on the left, speed on the right. Every value is measured.
const DISPLAY=preload("res://assets/typography/BarlowCondensed-BlackItalic.res")
const TEXT=preload("res://assets/typography/BarlowCondensed-SemiBold.res")
const BOLD=preload("res://assets/typography/Barlow-Bold.res")
const WHITE=Color("f4f8ff")
const SOFT=Color("9db4cf")
const SKY=Color("2f8dff")
const RED=Color("ff3a2c")
const AMBER=Color("ffb03a")
const GREEN=Color("45e08a")
var rpm:=0.
var limit:=6900.
var gear:=1
var speed:=0.
var lap:=1
var laps:=3
var timer:=0.
var last:=0.
var place:=1
var field:=1
var throttle:=0.
var brake:=0.
var rain:=false
var damaged:=0.
var service:=0.
var aids:=[[true,false],[true,false],[true,false]]
var force:=Vector2.ZERO

func report(p,game):
	rpm=p.launch if game.screen=="countdown" or game.interrupted=="countdown" and game.paused else p.rpm
	if game.screen=="cabin":rpm=720.
	limit=p.spec.engine_limit
	gear=p.gear
	speed=absf(p.v)*3.6
	lap=mini(game.lap_count,p.laps+1)
	laps=game.lap_count
	timer=maxf(0.,game.race.race_time-p.lap_start) if p.lap_start>=0. else 0.
	last=p.last_lap
	place=game.race.place
	field=game.race.drivers.size()
	throttle=p.throttle
	brake=p.brake
	rain=game.weather.rain>.111
	damaged=p.damage.total
	service=p.damage.repair_left
	force=Vector2(p.lateral,p.accel)/9.81
	aids=[[game.race.aid_enabled("abs"),p.abs_active>.319 and p.brake>.01],[game.race.aid_enabled("tc"),p.tc>.141],[game.race.aid_enabled("esc"),p.esc_active>.044]]
	queue_redraw()

func txt(t:String,x:float,y:float,px:int,c:Color,font:Font=TEXT,align:=0.):
	var w=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(font,Vector2(x-w*align,y+font.get_ascent(px)),t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

# One dial: ring, ticks with numbers, filled sweep and a pointer.
func dial(c:Vector2,r:float,value:float,top:float,unit:float,step:int,warn:float,name_:String):
	const A0=2.443
	const SPAN=4.538
	draw_circle(c,r+11.,Color("050d1c"),true,-1.,true)
	draw_arc(c,r+9.,0.,TAU,96,Color("274c7c"),2.,true)
	var f=clampf(value/top,0.,1.)
	draw_arc(c,r-9.,A0,A0+SPAN,80,Color("10233f"),17.,true)
	if f>.002:
		var n=maxi(2,int(70.*f))
		for i in n:
			var a=A0+SPAN*f*i/n
			var col=SKY.lerp(Color("9fe0ff"),float(i)/n) if value<warn else RED
			draw_arc(c,r-9.,a,a+SPAN*f/n+.006,3,col,17.,true)
	if warn<top:draw_arc(c,r+3.,A0+SPAN*warn/top,A0+SPAN,18,RED,4.,true)
	var count=int(top/step)
	for i in count+1:
		var dir=Vector2.from_angle(A0+SPAN*i*step/top)
		draw_line(c+dir*(r-19.),c+dir*(r-2.),WHITE,2.5,true)
		var at=c+dir*(r-41.)
		txt(str(roundi(i*step/unit)),at.x,at.y-17.,25,WHITE,TEXT,.5)
	var tip=Vector2.from_angle(A0+SPAN*f)
	draw_line(c+tip*(r-62.),c+tip*(r+2.),WHITE if value<warn else RED,5.,true)
	txt(name_,c.x,c.y+r*.60,22,SOFT,TEXT,.5)

func clock(t:float)->String:
	var ms=int(t*1000.)
	return "%d:%02d.%03d"%[ms/60000,ms/1000%60,ms%1000]

func _draw():
	var w=size.x
	var h=size.y
	for i in 20:
		var k=i/19.
		draw_rect(Rect2(0,h*i/20.,w,h/20.+1.),Color("020611").lerp(Color("0a2d63"),pow(k,1.7)))
	# Light lines running towards the horizon between the dials.
	for i in 9:
		var x=(i-4)/4.
		draw_line(Vector2(w*.5+x*42.,128.),Vector2(w*.5+x*330.,h),Color(.25,.56,1.,.20),2.,true)
	draw_line(Vector2(330,128),Vector2(w-330,128),Color(.45,.72,1.,.55),2.,true)
	var hot=rpm>limit*.934
	dial(Vector2(182,193),160.,rpm,8000.,1000.,1000,limit*.93,"x1000/min")
	dial(Vector2(w-182,193),160.,speed,320.,1.,40,1e6,"km/h")
	txt("%d"%roundi(rpm/10.) + "0" if rpm>5. else "0",182,163,52,RED if hot else WHITE,BOLD,.5)
	txt(str(roundi(speed)),w-182,151,76,WHITE,BOLD,.5)
	# Middle: gear, race position, lap.
	txt("P %d/%d"%[place,field],376,18,38,WHITE,BOLD)
	txt("RUNDE %d/%d"%[lap,laps],w-376,18,38,WHITE,BOLD,1.)
	txt("%s"%clock(timer),w*.5,68,50,WHITE,BOLD,.5)
	var box=Rect2(w*.5-71,142,142,154)
	draw_rect(box,RED if hot else Color(.02,.06,.13,.86))
	draw_rect(box,RED if hot else SKY,false,3.)
	txt(str(gear) if gear>0 else "R",w*.5-3.,122,164,WHITE,DISPLAY,.5)
	# G force, throttle and brake beside it.
	var c=Vector2(w*.5-138,220)
	draw_circle(c,43.,Color(.02,.06,.13,.7),true,-1.,true)
	for r in [21.5,43.]:draw_arc(c,r,0.,TAU,40,Color(.5,.7,1.,.5),1.6,true)
	draw_circle(c+Vector2(-force.x,force.y).limit_length(2.)*21.5,7.,AMBER,true,-1.,true)
	txt("G",c.x,c.y+44.,22,SOFT,TEXT,.5)
	for i in 2:
		var x=w*.5+104.+i*38.
		draw_rect(Rect2(x,177,24,86),Color(.02,.06,.13,.8))
		var f=clampf([throttle,brake][i],0.,1.)
		draw_rect(Rect2(x,263-86.*f,24,86.*f),[GREEN,RED][i])
	txt("GAS",w*.5+116.,264,19,SOFT,TEXT,.5)
	txt("BR",w*.5+154.,264,19,SOFT,TEXT,.5)
	# Lower line with warning lamps.
	draw_rect(Rect2(0,358,w,42),Color(.01,.02,.05,.8))
	for i in 3:
		var on=aids[i][0]
		var col=(AMBER if aids[i][1] else GREEN) if on else Color("5d6c80")
		txt(["ABS","TC","ESC"][i]+("" if on else " OFF"),350.+i*96.,362,27,col,BOLD)
	if service>0.:txt(("BOX %.1f s"%service).replace(".",","),w-350.,362,27,AMBER,BOLD,1.)
	elif damaged>.001:txt("SCHADEN %d %%"%maxi(1,roundi(damaged*100.)),w-350.,362,27,RED if damaged>.41 else AMBER,BOLD,1.)
	else:txt("NASS" if rain else "TROCKEN",w-350.,362,27,Color("7cc8ff") if rain else SOFT,BOLD,1.)
	txt("LETZTE  "+(clock(last) if last>0. else "-:--.---"),w*.5,308,31,SOFT,TEXT,.5)
