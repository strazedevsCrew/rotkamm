extends Control

# All menus, HUD instruments and icons are native vector drawing and text.
const BOLD=preload("res://assets/typography/Barlow-Bold.res")
const TEXT=preload("res://assets/typography/Barlow-Medium.res")
const BOLDI=preload("res://assets/typography/Barlow-BlackItalic.res")
const TALL=preload("res://assets/typography/BarlowCondensed-SemiBold.res")
const RACE=preload("res://assets/typography/BarlowCondensed-BoldItalic.res")
const DISPLAY=preload("res://assets/typography/BarlowCondensed-BlackItalic.res")
const WHITE=Color("f7f9f8")
const INK=Color("09121b")
const LIME=Color("e1ff3d")
const SUB=Color("bac6cd")
const PALE=Color("d4dde2")
const MUTED=Color("93a4ae")
const AMBER=Color("ffb849")
const RED=Color("ff613c")
const DARK=Color("0c151c")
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
var map_points:=PackedVector2Array()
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
			if game.mode==0:return ["start","mode","weather","laps","skill","model","paint","settings","help","quit","cockpit","track","wheel","online","pit","cabin"]
			return ["start","mode","weather","laps","model","paint","settings","help","quit","cockpit","track","wheel","online","pit","cabin"]
		"pause":
			if game.net.live():return ["resume","repair","room_leave"] if can_repair() else ["resume","room_leave"]
			if game.race.player.pit.working():return ["resume","weather","restart","home","settings","help","wheel"]
			if can_repair():return ["resume","weather","inspect","repair","restart","home","settings","help","wheel"]
			return ["resume","weather","inspect","restart","home","settings","help","wheel"]
		"inspect":return ["back","parts","repair"] if can_repair() else ["back","parts"]
		"graphics":return ["resolution","quality","gi","ssr","shadows","clouds","fog","bloom","fullscreen","volume","motion","abs","tc","esc","brake_help","mechanical","manual","hands","updates","back"]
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
				if button in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_RIGHT] and !hover.begins_with("rig_") and !hover in ["track","parts","model","mode","laps","skill","weather","quality","resolution","fog","motion","volume","paint"]:return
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
func slant(x:float,y:float,w:float,h:float,cut:float,c:Color):
	poly([x+cut,y,x+w,y,x+w-cut,y+h,x,y+h],c)
func gradient(x:float,y:float,w:float,h:float,c1:Color,c2:Color,vert:=false):
	var colors=PackedColorArray([c1,c1,c2,c2] if vert else [c1,c2,c2,c1])
	draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),colors)

func chevron(x:float,y:float,rad:float,side:int,col:Color,th:=2.5):
	draw_polyline(PackedVector2Array([Vector2(x-rad*.33*side,y-rad),Vector2(x+rad*.59*side,y),Vector2(x-rad*.33*side,y+rad)]),col,th,true)

func mark(x:float,y:float,w:float,c:Color):
	poly([x,y+.64*w,x+.34*w,y,x+.48*w,y,x+.14*w,y+.64*w],c)
	poly([x+.25*w,y+.64*w,x+.59*w,y,x+.71*w,y,x+w,y+.64*w,x+.83*w,y+.64*w,x+.645*w,y+.25*w,x+.41*w,y+.64*w],c)

func logo(x:float,y:float):
	mark(x,y+5.,54.,LIME)
	txt("ROTKAMM",x+68,y-3,36,WHITE,BOLDI)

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

func keycap(x:float,y:float,key:String,small:=false,opac:=1.,ink:=false)->float:
	var fs=15 if small else 17
	var w=maxf(31.,text_w(BOLD,fs,key)+19.)
	var back=Color(INK,opac*.65) if !ink else Color(INK,opac*.144)
	var c=Color(PALE,opac) if !ink else Color(INK,opac)
	var r=Rect2(x,y,w,26. if small else 30.)
	draw_rect(r,back)
	draw_rect(r,Color(c,.54*opac),false,1.,true)
	txt(key,x+w*.5,y+3,fs,c,BOLD,1)
	return w

func time_value(t:float,ms:bool=true)->String:
	if t>=99000. or t<0.:return "--:--,---" if ms else "--:--"
	var d=roundi(t*1000.)
	return "%02d:%02d,%03d"%[d/60000,(d/1000)%60,d%1000] if ms else "%02d:%02d"%[d/60000,(d/1000)%60]

func backdrop(strong:=false):
	gradient(-1260.,-860.,1261.,2700.,Color(INK,.988),Color(INK,.95))
	gradient(0.,-860.,373.,2700.,Color(INK,.95),Color(INK,.838))
	gradient(373.,-860.,461.,2700.,Color(INK,.838),Color(INK,.0))
	gradient(833.,-860.,2020.,2700.,Color(INK,0.),Color(INK,.09))
	gradient(-1250.,-220.,4200.,413.,Color(INK,.81),Color(INK,.0),true)
	gradient(-1250.,602.,4200.,332.,Color(INK,0.),Color(INK,.88),true)
	rect(-1250.,934.,4200.,1341.,Color(INK,.88))
	if strong:rect(-1200.,-700.,4190.,2400.,Color(INK,.45))

func button(key:String,caption:String,x:float,y:float,w:float,h:float,primary:=true,shortcut:=""):
	var now=active(key)
	var fill=(Color("eeff74") if now else LIME) if primary else (Color(WHITE,.187) if now else Color(WHITE,.068))
	var fg=INK if primary else WHITE
	var dx=3. if now else 0.
	slant(x-7.+dx,y,w+7.,h,11.,fill)
	if now and !primary:slant(x-7.,y,16.,h,11.,LIME)
	txt(caption,x+21+dx,y+(h-38.)/2.-2.,31,fg,BOLDI)
	if shortcut!="":
		var k="A" if pad else shortcut
		keycap(x+w-text_w(BOLD,15,k)-65.+dx,y+h*.5-13.,k,true,.78,primary)
	chevron(x+w-30.+dx,y+h*.5,9.,1,fg,3.5)
	register(key,Rect2(x-7.,y,w+7.,h))

func row(key:String,label:String,value:String,x:float,y:float,w:float,h:float,icon:=false,locked:=false):
	var focus=active(key) and !locked
	if focus:
		rect(x-11.,y+1,w+22.,h-2.,Color(WHITE,.077))
		rect(x-13.,y+2,3.5,h-3.,LIME)
	line(x,y+h,x+w,y+h,Color(WHITE,.171))
	txt(label,x+2,y+(h-25.)*.5-1,21,Color(SUB,.58) if locked else PALE,TEXT)
	var c=Color(MUTED,.72) if locked else (LIME if focus else WHITE)
	var center=x+w-126.
	var total=text_w(BOLD,23,value)+(39. if icon else 0.)
	if icon:weather_icon(center-total*.5+14.,y+h*.5,14.,game.weather.weather,c)
	txt(value,center+(19. if icon else 0.),y+(h-28.)*.5-1,23,c,BOLD,1)
	if !locked:
		for side in [-1,1]:
			chevron(center+side*111.,y+h*.5,6.6,side,c,2.25)
		register(key,Rect2(x,y,w-176.,h),1)
		register(key,Rect2(center-124.,y,48.,h),-1)
		register(key,Rect2(center-76.,y,202.,h),1)

func tool_link(key:String,label:String,hotkey:String,x:float,y:float):
	var now=active(key)
	var w=keycap(x,y,hotkey,false,1. if now else .82)
	txt(label,x+w+13.,y+.4,21,LIME if now else WHITE,TEXT)
	register(key,Rect2(x-5,y-9,w+24+text_w(TEXT,22,label),53))

func main_menu():
	backdrop()
	logo(72.,50.)
	var x=78.
	var w=473.
	var wx=game.weather.weather
	var focus=active("volume_toggle")
	var tint=LIME if focus else WHITE
	var sx=1422.
	var sy=67.
	var off=game.sfx.muted or game.sfx.amount<.001
	poly([sx-13,sy-5,sx-8,sy-5,sx,sy-11,sx,sy+11,sx-8,sy+5,sx-13,sy+5],tint)
	var fresh=game.updater
	if fresh.phase==fresh.LOAD:txt("Update %s   /   %d %%"%[fresh.latest,int(fresh.progress()*100.)],1517,104,20,PALE,TEXT,2,true)
	elif fresh.phase==fresh.UNPACK:txt("Update %s wird vorbereitet"%fresh.latest,1517,104,20,PALE,TEXT,2,true)
	elif fresh.phase==fresh.READY:txt("Update %s ist bereit. Es wird beim Beenden eingebaut."%fresh.latest,1517,104,20,LIME,TEXT,2,true)
	if off:
		line(sx+5,sy-5,sx+14,sy+5,tint,2.)
		line(sx+5,sy+5,sx+14,sy-5,tint,2.)
	else:
		draw_arc(Vector2(sx+1,sy),7.,-.91,.91,12,tint,1.9,true)
		draw_arc(Vector2(sx+1,sy),12.,-.91,.91,16,tint,1.9,true)
	register("volume_toggle",Rect2(sx-26,sy-24,52,48))
	line(1454,52,1454,82,Color(WHITE,.32))
	gear_icon(1487,67,LIME if active("settings") else WHITE)
	register("settings",Rect2(1461,41,52,52))
	var quitcol=LIME if active("quit") else WHITE
	line(1528,59,1544,75,quitcol,2.4)
	line(1544,59,1528,75,quitcol,2.4)
	register("quit",Rect2(1511,41,52,52))
	var in_hot=active("cabin")
	slant(731,43,275,51,10,LIME if in_hot else Color(INK,.78))
	txt("INNENRAUM",756,51,28,INK if in_hot else WHITE,BOLDI)
	keycap(936,55,"A" if pad else "I",true,1.,in_hot)
	register("cabin",Rect2(731,41,275,55))
	var hot=active("online")
	slant(1032,43,338,51,10,LIME if hot else Color(INK,.79))
	slant(1033,43,18,51,10,INK if hot else LIME)
	txt("MULTIPLAYER",1069,51,28,INK if hot else WHITE,BOLDI)
	keycap(1301,55,"F4",true,1.,hot)
	register("online",Rect2(1032,41,338,55))
	var start_y=170.
	line(x,start_y+11.,x+29.,start_y+11.,LIME,3.)
	var ring=game.course.ring
	var track_ink=LIME if active("track") else WHITE
	stamp("NÜRBURGRING" if ring else "ALPENKURS",x+44.,start_y,18,LIME,2.86)
	keycap(x+w-116.,start_y-4.,"BACK" if pad else "K")
	chevron(x+w-47.,start_y+11.,6.,-1,track_ink,2.4)
	chevron(x+w-12.,start_y+11.,6.,1,track_ink,2.4)
	txt(game.course.title.to_upper(),x-3.,206. if ring else 193.,85 if ring else 110,track_ink,DISPLAY)
	txt("20,832 km" if ring else "3,23 km",x+1,328,23,WHITE,BOLD)
	draw_circle(Vector2(x+126,343),2.6,Color(SUB,.7))
	txt("%d m Höhenunterschied"%int(game.course.rise),x+144,328,23,PALE,TEXT)
	register("track",Rect2(x-8.,151.,w+17.,218.))
	var y=388.
	line(x,y,x+w,y,Color(WHITE,.25))
	row("mode","Modus",R_TYPES[game.mode],x,y,w,61.)
	row("weather","Wetter",WEATHERS[wx],x,y+61.,w,61.,true)
	row("laps","Runden",str(game.lap_count),x,y+122.,w,61.)
	row("skill","Gegner","Ohne" if game.mode==1 else LEVELS[game.skill],x,y+183.,w,61.,false,game.mode==1)
	button("start","RENNEN STARTEN" if !game.mode else "ZEITFAHREN",x+4.,675.,w,76.,true,"ENTER")
	tool_link("pit","Boxenstart" if game.box_start else "Aufstellung","B",80,766)
	txt("1 Pflichtstopp" if game.lap_count>=3 else "Freie Stoppwahl",550,767,20,PALE,TEXT,2)
	tool_link("cockpit","Cockpit an" if game.camera.preset==4 else "Cockpit","LS" if pad else "V",751,840)
	var sw_x=1128.
	var sw_y=747.
	var model=game.model_choice
	var bright=LIME if active("model") else WHITE
	gradient(576.,658.,1012.,139.,Color(INK,.0),Color(INK,.796),true)
	keycap(606,711,"RS" if pad else "TAB")
	chevron(703,727,7.,-1,bright,3.)
	chevron(1015,727,7.,1,bright,3.)
	txt(game.Spec.TITLE[model],859.,702.,36,bright,BOLDI,1,true)
	txt(game.Spec.LAYOUT[model],860.,751.,19,PALE,TEXT,1,true)
	register("model",Rect2(590.,694.,191.,91.),-1)
	register("model",Rect2(781.,694.,273.,91.))
	line(1070,708,1070,773,Color(WHITE,.33))
	stamp("LACK",sw_x+5.,698.,15,SUB,1.86)
	var col_index=game.paint_choice
	txt(["Werksteam","Volt","Blanc","Ametrin","Tanne","Gletscher","Rubin","Glut"][col_index] if game.model_choice==3 else game.race.COLOR_NAMES[col_index],1533,692.,20,WHITE,TEXT,2,true)
	for i in game.race.PAINT.size():
		var cx=sw_x+24.+i*50.5
		var point=Vector2(cx,sw_y+8)
		var is_active=col_index==i
		var hovered=active("paint_"+str(i))
		var radius=15.8 if is_active or hovered else 14.3
		draw_circle(point,radius+1.6,Color(INK,.59),true,-1.,true)
		draw_circle(point,radius,game.race.swatch(game.model_choice,i),true,-1.,true)
		draw_arc(point+Vector2(0,2.),radius-3.8,PI*1.14,PI*1.72,16,Color(WHITE,.44),1.6,true)
		if is_active or hovered:
			draw_arc(point,21.,0.,TAU,39,LIME if active("paint") else WHITE,2.2 if is_active else 1.1,true)
		register("paint_"+str(i),Rect2(cx-24.,sw_y-16,48,48))
	line(73,809,1532,809,Color(WHITE,.216))
	tool_link("settings","Einstellungen","Y" if pad else "F2",77,840)
	tool_link("help","Steuerung","X" if pad else "F1",324,840)
	tool_link("quit","Beenden","B" if pad else "ESC",546,840)
	tool_link("wheel","MOZA R3" if game.rig.connected and game.rig.rig_name()=="MOZA R3" else "Lenkrad","F3",948,840)
	if game.rig.connected:
		draw_circle(Vector2(926,853),5.,LIME if game.rig.ready else AMBER,true,-1,true)
		if !game.rig.calibrated:txt("Lenkrad einrichten   [F3]",1531,122,19,AMBER,BOLD,2,true)
	if game.record<99999.:
		txt("Bestzeit",1203,840,21,SUB,TEXT)
		txt(time_value(game.record),1530,833,31,LIME,RACE,2)
	else:
		txt("Lack wechseln",1452,839,21,PALE,TEXT,2)
		keycap(1473,840,"RB" if pad else "C")
	register("paint",Rect2(1263,823,269,56))
func cabin_menu():
	gradient(-1440.,775.,5400.,130.,Color(INK,0.),Color(INK,.94),true)
	tool_link("back","Zurück","B" if pad else "ESC",62,835)
	tool_link("model",game.Spec.TITLE[game.model_choice],"RS" if pad else "TAB",252,835)
	txt("Ziehen zum Umsehen   /   Mausrad zum Zoomen",793,835,21,PALE,TEXT,1,true)
	tool_link("seat_center","Zentrieren","A" if pad else "0",1054,835)
	button("seat_start","FAHREN",1271,818,273,61,true,"ENTER")

func panel_header(caption:String,byline:String=""):
	backdrop()
	logo(72.,50.)
	txt(caption,75.,124.,81,WHITE,DISPLAY)
	if byline!="":txt(byline,79.,229.,23,PALE,TEXT)

func paused_menu():
	if game.net.live():
		session_pause()
		return
	panel_header("PAUSE",game.course.title+"    /    "+game.course.sector(game.race.player.s).capitalize())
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
		txt("Schaden   %d %%"%maxi(1,roundi(health.total*100.)),1517,692,30,damage_color(health.peak),BOLD,2,true)
	tool_link("settings","Einstellungen","Y" if pad else "F2",79,816)
	tool_link("help","Steuerung","X" if pad else "F1",324,816)
	tool_link("wheel","Lenkrad","F3",561,816)
	if game.rig_reminder and !game.rig.ready:txt("Lenkrad getrennt   /   F3 zum Einrichten",1517,629,23,AMBER,BOLD,2,true)
	txt("Runde %d von %d"%[mini(game.lap_count,game.race.player.laps+1),game.lap_count],1516,750,27,PALE,BOLD,2,true)
	txt(time_value(game.race.race_time),1517,777,54,WHITE,DISPLAY,2,true)

func can_repair()->bool:
	var d=game.race.player.damage
	return !game.race.player.pit.in_lane() and game.interrupted=="drive" and d.peak>.001 and d.repair_left<=0.

func damage_color(value:float)->Color:
	if value>.579:return RED
	if value>.01:return AMBER
	return LIME

func inspect_menu():
	var d=game.race.player.damage
	var c=damage_color(d.peak)
	panel_header("ZUSTAND",game.Spec.NAMES[game.model_choice]+"    /    %d von 32 Teilen beschädigt"%d.count)
	stamp("GESAMTSCHADEN",79,286,17,SUB,1.9)
	txt("%d %%"%roundi(d.total*100.),547,261,51,c,DISPLAY,2)
	line(79,324,544,324,Color(WHITE,.28))
	var pg=game.damage_page
	var labels=["Vorne links","Vorne rechts","Linke Seite","Rechte Seite","Hinten links","Hinten rechts","Frontmitte","Heckmitte"]
	var label=labels[pg]
	var focus=LIME if active("parts") else WHITE
	for sg in [-1,1]:
		chevron(311+sg*219,359,7.2,sg,focus,3.)
	txt(label,312,337,29,focus,BOLDI,1)
	register("parts",Rect2(73.,328.,185.,63.),-1)
	register("parts",Rect2(258.,328.,290.,63.),1)
	for i in 8:
		var cc=damage_color(d.regional[i]) if d.regional[i]>.01 else Color(WHITE,.248)
		rect(79.+i*59.,387.,51.,5.,cc)
		if i==pg:rect(79.+i*59.,396.,51.,2.,LIME)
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
		txt("Leistung  −%d %%     /     Grip  −%d %%"%[roundi(d.power_loss*100.),roundi(d.grip_loss*100.)],79,641,22,PALE,BOLD)
	else:
		txt("Keine Schäden" if d.peak<=0. else "Nur optische Schäden",79,641,22,PALE,TEXT)
	if can_repair():button("repair","REPARIEREN   /   2,5 S",83,716,463,62,true,"F")
	elif d.repair_left>.0:txt("Reparatur läuft",79,720,24,LIME,BOLD)
	tool_link("back","Zurück","B" if pad else "ESC",79,822)
	tool_link("parts","Bauteile   %d / 8"%(pg+1),"RB" if pad else "TAB",327,822)
	txt("Fahrzeug drehen",1442,824,22,WHITE,TEXT,2,true)
	keycap(1464,822,"←" if pad else "A")
	keycap(1509,822,"→" if pad else "D")

func setting(key:String,label:String,val:String,y:float,on:bool=false,toggle:=true,x:=85.):
	var focus=active(key)
	var w=638.
	if focus:
		rect(x-13,y+1,w+24,38,Color(WHITE,.081))
		rect(x-13,y+1,3.8,38,LIME)
	line(x,y+40.,x+w,y+40.,Color(WHITE,.144))
	txt(label,x,y+7.,22,LIME if focus else WHITE,TEXT)
	if toggle:
		var col=LIME if on else Color(WHITE,.21)
		var left=x+w-64.
		var top=y+9.
		slant(left,top,57,23,5,col)
		slant(left+(31. if on else 4.),top+3.,22.,17.,4.,INK if on else WHITE)
		txt("An" if on else "Aus",x+w-84.,y+7.4,21,PALE,TEXT,2)
		register(key,Rect2(x-12,y,w+26,40))
	else:
		var xc=x+w-107.
		txt(val,xc,y+5.6,23,WHITE,BOLD,1)
		for sg in [-1,1]:
			chevron(xc+sg*88.,y+20.6,6.4,sg,LIME if focus else PALE)
		register(key,Rect2(x-12,y,w+12,40),1)
		register(key,Rect2(xc-117.,y,64.,40),-1)

func options_menu():
	backdrop(true)
	logo(72.,43.)
	txt("EINSTELLUNGEN",75.,110.,72,WHITE,DISPLAY)
	var w=game.weather
	var y=251.
	var x=852.
	stamp("BILD UND TON",85.,211.,18,LIME,2.4)
	gradient(x-17.,193.,822.,389.,Color(INK,.794),Color(INK,.68))
	stamp("FAHRZEUG",x,211.,18,LIME,2.4)
	line(85.,y,x-129.,y,Color(WHITE,.28))
	line(x,y,x+638.,y,Color(WHITE,.28))
	setting("resolution","Auflösung",game.resolution_name(),y+0,false,false)
	setting("quality","Grafikqualität",QUALITY[w.quality],y+40,false,false)
	setting("gi","Globale Beleuchtung (SDFGI)","",y+80,w.gi)
	setting("ssr","Screen Space Reflections","",y+120,w.ssr)
	setting("shadows","Dynamische Schatten","",y+160,w.shadows)
	setting("clouds","Volumetrische Wolken","",y+200,w.clouds)
	setting("fog","Volumetrischer Nebel",w.FOG[w.fog_level],y+240,false,false)
	setting("bloom","Bloom","",y+280,w.bloom)
	setting("fullscreen","Vollbild","",y+320,game.fullscreen)
	setting("volume","Lautstärke","%d %%"%roundi((0. if game.sfx.muted else game.sfx.amount)*100.),y+360,false,false)
	setting("motion","Kopfbewegung im Cockpit",["Aus","Sanft","Normal","Stark"][game.camera.movement],y+0,false,false,x)
	setting("abs","Antiblockiersystem (ABS)","",y+40,game.race.aid_enabled("abs"),true,x)
	setting("tc","Traktionskontrolle (TC)","",y+80,game.race.aid_enabled("tc"),true,x)
	setting("esc","Stabilitätskontrolle (ESC)","",y+120,game.race.aid_enabled("esc"),true,x)
	setting("brake_help","Automatische Kurvenbremse","",y+160,game.race.brake_help,true,x)
	setting("mechanical","Schäden beeinflussen Fahrverhalten","",y+200,game.race.mechanical,true,x)
	setting("manual","Getriebe","Manuell" if game.manual_gears else "Automatik",y+240,false,false,x)
	setting("hands","Fahrerhände mit echtem Lenkrad","",y+280,game.wheel_hands,true,x)
	setting("updates","Updates automatisch laden","",y+320,game.auto_update,true,x)
	tool_link("back","Zurück","B" if pad else "ESC",83,815)
	var which=selected if keyboard else hover
	var drawn=game.rendered_size()
	var detail={
		"resolution":["Auflösung","Das 3D-Bild wird mit %d × %d berechnet."%[drawn.x,drawn.y],"Weniger Bildpunkte bringen mehr Bilder pro Sekunde."],
		"quality":["Grafikqualität","Ändert Kantenglättung, Spiegelungen und","die Reichweite der Schatten."],
		"gi":["Indirektes Licht","Die Umgebung wirft Licht auf die Strecke","und die Karosserie zurück."],
		"ssr":["Spiegelungen","Nasser Asphalt spiegelt die Fahrzeuge","und die Umgebung im Sichtfeld."],
		"shadows":["Schatten","Sonne, Autos und Objekte erzeugen","dynamische Schatten auf der Fahrbahn."],
		"clouds":["Wolken","Der Himmel berechnet das Licht in","einer beweglichen Wolkenschicht."],
		"fog":["Nebel","Licht und Schatten fallen in den Nebel.","Mit N änderst du die Dichte unterwegs."],
		"motion":["Kopfbewegung","Die Kamera folgt den Kräften beim Bremsen,","Einlenken und Überfahren von Randsteinen."],
		"hands":["Fahrerhände","Zeigt Arme und Hände auch, wenn du mit einem","angeschlossenen Lenkrad fährst."],
		"updates":["Automatische Updates","Lädt neue Versionen im Hintergrund und baut","sie beim Beenden ein. So passt es auch online."],
		"bloom":["Lichtschein","Helle Lichtquellen wie Scheinwerfer","bekommen einen weichen Lichtschein."],
		"abs":["Antiblockiersystem","Begrenzt die Bremskraft an jedem Rad.","So kannst du beim Bremsen noch lenken."],
		"tc":["Traktionskontrolle","Reduziert die Motorleistung, wenn die","Antriebsräder beim Gasgeben durchdrehen."],
		"esc":["Stabilitätskontrolle","Fängt ein ausbrechendes Heck ab. Schalte","sie aus, um selbst gegenzulenken."],
		"brake_help":["Kurvenbremse","Bremst auf Wunsch vor engen Kurven ab.","Die Lenkung bleibt komplett bei dir."],
		"manual":["Schaltwippen","E schaltet hoch, X herunter. Belege die Wippen","unter F3. Die Kupplung arbeitet automatisch."],
		"mechanical":["Schäden","Bei eingeschalteter Option kosten Schäden","Leistung und Grip. Dellen bleiben sichtbar."],
		"volume":["Ton","Regelt Motor, Reifen, Wetter und Menütöne.","Mit M schaltest du den Ton stumm."],
		"fullscreen":["Anzeige","Mit F11 wechselst du jederzeit zwischen","Fenster und Vollbild."]}
	if detail.has(which):
		var block=detail[which]
		var y0=633.
		gradient(833.,y0-23.,767.,172.,Color(INK,.92),Color(INK,.56))
		rect(833.,y0-23.,4.,172.,LIME)
		txt(block[0],866,y0,32,LIME,BOLD)
		txt(block[1],866,y0+56,23,WHITE,TEXT)
		txt(block[2],866,y0+88,23,WHITE,TEXT)
	txt("Änderungen werden automatisch gespeichert.",853,819,20,PALE,TEXT)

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
	backdrop(true)
	logo(72.,43.)
	txt("TASTENBELEGUNG" if keys else "LENKRAD",75.,110.,72,WHITE,DISPLAY)
	var state="VERBUNDEN" if r.connected else "NICHT VERBUNDEN"
	if r.ready:state="FAHRBEREIT"
	elif r.connected and !r.calibrated:state="KALIBRIEREN"
	elif r.connected and r.step<0:state="PEDALE LÖSEN"
	if !r.available:state="TREIBERMODUL FEHLT"
	elif !r.enabled:state="DEAKTIVIERT"
	elif r.status==3:state="GERÄT BELEGT"
	elif r.status==2:state="SPIEL IM HINTERGRUND"
	elif r.status<0:state="DIRECTINPUT FEHLER"
	txt(r.rig_name() if r.connected else "MOZA R3   /   PC",1492.,70.,27,WHITE,BOLDI,2)
	txt(state,1492.,113.,21,LIME if r.ready else AMBER,BOLD,2)
	draw_circle(Vector2(1510.,127.),5.5,LIME if r.ready else AMBER,true,-1,true)
	rect(62.,200.,691.,576.,Color(INK,.64))
	rect(807.,200.,714.,576.,Color(INK,.76))
	stamp("LIVE-EINGABE",859.,223.,18,LIME,2.1)
	var angle=roundi(r.steering*r.TURNS[r.turn_index]*.5)
	var sx="  /  "+r.AXES[r.profile.axis] if r.calibrated else ""
	var tx="  /  "+r.AXES[r.profile.gas] if r.calibrated else ""
	var bx="  /  "+r.AXES[r.profile.stop] if r.calibrated else ""
	axis_meter(859.,272.,"Lenkung"+sx,r.steering,str(angle)+"°",LIME,true)
	axis_meter(859.,346.,"Gas"+tx,r.throttle,"%d %%"%roundi(r.throttle*100.),Color("74e9cf"))
	axis_meter(859.,420.,"Bremse"+bx,r.brake,"%d %%"%roundi(r.brake*100.),RED)
	stamp("DIRECTINPUT",859.,518.,17,LIME,2.05)
	for i in 8:
		var x=858.+i*77.
		var v=r.read_axis(i)
		var present=r.connected and r.mask&(1<<i)
		var col=Color(WHITE,.16) if !present else LIME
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
		stamp("KALIBRIERUNG     /     %02d   VON   06"%(r.step+1),90,226,18,LIME,2.12)
		for j in 6:slant(91+j*105,286,97,8,2,LIME if r.step>=j else Color(WHITE,.24))
		txt(r.STEPS[r.step],89,326,48,WHITE,DISPLAY)
		txt(r.GUIDE[r.step],90,420,22,WHITE,TEXT)
		txt("Dann mit Enter oder per Klick bestätigen.",90,459,21,PALE,TEXT)
		button("rig_calibrate","SPEICHERN" if r.step==5 else "ÜBERNEHMEN",94,634,617,83,true,"ENTER")
	else:
		stamp("FAHRERPROFIL",86.,223.,18,LIME,2.1)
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
	tool_link("back","Abbrechen" if r.step>=0 or r.listening!="" else "Zurück","B" if pad else "ESC",83,815)
	if r.note!="":txt(r.note,1496.,813.,23,AMBER,BOLD,2,true)

func wheel_bindings(r):
	stamp("FUNKTION",89.,223.,18,LIME,2.1)
	for j in r.ACTIONS.size():
		var id=r.ACTIONS[j]
		var key="rig_key_"+id
		var y=251.+j*35.
		var focus=active(key) or r.listening==id
		var fg=LIME if focus else WHITE
		if focus:rect(77.,y,655.,34.,Color(WHITE,.11))
		txt(r.LABELS[j],90.,y+5.,21,fg,TEXT)
		var label="Taste drücken …" if r.listening==id else r.keyname(r.binds.get(id,-1))
		txt(label,702.,y+5.,21,fg,BOLD,2)
		line(89.,y+34.,716.,y+34.,Color(WHITE,.13))
		register(key,Rect2(77.,y,655.,35.))
	txt("Enter oder Klick zum Belegen   /   Entf zum Löschen",88.,730.,19,PALE,TEXT)

func help_menu():
	backdrop(true)
	logo(72.,43.)
	txt("STEUERUNG",75.,111.,72,WHITE,DISPLAY)
	stamp("QUELLEN UND HINWEISE",1142,145,16,LIME,2.)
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
		["Nebel wechseln","N","Einstellungen"],
		["Pause und Wettermenü","Esc   /   P","Start"],
		["Ton an / aus","M","–"],
		["Auto im Menü wechseln","Tab   /   Umschalt + Tab","Rechter Stick drücken"]]
	var x=79.
	var y=217.
	rect(57.,y-17.,1035.,606.,Color(INK,.55))
	for a in [[x,"AKTION"],[x+388,"TASTATUR"],[x+729,"CONTROLLER"]]:stamp(a[1],a[0],y,16,LIME,1.94)
	for i in actions.size():
		var a=actions[i]
		var top=y+34.+29.9*i
		line(x,top-5.,1064.,top-5.,Color(WHITE,.159))
		txt(a[0],x,top+3.,21,PALE,TEXT)
		txt(a[1],x+388.,top+3.,21,WHITE,BOLD)
		txt(a[2],x+729.,top+3.,21,WHITE,BOLD)
	tool_link("back","Zurück","B" if pad else "ESC",80,815)
	txt("F11    Vollbild",1064.,817.,21,PALE,TEXT,2)
	rect(1112.,200.,414.,606.,Color(INK,.71))
	stamp("FAHRZEUG",1142,217,16,LIME,2.)
	var accent=LIME if active("lc_credit") else WHITE
	txt("LC-GT3 by LibreCorsa",1142,248,25,accent,BOLD)
	line(1142,282,1402,282,accent,1.)
	txt("librecorsa.org",1142,289,19,accent,TEXT)
	register("lc_credit",Rect2(1130,245,371,70))
	txt("© 2026 Alp Yalay  ·  AGPL-3.0+",1142,322,18,PALE,TEXT)
	txt("Für ROTKAMM angepasst",1142,347,18,PALE,TEXT)
	txt("Dateien und Lizenz in Lizenzen/LC-GT3",1142,372,17,SUB,TEXT)
	stamp("LENKRAD",1142,419,16,LIME,2.)
	tool_link("wheel","Lenkrad einrichten","F3",1142,449)
	txt("G    Rückwärtsgang im Stand",1142,491,19,PALE,TEXT)
	txt("F2    Getriebe auf Manuell stellen",1142,519,18,PALE,TEXT)
	stamp("NORDSCHLEIFE",1142,571,16,LIME,2.)
	txt("K    Kurs im Menü wechseln",1142,605,20,WHITE,BOLD)
	txt("© OpenStreetMap-Mitwirkende",1142,646,18,PALE,TEXT)
	txt("openstreetmap.org/copyright",1142,670,17,SUB,TEXT)
	txt("© GeoBasis-DE / LVermGeoRP 2026",1142,700,17,PALE,TEXT)
	txt("dl-de/by-2-0   ·   lvermgeo.rlp.de",1142,722,17,SUB,TEXT)
	txt("Daten bearbeitet   ·   ODbL 1.0",1142,744,17,SUB,TEXT)
	txt("Details in Lizenzen/Nordschleife.txt",1142,767,17,SUB,TEXT)

func confirm_menu():
	rect(-1400.,-840.,4400.,2700.,Color(INK,.737))
	rect(460,273,680,354,Color("111e29"))
	rect(460,273,680,4,LIME)
	mark(767,312,66,LIME)
	txt("SPIEL BEENDEN?",800,382,61,WHITE,DISPLAY,1)
	button("cancel","ZURÜCK",520,504,256,64,true)
	button("exit","BEENDEN",823,504,260,64,false)

func results():
	backdrop()
	var race=game.race
	var p=race.player
	logo(72.,48.)
	stamp(game.course.title.to_upper()+"   /   ZIEL",79,148,19,LIME,2.1)
	txt("GESCHAFFT" if game.mode==1 else ("SIEG!" if race.place==1 else "%d. PLATZ"%race.place),74,168,101,WHITE,DISPLAY)
	txt("Gesamtzeit",79,307,23,SUB,TEXT)
	txt(time_value(p.finish_time),551,293,39,WHITE,RACE,2)
	line(79,352,551,352,Color(WHITE,.23))
	txt("Neue Bestzeit" if game.record_broken else "Beste Runde",79,375,23,LIME if game.record_broken else SUB,TEXT)
	txt(time_value(p.fastest),551,360,39,LIME,RACE,2)
	if game.mode==0:
		for i in race.order.size():
			var d=race.order[i]
			var y=440.+32.*i
			var c=LIME if d==p else PALE
			txt("%02d"%(i+1),81,y,20,c,BOLD)
			slant(130,y+8,15,12,4,d.paint)
			fit_text(d.name,161,y,186,21,c,BOLD if d==p else TEXT)
			if game.net.live() and d.bot:
				rect(349,y+3,44,21,Color(SUB,.16))
				txt("BOT",371,y+4,15,PALE,BOLD,1)
			txt("Ausgeschieden" if d.retired else (time_value(d.finish_time) if d.finished else "%d m zurück"%maxi(0,roundi(p.s-d.s))),546,y,20,c,TEXT,2)
	else:
		for i in race.lap_times.size():
			var t=race.lap_times[i]
			var c=LIME if t==p.fastest else WHITE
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
	draw_polyline(map_points,Color(INK,.81),8.1,true)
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
			draw_colored_polygon(PackedVector2Array([center+ax*11.,center+r*7.7-ax*7.,center-ax*4.,center-r*7.7-ax*7.]),LIME)
		else:
			draw_circle(center,6.45,Color(INK,.89),true,-1.,true)
			draw_circle(center,4.7,d.paint,true,-1.,true)
	txt(game.course.sector(p.s),52.,842.,19,WHITE,BOLD,0,true)
	if game.course.ring:txt("© OpenStreetMap-Mitwirkende  ·  F1",52.,868.,13,Color(PALE,.87),TEXT,0,true)

func instruments():
	var race=game.race
	var p=race.player
	var x=1546.
	var y=774.
	var rpm=p.launch if game.screen=="countdown" else p.rpm
	var g=str(p.gear) if p.gear>0 else "R"
	var speed=roundi(absf(p.v)*3.6)
	var redline=rpm>p.spec.engine_limit*.931
	var c=RED if redline else LIME
	for j in 28:
		var col=Color(WHITE,.26)
		if (j+.1)/28.<rpm/p.spec.engine_limit:
			col=RED if j>=24 else LIME
		var height=10.+j*.498
		slant(x-324+j*11.74,719.-height,13.,height,3.8,col)
	slant(x-325,747.,73.,70.,13.,c)
	txt(g,x-290.,743.,57,INK,DISPLAY,1)
	txt("%03d"%speed,x-82,709,113,WHITE,DISPLAY,2,true)
	txt("KM/H",x-1,787,26,PALE,RACE,2,true)
	stamp("U/MIN",x-321,837,14,PALE,1.26)
	txt("%d"%(roundi(rpm/50.)*50),x-213.,833.,19,WHITE,BOLD,2,true)
	if race.assists_applied:
		txt("BREMSEINGRIFF",x,831,19,AMBER,BOLD,2,true)
	elif p.abs_active>.33 and p.brake>.09:
		txt("ABS",x,831,19,AMBER,BOLD,2,true)
	elif p.esc_active>.044:
		txt("STABILISIERUNG",x,831,19,AMBER,BOLD,2,true)
	elif p.tc>.183:
		txt("TRAKTIONSKONTROLLE",x,831,18,AMBER,BOLD,2,true)
	elif p.draft>.54 and p.v>18.:
		txt("WINDSCHATTEN",x,831,19,LIME,BOLD,2,true)
	elif game.weather.rain>.07:
		weather_icon(x-119.,846.,12.,1,PALE)
		txt("NASS",x,831.,20,PALE,BOLD,2,true)
	else:
		txt("MANUELL" if p.manual else ("SCHALTWIPPE" if p.hold_gear>0. else "AUTOMATIK"),x,831.,19,PALE,TEXT,2,true)

func race_timing():
	var race=game.race
	var p=race.player
	var pos=race.place
	var solo=game.mode==1
	stamp("ZEITFAHREN" if solo else "POSITION",53,43,17,LIME,2.1)
	if !solo:
		txt(str(pos),48,50,91,WHITE,DISPLAY,0,true)
		txt("/ %d"%race.drivers.size(),107,89,44,PALE,RACE,0,true)
		var start_idx=clampi(pos-2,0,maxi(0,race.drivers.size()-3))
		for j in mini(3,race.drivers.size()):
			var idx=start_idx+j
			var other=race.order[idx]
			var yy=166.+34.*j
			var own=other==p
			var col=LIME if own else WHITE
			if own:gradient(48,yy-2,250,33,Color(INK,.72),Color(INK,.0))
			txt(str(idx+1),57,yy,21,col,BOLD,0,true)
			slant(87,yy+7,15,13,4,other.paint)
			fit_text(other.name if !own else "DU",114,yy,182,21,MUTED if other.retired else col,BOLD if own else TEXT,0,true)
			if game.net.live() and other.bot and !other.retired and !other.pit.working() and !other.stale(race.race_time):
				rect(307,yy+3,46,22,Color(INK,.78))
				txt("BOT",330,yy+4,16,PALE,BOLD,1)
			if !own and (other.retired or other.pit.working()):txt("AUS" if other.retired else "BOX",310,yy+1,18,AMBER,BOLD,0,true)
			elif !own and other.stale(race.race_time):txt("NETZ",310,yy+1,18,AMBER,BOLD,0,true)
	elif game.record<99999.:
		txt(time_value(game.record),50,73,43,WHITE,RACE,0,true)
		txt("Persönliche Bestzeit",53,130,19,PALE,TEXT,0,true)
	else:
		txt(game.course.title.to_upper(),51,79,43,WHITE,DISPLAY,0,true)
	stamp("RUNDE",1278.,42.,17,LIME,2.)
	txt(str(mini(p.laps+1,game.lap_count)),1374,31,34,WHITE,DISPLAY,0,true)
	txt("/ %d"%game.lap_count,1402,35,29,PALE,RACE,0,true)
	txt(time_value(race.lap_time()),1548,64,59,WHITE,DISPLAY,2,true)
	txt("Gesamt",1279,149,20,PALE,TEXT,0,true)
	txt(time_value(race.race_time),1547,143,26,WHITE,RACE,2,true)
	var best=minf(p.fastest,game.record)
	if best<99999.:
		txt("Beste Runde",1279,185,20,PALE,TEXT,0,true)
		txt(time_value(best),1547,179,26,LIME,RACE,2,true)
	var remaining=fposmod(p.s,game.course.length_m)/game.course.length_m if p.lap_start>=0. else 0.
	rect(0,0,1600,4,Color(INK,.32))
	rect(0,0,remaining*1600.,4,LIME)
	var col=LIME if active("pause") else WHITE
	line(1522,40,1522,58,col,5.)
	line(1532,40,1532,58,col,5.)
	register("pause",Rect2(1497,21,60,55))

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
		txt("WAGEN ZURÜCKSETZEN    [R]",800,63,21,WHITE,BOLD,1)
	elif corner>.0096 and race.hint_dist<maxf(71.,p.v*3.13) and p.v>16.:
		var danger=p.v>race.hint_speed*1.038 and race.hint_dist<maxf(16.,(p.v*p.v-race.hint_speed*race.hint_speed)/32.+.39*p.v)
		var c=AMBER if danger else WHITE
		slant(675,46,250,61,9,Color(INK,.756))
		var dir=int(race.hint_sign)
		chevron(709,77,12.,dir,c,4.)
		chevron(723,77,12.,dir,c,4.)
		txt(str(roundi(race.hint_speed*3.6/5.)*5),824,51,39,c,DISPLAY,2)
		txt("KM/H",888,67,21,PALE,RACE,2)
		if danger:txt("BREMSEN",800,117,19,AMBER,BOLD,1,true)

func tyre_colour(left:float,b)->Color:
	if left<=1.-b.DUE:return RED
	if left<=1.-b.WARN:return AMBER
	return LIME

func tyres():
	var p=game.race.player
	var b=p.pit
	if !b.enabled:return
	var x=1276.
	var y=226.
	var required=b.required(game.lap_count)
	var locked=b.forced(p,game.lap_count)
	var scheduled=locked or b.requested
	var status="STOPP   %d"%b.stops if b.stops else "OPTIONAL"
	if game.lap_count>=3:status="PFLICHT   0/1" if required else "PFLICHT   1/1"
	if b.in_lane():status="BOX   %02d"%(b.slot+1)
	elif b.needs_tyres(p,game.lap_count):status="WECHSEL"
	gradient(x-56,y-6,343,147,Color(INK,.0),Color(INK,.78))
	stamp("PROFIL",x+2,y,16,PALE,1.8)
	txt(status,1548,y-2,18,AMBER if required or b.needs_tyres(p,game.lap_count) else LIME,BOLD,2,true)
	for j in 4:
		var col=j%2
		var row=j>>1
		var a=x+col*146.
		var top=y+30.+row*36.
		var tread=clampf(1.-b.wear[j],.0,1.)
		var tone=tyre_colour(tread,b)
		txt(["VL","VR","HL","HR"][j],a+2,top,17,PALE,BOLD,0,true)
		txt("%d %%"%roundi(100.*tread),a+125,top-5,23,WHITE if tone==LIME else tone,RACE,2,true)
		rect(a+2,top+22,123,4,Color(PALE,.23))
		rect(a+2,top+22,123*tread,4,tone)
	if !b.in_lane() and game.screen=="drive":
		var caption=("BACK" if pad else "B")+"   /   "+("Abwählen" if b.requested else "Boxenstopp")
		if scheduled:
			var dist=(p.laps+1)*game.course.length_m-p.s+b.approach(p.v)
			if b.too_late(p,game.course.length_m) or p.lap_start<.0:dist+=game.course.length_m if p.lap_start>=.0 else .0
			var suffix="%.1f km"%(dist*.001) if dist>999. else "%d m"%maxi(0,roundi(dist))
			caption=("Auto" if locked else ("BACK" if pad else "B")+" / Storno")+"   ·   "+suffix.replace(".",",")
		txt(caption,1548,y+104,19,LIME if active("pit") or scheduled else PALE,BOLD,2,true)
		if !locked:register("pit",Rect2(x,y+98,281,41))
	if game.net.live():
		var net=game.net.room
		var state="HOST" if net.owner else ("%d ms"%net.ping if net.ping>=0 else "ONLINE")
		txt(state,1548,y+146,17,PALE if net.ping<200 else AMBER,BOLD,2,true)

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
	slant(555,767,496,87,11,Color(INK,.88))
	rect(576,780,4,59,LIME)
	txt(b.phase(),596,774,30,WHITE,DISPLAY)
	txt(speed_hint,1022,778,23,LIME,RACE,2)
	txt(msg,596,813,21,PALE,TEXT)

func service_hud():
	var b=game.race.player.pit
	gradient(-1000,-220,3600,451,Color(INK,.92),Color(INK,.0),true)
	gradient(-1000,655,3600,281,Color(INK,.0),Color(INK,.93),true)
	stamp("BOX   %02d   /   REIFENWECHSEL"%(b.slot+1),53,43,18,LIME,2.1)
	txt(b.phase(),49,69,55,WHITE,DISPLAY,0,true)
	txt("RESTZEIT",1453,43,18,PALE,BOLD,2,true)
	txt(("%.1f S"%maxf(.0,b.TIME-b.clock)).replace(".",","),1454,69,55,WHITE,DISPLAY,2,true)
	var col=LIME if active("pause") else WHITE
	line(1522,43,1522,61,col,5.)
	line(1532,43,1532,61,col,5.)
	register("pause",Rect2(1497,21,60,55))
	var names=["VORNE LINKS","VORNE RECHTS","HINTEN LINKS","HINTEN RECHTS"]
	for i in 4:
		var t=b.wheel_time(i)
		var fresh=(b.mask & (1<<i))!=0
		var x=51.+i*386.
		var col_t=LIME if fresh else AMBER
		var value="NEU" if fresh else ("–" if t>2.25 else "%d %%"%roundi((1.-b.wear[i])*100.))
		txt(names[i],x,791,21,PALE,BOLD,0,true)
		txt(value,x+339,783,31,col_t,DISPLAY,2,true)
		rect(x,833,339,6,Color(PALE,.26))
		rect(x,833,339*minf(1.,t/b.TIGHT),6,col_t)
	rect(0,892,1600,8,Color(INK,.75))
	rect(0,892,1600.*(b.clock/b.TIME),8,LIME)

func nearby():
	var r=game.race
	var side=r.traffic.flanks(r.drivers,r.race_time)
	for j in 2:
		var d=side[j]
		if !d:continue
		var label=("BOT  ·  " if d.bot else "")+d.name
		var width=clampf(text_w(BOLD,20,label)+79.,146.,254.)
		var x=44. if j==0 else 1556.-width
		var tone=RED if r.traffic.gap(r.player,d)<.46 else AMBER
		var dir=-1 if j==0 else 1
		var arrow=x+24. if !j else x+width-24.
		slant(x,437.,width,45.,9.,Color(INK,.84))
		chevron(arrow,459.,10.,dir,tone,4.)
		slant(x+width-24. if !j else x+16.,452.,11.,14.,3.,d.paint)
		fit_text(label,x+(42. if !j else 34.),446.,width-76.,20,WHITE,BOLD)

func hud():
	if game.race.player.pit.working():
		service_hud()
		return
	var inside=game.cars[0].cockpit.active
	gradient(-1000.,-220.,3600.,461.,Color(INK,.819),Color(INK,.0),true)
	if !inside:gradient(-1000.,634.,3600.,361.,Color(INK,.0),Color(INK,.79),true)
	gradient(-19.,-12.,373.,327.,Color(INK,.48),Color(INK,.0))
	gradient(1163.,-9.,474.,287.,Color(INK,.0),Color(INK,.414))
	race_timing()
	tyres()
	if game.net.live() and game.screen=="drive":nearby()
	pit_guide()
	if inside:
		draw_set_transform(shift+Vector2(7.,260.)*s,0.,Vector2(s,s)*.707)
		mini_map()
		draw_set_transform(shift,0.,Vector2(s,s))
	else:mini_map()
	if !inside:instruments()
	var d=game.race.player.damage
	if d.repair_left>0.:
		var left=d.repair_left
		slant(590,52,420,75,11,Color(INK,.92))
		txt(("REPARATUR     %.1f S"%left).replace(".",","),800,59,39,WHITE,RACE,1)
		rect(625,115,346,5,Color(SUB,.31))
		rect(625,115,346.*(1.-left/d.SERVICE_TIME),5,LIME)
	elif d.peak>.001:
		var top=772 if inside else 591
		var col=damage_color(d.peak)
		gradient(1210,top,365,83,Color(INK,.0),Color(INK,.87))
		txt("SCHADEN  %d %%"%maxi(1,roundi(d.total*100.)),1540,top+3,28,col,BOLDI,2,true)
		if !game.race.player.pit.in_lane():txt("Reparieren    "+("[↓]" if pad else "[F]"),1540,top+41,19,WHITE,TEXT,2,true)
	var time_left=game.countdown
	if game.screen=="countdown" or game.race.race_time<.752:
		var ready=game.screen=="countdown"
		var count=clampi(ceili(time_left),1,3)
		var word=str(count) if ready else "LOS!"
		var col=LIME if !ready else WHITE
		var strength=clampf(time_left-floorf(time_left),.0,1.) if ready else 1.-game.race.race_time/.752
		var mid=800.
		var dy=-133 if inside else 0
		slant(mid-112,229+dy,224,142,24,Color(INK,.79))
		txt(word,mid,212+dy,131 if ready else 100,col,DISPLAY,1,true)
		rect(mid-109,372+dy,206.*strength,4.4,LIME)
		if ready and !inside:
			slant(561,808,490,49,9,Color(INK,.74))
			var hint="RT   GAS     /     LINKER STICK   LENKEN" if pad else "W   GAS       A   D   LENKEN       S   BREMSE"
			if game.rig.ready:hint="PEDALE    /    G   RÜCKWÄRTSGANG"
			elif game.rig.connected:hint="F3   LENKRAD EINRICHTEN"
			txt(hint,803,818,21,WHITE,BOLD,1)
	else:
		hint()
		if game.toast_time>0.:
			var phrase=game.toast
			var ww=text_w(BOLD,22,phrase)+76.
			var top=138. if d.repair_left>0. else 46.
			slant(800-ww*.5,top,ww,53.,9.,Color(INK,.85))
			txt(phrase,800.,top+11.,22,LIME,BOLD,1)
	if game.race.player.invuln>0. and d.repair_left<=0.:
		txt("KURZ GESCHÜTZT",800.,130. if inside else 750.,18,LIME,BOLD,1,true)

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
		stamp("STRECKENWECHSEL",662,381,18,LIME,2.3)
		txt("SILBERSEE" if game.course.ring else "NORDSCHLEIFE",800,426,52,WHITE,DISPLAY,1)
	if game.fade>0.:rect(-1440.,-1500.,5400.,4400.,Color(INK,game.fade))




func fit_text(value:String,x:float,y:float,width:float,size_px:int,color:Color,font:Font=BOLD,align:=0,shadow:=false):
	var px=size_px
	while px>13 and text_w(font,px,value)>width:px-=1
	txt(value,x,y,px,color,font,align,shadow)

func input_bar(key:String,value:String,prompt:String,x:float,y:float,w:float):
	var n=game.net
	var editing=n.field==key
	var color=LIME if editing or active(key) else SUB
	rect(x,y,w,61,Color(INK,.76))
	rect(x,y+59,w,2,color)
	if editing and n.select_text:rect(x+13,y+11,minf(w-29.,text_w(BOLD,25,value)+7.),37,Color(LIME,.26))
	var visible_value=value
	if editing and int(game.timer*2.)%2==0:visible_value+="|"
	if visible_value=="":visible_value=prompt
	fit_text(visible_value,x+17,y+14,w-32.,25,WHITE if editing or !value.is_empty() else MUTED,BOLD)
	register(key,Rect2(x,y,w,61))

func online_menu():
	var n=game.net
	var r=n.room
	backdrop(true)
	logo(72.,48.)
	stamp("MULTIPLAYER     /     PRIVAT",79,144,18,LIME,2.1)
	var setup=r.phase==r.OFF
	var pending=r.phase in [r.OPENING,r.JOINING,r.STAGING]
	var headline="MIT FREUNDEN" if setup else ("VERBINDEN" if pending else "RENNRAUM")
	txt(headline,74,164,85,WHITE,DISPLAY)
	var w=661.
	if setup:
		stamp("DEIN FAHRERNAME",80,296,16,LIME,1.9)
		input_bar("room_name",n.nickname,"Fahrername",79,325,w)
		button("room_host","RAUM ERSTELLEN",85,420,w-5,66,true)
		line(80,526,335,526,Color(WHITE,.28))
		txt("ODER",410,510,21,SUB,BOLD,1)
		line(483,526,742,526,Color(WHITE,.28))
		input_bar("room_code",n.code,"Raumcode einfügen   /   Strg + V",79,562,w)
		button("room_join","BEITRETEN",85,650,358,66,true)
		button("room_paste","EINFÜGEN",470,650,270,66,false)
		update_notice()
		gradient(810.,256.,726.,516.,Color(INK,.93),Color(INK,.72))
		rect(852,303,6,37,LIME)
		txt("DEIN RENNEN",880,292,40,WHITE,BOLDI)
		var values=[["Kurs",game.course.title],["Wagen",game.Spec.NAMES[game.model_choice]],["Wetter",WEATHERS[game.weather.weather]],["Runden",str(game.lap_count)],["Reifenwechsel","Pflichtstopp" if game.lap_count>=3 else "Nach Verschleiß"]]
		for i in values.size():
			var y=373+i*43
			txt(values[i][0],853,y,22,SUB,TEXT)
			txt(values[i][1],1485,y,23,WHITE,BOLD,2)
		line(852,602,1485,602,Color(WHITE,.21))
		txt("6 Startplätze   /   Bots füllen auf   /   Kollisionen an",853,622,23,LIME,BOLD)
		txt("Ein temporärer Cloudflare-Tunnel verbindet eure PCs.",853,665,20,PALE,TEXT)
		txt("Nur den Raumcode teilen. Der Gastgeber bleibt im Spiel.",853,696,20,PALE,TEXT)
		txt("Beim Beitritt gelten Kurs und Regeln des Gastgebers.",853,726,19,SUB,TEXT)
		tool_link("back","Hauptmenü","B" if pad else "ESC",79,815)
	elif pending:
		var message="Raum wird eingerichtet …" if r.phase==r.OPENING else ("Warte auf die Fahrzeuge …" if r.phase==r.STAGING else "Raum wird gesucht …")
		var verifying=r.phase==r.OPENING and r.pending_label!=""
		if verifying:message="Raumadresse wird geprüft …"
		txt(message,79,342,36,WHITE,BOLDI)
		rect(80,410,660,5,Color(SUB,.37))
		rect(80+490*(.5+.5*sin(game.timer*2.7)),410,170,5,LIME)
		txt("Der Raum bleibt nur geöffnet, solange der Gastgeber da ist.",79,461,22,PALE,TEXT)
		if verifying:
			var secs=maxi(0,int(r.now()-r.check_start))
			txt("Warte auf Cloudflare   /   %02d:%02d"%[secs/60,secs%60],79,515,23,LIME,BOLD)
			txt("Der Raumcode erscheint, sobald ihr euch verbinden könnt.",79,552,21,PALE,TEXT)
			txt("Das kann einige Minuten dauern. Esc beendet den Versuch.",79,585,21,PALE,TEXT)
		button("room_leave","ABBRECHEN",84,641,430,63,false,"ESC")
	else:
		var host=r.owner
		var ready=r.roster.has(r.me) and r.roster[r.me].ready
		var track="Nordschleife" if r.rules[0]==1 else "Silbersee"
		var summary="%s    /    %s    /    %d %s"%[track,WEATHERS[r.rules[2]],r.rules[1],"Runde" if r.rules[1]==1 else "Runden"]
		txt(summary,80,277,25,PALE,BOLD)
		stamp("RAUMCODE",80,378,17,LIME,1.85)
		rect(78,416,671,68,Color(INK,.87))
		fit_text(r.invite,94,435,635,23,WHITE,BOLD)
		button("room_copy","CODE KOPIEREN",85,503,659,57,false)
		var field=r.lineup()
		var count=r.MAX-r.roster.size()
		var line1="Teile den Code privat mit deinen Freunden." if host else "Du startest in Box %02d. Der Gastgeber startet das Rennen."% (r.me+1)
		txt(line1,80,581,22,PALE,TEXT)
		txt("Bis zum Start ersetzt jeder neue Spieler einen Bot." if count else "Alle sechs Plätze sind belegt.",80,613,20,SUB,TEXT)
		var what="RENNEN STARTEN" if host else ("BEREIT ZURÜCKNEHMEN" if ready else "ICH BIN BEREIT")
		button("room_start" if host else "room_ready",what,85,657,658,70,!host or r.can_start(),"ENTER")
		gradient(802,250,737,516,Color(INK,.95),Color(INK,.69))
		stamp("STARTFELD",844,287,17,LIME,1.9)
		var total="%d Spieler"%r.roster.size()
		if count>0:total+="   +   %d %s"%[count,"Bot" if count==1 else "Bots"]
		txt(total,1495,277,28,WHITE,RACE,2)
		for j in 6:
			var y=341.+j*60.
			var own=j==r.me
			if own:rect(831,y-6,678,49,Color(LIME,.088))
			line(843,y-12,1493,y-12,Color(SUB,.18))
			txt("%02d"%(j+1),845,y+1,24,LIME if own else SUB,RACE)
			var rec=field[j]
			slant(888,y+10,14,13,3,game.race.swatch(rec.model,rec.paint))
			fit_text(rec.name+("  · DU" if own else ""),915,y+2,208,22,PALE if rec.bot else WHITE,TEXT if rec.bot else BOLD)
			txt(game.Spec.TITLE[rec.model],1142,y+2,21,PALE,TALL)
			if rec.bot:
				slant(1434,y+2,61,28,5,Color(SUB,.14))
				txt("BOT",1465,y+4,18,PALE,BOLD,1)
			else:
				var status="HOST" if j==0 else ("BEREIT" if rec.ready else "WARTET")
				txt(status,1495,y+4,18,LIME if rec.ready else AMBER,BOLD,2)
		var lower="Kollisionen an   /   "
		if count:lower+="Bots ("+LEVELS[r.level]+")   /   "
		fit_text(lower+("1 Pflichtstopp" if r.rules[1]>=3 else "Reifen nach Verschleiß"),844,710,545,20,SUB,TEXT)
		if !host and r.ping>=0:txt("%d ms"%r.ping,1495,710,20,PALE,BOLD,2)
		tool_link("room_leave","Raum schließen" if host else "Raum verlassen","ESC",79,815)
	if r.problem!="":fit_text(r.problem,80,751,665,21,AMBER,BOLD)
	elif n.notice!="" and n.message_time>game.timer:fit_text(n.notice,80,751,665,21,LIME,BOLD)
	if n.confirm:
		hits.clear()
		rect(-1100,-700,3800,2400,Color(INK,.88))
		txt("RAUM SCHLIESSEN?",800,284,68,WHITE,DISPLAY,1)
		txt("Damit endet die Sitzung für alle Fahrer.",800,383,26,PALE,TEXT,1)
		button("room_cancel","BLEIBEN",426,492,340,65,true)
		button("room_leave","SCHLIESSEN",821,492,355,65,false)

func update_notice():
	# Everyone in a room needs the same game, so the offer sits next to it.
	var u=game.updater
	if u.phase==u.OFF or u.phase==u.CHECK:return
	if u.phase==u.CURRENT:
		txt("Version %s   /   aktuell"%u.current,1517,212,20,SUB,TEXT,2)
		return
	gradient(810.,124.,726.,112.,Color(INK,.93),Color(INK,.72))
	rect(852,145,6,70,LIME)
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
		rect(852,226,655*u.progress(),4,LIME)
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
	txt(time_value(game.race.race_time),1517,777,54,WHITE,DISPLAY,2,true)

func holding():
	gradient(-1000.,584.,3700.,432.,Color(INK,.0),Color(INK,.96),true)
	stamp("BOX %02d   /   ONLINE"%(game.race.player.pit.slot+1),78,703,19,LIME,2.4)
	txt("WARTE AUF STARTFREIGABE",74,731,58,WHITE,DISPLAY)
	tool_link("room_leave","Abbrechen","ESC",80,823)



