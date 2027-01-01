extends Control
# Instrument display painted onto the actual LCD surface in the 3D cockpit.
const DISPLAY=preload("res://assets/typography/BarlowCondensed-BlackItalic.res")
const TEXT=preload("res://assets/typography/BarlowCondensed-SemiBold.res")
const BOLD=preload("res://assets/typography/Barlow-Bold.res")
const LIME=Color("daff34")
const WHITE=Color("f7fbff")
const GRAY=Color("9fb5bb")
const RED=Color("ff4923")
const ORANGE=Color("ffab2d")
const BG=Color("050b12")
var rpm:=0.
var gear:=1
var speed:=0
var wet:=false
var lap:=1
var lap_count:=3
var tc:=false
var abs_light:=false
var model_name:=""
var limit_rpm:=8500.
var abs_enabled:=true
var tc_enabled:=true
var esc_enabled:=true
var esc_light:=false
var damaged:=0.
var service:=0.
var inputs:=Vector2.ZERO
var timer:=.0
var lc:=false
var stock
var parked:=false
var tread=PackedFloat32Array([1.,1.,1.,1.])
var bias:=0.
var previous:=.0

func update_dash(p,game):
	rpm=p.launch if game.screen=="countdown" or game.interrupted=="countdown" and game.paused else p.rpm
	gear=p.gear
	if lc:
		parked=game.screen=="cabin"
		bias=p.spec.brake_balance
		previous=p.last_lap
		for i in 4:tread[i]=1.-p.pit.wear[i]
	speed=roundi(absf(p.v)*3.6)
	wet=game.weather.rain>.111
	lap=mini(game.lap_count,p.laps+1)
	lap_count=game.lap_count
	tc=p.tc>.141
	abs_light=p.abs_active>.319 and p.brake>.01
	abs_enabled=game.race.aid_enabled("abs")
	tc_enabled=game.race.aid_enabled("tc")
	esc_enabled=game.race.aid_enabled("esc")
	esc_light=p.esc_active>.044
	model_name=p.spec.TITLE[p.spec.id]
	limit_rpm=p.spec.engine_limit
	damaged=p.damage.total
	service=p.damage.repair_left
	inputs=Vector2(p.throttle,p.brake)
	timer=maxf(.0,game.race.race_time-p.lap_start) if p.lap_start>=.0 else .0
	queue_redraw()

func txt(t:String,x:float,y:float,size_px:int,c:Color,font:Font=TEXT,align:=0.):
	var w=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px).x
	draw_string(font,Vector2(x-w*align,y+font.get_ascent(size_px)),t,HORIZONTAL_ALIGNMENT_LEFT,-1,size_px,c)
func bar(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)
func system_light(label:String,x:float,enabled:bool,working:bool):
	var col=(ORANGE if working else Color("69edbe")) if enabled else Color("53637b")
	bar(x,407,118,63,col if working else Color("102538"))
	bar(x,407,118,5,col)
	txt(label,x+59,404,54,BG if working else col,TEXT,.5)

func lc_page():
	# Preserve the original parked LCD pages. While driving, put measured
	# values in the same colour-coded tiles, including all four tyre profiles.
	if parked and stock:
		draw_texture_rect(stock,Rect2(0,0,640,480),false)
		return
	const DARK=Color("090d11")
	const TURQ=Color("48cbd4")
	bar(0,0,640,480,Color.BLACK)
	for x in [10,325]:bar(x,10,305,112,DARK)
	txt("KM/H",19,37,48,TURQ)
	txt(str(speed),305,1,93,WHITE,BOLD,1.)
	txt("LAPS",335,38,53,TURQ)
	txt("%d/%d"%[lap,lap_count],615,22,72,WHITE,BOLD,1.)
	for i in 4:
		var col=i%2
		var x=10+col*276
		var y=132+122*(i/2)
		bar(x,y,122,112,Color("33df78") if tread[i]>.36 else (ORANGE if tread[i]>.18 else RED))
		txt(str(roundi(100.*tread[i])),x+61,y+3,84,BG,TEXT,.5)
		var xx=419+col*110
		bar(xx,y,101,112,DARK)
		bar(xx,y,101,42,[Color("104b9d"),ORANGE,Color("9d210f"),Color("34ab6a")][i])
		txt(["TC","ABS","MAP","BB"][i],xx+50,y-4,38,WHITE if i%2==0 else BG,BOLD,.5)
		txt(["ON" if tc_enabled else "OFF","ON" if abs_enabled else "OFF","1","%.1f"%(100.*bias)][i],xx+50,y+41,49,WHITE,TEXT,.5)
	bar(140,132,138,234,DARK)
	txt("VL  VR",209,164,45,WHITE,TEXT,.5)
	txt("%",209,220,43,TURQ,BOLD,.5)
	txt("HL  HR",209,284,45,WHITE,TEXT,.5)
	bar(10,376,620,94,DARK)
	txt("L    %d    LAST"%lap,20,385,57,TURQ,BOLD)
	var ms=int(previous*1000.)
	txt("%d:%02d.%03d"%[ms/60000,ms/1000%60,ms%1000] if ms>0 else "–:––.–––",610,376,69,WHITE,TEXT,1.)

func _draw():
	if lc:
		lc_page()
		return
	const COOL=Color("69ceff")
	const TRACE=Color("40627e")
	const BLUE=Color("102a43")
	bar(0,0,960,492,Color("020814"))
	var limit=rpm>limit_rpm*.934
	var ratio=clampf(rpm/limit_rpm,0.,1.)
	for i in 23:
		var col=Color("20364a")
		if i<roundi(ratio*23.):col=Color("53f0ac") if i<14 else (Color("ffb329") if i<19 else RED)
		bar(22+i*40,13,35,38,RED if limit else col)
	bar(21,62,307,47,BLUE)
	bar(632,62,307,47,BLUE)
	txt("KM/H",173,57,43,COOL,BOLD,.5)
	txt("U/MIN",784,57,43,COOL,BOLD,.5)
	txt(str(speed),168,86,174,WHITE,DISPLAY,.5)
	bar(346,62,268,298,Color("fc3c26") if limit else Color("f1f7ff"))
	txt(str(gear) if gear else "R",473,10,326,Color("041426"),DISPLAY,.5)
	bar(346,305,268,55,RED if limit else Color("8bddff"))
	txt("GEAR",480,299,49,BG,BOLD,.5)
	txt("%d"%(roundi(rpm/10.)*10),780,108,124,RED if limit else WHITE,DISPLAY,.5)
	txt("LAP   %d / %d"%[lap,lap_count],781,251,68,COOL,BOLD,.5)
	for i in 2:
		var y=286+41*i
		bar(22,y,302,26,BLUE)
		bar(22,y,302*clampf(inputs[i],0.,1.),26,Color("53f0ac") if i==0 else RED)
	bar(21,380,918,4,TRACE)
	system_light("ABS",21,abs_enabled,abs_light)
	system_light("TC",149,tc_enabled,tc)
	system_light("ESC",277,esc_enabled,esc_light)
	txt("WET" if wet else "DRY",487,400,54,COOL if wet else WHITE,BOLD,.5)
	if service>0.:
		txt(("BOX   %.1f"%service).replace(".",","),927,390,69,ORANGE,BOLD,1.)
	elif damaged>.001:
		txt("DMG   %d %%"%maxi(1,roundi(damaged*100)),927,390,65,RED if damaged>.41 else ORANGE,BOLD,1.)
	else:
		var ms=int(timer*1000.)
		txt("%d:%02d.%03d"%[ms/60000,ms/1000%60,ms%1000],935,382,81,WHITE,TEXT,1.)
