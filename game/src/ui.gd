extends Control

# All menus, HUD instruments and icons are native vector drawing and text.
const BOLD=preload("res://assets/typography/Barlow-Bold.res")
const TEXT=preload("res://assets/typography/Barlow-Medium.res")
const BOLDI=preload("res://assets/typography/Barlow-Bold.res")
const TALL=preload("res://assets/typography/BarlowCondensed-SemiBold.res")
const RACE=TALL
const DISPLAY=TALL
# Black, grey and one red. Status uses white for good, amber for a warning, the bright red for trouble.
const WHITE=Color("f6f6f7")
const INK=Color("0a0a0c")
const ACCENT=Color("e0142c")
const ACCENT_UP=Color("f5283f")
const ACCENT_TEXT=Color("ff5063")
const GOOD=Color("eceef1")
const SUB=Color("b2b4ba")
const PALE=Color("d3d5d9")
const MUTED=Color("8b8e96")
const AMBER=Color("ffb347")
const RED=Color("ff4a4f")
const PANEL=Color("131417e6")
const TILE=Color("25272cf2")
const RULE=Color("ffffff17")
const GAUGE=Color("0c0d0fd6")
const FOCUS=Color("e0142c38")
const WEATHERS=["Sonne","Regen","Starkregen"]
const LEVELS=["Einsteiger","Sport","Profi"]
const QUALITY=["Leistung","Hoch","Ultra"]
const R_TYPES=["Rennen","Zeitfahren"]
const MENU_KEYS=["cabin","online","holding","race","pause","wheel","bindings","graphics","help","finish","quit","inspect"]
var game
var hits:Array=[]
var mouse_at=Vector2(-1.,-1.)
var hover:=""
var selected:=""
var keyboard:=true
var s:=1.
var shift:=Vector2.ZERO
var hud_offset:=Vector2.ZERO
var map_points:=PackedVector2Array()
var preview_points:=PackedVector2Array()
var map_w:=0.
var map_h:=0.
var map_s:=1.
var map_org:=Vector2.ZERO
var map_min:=Vector2.ZERO
var label_shadow:=Color(.01,.02,.026,.64)
var ticker:=0.
var history_focus:=""
var pad:=false
var next_select:=""
var anim:=0.0
var shape:=StyleBoxFlat.new()
var page:=0
var card
var card_id:=-1
const PAGE_NAMES=["BILD","FAHREN","SPIEL"]
const PAGES=[["resolution","fsr","quality","rays","fog","gi","ssr","shadows","clouds","bloom"],
	["abs","tc","esc","brake_help","manual","mechanical","motion","hands"],
	["volume","fullscreen","show_rate","updates"]]

func begin(g):
	game=g
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_prepare()
	select_default()

func map_prepare():
	map_points.clear()
	var course=game.course
	var lo=Vector2(1e6,1e6)
	var hi=Vector2(-1e6,-1e6)
	for p in course.center:
		lo=lo.min(Vector2(p.x,p.z))
		hi=hi.max(Vector2(p.x,p.z))
	map_min=lo
	map_s=minf(212./(hi.y-lo.y),254./(hi.x-lo.x))
	map_w=(hi.x-lo.x)*map_s
	map_h=(hi.y-lo.y)*map_s
	map_org=Vector2(55.,824.-map_h)
	for i in range(0,course.count,28 if course.ring else 18):
		var p=course.center[i]
		map_points.append(map_org+(Vector2(p.x,p.z)-map_min)*map_s)
	map_points.append(map_points[0])
	# Fit the same racing line into the track selector once per course.
	preview_points.clear()
	var scale_factor=minf(122./map_w,82./map_h)
	var mid=map_org+Vector2(map_w,map_h)*.5
	for point in map_points:
		preview_points.append(Vector2(478,327)+(point-mid)*scale_factor)

func _process(d:float):
	if !game:return
	ticker+=d
	anim=minf(1.,anim+d*5.)
	queue_redraw()

func select_default():
	hits.clear()
	queue_redraw()
	anim=.0
	hover=""
	keyboard=true
	var options=available()
	selected=options[0] if options.size() else ""
	if game.screen=="race":selected="start"
	if game.screen=="quit":selected="cancel"

func available()->Array:
	if !game:return []
	match game.screen:
		"cabin":return ["seat_start","model","seat_center","back"]
		"online":return game.net.actions(game.updater)
		"holding":return ["room_leave"]
		"race":
			if game.mode==0:return ["track","mode","weather","laps","skill","start","pit","model","paint","cockpit","cabin","online","settings","help","wheel","update","quit"]
			return ["track","mode","weather","laps","start","pit","model","paint","cockpit","cabin","online","settings","help","wheel","update","quit"]
		"pause":
			if game.net.live():return ["resume","repair","room_leave"] if can_repair() else ["resume","room_leave"]
			if game.race.player.pit.working():return ["resume","weather","restart","home","settings","help","wheel"]
			if can_repair():return ["resume","weather","inspect","repair","restart","home","settings","help","wheel"]
			return ["resume","weather","inspect","restart","home","settings","help","wheel"]
		"inspect":return ["back","parts","repair"] if can_repair() else ["back","parts"]
		"graphics":return PAGES[page]+["back"]
		"wheel":
			if game.rig.step>=0:return ["rig_calibrate","back"]
			return ["rig_calibrate","rig_bindings","rig_toggle","rig_lock","rig_center","rig_pedal","rig_ff","rig_direction","rig_scan","back"]
		"bindings":
			var rows=[]
			if game.rig.listening=="":
				for key in game.rig.ACTIONS:rows.append("rig_key_"+key)
			rows.append("back")
			return rows
		"help":return ["back","lc_credit","wheel"]
		"finish":
			if game.net.live():return ["room_again","room_leave"] if game.net.room.owner else ["room_leave"]
			return ["restart","home"]
		"quit":return ["cancel","exit"]
	return []

func navigate(dir:int):
	var buttons=available()
	if !buttons.size():return
	keyboard=true
	selected=buttons[posmod(buttons.find(selected)+dir,buttons.size())]
	game.sfx.cue("select",.26)

func use_selected(dir:int=1):
	keyboard=true
	if selected!="":game.action(selected,dir)

func pointer(pos:Vector2,click:bool,button:int=1):
	mouse_at=(pos-shift)/s
	var last=hover
	hover=""
	for i in range(hits.size()-1,-1,-1):
		var hit=hits[i]
		if hit[0].has_point(mouse_at):
			hover=hit[1]
			if click:
				keyboard=false
				var step=hit[2]
				if button==MOUSE_BUTTON_RIGHT or button==MOUSE_BUTTON_WHEEL_DOWN:step=-1
				if button==MOUSE_BUTTON_WHEEL_UP:step=1
				if button in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_RIGHT] and !hover.begins_with("rig_") and !hover in ["track","parts","model","mode","laps","skill","weather","quality","resolution","fsr","fog","motion","volume","paint"]:return
				if hover.begins_with("paint_"):
					game.set_paint(int(hover.substr(6)))
				else:game.action(hover,step)
			break
	if !click and game.screen in MENU_KEYS:
		keyboard=false
		if hover!=last and hover!="":game.sfx.cue("select",.144)
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hover!="" else Input.CURSOR_ARROW)

func register(key:String,r:Rect2,dir:int=1):
	hits.append([r,key,dir])

func active(key:String)->bool:
	return (selected==key and keyboard) or (hover==key and !keyboard)

func text_w(font:Font,sz:int,t:String)->float:
	return font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x

func txt(t:String,x:float,y:float,sz:int=21,c:Color=WHITE,font:Font=BOLD,align:int=0,shadow:=false):
	var off=0.
	if align!=0:off=text_w(font,sz,t)*(-.5 if align==1 else -1.)
	var p=Vector2(roundf(x+off),roundf(y+font.get_ascent(sz)))
	if shadow:draw_string(font,p+Vector2(1.,2.),t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,label_shadow)
	draw_string(font,p,t,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,c)

func stamp(t:String,x:float,y:float,sz:int,c:Color=SUB,space:float=1.98,font:Font=BOLD):
	for ch in t:
		txt(ch,x,y,sz,c,font)
		x+=text_w(font,sz,ch)+space

func line(x1:float,y1:float,x2:float,y2:float,c:Color,th:float=1.):
	draw_line(Vector2(x1,y1),Vector2(x2,y2),c,th,true)
func rect(x:float,y:float,w:float,h:float,col:Color):
	draw_rect(Rect2(x,y,w,h),col)
func poly(v:Array,c:Color):
	var pts=PackedVector2Array()
	for i in range(0,v.size(),2):pts.append(Vector2(v[i],v[i+1]))
	draw_colored_polygon(pts,c)
# The basic shape of the design: a box with round corners and an optional fine outline.
func box(x:float,y:float,w:float,h:float,round_by:float,c:Color,edge:=Color(1.,1.,1.,0.),width:=0):
	shape.bg_color=c
	shape.set_corner_radius_all(int(minf(round_by,minf(w,h)*.5)))
	shape.set_border_width_all(width)
	shape.border_color=edge
	draw_style_box(shape,Rect2(x,y,w,h))
func slant(x:float,y:float,w:float,h:float,cut:float,c:Color):
	self.cut(x,y,w,h,minf(cut*1.15,h*.34),c)

func gradient(x:float,y:float,w:float,h:float,c1:Color,c2:Color,vert:=false):
	var colors=PackedColorArray([c1,c1,c2,c2] if vert else [c1,c2,c2,c1])
	draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),colors)

func chevron(x:float,y:float,rad:float,side:int,col:Color,th:=2.5):
	draw_polyline(PackedVector2Array([Vector2(x-rad*.33*side,y-rad),Vector2(x+rad*.59*side,y),Vector2(x-rad*.33*side,y+rad)]),col,th,true)

func mark(x:float,y:float,w:float,c:Color):
	poly([x,y+.64*w,x+.34*w,y,x+.48*w,y,x+.14*w,y+.64*w],c)
	poly([x+.25*w,y+.64*w,x+.59*w,y,x+.71*w,y,x+w,y+.64*w,x+.83*w,y+.64*w,x+.645*w,y+.25*w,x+.41*w,y+.64*w],WHITE if c==ACCENT else c)

func logo(x:float,y:float):
	mark(x,y+5.,54.,ACCENT)
	stamp("ROTKAMM",x+70,y+1,31,WHITE,4.2,BOLD)

func weather_icon(x:float,y:float,r:float,idx:int,c:Color):
	var mid=Vector2(x,y)
	if idx==0:
		draw_arc(mid,r*.47,0,TAU,33,c,2.1,true)
		for j in 8:
			var d=Vector2.RIGHT.rotated(j*PI/4.)
			draw_line(mid+d*(r*.694),mid+d*r,c,2.16,true)
	else:
		var path=PackedVector2Array()
		for q in [[-.521,-.045,.406,.5,1.374],[.016,-.336,.538,1.062,1.986],[.53,-.01,.385,1.491,2.503]]:
			for j in range(13):
				var t=lerpf(q[3],q[4],j/12.)*PI
				path.append(mid+Vector2(q[0]+q[2]*cos(t),q[1]+q[2]*sin(t))*r)
		path.append(path[0])
		draw_polyline(path,c,1.9,true)
		for j in range(2 if idx==1 else 3):
			var a=mid+Vector2(r*(-.31+j*.42),r*.539)
			draw_line(a,a+Vector2(-.21*r,.441*r),c,2.,true)

func gear_icon(x:float,y:float,c:Color):
	var mid=Vector2(x,y)
	draw_arc(mid,10,0.,TAU,32,c,2.6,true)
	draw_arc(mid,3.54,0.,TAU,24,c,1.82,true)
	for j in 8:
		var d=Vector2.RIGHT.rotated(j*PI/4.)
		draw_line(mid+d*9.,mid+d*13.9,c,3.72,true)

func keycap(x:float,y:float,key:String,small:=false,opac:=1.,on_red:=false)->float:
	var fs=14 if small else 16
	var w=maxf(30.,text_w(BOLD,fs,key)+18.)
	var h=26. if small else 30.
	box(x,y,w,h,8.,Color(0.,0.,0.,.24*opac) if on_red else Color(1.,1.,1.,.10*opac),Color(1.,1.,1.,(.30 if on_red else .16)*opac),1)
	txt(key,x+w*.5,y+h*.5-fs*.62,fs,Color(WHITE,opac),BOLD,1)
	return w

# A short red dash leads into every heading.
func stripes(x:float,y:float,h:float,col:Color=ACCENT):
	for i in 2:poly([x+i*10.,y+h*.5+6.,x+i*10.+7.,y+h*.5-6.,x+i*10.+13.,y+h*.5-6.,x+i*10.+6.,y+h*.5+6.],col if i==0 else Color(col,.55))

func panel(x:float,y:float,w:float,h:float,col:Color=PANEL):
	box(x,y,w,h,4.,col)
	rect(x,y,w,1.,Color(1.,1.,1.,.10))

func paint_chip(x:float,y:float,paint:Color):
	box(x-1,y-2,18,18,9,Color(WHITE,.55))
	box(x+1,y,14,14,7,paint)

func focus_band(x:float,y:float,w:float,h:float):
	gradient(x,y,w,h,Color(ACCENT,.50),Color(ACCENT,.10))
	rect(x,y,4.,h,ACCENT_UP)

func footer(top:float=800.):
	gradient(-1400,top-46,4400,46,Color(INK,0.),Color(INK,.80),true)
	rect(-1400,top,4400,1500,Color(INK,.80))

# Shape of the design: a plate with two cut corners in the slope of the logo.
func cut(x:float,y:float,w:float,h:float,k:float,c:Color,edge:=Color(1.,1.,1.,0.),th:=1.5):
	var q=k*.56
	var p=PackedVector2Array([Vector2(x+q,y),Vector2(x+w,y),Vector2(x+w,y+h-k),Vector2(x+w-q,y+h),Vector2(x,y+h),Vector2(x,y+k)])
	draw_colored_polygon(p,c)
	p.append(p[0])
	draw_polyline(p,edge if edge.a>0. else c,th if edge.a>0. else 1.,true)

func paragraph(t:String,x:float,y:float,w:float,sz:int,c:Color):
	var now=""
	for word in t.split(" "):
		if now!="" and text_w(TEXT,sz,now+" "+word)>w:
			txt(now,x,y,sz,c,TEXT)
			y+=sz*1.45
			now=word
		else:now=word if now=="" else now+" "+word
	txt(now,x,y,sz,c,TEXT)

func time_value(t:float,ms:bool=true)->String:
	if t>=99000. or t<0.:return "--:--,---" if ms else "--:--"
	var d=roundi(t*1000.)
	return "%02d:%02d,%03d"%[d/60000,(d/1000)%60,d%1000] if ms else "%02d:%02d"%[d/60000,(d/1000)%60]

func backdrop(strong:=false):
	# A dark shoulder keeps the text legible without tinting the car.
	gradient(-1400,-900,1700,2700,Color(INK,.90),Color(INK,.74))
	gradient(300,-900,520,2700,Color(INK,.74),Color(INK,0.))
	gradient(-1400,-250,4400,440,Color(INK,.90),Color(INK,.0),true)
	gradient(-1400,616,4400,300,Color(INK,.0),Color(INK,.90),true)
	rect(-1400,916,4400,1200,Color(INK,.90))
	if strong:rect(-1400,-900,4400,2700,Color(INK,.78))

func button(key:String,caption:String,x:float,y:float,w:float,h:float,primary:=true,shortcut:=""):
	var now=active(key)
	var k=h*.34
	if primary:
		cut(x-7,y,w+7,h,k,ACCENT_UP if now else ACCENT)
		if now:cut(x-12,y-5,w+17,h+10,k+3.,Color(WHITE,0.),Color(WHITE,.9),2.)
	else:cut(x-7,y,w+7,h,k,Color("3a3d45f5") if now else TILE,ACCENT_UP if now else Color(1.,1.,1.,.12),2. if now else 1.)
	var left=x+19.
	var right=x+w-54.
	if pad:
		if key=="start":shortcut="START"
		elif shortcut=="ESC":shortcut="B"
		else:shortcut="A" if now else ""
	elif shortcut=="ENTER" and selected!=key:
		# Enter also starts the race from the setup selectors (see main._input).
		if key!="start" or selected not in ["model","mode","weather","laps","skill","paint"]:shortcut=""
	if shortcut!="":
		right-=maxf(31.,text_w(BOLD,15,shortcut)+19.)
		keycap(right,y+h*.5-13.,shortcut,true,1.,primary)
		right-=12.
	var fs=29 if h>=64 else 23
	while fs>17 and text_w(BOLDI,fs,caption)>right-left:fs-=1
	txt(caption,left,y+h*.5-fs*.62,fs,WHITE,BOLDI)
	chevron(x+w-30.,y+h*.5,7.,1,WHITE if primary or !now else ACCENT_TEXT,3.)
	register(key,Rect2(x-7.,y,w+7.,h))

func row(key:String,label:String,value:String,x:float,y:float,w:float,h:float,icon:=false,locked:=false):
	var focus=active(key) and !locked
	if focus:focus_band(x-14.,y,w+28.,h)
	rect(x,y+h,w,1.,RULE)
	txt(label,x+4,y+h*.5-14.,21,MUTED if locked else (WHITE if focus else SUB),TEXT)
	var c=MUTED if locked else WHITE
	var center=x+w-126.
	var total=text_w(BOLD,24,value)+(37. if icon else 0.)
	if icon:weather_icon(center-total*.5+13.,y+h*.5+.5,12.,game.weather.weather,c)
	txt(value,center+(18. if icon else 0.),y+h*.5-15.,24,c,BOLD,1)
	if !locked:
		for side in [-1,1]:
			chevron(center+side*112.,y+h*.5+.5,7.,side,WHITE if focus else SUB,2.6)
		register(key,Rect2(x,y,w-176.,h),1)
		register(key,Rect2(center-124.,y,48.,h),-1)
		register(key,Rect2(center-76.,y,202.,h),1)

func tool_link(key:String,label:String,hotkey:String,x:float,y:float):
	var now=active(key)
	var w=31.
	if pad and hotkey=="A" and !now:chevron(x+15,y+15,6.,1,SUB)
	else:w=keycap(x,y,hotkey,false,1. if now else .9)
	txt(label,x+w+13.,y+.4,21,ACCENT_TEXT if now else WHITE,BOLD if now else TEXT)
	register(key,Rect2(x-5,y-9,w+24+text_w(TEXT,22,label),53))

func track_selector(x:float,w:float):
	var ring=game.course.ring
	var focus=active("track")
	if focus:focus_band(x-14,132,w+28,238)
	stripes(x,145,18)
	stamp("NÜRBURGRING" if ring else "ALPENKURS",x+34,143,17,PALE,2.6)
	keycap(x+w-(154. if pad else 119.),139,"BACK" if pad else "K")
	for side in [-1,1]:
		chevron(x+w-34.+side*21.,154.,7.,side,WHITE,2.8)
	fit_text(game.course.title.to_upper(),x-3,166,w,96,WHITE,DISPLAY)
	txt("Länge",x+2,287,18,SUB,TEXT)
	txt("20,832 km" if ring else "3,23 km",x,307,35,WHITE,RACE)
	rect(x+150,294,1,54,Color(WHITE,.2))
	txt("Höhendifferenz",x+172,287,18,SUB,TEXT)
	txt("%d m"%int(game.course.rise),x+171,307,35,WHITE,RACE)
	draw_polyline(preview_points,Color(0.,0.,0.,.5),7.,true)
	draw_polyline(preview_points,WHITE,2.8,true)
	draw_circle(preview_points[0],6.5,INK,true,-1.,true)
	draw_circle(preview_points[0],4.8,ACCENT_UP,true,-1.,true)
	register("track",Rect2(x-8.,132.,w+17.,238.))

# One line of navigation on top. Every page is reached from here, nothing is offered twice.
func navigation():
	gradient(-1400,-900,4400,1010,Color(INK,.88),Color(INK,.62),true)
	rect(-1400,110,4400,1,Color(WHITE,.12))
	var keys_pad={"settings":"Y","help":"X"}
	var x=1424.
	for item in [["wheel","Lenkrad","F3"],["help","Steuerung","F1"],["settings","Einstellungen","F2"],["online","Multiplayer","F4"],["cabin","Innenraum","I"]]:
		var now=active(item[0])
		var cap=keys_pad.get(item[0],"") if pad else item[2]
		var w=text_w(BOLD,21,item[1])
		var k=maxf(30.,text_w(BOLD,14,cap)+18.)+10. if cap!="" else 0.
		x-=w+k
		if cap!="":keycap(x,43,cap,true,1. if now else .8)
		txt(item[1],x+k,41,21,WHITE if now else PALE,BOLD)
		if now:rect(x,106,w+k,5,ACCENT_UP)
		if item[0]=="wheel" and game.rig.connected:draw_circle(Vector2(x+k+w+11.,50.),4.5,GOOD if game.rig.ready else AMBER,true,-1,true)
		register(item[0],Rect2(x-13,8,w+k+26,100))
		x-=34.
	var tint=ACCENT_TEXT if active("volume_toggle") else WHITE
	var sx=1474.
	var sy=56.
	rect(1447,38,1,36,Color(WHITE,.18))
	poly([sx-13,sy-5,sx-8,sy-5,sx,sy-11,sx,sy+11,sx-8,sy+5,sx-13,sy+5],tint)
	if game.sfx.muted or game.sfx.amount<.001:
		line(sx+5,sy-5,sx+14,sy+5,tint,2.)
		line(sx+5,sy+5,sx+14,sy-5,tint,2.)
	else:
		draw_arc(Vector2(sx+1,sy),7.,-.91,.91,12,tint,1.9,true)
		draw_arc(Vector2(sx+1,sy),12.,-.91,.91,16,tint,1.9,true)
	register("volume_toggle",Rect2(sx-22,8,46,100))
	var quitcol=ACCENT_TEXT if active("quit") else WHITE
	line(1522,48,1538,64,quitcol,2.6)
	line(1538,48,1522,64,quitcol,2.6)
	register("quit",Rect2(1505,8,52,100))

func main_menu():
	# The car stands free. Only the left edge and the bottom are darkened for the text.
	gradient(-1400,-900,1860,2700,Color(INK,.93),Color(INK,.80))
	gradient(460,-900,300,2700,Color(INK,.80),Color(INK,0.))
	gradient(-1400,560,4400,190,Color(INK,0.),Color(INK,.78),true)
	rect(-1400,750,4400,1400,Color(INK,.78))
	navigation()
	logo(72.,37.)
	var x=78.
	var w=473.
	track_selector(x,w)
	var y=388.
	rect(x,y,w,1,RULE)
	row("mode","Modus",R_TYPES[game.mode],x,y,w,61.)
	row("weather","Wetter",WEATHERS[game.weather.weather],x,y+61.,w,61.,true)
	row("laps","Runden",str(game.lap_count),x,y+122.,w,61.)
	row("skill","Gegner","Ohne" if game.mode==1 else LEVELS[game.skill],x,y+183.,w,61.,false,game.mode==1)
	button("start","RENNEN STARTEN" if !game.mode else "ZEITFAHREN",x+7.,660.,w-7.,82.,true,"ENTER")
	tool_link("pit","Start aus der Box" if game.box_start else "Start auf der Strecke","A" if pad else "B",78,766)
	txt("1 Pflichtstopp" if game.lap_count>=3 else "Freie Stoppwahl",551,767,19,SUB,TEXT,2)
	rect(x,815,w,1,RULE)
	txt("Deine Bestzeit",x+2,834,20,SUB,TEXT)
	txt(time_value(game.record),551,827,34,WHITE if game.record<99999. else MUTED,RACE,2)
	vehicle_selector()
	update_button()
	if game.rig.connected and !game.rig.calibrated:txt("Lenkrad einrichten   [F3]",1544,172,19,AMBER,BOLD,2,true)

func vehicle_selector():
	var model=game.model_choice
	if card_id!=model:
		card_id=model
		card=game.Spec.new(model)
	var x=648.
	if active("model"):focus_band(x-22,662,452,148)
	stripes(x,676,18)
	stamp("FAHRZEUG   %d / %d"%[model+1,game.Spec.TITLE.size()],x+34,674,17,PALE,2.2)
	fit_text(game.Spec.TITLE[model],x-2,690,296,78,WHITE,DISPLAY)
	txt(game.Spec.LAYOUT[model],x+2,783,18,PALE,TEXT)
	for i in 2:
		var bx=x+308.+i*56.
		cut(bx,716,48,48,14,Color(WHITE,.16 if active("model") else .09),Color(WHITE,.22),1.)
		chevron(bx+24.,740.,8.,i*2-1,WHITE,3.)
	register("model",Rect2(x-22.,662.,314.,148.),1)
	register("model",Rect2(x+300.,700.,60.,80.),-1)
	register("model",Rect2(x+360.,700.,70.,80.),1)
	keycap(x+(362. if pad else 356.),674,"RS" if pad else "TAB",true)
	var facts=[["Leistung","%d PS"%roundi(card.max_power/735.5),card.max_power/550000.],["Spitze","%d km/h"%(roundi(card.top*.72)*5),card.top/100.],["Gewicht","%d kg"%roundi(card.mass),card.mass/1900.]]
	for i in 3:
		var fx=1124.+i*145.
		txt(facts[i][0],fx,674,18,SUB,TEXT)
		txt(facts[i][1],fx,695,33,WHITE,RACE)
		rect(fx,739,130,4,Color(WHITE,.16))
		rect(fx,739,130*clampf(facts[i][2],0.,1.),4,ACCENT_UP)
	rect(x,815,896,1,RULE)
	tool_link("cockpit","Cockpitsicht" if game.camera.preset==4 else "Außensicht","LS" if pad else "V",x,828)
	var current=game.paint_choice
	var name=["Werksteam","Volt","Blanc","Ametrin","Tanne","Gletscher","Rubin","Glut"][current] if model==3 else (["Obsidianschwarz","Graphitgrau","Hightechsilber","Polarweiß","Nautikblau","Hyazinthrot","Smaragdgrün","Bronze"][current] if model==game.Spec.ROAD else game.race.COLOR_NAMES[current])
	keycap(1124,764,"RB" if pad else "C",true)
	txt("Lack",1168,765,20,ACCENT_TEXT if active("paint") else SUB,TEXT)
	txt(name,1544,765,21,WHITE,BOLD,2)
	register("paint",Rect2(1118,754,426,46))
	for i in game.race.PAINT.size():
		var cx=1146.+i*54.
		var hot=active("paint_"+str(i))
		var mid=Vector2(cx,844)
		if current==i or hot:draw_arc(mid,22.,0.,TAU,48,ACCENT_UP if current==i else WHITE,2.6,true)
		draw_circle(mid,17.,Color(WHITE,.30),true,-1.,true)
		draw_circle(mid,16.,game.race.swatch(model,i),true,-1.,true)
		draw_arc(mid,11.5,PI*1.08,PI*1.62,16,Color(WHITE,.36),2.6,true)
		register("paint_"+str(i),Rect2(cx-27.,818,54,52))

func cabin_menu():
	footer()
	tool_link("back","Zurück","B" if pad else "ESC",62,835)
	tool_link("model",game.Spec.TITLE[game.model_choice],"RS" if pad else "TAB",252,835)
	fit_text("Ziehen zum Umsehen   /   Mausrad zum Zoomen",790,835,466,21,PALE,TEXT,1)
	tool_link("seat_center","Zentrieren","A" if pad else "0",1054,835)
	button("seat_start","FAHREN",1271,818,273,61,true,"ENTER")

func menu_header(caption:String):
	backdrop(true)
	footer()
	logo(72.,43.)
	txt(caption,75.,101.,72,WHITE,DISPLAY)

func panel_header(caption:String,byline:String=""):
	backdrop()
	logo(72.,47.)
	txt(caption,75.,122.,81,WHITE,DISPLAY)
	stripes(79.,231.,18.)
	fit_text(byline,117.,224.,465.,23,PALE,TEXT)

func pause_time():
	panel(1234,727,306,134)
	stripes(1254,750,16)
	stamp("RUNDE",1288,747,17,SUB,1.6)
	var lap=mini(game.lap_count,game.race.player.laps+1)
	txt("%d / %d"%[lap,game.lap_count],1516,739,29,WHITE,RACE,2)
	txt(time_value(game.race.race_time),1517,769,62,WHITE,DISPLAY,2)

func paused_menu():
	if game.net.live():
		session_pause()
		return
	panel_header("PAUSE",game.course.title+"    /    "+game.course.sector(game.race.player.s).capitalize())
	footer(793)
	panel(67,300,488,67)
	row("weather","Wetter",WEATHERS[game.weather.weather],79,300,464,67,true)
	button("resume","WEITERFAHREN",83,395,463,66,true,"ESC")
	var y=477
	if !game.race.player.pit.working():
		button("inspect","FAHRZEUGZUSTAND",83,477,463,56,false)
		y+=70
	if can_repair():
		button("repair","REPARIEREN   /   2,5 S",83,y,463,56,false,"F")
		y+=70
	button("restart","NEUSTART",83,y,463,56,false)
	button("home","HAUPTMENÜ",83,y+70,463,56,false)
	var health=game.race.player.damage
	if health.peak>0.:
		panel(1234,658,306,61)
		txt("Schaden   %d %%"%maxi(1,roundi(health.total*100.)),1517,668,30,damage_color(health.peak),BOLD,2,true)
	tool_link("settings","Einstellungen","Y" if pad else "F2",79,816)
	tool_link("help","Steuerung","X" if pad else "F1",324,816)
	tool_link("wheel","Lenkrad","F3",561,816)
	if game.rig_reminder and !game.rig.ready:txt("Lenkrad getrennt   /   F3 zum Einrichten",1517,629,23,AMBER,BOLD,2,true)
	pause_time()

func can_repair()->bool:
	var d=game.race.player.damage
	return !game.race.player.pit.in_lane() and game.interrupted=="drive" and d.peak>.001 and d.repair_left<=0.

func damage_color(value:float)->Color:
	if value>.579:return RED
	if value>.01:return AMBER
	return GOOD

func inspect_menu():
	var d=game.race.player.damage
	var c=damage_color(d.peak)
	panel_header("ZUSTAND",game.Spec.NAMES[game.model_choice]+"    /    %d von 32 Teilen beschädigt"%d.count)
	footer()
	panel(63,266,499,424,Color(PANEL,.78))
	stamp("GESAMTSCHADEN",79,286,17,SUB,1.9)
	txt("%d %%"%roundi(d.total*100.),547,261,51,c,DISPLAY,2)
	line(79,324,544,324,Color(WHITE,.28))
	var pg=game.damage_page
	var labels=["Vorne links","Vorne rechts","Linke Seite","Rechte Seite","Hinten links","Hinten rechts","Frontmitte","Heckmitte"]
	var label=labels[pg]
	if active("parts"):focus_band(67,327,491,55)
	var focus=ACCENT_TEXT if active("parts") else WHITE
	for sg in [-1,1]:
		chevron(311+sg*219,359,7.2,sg,focus,3.)
	txt(label,312,337,29,focus,BOLDI,1)
	register("parts",Rect2(73.,328.,185.,63.),-1)
	register("parts",Rect2(258.,328.,290.,63.),1)
	for i in 8:
		var cc=damage_color(d.regional[i]) if d.regional[i]>.01 else Color(WHITE,.248)
		rect(79.+i*59.,387.,51.,5.,cc)
		if i==pg:rect(79.+i*59.,396.,51.,2.,ACCENT)
	var ids=d.REGIONS[pg]
	for i in ids.size():
		var y=411.+35.*i
		var idx=ids[i]
		var val=d.zones[idx]
		var col=damage_color(val) if val>.01 else SUB
		txt(d.NAMES[idx],79,y,20,WHITE if val>.01 else PALE,TEXT)
		rect(257,y+10,201,6,Color(WHITE,.18))
		rect(257,y+10,201*val,6,col)
		txt("%d %%"%roundi(val*100.),544,y-1,21,col,BOLD,2)
	if d.peak>.0 and game.race.mechanical:
		txt("Leistung  %d %%     /     Grip  %d %%"%[-roundi(d.power_loss*100.),-roundi(d.grip_loss*100.)],79,641,22,PALE,BOLD)
	else:
		txt("Keine Schäden" if d.peak<=0. else "Nur optische Schäden",79,641,22,PALE,TEXT)
	if can_repair():button("repair","REPARIEREN   /   2,5 S",83,716,463,62,true,"F")
	elif d.repair_left>.0:txt("Reparatur läuft",79,720,24,WHITE,BOLD)
	tool_link("back","Zurück","B" if pad else "ESC",79,822)
	tool_link("parts","Bauteile   %d / 8"%(pg+1),"RB" if pad else "TAB",327,822)
	txt("Fahrzeug drehen",1442,824,22,WHITE,TEXT,2,true)
	keycap(1464,822,"←" if pad else "A")
	keycap(1509,822,"→" if pad else "D")

func setting(key:String,label:String,val:String,y:float,on:bool=false,toggle:=true,x:=85.,w:=638.,h:=40.):
	var focus=active(key)
	if focus:focus_band(x-13,y+1,w+26,h-1)
	line(x,y+h,x+w,y+h,RULE)
	txt(label,x,y+h*.5-13.,22,WHITE if focus else PALE,TEXT)
	if toggle:
		var left=x+w-64.
		var top=y+h*.5-11.
		box(left,top-1.,57,26,13,ACCENT if on else Color(WHITE,.16))
		box(left+(34. if on else 3.),top+2.,20.,20.,10.,WHITE if on else SUB)
		txt("An" if on else "Aus",x+w-84.,y+h*.5-14.,21,WHITE if on else SUB,BOLD if on else TEXT,2)
		register(key,Rect2(x-12,y,w+26,h))
	else:
		var xc=x+w-107.
		fit_text(val,xc,y+h*.5-15.,166.,23,WHITE,BOLD,1)
		for sg in [-1,1]:
			chevron(xc+sg*95.,y+h*.5+.6,6.4,sg,WHITE if focus else SUB)
		register(key,Rect2(x-12,y,w+12,h),1)
		register(key,Rect2(xc-124.,y,71.,h),-1)

func options_menu():
	menu_header("EINSTELLUNGEN")
	var w=game.weather
	var x=92.
	for i in PAGES.size():
		var tx=92.+i*170.
		var on=page==i
		var key="page_%d"%i
		if active(key) and !on:rect(tx,246,150,3,SUB)
		txt(PAGE_NAMES[i],tx+75.,208,24,WHITE if on or active(key) else SUB,BOLD,1)
		if on:rect(tx,244,150,5,ACCENT_UP)
		register(key,Rect2(tx,196,150,54))
	if pad:
		keycap(620,208,"LB",true)
		keycap(664,208,"RB",true)
	else:keycap(620,208,"TAB",true)
	rect(x,249,838,1,Color(WHITE,.16))
	var values={
		"resolution":["Auflösung",game.resolution_name()],
		"fsr":[w.fsr_name(),w.FSR[w.fsr_level()]],
		"quality":["Grafikqualität",QUALITY[w.quality]],
		"rays":["Raytracing",w.RAYS[w.rays] if w.rays_possible() else "Nicht möglich"],
		"fog":["Volumetrischer Nebel",w.FOG[w.fog_level]],
		"gi":["Globale Beleuchtung (SDFGI)",w.gi],
		"ssr":["Screen Space Reflections",w.ssr],
		"shadows":["Dynamische Schatten",w.shadows],
		"clouds":["Volumetrische Wolken",w.clouds],
		"bloom":["Bloom",w.bloom],
		"abs":["Antiblockiersystem (ABS)",game.race.aid_enabled("abs")],
		"tc":["Traktionskontrolle (TC)",game.race.aid_enabled("tc")],
		"esc":["Stabilitätskontrolle (ESC)",game.race.aid_enabled("esc")],
		"brake_help":["Automatische Kurvenbremse",game.race.brake_help],
		"mechanical":["Schäden beeinflussen Fahrverhalten",game.race.mechanical],
		"manual":["Getriebe","Manuell" if game.manual_gears else "Automatik"],
		"motion":["Kopfbewegung im Cockpit",["Aus","Sanft","Normal","Stark"][game.camera.movement]],
		"hands":["Fahrerhände mit echtem Lenkrad",game.wheel_hands],
		"volume":["Lautstärke","%d %%"%roundi((0. if game.sfx.muted else game.sfx.amount)*100.)],
		"fullscreen":["Vollbild",game.fullscreen],
		"show_rate":["Bildrate beim Fahren anzeigen",game.show_rate],
		"updates":["Updates automatisch laden",game.auto_update]}
	var keys=PAGES[page]
	for i in keys.size():
		var v=values[keys[i]]
		var toggle=v[1] is bool
		setting(keys[i],v[0],"" if toggle else v[1],262.+i*51.,v[1] if toggle else false,toggle,x,838.,50.)
	tool_link("back","Zurück","B" if pad else "ESC",83,835)
	txt("Änderungen werden automatisch gespeichert.",1516,837,20,SUB,TEXT,2)
	var which=selected if keyboard else hover
	var drawn=game.rendered_size()
	var detail={
		"resolution":["Auflösung","Das 3D-Bild wird mit %d × %d berechnet. Weniger Bildpunkte bringen mehr Bilder pro Sekunde."%[drawn.x,drawn.y]],
		"fsr":[game.weather.fsr_name(),"Setzt jedes Bild aus mehreren zusammen: ruhige Blätter und Kanten. Ab Ultra-Qualität rechnet es weniger Bildpunkte und bringt mehr Bilder pro Sekunde. Läuft auf jeder Grafikkarte."],
		"quality":["Grafikqualität","Ändert Kantenglättung, Spiegelungen und die Reichweite der Schatten."],
		"rays":["Raytracing","Die Grafikkarte verfolgt echte Lichtstrahlen. Jede Stufe mehr sieht echter aus und kostet Leistung." if w.rays_possible() else "Dafür braucht es eine Grafikkarte mit Raytracing-Kernen, etwa ab RX 6000 oder RTX 20."],
		"gi":["Indirektes Licht","Die Umgebung wirft Licht auf die Strecke und die Karosserie zurück."],
		"ssr":["Spiegelungen","Nasser Asphalt spiegelt die Fahrzeuge und die Umgebung im Sichtfeld."],
		"shadows":["Schatten","Sonne, Autos und Objekte erzeugen dynamische Schatten auf der Fahrbahn."],
		"clouds":["Wolken","Der Himmel berechnet das Licht in einer beweglichen Wolkenschicht."],
		"fog":["Nebel","Licht und Schatten fallen in den Nebel. Wetter: klare Sicht bei Sonne, Dunst nur bei Regen."],
		"motion":["Kopfbewegung","Die Kamera folgt den Kräften beim Bremsen, Einlenken und Überfahren von Randsteinen."],
		"hands":["Fahrerhände","Zeigt Arme und Hände auch, wenn du mit einem angeschlossenen Lenkrad fährst."],
		"updates":["Automatische Updates","Lädt neue Versionen im Hintergrund und baut sie beim Beenden ein. So passt es auch online."],
		"bloom":["Lichtschein","Helle Lichtquellen wie Scheinwerfer bekommen einen weichen Lichtschein."],
		"abs":["Antiblockiersystem","Begrenzt die Bremskraft an jedem Rad. So kannst du beim Bremsen noch lenken."],
		"tc":["Traktionskontrolle","Reduziert die Motorleistung, wenn die Antriebsräder beim Gasgeben durchdrehen."],
		"esc":["Stabilitätskontrolle","Fängt ein ausbrechendes Heck ab. Schalte sie aus, um selbst gegenzulenken."],
		"brake_help":["Kurvenbremse","Bremst auf Wunsch vor engen Kurven ab. Die Lenkung bleibt komplett bei dir."],
		"manual":["Schaltwippen","E schaltet hoch, X herunter. Belege die Wippen unter F3. Die Kupplung arbeitet automatisch."],
		"mechanical":["Schäden","Bei eingeschalteter Option kosten Schäden Leistung und Grip. Dellen bleiben sichtbar."],
		"volume":["Ton","Regelt Motor, Reifen, Wetter und Menütöne. Mit M schaltest du den Ton stumm."],
		"show_rate":["Bildrate","Zeigt beim Fahren oben die Bilder pro Sekunde und die gerade berechnete Auflösung."],
		"fullscreen":["Anzeige","Mit F11 wechselst du jederzeit zwischen Fenster und Vollbild."]}
	panel(1000,262,516,510)
	if detail.has(which):
		stripes(1034,294,18)
		txt(detail[which][0],1034,322,38,WHITE,BOLDI)
		paragraph(detail[which][1],1034,384,448,22,PALE)
	rect(1034,566,448,1,RULE)
	txt("3D-Bild",1034,586,20,SUB,TEXT)
	txt("%d × %d"%[drawn.x,drawn.y],1482,583,24,WHITE,BOLD,2)
	txt("Dein Bildschirm",1034,626,20,SUB,TEXT)
	var own=game.display_size()
	txt("%d × %d"%[own.x,own.y],1482,623,24,WHITE,BOLD,2)
	txt("Letzte Fahrt",1034,666,20,SUB,TEXT)
	txt("%d Bilder/s"%roundi(game.drive_rate) if game.drive_rate>0. else "–",1482,663,24,WHITE,BOLD,2)
	if game.resolution>own.y:
		paragraph("Höher als dein Bildschirm wirkt nur ohne FSR und kostet viel Leistung." if w.fsr_level()==0 else "Mit FSR zählt höchstens die Auflösung deines Bildschirms.",1034,706,448,20,AMBER)

func axis_meter(x:float,y:float,label:String,value:float,number:String,col:Color,centered:=false):
	txt(label,x,y,23,WHITE,BOLD)
	txt(number,x+600.,y,23,PALE,BOLD,2)
	rect(x,y+38.,600.,10.,Color(WHITE,.175))
	if centered:
		rect(x+300.+300.*minf(.0,value),y+38.,300.*absf(value),10.,col)
		rect(x+298.,y+33.,4.,20.,WHITE)
	else:rect(x,y+38.,600.*value,10.,col)

func wheel_menu():
	var r=game.rig
	var keys=game.screen=="bindings"
	menu_header("TASTENBELEGUNG" if keys else "LENKRAD")
	var state="VERBUNDEN" if r.connected else "NICHT VERBUNDEN"
	if r.ready:state="FAHRBEREIT"
	elif r.connected and !r.calibrated:state="KALIBRIEREN"
	elif r.connected and r.step<0:state="PEDALE LÖSEN"
	if !r.available:state="TREIBERMODUL FEHLT"
	elif !r.enabled:state="DEAKTIVIERT"
	elif r.status==3:state="GERÄT BELEGT"
	elif r.status==2:state="SPIEL IM HINTERGRUND"
	elif r.status<0:state="DIRECTINPUT FEHLER"
	fit_text(r.rig_name() if r.connected else "MOZA R3   /   PC",1492.,70.,729.,27,WHITE,BOLDI,2)
	txt(state,1492.,113.,21,GOOD if r.ready else AMBER,BOLD,2)
	draw_circle(Vector2(1510.,127.),5.5,GOOD if r.ready else AMBER,true,-1,true)
	panel(62.,200.,691.,576.)
	panel(807.,200.,714.,576.)
	stamp("LIVE-EINGABE",859.,223.,18,SUB,2.1)
	var angle=roundi(r.steering*r.TURNS[r.turn_index]*.5)
	var sx="  /  "+r.AXES[r.profile.axis] if r.calibrated else ""
	var tx="  /  "+r.AXES[r.profile.gas] if r.calibrated else ""
	var bx="  /  "+r.AXES[r.profile.stop] if r.calibrated else ""
	axis_meter(859.,272.,"Lenkung"+sx,r.steering,str(angle)+"°",WHITE,true)
	axis_meter(859.,346.,"Gas"+tx,r.throttle,"%d %%"%roundi(r.throttle*100.),Color("c2c5cb"))
	axis_meter(859.,420.,"Bremse"+bx,r.brake,"%d %%"%roundi(r.brake*100.),ACCENT_UP)
	stamp("DIRECTINPUT",859.,518.,17,SUB,2.05)
	for i in 8:
		var x=858.+i*77.
		var v=r.read_axis(i)
		var present=r.connected and r.mask&(1<<i)
		var col=Color(WHITE,.16) if !present else ACCENT_TEXT
		rect(x,564.,60.,85.,Color(WHITE,.067))
		if present:
			rect(x+2.,604.+minf(.0,v)*40.,56.,maxf(2.,absf(v)*40.),Color(col,.817))
			rect(x+2,604.,56.,2.,WHITE)
		txt(r.AXES[i],x+30.,655.,18,PALE if present else MUTED,BOLD,1)
	var about="Lenkrad und Pedale in MOZA Pit House prüfen."
	if !r.available:about="RotkammLenkrad.dll neben die EXE legen."
	elif r.status==3:about="Andere Rennspiele schließen und erneut suchen."
	elif r.status==2:about="Zum Fahren das Spielfenster aktivieren."
	elif r.connected:
		about="Drehbereich passend zu Pit House einstellen."
		if !r.calibrated:about="Achsen über die Kalibrierung zuweisen."
		elif !r.ready:about="Lenkrad mittig halten und Pedale loslassen."
		if r.invalid_force:about="Krafteffekt vom Gerät abgelehnt."
		if keys and r.last_button>=0:about="Letzte Eingabe    /    "+r.keyname(r.last_button)
	if r.step>=0:about="Rohwerte zeigen jede erkannte Achse."
	txt(about,858.,714.,20,PALE,TEXT)
	if keys:
		wheel_bindings(r)
	elif r.step>=0:
		stamp("KALIBRIERUNG     /     %02d   VON   06"%(r.step+1),90,226,18,SUB,2.12)
		for j in 6:slant(91+j*105,286,97,8,2,ACCENT if r.step>=j else Color(WHITE,.24))
		fit_text(r.STEPS[r.step],89,326,638,48,WHITE,DISPLAY)
		fit_text(r.GUIDE[r.step],90,420,638,22,WHITE,TEXT)
		txt("Dann mit A bestätigen." if pad else "Dann mit Enter oder per Klick bestätigen.",90,459,21,PALE,TEXT)
		button("rig_calibrate","SPEICHERN" if r.step==5 else "ÜBERNEHMEN",94,634,617,83,true,"ENTER")
	else:
		stamp("FAHRERPROFIL",86.,223.,18,SUB,2.1)
		setting("rig_toggle","Lenkradeingabe","",265.,r.enabled)
		setting("rig_lock","Drehbereich",str(r.TURNS[r.turn_index])+"°",310.,false,false)
		setting("rig_center","Totzone Lenkung","%d %%"%r.center_zone,355.,false,false)
		setting("rig_pedal","Totzone Pedale","%d %%"%r.pedal_zone,400.,false,false)
		setting("rig_ff","Force Feedback","Aus" if r.gain==0 else "%d %%"%r.GAINS[r.gain],445.,false,false)
		setting("rig_direction","Kraftrichtung umkehren","",490.,r.invert)
		txt("Force Feedback ist nach jedem Spielstart aus.",86.,552.,19,PALE,TEXT)
		button("rig_calibrate","KALIBRIEREN",92.,601.,625.,64.,true,"ENTER")
		button("rig_bindings","TASTEN BELEGEN",92.,685.,352.,56.,false)
		button("rig_scan","SUCHEN",463.,685.,254.,56.,false)
	tool_link("back","Abbrechen" if r.step>=0 or r.listening!="" else "Zurück","B" if pad else "ESC",83,835)
	if r.note!="":fit_text(r.note,1496.,835.,1110.,23,AMBER,BOLD,2)

func wheel_bindings(r):
	stamp("FUNKTION",89.,223.,18,SUB,2.1)
	for j in r.ACTIONS.size():
		var id=r.ACTIONS[j]
		var key="rig_key_"+id
		var y=251.+j*35.
		var focus=active(key) or r.listening==id
		var fg=ACCENT_TEXT if focus else WHITE
		if focus:focus_band(77.,y,655.,34.)
		txt(r.LABELS[j],90.,y+5.,21,fg,TEXT)
		var label="Taste drücken …" if r.listening==id else r.keyname(r.binds.get(id,-1))
		txt(label,702.,y+5.,21,fg,BOLD,2)
		line(89.,y+34.,716.,y+34.,Color(WHITE,.13))
		register(key,Rect2(77.,y,655.,35.))
	txt("Enter oder Klick zum Belegen   /   Entf zum Löschen",88.,730.,19,PALE,TEXT)

func help_menu():
	menu_header("STEUERUNG")
	stripes(1142,149,16)
	stamp("QUELLEN UND HINWEISE",1177,145,17,SUB,2.)
	var actions=[
		["Gas geben","W   /   Pfeil hoch","RT"],
		["Bremsen, dann rückwärts","S   /   Pfeil runter","LT"],
		["Lenken","A   D   /   Pfeile","Linker Stick"],
		["Handbremse","Leertaste","A"],
		["Hoch- und herunterschalten","E   /   X","Steuerkreuz rechts / links"],
		["Kamera wechseln","C","Y"],
		["Cockpit an / aus","V","Steuerkreuz hoch"],
		["Innenraum ansehen im Menü","I","Menüauswahl"],
		["Zurückblicken","Q  halten","LB  halten"],
		["Wagen aufrichten","R","X"],
		["Reparieren  /  2,5 Sekunden","F","Steuerkreuz runter"],
		["Boxenstopp vormerken","B","Back"],
		["Multiplayer im Menü","F4","Menüauswahl"],
		["Wetter wechseln","T","RB"],
		["Pause und Wettermenü","Esc   /   P","Start"],
		["Ton an / aus","M","–"],
		["Auto im Menü wechseln","Tab   /   Umschalt + Tab","Rechter Stick drücken"]]
	var x=79.
	var y=200.
	panel(57.,y-12.,1035.,599.)
	for a in [[x,"AKTION"],[x+388,"TASTATUR"],[x+729,"CONTROLLER"]]:stamp(a[1],a[0],y,16,SUB,1.94)
	for i in actions.size():
		var a=actions[i]
		var top=y+34.+29.9*i
		if i%2==0:rect(58,top,1033,30,Color(WHITE,.038))
		if i==0:rect(x,top-5.,985.,1,RULE)
		txt(a[0],x,top+3.,21,PALE,TEXT)
		txt(a[1],x+388.,top+3.,21,WHITE,BOLD)
		txt(a[2],x+729.,top+3.,21,WHITE,BOLD)
	tool_link("back","Zurück","B" if pad else "ESC",80,835)
	txt("F11    Vollbild",1064.,836.,21,PALE,TEXT,2)
	panel(1112.,188.,414.,599.)
	stamp("FAHRZEUG",1142,200,16,SUB,2.)
	var accent=ACCENT_TEXT if active("lc_credit") else WHITE
	txt("LC-GT3 by LibreCorsa",1142,248,25,accent,BOLD)
	line(1142,282,1402,282,accent,1.)
	txt("librecorsa.org",1142,289,19,accent,TEXT)
	register("lc_credit",Rect2(1130,245,371,70))
	txt("© 2026 Alp Yalay  ·  AGPL-3.0+",1142,322,18,PALE,TEXT)
	txt("Für ROTKAMM angepasst",1142,347,18,PALE,TEXT)
	txt("Dateien und Lizenz in Lizenzen/LC-GT3",1142,372,17,SUB,TEXT)
	stamp("LENKRAD",1142,419,16,SUB,2.)
	tool_link("wheel","Lenkrad einrichten","F3",1142,449)
	txt("G    Rückwärtsgang im Stand",1142,491,19,PALE,TEXT)
	txt("F2    Getriebe auf Manuell stellen",1142,519,18,PALE,TEXT)
	stamp("NORDSCHLEIFE",1142,571,16,SUB,2.)
	txt("K    Kurs im Menü wechseln",1142,605,20,WHITE,BOLD)
	txt("© OpenStreetMap-Mitwirkende",1142,646,18,PALE,TEXT)
	txt("openstreetmap.org/copyright",1142,670,17,SUB,TEXT)
	txt("© GeoBasis-DE / LVermGeoRP 2026",1142,700,17,PALE,TEXT)
	txt("dl-de/by-2-0   ·   lvermgeo.rlp.de",1142,722,17,SUB,TEXT)
	txt("Daten bearbeitet   ·   ODbL 1.0",1142,744,17,SUB,TEXT)
	txt("Details in Lizenzen/Nordschleife.txt",1142,762,17,SUB,TEXT)

func confirm_menu():
	rect(-1400.,-840.,4400.,2700.,Color(INK,.78))
	panel(460,273,680,354,Color("17181bfa"))
	mark(767,312,66,ACCENT)
	txt("SPIEL BEENDEN?",800,382,61,WHITE,DISPLAY,1)
	button("cancel","ZURÜCK",520,504,256,64,true)
	button("exit","BEENDEN",823,504,260,64,false)

func results():
	backdrop()
	var race=game.race
	var p=race.player
	logo(72.,48.)
	stripes(79,139,18)
	stamp(game.course.title.to_upper()+"   /   ZIEL",115,138,19,SUB,2.1)
	txt("GESCHAFFT" if game.mode==1 else ("SIEG!" if race.place==1 else "%d. PLATZ"%race.place),74,168,101,WHITE,DISPLAY)
	panel(63,288,504,125)
	txt("Gesamtzeit",79,307,23,SUB,TEXT)
	txt(time_value(p.finish_time),551,293,39,WHITE,RACE,2)
	line(79,352,551,352,Color(WHITE,.23))
	txt("Neue Bestzeit" if game.record_broken else "Beste Runde",79,375,23,ACCENT_TEXT if game.record_broken else SUB,TEXT)
	txt(time_value(p.fastest),551,360,39,WHITE,RACE,2)
	panel(63,425,504,209)
	if game.mode==0:
		for i in race.order.size():
			var d=race.order[i]
			var y=440.+32.*i
			if d==p:focus_band(63,y-2,504,31)
			var c=WHITE if d==p else PALE
			txt("%02d"%(i+1),81,y,20,c,BOLD)
			paint_chip(130,y+8,d.paint)
			fit_text(d.name,161,y,186,21,c,BOLD if d==p else TEXT)
			if game.net.live() and d.bot:
				rect(349,y+3,44,21,Color(SUB,.16))
				txt("BOT",371,y+4,15,PALE,BOLD,1)
			var result="Ausgeschieden" if d.retired else (time_value(d.finish_time) if d.finished else "%d m zurück"%maxi(0,roundi(p.s-d.s)))
			fit_text(result,546,y,146,20,c,BOLD if d==p else TEXT,2)
	else:
		for i in race.lap_times.size():
			var t=race.lap_times[i]
			var c=WHITE if t==p.fastest else PALE
			if t==p.fastest:focus_band(63,445.+37.*i,504,35)
			txt("Runde %d"%(i+1),79,449.+37.*i,21,c,TEXT)
			txt(time_value(t),546,449.+37.*i,21,c,BOLD,2)
	if game.net.live():
		if game.net.room.owner:
			var left=game.net.on_track()
			var next="ZURÜCK IN DEN RAUM"
			if left>0:
				next="LAUF ABBRECHEN" if game.timer>game.net.early_end else "ABBRUCH BESTÄTIGEN"
				txt("%d  noch auf der Strecke"%left,81,642,19,AMBER,BOLD)
			button("room_again",next,83,683,470,67,true)
		else:txt("Warte auf den Gastgeber …",81,697,23,SUB,BOLD)
		button("room_leave","RAUM SCHLIESSEN" if game.net.room.owner else "RAUM VERLASSEN",83,767,470,60,false)
	else:
		button("restart","NOCH EINMAL",83,683,470,67,true,"ENTER")
		button("home","HAUPTMENÜ",83,767,470,60,false)

func mini_map():
	draw_polyline(map_points,Color(INK,.66),9.,true)
	draw_polyline(map_points,Color(WHITE,.816),3.7,true)
	var race=game.race
	var p=race.player
	for i in range(race.drivers.size()-1,-1,-1):
		var d=race.drivers[i]
		if d.retired:continue
		var point=game.course.pos(d.s)
		var center=map_org+(Vector2(point.x,point.z)-map_min)*map_s
		if d==p:
			var dir=game.course.travel(d.s)
			var ax=Vector2(dir.x,dir.z).normalized()
			var r=Vector2(-ax.y,ax.x)
			draw_circle(center,12.,Color(INK,.74),true,-1.,true)
			draw_colored_polygon(PackedVector2Array([center+ax*11.,center+r*7.7-ax*7.,center-ax*4.,center-r*7.7-ax*7.]),ACCENT_UP)
		else:
			draw_circle(center,6.45,Color(INK,.89),true,-1.,true)
			draw_circle(center,4.7,d.paint,true,-1.,true)
	var sector=game.course.sector(p.s)
	var width=maxf(133.,text_w(BOLD,20,sector)+64.)
	slant(36,836,width,36,7,GAUGE)
	stripes(50,846,16)
	txt(sector,83,840,20,WHITE,BOLD)
	if game.course.ring:
		slant(32,873,268,24,5,GAUGE)
		txt("© OpenStreetMap-Mitwirkende  ·  F1",45.,874.,15,WHITE,TEXT)

func instruments():
	var race=game.race
	var p=race.player
	var rpm=p.launch if game.screen=="countdown" else p.rpm
	var share=clampf(rpm/p.spec.engine_limit,0.,1.)
	var redline=share>.931
	# Round rev counter with the speed in the middle
	var mid=Vector2(1428.,742.)
	var from=PI*.78
	var span=PI*1.44
	draw_circle(mid,138.,Color(INK,.72),true,-1.,true)
	draw_arc(mid,122.,from,from+span,72,Color(WHITE,.14),14.,true)
	draw_arc(mid,122.,from+span*.9,from+span,16,Color(ACCENT,.55),14.,true)
	if share>.01:draw_arc(mid,122.,from,from+span*share,maxi(4,int(72*share)),ACCENT_UP if redline else WHITE,14.,true)
	var most=int(p.spec.engine_limit/1000.)
	for i in most+1:
		var d=Vector2.RIGHT.rotated(from+span*minf(1.,i*1000./p.spec.engine_limit))
		draw_line(mid+d*111.,mid+d*101.,Color(WHITE,.6),2.2,true)
		txt(str(i),mid.x+d.x*87.,mid.y+d.y*87.-10.,16,SUB,BOLD,1)
	txt(str(roundi(absf(p.v)*3.6)),mid.x,mid.y-60.,94,WHITE,DISPLAY,1)
	txt("km/h",mid.x,mid.y+34.,19,SUB,TEXT,1)
	cut(mid.x-31,mid.y+66,62,62,15,ACCENT_UP if redline else ACCENT)
	txt(str(p.gear) if p.gear>0 else "R",mid.x,mid.y+66,50,WHITE,DISPLAY,1)
	# Throttle and brake beside it
	for i in 2:
		var v=clampf(p.brake if i==0 else p.throttle,0.,1.)
		var bx=mid.x+(-62. if i==0 else 52.)
		rect(bx,mid.y+74.,10.,46.,Color(WHITE,.16))
		rect(bx,mid.y+120.-46.*v,10.,46.*v,ACCENT_UP if i==0 else WHITE)
	var note=""
	var tone=AMBER
	if race.assists_applied:note="BREMSEINGRIFF"
	elif p.abs_active>.33 and p.brake>.09:note="ABS"
	elif p.esc_active>.044:note="ESC"
	elif p.tc>.183:note="TC"
	elif p.draft>.54 and p.v>18.:
		note="WINDSCHATTEN"
		tone=WHITE
	elif p.manual or p.hold_gear>0.:
		note="MANUELL"
		tone=SUB
	if note!="":
		var nw=text_w(BOLD,18,note)+28.
		cut(1284.-nw,844,nw,30,8,GAUGE)
		txt(note,1284.-nw*.5,848,18,tone,BOLD,1)

func standings():
	var race=game.race
	var p=race.player
	if game.mode==1:
		var record=game.record<99999.
		panel(35,32,299,137 if record else 105,GAUGE)
		stripes(53,50,16)
		stamp("ZEITFAHREN",86,47,17,SUB,2.1)
		if record:
			txt(time_value(game.record),50,66,47,WHITE,RACE)
			txt("Persönliche Bestzeit",53,129,20,PALE,TEXT)
		else:fit_text(game.course.title.to_upper(),51,69,265.,43,WHITE,DISPLAY)
		return
	# The whole field with the distance to your own car in seconds
	var width=322.
	panel(35,32,width,66+race.order.size()*33,GAUGE)
	cut(35,32,74,58,15,ACCENT)
	txt(str(race.place),72,26,50,WHITE,DISPLAY,1)
	txt("/ %d"%race.drivers.size(),120,46,30,WHITE,RACE)
	stamp("POSITION",176,53,15,SUB,1.5)
	for i in race.order.size():
		var d=race.order[i]
		var own=d==p
		var y=95.+33.*i
		if own:focus_band(35,y,width,32)
		var c=MUTED if d.retired else (WHITE if own else PALE)
		txt(str(i+1),60,y+3,20,c,BOLD,1)
		rect(78,y+6,5,20,d.paint)
		var status=""
		var tone=SUB
		if !own:
			if d.retired:status="AUS"
			elif d.pit.working():status="BOX"
			elif d.stale(race.race_time):status="NETZ"
			if status!="":tone=AMBER
			elif race.race_time>1.:
				var gap=(p.s-d.s)/maxf(12.,maxf(p.v,d.v))
				status=("+" if gap>=0. else "−")+("%.1f"%absf(gap)).replace(".",",")
		var label="DU" if own else d.name
		if game.net.live() and d.bot:label+="  ·  BOT"
		fit_text(label,94,y+3,176,20,c,BOLD if own else TEXT)
		if status!="":txt(status,width+20,y+3,20,tone,BOLD,2)

func race_timing():
	var race=game.race
	var p=race.player
	panel(1292,32,274,142,GAUGE)
	stripes(1308,49,16)
	stamp("RUNDE",1340,46,16,SUB,2.)
	txt("%d / %d"%[mini(p.laps+1,game.lap_count),game.lap_count],1452,37,29,WHITE,RACE,1)
	pause_icon()
	txt(time_value(race.lap_time()),1550,66,54,WHITE,DISPLAY,2)
	rect(1308,133,242,1,RULE)
	var best=minf(p.fastest,game.record)
	txt("Beste",1308,142,19,SUB,TEXT)
	txt(time_value(best),1550,137,25,WHITE if best<99999. else SUB,RACE,2)

func progress_bar(y:float,h:float,portion:float):
	var width=size.x/s
	rect(-shift.x/s,y,width,h,Color(INK,.64))
	rect(-shift.x/s,y,width*portion,h,ACCENT)

func pause_icon():
	var col=ACCENT_TEXT if active("pause") else WHITE
	box(1512,40,38,32,4,Color(WHITE,.12))
	line(1526,48,1526,64,col,4.5)
	line(1536,48,1536,64,col,4.5)
	register("pause",Rect2(Vector2(1497,21)+hud_offset,Vector2(60,55)))

func hint():
	var race=game.race
	var p=race.player
	var corner=race.hint_curve
	if p.pit.in_lane() or game.screen=="countdown" or game.toast_time>0. or race.race_time<1.6 or p.damage.repair_left>0.:return
	if p.along_speed< -2. and !p.reverse:
		slant(625,53,350,46,8,Color(INK,.85))
		txt("FALSCHE RICHTUNG",800,59,25,AMBER,BOLDI,1)
	elif p.reverse:
		slant(657,53,286,46,8,Color(INK,.85))
		txt("RÜCKWÄRTS",800,59,25,AMBER,BOLDI,1)
	elif absf(p.x)>6.53 and absf(p.v)<2.13:
		slant(597,53,406,46,8,Color(INK,.82))
		txt("WAGEN ZURÜCKSETZEN    "+("[X]" if pad else "[R]"),800,63,21,WHITE,BOLD,1)
	elif corner>.0096 and race.hint_dist<maxf(71.,p.v*3.13) and p.v>16.:
		var danger=p.v>race.hint_speed*1.038 and race.hint_dist<maxf(16.,(p.v*p.v-race.hint_speed*race.hint_speed)/37.+.37*p.v)
		var c=AMBER if danger else WHITE
		slant(675,46,250,61,9,GAUGE)
		var dir=int(race.hint_sign)
		chevron(709,77,12.,dir,c,4.)
		chevron(723,77,12.,dir,c,4.)
		txt(str(roundi(race.hint_speed*3.6/5.)*5),824,51,39,c,DISPLAY,2)
		txt("KM/H",888,67,21,PALE,RACE,2)
		if danger:
			slant(685,111,214,31,5,AMBER)
			txt("BREMSEN",792,113,21,INK,BOLDI,1)

func tyre_colour(left:float,b)->Color:
	if left<=1.-b.DUE:return RED
	if left<=1.-b.WARN:return AMBER
	return GOOD

func tyres():
	var p=game.race.player
	var b=p.pit
	if !b.enabled:return
	var x=1308.
	var y=182.
	var locked=b.forced(p,game.lap_count)
	var scheduled=locked or b.requested
	var required=b.required(game.lap_count)
	var worn=b.needs_tyres(p,game.lap_count)
	var on_road=!b.in_lane() and game.screen=="drive"
	panel(1292,y,274,92 if on_road else 54,GAUGE)
	# Four tyres in a row, filled up to the tread that is left
	for j in 4:
		var a=x+j*63.
		var tread=clampf(1.-b.wear[j],0.,1.)
		var tone=tyre_colour(tread,b)
		box(a,y+10,13,34,4,Color(WHITE,.16))
		box(a,y+10+34.*(1.-tread),13,maxf(4.,34.*tread),4,tone)
		txt(["VL","VR","HL","HR"][j],a+20,y+7,14,SUB,BOLD)
		txt(str(roundi(100.*tread)),a+20,y+22,21,WHITE if tone==GOOD else tone,RACE)
	if on_road:
		rect(x,y+54,242,1,RULE)
		if active("pit"):focus_band(1292,y+55,274,37)
		var info="Box frei"
		if required:info="Pflichtstopp"
		elif worn:info="Reifen wechseln"
		elif b.stops:info="%d. Stopp erledigt"%b.stops
		var caption=("BACK" if pad else "B")+"  "+("Abwählen" if b.requested else "Stopp")
		if scheduled:
			var dist=(p.laps+1)*game.course.length_m-p.s+b.approach(p.v)
			if b.too_late(p,game.course.length_m):dist+=game.course.length_m
			if p.lap_start<0.:dist=maxf(0.,dist)
			info="Box in "+(("%.1f km"%(dist*.001) if dist>999. else "%d m"%maxi(0,roundi(dist))).replace(".",","))
			if locked:caption="Auto"
		fit_text(info,x,y+62,150,18,AMBER if required or worn else PALE,TEXT)
		txt(caption,1550,y+62,18,ACCENT_TEXT if active("pit") or scheduled else WHITE,BOLD,2)
		if !locked:register("pit",Rect2(Vector2(1292,y+54)+hud_offset,Vector2(274,40)))
	if game.net.live():
		var net=game.net.room
		var state="HOST" if net.owner else ("%d ms"%net.ping if net.ping>=0 else "ONLINE")
		var top=y+(98 if on_road else 60)
		slant(1466,top,100,30,6,GAUGE)
		txt(state,1516,top+3,17,PALE if net.ping<200 else AMBER,BOLD,1)

func pit_guide():
	var p=game.race.player
	var b=p.pit
	if !b.in_lane() or game.screen!="drive":return
	var entering=b.state==b.INBOUND
	var speed_hint="LIMIT   60 KM/H"
	if entering and p.v>b.LIMIT+.15:speed_hint="BREMSEN"
	var msg="Boxenassistent lenkt"
	if entering:msg="Noch %d m bis zum Stopp"%maxi(0,ceili(b.anchor+b.bay()-p.s))
	elif p.v<2. and p.throttle<.03:msg="Zum Losfahren Gas geben"
	elif b.stops>0:msg="Neue Reifen   /   Gas geben"
	else:msg="Gas geben   /   Automatische Lenkung"
	var accent=AMBER if speed_hint=="BREMSEN" else ACCENT_TEXT
	slant(555,767,496,87,11,GAUGE)
	box(571,781,5,59,2.5,accent)
	txt(b.phase(),596,774,30,WHITE,DISPLAY)
	txt(speed_hint,1022,778,23,accent,RACE,2)
	txt(msg,596,813,21,PALE,TEXT)

func service_hud():
	var b=game.race.player.pit
	hud_anchor(Vector2(-1,-1))
	panel(35,32,418,116,GAUGE)
	stripes(53,50,17)
	stamp("BOX   %02d   /   REIFENWECHSEL"%(b.slot+1),89,47,18,SUB,2.1)
	txt(b.phase(),50,68,55,WHITE,DISPLAY)
	hud_anchor(Vector2(1,-1))
	panel(1320,32,246,116,GAUGE)
	stamp("RESTZEIT",1343,47,18,SUB,1.9)
	txt(("%.1f S"%maxf(.0,b.TIME-b.clock)).replace(".",","),1342,68,55,WHITE,DISPLAY)
	pause_icon()
	hud_anchor(Vector2.DOWN)
	var names=["VORNE LINKS","VORNE RECHTS","HINTEN LINKS","HINTEN RECHTS"]
	for i in 4:
		var t=b.wheel_time(i)
		var fresh=(b.mask & (1<<i))!=0
		var x=51.+i*386.
		var col_t=GOOD if fresh else AMBER
		var value="NEU" if fresh else ("–" if t>2.25 else "%d %%"%roundi((1.-b.wear[i])*100.))
		panel(x-17,766,372,99,GAUGE)
		txt(names[i],x,791,21,PALE,BOLD)
		txt(value,x+339,783,31,col_t,DISPLAY,2,true)
		rect(x,833,339,6,Color(PALE,.26))
		rect(x,833,339*clampf(t/b.TIGHT,0.,1.),6,col_t)
	progress_bar(892,8,b.clock/b.TIME)
	hud_anchor(Vector2.ZERO)

func nearby():
	var r=game.race
	var side=r.traffic.flanks(r.drivers,r.race_time)
	for j in 2:
		var d=side[j]
		if !d:continue
		var label=("BOT  ·  " if d.bot else "")+d.name
		var width=clampf(text_w(BOLD,20,label)+79.,146.,254.)
		var x=44.-shift.x/s if j==0 else 1556.-width+shift.x/s
		var tone=RED if r.traffic.gap(r.player,d)<.46 else AMBER
		var dir=-1 if j==0 else 1
		var arrow=x+24. if !j else x+width-24.
		slant(x,437.,width,45.,9.,GAUGE)
		chevron(arrow,459.,10.,dir,tone,4.)
		slant(x+width-24. if !j else x+16.,452.,11.,14.,3.,d.paint)
		fit_text(label,x+(42. if !j else 34.),446.,width-76.,20,WHITE,BOLD)

# Menus use a centered 16:9 design. The driving instruments follow the
# corners of the expanded viewport, with hit boxes in the same coordinates.
func hud_anchor(edge:Vector2):
	hud_offset=shift*edge/s
	draw_set_transform(shift+hud_offset*s,0.,Vector2(s,s))

func hud():
	var p=game.race.player
	if p.pit.working():
		service_hud()
		return
	var inside=game.cars[0].cockpit.active
	if game.show_rate:
		hud_anchor(Vector2.UP)
		var at=game.rendered_size()
		cut(688,14,224,28,7,Color(INK,.7))
		txt("%d Bilder/s   ·   %dp"%[roundi(game.rate),at.y],800,17,17,WHITE if game.rate>=50. else AMBER,BOLD,1)
	hud_anchor(Vector2.UP)
	var remaining=fposmod(p.s,game.course.length_m)/game.course.length_m if p.lap_start>=0. else 0.
	progress_bar(0,5,remaining)
	hud_anchor(Vector2(-1,-1))
	standings()
	hud_anchor(Vector2(1,-1))
	race_timing()
	tyres()
	hud_anchor(Vector2.DOWN)
	pit_guide()
	var map_scale=.707 if inside else 1.
	var origin=Vector2(7,248) if inside else Vector2(0,-18)
	draw_set_transform(Vector2(0,shift.y*2)+origin*s,0.,Vector2(s,s)*map_scale)
	mini_map()
	hud_anchor(Vector2(1,1))
	if !inside:instruments()
	var d=p.damage
	if d.peak>.001 and d.repair_left<=0.:
		var h=53. if p.pit.in_lane() else 83.
		var top=(855. if inside else 590.)-h
		var col=damage_color(d.peak)
		panel(1290,top,276,h,GAUGE)
		box(1302,top+14,5,h-28,2.5,col)
		txt("SCHADEN  %d %%"%maxi(1,roundi(d.total*100.)),1546,top+6,28,col,BOLDI,2)
		if !p.pit.in_lane():txt("Reparieren    "+("[↓]" if pad else "[F]"),1546,top+43,19,WHITE,TEXT,2)
	hud_anchor(Vector2.ZERO)
	if game.net.live() and game.screen=="drive":nearby()
	if d.repair_left>0.:
		var left=d.repair_left
		slant(590,52,420,75,11,Color(INK,.92))
		txt(("REPARATUR     %.1f S"%left).replace(".",","),800,59,39,WHITE,RACE,1)
		rect(625,115,346,5,Color(SUB,.31))
		rect(625,115,346.*(1.-left/d.SERVICE_TIME),5,ACCENT)
	var time_left=game.countdown
	if game.screen=="countdown" or game.race.race_time<.752:
		var ready=game.screen=="countdown"
		var count=clampi(ceili(time_left),1,3)
		var word=str(count) if ready else "LOS!"
		var col=WHITE
		var strength=clampf(time_left-floorf(time_left),.0,1.) if ready else 1.-game.race.race_time/.752
		var mid=800.
		var top=69. if inside else 191.
		slant(mid-109,top,218,163,27,GAUGE)
		for i in 3:
			var lamp=Vector2(mid-34+i*34,top+25)
			var lit=!ready or i<=3-count
			var tone=ACCENT_UP if ready else WHITE
			draw_circle(lamp,13.,Color(tone,.18) if lit else INK,true,-1.,true)
			draw_circle(lamp,9.,tone if lit else Color("3a3c42"),true,-1.,true)
		txt(word,mid-6,top+(23 if ready else 44),119 if ready else 86,col,DISPLAY,1)
		box(mid-85,top+150,170.*strength,4.,2.,ACCENT)
		if ready and !inside:
			hud_anchor(Vector2.DOWN)
			box(545,808,510,49,16,GAUGE)
			var hint="RT   GAS     /     LINKER STICK   LENKEN" if pad else "W   GAS       A   D   LENKEN       S   BREMSE"
			if game.rig.ready:hint="PEDALE    /    G   RÜCKWÄRTSGANG"
			elif game.rig.connected:hint="F3   LENKRAD EINRICHTEN"
			txt(hint,803,818,21,WHITE,BOLD,1)
			hud_anchor(Vector2.ZERO)
	else:
		hint()
		if game.toast_time>0.:
			var phrase=game.toast
			var ww=minf(790.,text_w(BOLD,22,phrase)+76.)
			var top=138. if d.repair_left>0. else 46.
			slant(800-ww*.5,top,ww,53.,9.,Color(INK,.85))
			fit_text(phrase,800.,top+11.,ww-68.,22,WHITE,BOLD,1)
	if game.race.player.invuln>0. and d.repair_left<=0.:
		var top=248. if inside else 718.+shift.y/s
		slant(690,top,220,35,6,GAUGE)
		txt("KURZ GESCHÜTZT",800.,top+5.,18,WHITE,BOLD,1)

func _draw():
	if !game:return
	s=minf(size.x/1600.,size.y/900.)
	if s<=.01:return
	shift=.5*(size-Vector2(1600,900)*s)
	draw_set_transform(shift,0.,Vector2(s,s))
	hits.clear()
	match game.screen:
		"online":online_menu()
		"holding":holding()
		"race":main_menu()
		"cabin":cabin_menu()
		"graphics":options_menu()
		"wheel","bindings":wheel_menu()
		"help":help_menu()
		"pause":paused_menu()
		"inspect":inspect_menu()
		"finish":results()
		"quit":confirm_menu()
		"countdown","drive":hud()
	if game.changing_state:
		rect(-1440.,-1500.,5400.,4400.,Color(INK,.914))
		mark(768,302,64,ACCENT)
		stamp("STRECKENWECHSEL",680,381,18,SUB,2.3)
		txt("SILBERSEE" if game.course.ring else "NORDSCHLEIFE",800,426,52,WHITE,DISPLAY,1)
	if game.fade>0.:rect(-1440.,-1500.,5400.,4400.,Color(INK,game.fade))

func fit_text(value:String,x:float,y:float,width:float,size_px:int,color:Color,font:Font=BOLD,align:=0,shadow:=false):
	var px=size_px
	while px>14 and text_w(font,px,value)>width:px-=1
	if text_w(font,px,value)>width:
		while !value.is_empty() and text_w(font,px,value+"…")>width:value=value.left(-1)
		value+="…"
	txt(value,x,y,px,color,font,align,shadow)

# A room code can be up to 84 characters. Keep both halves visible for copying.
func code_text(value:String,x:float,y:float,width:float):
	if text_w(BOLD,17,value)<=width:
		fit_text(value,x,y+14,width,23,WHITE,BOLD)
	else:
		var mid=ceili(value.length()*.5)
		fit_text(value.left(mid),x,y+5,width,18,WHITE,BOLD)
		fit_text(value.substr(mid),x,y+30,width,18,WHITE,BOLD)

func input_bar(key:String,value:String,prompt:String,x:float,y:float,w:float):
	var n=game.net
	var editing=n.field==key
	var color=ACCENT_TEXT if editing or active(key) else SUB
	panel(x,y,w,61,Color(WHITE,.09) if editing or active(key) else PANEL)
	if editing or active(key):box(x,y,w,61,18,Color(1.,1.,1.,0.),ACCENT_UP,2)
	if editing and n.select_text:rect(x+12,y+4,minf(w-25.,text_w(BOLD,25,value)+9.),51,Color(ACCENT,.21))
	var visible_value=value
	if editing:visible_value+="|" if int(game.timer*2.)%2==0 else " "
	if visible_value=="":visible_value=prompt
	if key=="room_code" and !value.is_empty():
		code_text(visible_value,x+17,y,w-32.)
	else:
		fit_text(visible_value,x+17,y+14,w-32.,25,WHITE if editing or !value.is_empty() else MUTED,BOLD)
	register(key,Rect2(x,y,w,61))

func online_menu():
	var n=game.net
	var r=n.room
	backdrop(true)
	logo(72.,48.)
	stripes(79,142,18)
	stamp("MULTIPLAYER    /    PRIVAT",116,139,18,SUB,2.1)
	var setup=r.phase==r.OFF
	var pending=r.phase in [r.OPENING,r.JOINING,r.STAGING]
	var headline="MIT FREUNDEN" if setup else ("VERBINDEN" if pending else "RENNRAUM")
	txt(headline,74,164,85,WHITE,DISPLAY)
	var w=661.
	if setup:
		footer()
		stamp("DEIN FAHRERNAME",80,296,16,SUB,1.9)
		input_bar("room_name",n.nickname,"Fahrername",79,325,w)
		button("room_host","RAUM ERSTELLEN",85,420,w-5,66,true)
		line(80,526,335,526,Color(WHITE,.28))
		txt("ODER",410,510,21,SUB,BOLD,1)
		line(483,526,742,526,Color(WHITE,.28))
		input_bar("room_code",n.code,"Raumcode einfügen   /   Strg + V",79,562,w)
		button("room_join","BEITRETEN",85,650,358,66,true)
		button("room_paste","EINFÜGEN",470,650,270,66,false)
		update_notice()
		panel(810.,256.,726.,516.)
		box(852,304,5,37,2.5,ACCENT)
		txt("DEIN RENNEN",880,292,40,WHITE,BOLDI)
		var values=[["Kurs",game.course.title],["Wagen",game.Spec.NAMES[game.model_choice]],["Wetter",WEATHERS[game.weather.weather]],["Runden",str(game.lap_count)],["Reifenwechsel","Pflichtstopp" if game.lap_count>=3 else "Nach Verschleiß"]]
		for i in values.size():
			var y=373+i*43
			txt(values[i][0],853,y,22,SUB,TEXT)
			txt(values[i][1],1485,y,23,WHITE,BOLD,2)
		line(852,602,1485,602,Color(WHITE,.21))
		txt("6 Startplätze   /   Bots füllen auf   /   Kollisionen an",853,622,23,WHITE,BOLD)
		txt("Ein temporärer Cloudflare-Tunnel verbindet eure PCs.",853,665,20,PALE,TEXT)
		txt("Nur den Raumcode teilen. Der Gastgeber bleibt im Spiel.",853,696,20,PALE,TEXT)
		txt("Beim Beitritt gelten Kurs und Regeln des Gastgebers.",853,726,19,SUB,TEXT)
		tool_link("back","Hauptmenü","B" if pad else "ESC",79,835)
	elif pending:
		var message="Raum wird eingerichtet …" if r.phase==r.OPENING else ("Warte auf die Fahrzeuge …" if r.phase==r.STAGING else "Raum wird gesucht …")
		var verifying=r.phase==r.OPENING and r.pending_label!=""
		if verifying:message="Raumadresse wird geprüft …"
		txt(message,79,342,36,WHITE,BOLDI)
		rect(80,410,660,5,Color(SUB,.37))
		rect(80+490*(.5+.5*sin(game.timer*2.7)),410,170,5,ACCENT)
		txt("Der Raum bleibt nur geöffnet, solange der Gastgeber da ist.",79,461,22,PALE,TEXT)
		if verifying:
			var secs=maxi(0,int(r.now()-r.check_start))
			txt("Warte auf Cloudflare   /   %02d:%02d"%[secs/60,secs%60],79,515,23,ACCENT_TEXT,BOLD)
			txt("Der Raumcode erscheint, sobald ihr euch verbinden könnt.",79,552,21,PALE,TEXT)
			txt("Das kann einige Minuten dauern. Esc beendet den Versuch.",79,585,21,PALE,TEXT)
		button("room_leave","ABBRECHEN",84,641,430,63,false,"ESC")
	else:
		footer()
		var host=r.owner
		var ready=r.roster.has(r.me) and r.roster[r.me].ready
		var track="Nordschleife" if r.rules[0]==1 else "Silbersee"
		var summary="%s    /    %s    /    %d %s"%[track,WEATHERS[r.rules[2]],r.rules[1],"Runde" if r.rules[1]==1 else "Runden"]
		txt(summary,80,277,25,PALE,BOLD)
		stamp("RAUMCODE",80,378,17,SUB,1.85)
		panel(78,416,671,68)
		code_text(r.invite,94,419,635)
		button("room_copy","CODE KOPIEREN",85,503,659,57,false)
		var field=r.lineup()
		var count=r.MAX-r.roster.size()
		var line1="Teile den Code privat mit deinen Freunden." if host else "Du startest in Box %02d. Der Gastgeber startet das Rennen."% (r.me+1)
		txt(line1,80,581,22,PALE,TEXT)
		txt("Bis zum Start ersetzt jeder neue Spieler einen Bot." if count else "Alle sechs Plätze sind belegt.",80,613,20,SUB,TEXT)
		var what="RENNEN STARTEN" if host else ("BEREIT ZURÜCKNEHMEN" if ready else "ICH BIN BEREIT")
		button("room_start" if host else "room_ready",what,85,657,658,70,!host or r.can_start(),"ENTER")
		panel(802,250,737,516)
		stamp("STARTFELD",844,287,17,SUB,1.9)
		var total="%d Spieler"%r.roster.size()
		if count>0:total+="   +   %d %s"%[count,"Bot" if count==1 else "Bots"]
		txt(total,1495,277,28,WHITE,RACE,2)
		for j in 6:
			var y=341.+j*60.
			var own=j==r.me
			if own:focus_band(831,y-6,678,49)
			line(843,y-12,1493,y-12,Color(SUB,.18))
			txt("%02d"%(j+1),845,y+1,24,ACCENT_TEXT if own else SUB,RACE)
			var rec=field[j]
			paint_chip(888,y+10,game.race.swatch(rec.model,rec.paint))
			fit_text(rec.name,915,y+2,204,22,PALE if rec.bot else WHITE,TEXT if rec.bot else BOLD)
			if own:txt("DU",1325,y+4,18,ACCENT_TEXT,BOLD,2)
			txt(game.Spec.TITLE[rec.model],1142,y+2,21,PALE,TALL)
			if rec.bot:
				slant(1434,y+2,61,28,5,Color(SUB,.14))
				txt("BOT",1465,y+4,18,PALE,BOLD,1)
			else:
				var status="HOST" if j==0 else ("BEREIT" if rec.ready else "WARTET")
				txt(status,1495,y+4,18,GOOD if rec.ready else AMBER,BOLD,2)
		var lower="Kollisionen an   /   "
		if count:lower+="Bots ("+LEVELS[r.level]+")   /   "
		fit_text(lower+("1 Pflichtstopp" if r.rules[1]>=3 else "Reifen nach Verschleiß"),844,710,545,20,SUB,TEXT)
		if !host and r.ping>=0:txt("%d ms"%r.ping,1495,710,20,PALE,BOLD,2)
		tool_link("room_leave","Raum schließen" if host else "Raum verlassen","B" if pad else "ESC",79,835)
	if r.problem!="":fit_text(r.problem,80,751,665,21,AMBER,BOLD)
	elif n.notice!="" and n.message_time>game.timer:fit_text(n.notice,80,751,665,21,WHITE,BOLD)
	if n.confirm:
		hits.clear()
		rect(-1400,-900,4400,2700,Color(INK,.84))
		panel(365,232,870,382)
		txt("RAUM SCHLIESSEN?",800,284,68,WHITE,DISPLAY,1)
		txt("Damit endet die Sitzung für alle Fahrer.",800,383,26,PALE,TEXT,1)
		button("room_cancel","BLEIBEN",426,492,340,65,true)
		button("room_leave","SCHLIESSEN",821,492,355,65,false)

func update_button():
	# Always in the same place of the main menu, so nobody has to look for a download page.
	var u=game.updater
	if !u.enabled():return
	var caption="Nach Updates suchen"
	var info="Version "+u.current
	var strong=false
	match u.phase:
		u.CHECK:caption="Suche läuft"
		u.CURRENT:info="Version %s ist aktuell"%u.current
		u.OFFER:
			caption="Update %s laden"%u.latest
			info="%d MB"%ceili(u.size/1000000.)
			strong=true
		u.LOAD:
			caption="Update %s   %d %%"%[u.latest,int(u.progress()*100.)]
			info="Anklicken zum Abbrechen"
		u.UNPACK:
			caption="Update wird vorbereitet"
			info="Version "+u.latest
		u.READY:
			caption="Neu starten und aktualisieren"
			info="Version %s ist geladen"%u.latest
			strong=true
		u.FAILED:
			caption="Update erneut laden"
			info=u.problem
			strong=true
		_:
			if u.problem!="":info=u.problem
	var focus=active("update")
	var w=text_w(BOLDI,18,caption)+84.
	var x=1544.-w
	var lit=strong or focus
	cut(x,122,w,40,12,(ACCENT_UP if focus else ACCENT) if lit else PANEL)
	if u.phase==u.LOAD:box(x+12.,156,maxf(6.,(w-24.)*u.progress()),4,2,ACCENT_UP)
	var c=WHITE if lit else ACCENT_TEXT
	# Arrow into a tray
	var m=Vector2(x+35.,141.)
	draw_line(m+Vector2(0.,-10.),m+Vector2(0.,3.),c,2.6,true)
	draw_polyline(PackedVector2Array([m+Vector2(-6.,-3.),m+Vector2(0.,4.),m+Vector2(6.,-3.)]),c,2.6,true)
	draw_polyline(PackedVector2Array([m+Vector2(-10.,4.),m+Vector2(-10.,10.),m+Vector2(10.,10.),m+Vector2(10.,4.)]),c,2.6,true)
	txt(caption,x+60.,131.,18,WHITE,BOLDI)
	var iw=text_w(TEXT,18,info)+26.
	box(x-iw-4.,122,iw,40,4,PANEL)
	txt(info,x-17.,131.,18,AMBER if u.problem!="" else PALE,TEXT,2)
	if !u.phase in [u.CHECK,u.UNPACK]:register("update",Rect2(x,120,w,44))

func update_notice():
	# Everyone in a room needs the same game, so the offer sits next to it.
	var u=game.updater
	if u.phase==u.OFF or u.phase==u.CHECK:return
	if u.phase==u.CURRENT:
		txt("Version %s   /   aktuell"%u.current,1517,212,20,SUB,TEXT,2)
		return
	panel(810.,124.,726.,112.)
	box(834,145,5,70,2.5,ACCENT)
	var title="VERSION %s IST DA"%u.latest
	var info="Du spielst %s.  Download %d MB."%[u.current,ceili(u.size/1000000.)]
	var caption="JETZT LADEN"
	match u.phase:
		u.LOAD:
			title="WIRD GELADEN   %d %%"%int(u.progress()*100.)
			info="%d von %d MB"%[int(u.progress()*u.size/1000000.),ceili(u.size/1000000.)]
			caption="ABBRECHEN"
		u.UNPACK:
			title="WIRD VORBEREITET"
			info="Das Paket wird geprüft und entpackt."
			caption=""
		u.READY:
			title="VERSION %s IST BEREIT"%u.latest
			info="Jetzt neu starten oder beim Beenden einbauen."
			caption="NEU STARTEN"
		u.FAILED:
			title="NICHT AKTUALISIERT"
			info=u.problem
			caption="ERNEUT"
	fit_text(title,880,143,340,30,WHITE,BOLDI)
	fit_text(info,880,187,345,20,AMBER if u.phase==u.FAILED else PALE,TEXT)
	if u.phase==u.LOAD:
		rect(852,226,655,4,Color(SUB,.37))
		rect(852,226,655*u.progress(),4,ACCENT)
	if caption!="":button("room_update",caption,1243,152,264,56,u.phase!=u.LOAD)

func session_pause():
	var r=game.net.room
	panel_header("ONLINE",game.course.title+"   /   Runde %d von %d"%[mini(game.race.player.laps+1,game.lap_count),game.lap_count])
	txt("Das Rennen läuft weiter. Dein Wagen bremst.",78,288,24,AMBER,BOLD)
	button("resume","WEITERFAHREN",84,369,493,67,true,"ESC")
	if can_repair():button("repair","REPARIEREN",84,451,493,57,false,"F")
	button("room_leave","RAUM SCHLIESSEN" if r.owner else "RAUM VERLASSEN",84,531,493,60,false)
	if r.owner:txt("Schließen beendet das Rennen für alle.",79,613,21,PALE,TEXT)
	if game.rig_reminder:txt("Lenkrad getrennt. Prüfe den Anschluss.",79,658,21,AMBER,TEXT)
	pause_time()

func holding():
	gradient(-1000.,584.,3700.,432.,Color(INK,.0),Color(INK,.96),true)
	footer(810)
	stripes(78,706,18)
	stamp("BOX %02d   /   ONLINE"%(game.race.player.pit.slot+1),114,703,19,SUB,2.4)
	txt("WARTE AUF STARTFREIGABE",74,731,58,WHITE,DISPLAY)
	tool_link("room_leave","Abbrechen","ESC",80,838)
