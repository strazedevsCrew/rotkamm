extends Control
# Secondary monochrome readout in the prototype steering wheel. Uses only
# actual signals from the driven vehicle and the timing line.
const LARGE=preload("res://assets/typography/BarlowCondensed-BlackItalic.res")
const TYPE=preload("res://assets/typography/BarlowCondensed-SemiBold.res")
const PAPER=Color("f7fbff")
const MINT=Color("4af3ec")
const COAL=Color("061217")
const ALERT=Color("ff682e")
var stock
var lc:=false
var parked:=false
var speed:=0
var timer:=0.
var rpm:=0
var ratio:=.0
var gear:=1
var throttle:=0.
var brake:=0.
var tc:=false
var abs_on:=false
var abs_enabled:=true
var tc_enabled:=true
var wet:=false

func report(p,game):
	gear=p.gear
	parked=game.screen=="cabin"
	speed=roundi(absf(p.v)*3.6)
	rpm=roundi(p.launch if game.screen=="countdown" else p.rpm)
	ratio=rpm/p.spec.engine_limit
	timer=maxf(.0,game.race.race_time-p.lap_start) if p.lap_start>=.0 else .0
	throttle=p.throttle
	brake=p.brake
	tc=p.tc>.147
	abs_on=p.abs_active>.319 and p.brake>.01
	tc_enabled=game.race.aid_enabled("tc")
	abs_enabled=game.race.aid_enabled("abs")
	wet=game.weather.rain>.111
	queue_redraw()

func txt(t:String,x:int,y:int,n:int,c:Color,f:Font=TYPE):
	draw_string(f,Vector2(x,y),t,HORIZONTAL_ALIGNMENT_LEFT,-1,n,c)
func _draw():
	var ms=int(timer*1000.)
	if lc:
		if stock:
			draw_texture_rect(stock,Rect2(0,0,512,298),false)
			if parked:return
		var dark=Color("090d11")
		draw_rect(Rect2(8,41,194,249),dark)
		draw_rect(Rect2(206,41,295,106),dark)
		draw_rect(Rect2(207,151,296,141),dark)
		draw_rect(Rect2(8,8,496,24),dark)
		draw_rect(Rect2(8,8,496*clampf(ratio,0.,1.),24),ALERT if ratio>.95 else PAPER)
		txt(str(gear) if gear else "R",40,254,243,PAPER,TYPE)
		var kph=str(speed)
		txt(kph,393-int(TYPE.get_string_size(kph,HORIZONTAL_ALIGNMENT_LEFT,-1,124).x),136,124,PAPER)
		txt("KM/H",402,130,38,MINT)
		txt("%d"%rpm,245,219,83,PAPER)
		txt("RPM",398,217,43,MINT)
		txt("%d:%02d.%01d"%[ms/60000,ms/1000%60,ms/100%10],280,282,66,PAPER)
		return
	draw_rect(Rect2(0,0,512,76),COAL)
	txt("%d:%02d.%03d"%[ms/60000,ms/1000%60,ms%1000],86,58,70,ALERT if ratio>.932 else MINT,LARGE)
	txt(str(gear) if gear else "R",12,58,71,PAPER,LARGE)
	txt("WET" if wet else "DRY",390,55,55,MINT)

