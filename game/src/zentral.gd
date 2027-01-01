extends Control
# Centre screen of the E-Klasse. Standing still it shows the start page with the
# apps, on the track the lap recorder with the course and all cars on it.
const TEXT=preload("res://assets/typography/BarlowCondensed-SemiBold.res")
const BOLD=preload("res://assets/typography/Barlow-Bold.res")
const WHITE=Color("f6f9ff")
const SOFT=Color("a8b6c8")
const APPS=[["Radio","f6c51d"],["Performance","d3222a"],["TRACK PACE","d3222a"],["Einstellungen","8b939d"],["Komfort","f08a24"],["Routinen","d94fa0"],["Telefon","3fc98a"],["Medien","c95fe0"]]
var driving:=false
var line:=PackedVector2Array()
var course
var cars:=[]
var lap_time:=0.
var best:=0.
var last:=0.
var lap:=1
var laps:=1
var sector:=""
var drawn:=false
var low:=Vector2.ZERO
var factor:=1.
var shift:=Vector2.ZERO

func report(p,game):
	var now=game.screen not in ["cabin","countdown"]
	if game.course!=course or line.is_empty():fit(game.course)
	if !now and !driving and drawn:return
	driving=now
	drawn=true
	cars.clear()
	for d in game.race.drivers:
		if d.retired:continue
		var at=game.course.pos(d.s)
		cars.append([(Vector2(at.x,at.z)-low)*factor+shift,d.paint,d==p])
	lap_time=maxf(0.,game.race.race_time-p.lap_start) if p.lap_start>=0. else 0.
	best=game.race.best_lap
	last=p.last_lap
	lap=mini(game.lap_count,p.laps+1)
	laps=game.lap_count
	sector=game.course.sector(p.s)
	queue_redraw()

func fit(new_course):
	course=new_course
	line.clear()
	low=Vector2(1e6,1e6)
	var high=-low
	for q in course.center:
		low=low.min(Vector2(q.x,q.z))
		high=high.max(Vector2(q.x,q.z))
	var span=high-low
	factor=minf(610./span.x,410./span.y)
	shift=Vector2(58.,86.)+(Vector2(610.,410.)-span*factor)*.5
	var step=maxi(1,course.count/420)
	for i in range(0,course.count,step):
		var q=course.center[i]
		line.append((Vector2(q.x,q.z)-low)*factor+shift)
	line.append(line[0])
	drawn=false

func txt(t:String,x:float,y:float,px:int,c:Color,font:Font=TEXT,align:=0.):
	var w=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(font,Vector2(x-w*align,y+font.get_ascent(px)),t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func round_rect(r:Rect2,radius:float,c:Color):
	var s=StyleBoxFlat.new()
	s.bg_color=c
	s.set_corner_radius_all(int(radius))
	s.anti_aliasing=true
	draw_style_box(s,r)

func clock(t:float)->String:
	if t<=0. or t>9000.:return "-:--.---"
	var ms=int(t*1000.)
	return "%d:%02d.%03d"%[ms/60000,ms/1000%60,ms%1000]

func _draw():
	if driving:pace()
	else:home()
	# Climate bar.
	draw_rect(Rect2(0,569,size.x,72),Color("07090c"))
	txt("21,5°",64,583,33,WHITE,TEXT,.5)
	txt("21,5°",size.x-64,583,33,WHITE,TEXT,.5)
	txt("AUTO",190,585,28,SOFT,TEXT,.5)
	txt("A/C",size.x-190,585,28,SOFT,TEXT,.5)
	txt("MENÜ",330,585,28,WHITE,TEXT,.5)
	var c=Vector2(size.x*.5,606)
	draw_colored_polygon(PackedVector2Array([c+Vector2(-23,-1),c+Vector2(0,-21),c+Vector2(23,-1),c+Vector2(15,-1),c+Vector2(15,17),c+Vector2(-15,17),c+Vector2(-15,-1)]),WHITE)
	for s in [-1,1]:
		var x=c.x+190.+s*26.
		draw_colored_polygon(PackedVector2Array([Vector2(x+s*13.,605),Vector2(x-s*8.,593),Vector2(x-s*8.,617)]),WHITE)
		draw_line(Vector2(x+s*15.,593),Vector2(x+s*15.,617),WHITE,3.)

func home():
	# Pale street map behind the blue sheet with the apps.
	draw_rect(Rect2(0,0,size.x,570),Color("cdd6dc"))
	for i in 14:
		var y=-180.+i*66.
		draw_line(Vector2(0,y),Vector2(size.x,y+150.),Color("f5f7f8"),11. if i%3==0 else 5.,true)
		draw_line(Vector2(i*92.,0),Vector2(i*92.-130.,570),Color("f5f7f8"),9. if i%4==0 else 4.,true)
	draw_line(Vector2(0,420),Vector2(size.x,300),Color("f0c35a"),13.,true)
	round_rect(Rect2(112,42,936,500),24.,Color("12305f"))
	round_rect(Rect2(112,42,936,250),24.,Color(.13,.31,.60,.5))
	for i in 8:
		var x=238.+(i%4)*228.
		var y=86.+(i/4)*226.
		round_rect(Rect2(x-62,y,124,124),27.,Color(APPS[i][1]))
		round_rect(Rect2(x-62,y,124,58),27.,Color(1.,1.,1.,.13))
		icon(i,Vector2(x,y+62.))
		txt(APPS[i][0],x,y+131.,31,WHITE,TEXT,.5)

func icon(i:int,c:Vector2):
	match i:
		0:
			for r in [12.,25.,38.]:draw_arc(c+Vector2(0,13),r,-2.4,-.74,18,WHITE,6.,true)
			draw_circle(c+Vector2(0,15),6.,WHITE,true,-1.,true)
		1:
			draw_arc(c+Vector2(0,10),35.,-PI,0.,28,WHITE,7.,true)
			draw_line(c+Vector2(0,10),c+Vector2(19,-14),WHITE,6.,true)
		2:
			for a in 2:
				for b in 5:
					if (a+b)%2==0:draw_rect(Rect2(c+Vector2(-37+b*15,-19+a*19),Vector2(15,19)),WHITE)
			draw_rect(Rect2(c+Vector2(-37,-19),Vector2(75,38)),WHITE,false,3.)
		3:
			draw_arc(c,20.,0.,TAU,32,WHITE,11.,true)
			for k in 8:draw_line(c+Vector2.from_angle(k*PI/4.)*24.,c+Vector2.from_angle(k*PI/4.)*37.,WHITE,10.,true)
		4:
			draw_polyline(PackedVector2Array([c+Vector2(-22,-32),c+Vector2(-11,15),c+Vector2(25,17)]),WHITE,13.,true)
			draw_line(c+Vector2(-15,31),c+Vector2(24,31),WHITE,7.,true)
		5:
			draw_arc(c,28.,.5,5.5,36,WHITE,8.,true)
			draw_colored_polygon(PackedVector2Array([c+Vector2(14,-32),c+Vector2(38,-20),c+Vector2(15,-3)]),WHITE)
		6:
			draw_arc(c+Vector2(18,-18),44.,1.75,2.96,20,WHITE,14.,true)
			for q in [Vector2(-25,-17),Vector2(15,25)]:draw_circle(c+q,11.,WHITE,true,-1.,true)
		7:
			for x in [-18,22]:
				draw_circle(c+Vector2(x-8,25),11.,WHITE,true,-1.,true)
				draw_line(c+Vector2(x,25),c+Vector2(x,-27),WHITE,6.,true)
			draw_line(c+Vector2(-21,-26),c+Vector2(25,-26),WHITE,11.)

func pace():
	draw_rect(Rect2(0,0,size.x,570),Color("0b0e13"))
	draw_rect(Rect2(0,0,size.x,58),Color("171c24"))
	txt("TRACK PACE",30,8,35,WHITE,BOLD)
	draw_rect(Rect2(0,56,size.x,3),Color("d3222a"))
	txt(sector,size.x-30.,12,30,SOFT,TEXT,1.)
	draw_polyline(line,Color("333d4b"),15.,true)
	draw_polyline(line,WHITE,5.,true)
	for c in cars:
		if c[2]:continue
		draw_circle(c[0],10.,Color("0b0e13"),true,-1.,true)
		draw_circle(c[0],7.5,c[1],true,-1.,true)
	for c in cars:
		if !c[2]:continue
		draw_circle(c[0],17.,Color(.83,.13,.16,.4),true,-1.,true)
		draw_circle(c[0],10.5,Color("ff3b3f"),true,-1.,true)
		draw_circle(c[0],4.5,WHITE,true,-1.,true)
	var rows=[["RUNDE","%d / %d"%[lap,laps]],["AKTUELL",clock(lap_time)],["LETZTE",clock(last)],["BESTE",clock(best)]]
	for i in 4:
		var y=82.+i*118.
		round_rect(Rect2(736,y,394,104),12.,Color("171c24"))
		txt(rows[i][0],758,y+7.,27,SOFT)
		txt(rows[i][1],1108,y+34.,54,WHITE,BOLD,1.)
