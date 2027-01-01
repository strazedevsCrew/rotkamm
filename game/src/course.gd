extends RefCounted

# Each sample uses the local forward, right and up vectors. Distance is in metres.
var length_m := 0.0
var count := 0
var stride := 1.0
var center := PackedVector3Array()
var forward := PackedVector3Array()
var right := PackedVector3Array()
var curvature := PackedFloat32Array()
var ring:=false
var profile_data:=PackedFloat32Array()
var areas:PackedStringArray=[]
var starts:PackedFloat32Array=[]
var title:="Silbersee"
var show_at:=163.
var rise:=45.

func _init(track:int=0):
	ring=track==1
	var src="res://assets/eifel/" if ring else "res://assets/"
	var f=FileAccess.open(src+"course.dat",FileAccess.READ)
	count=f.get_32()
	length_m=f.get_float()
	stride=length_m/count
	var vals=f.get_buffer(count*40).to_float32_array()
	for i in count:
		var j=i*10
		center.push_back(Vector3(vals[j],vals[j+1],vals[j+2]))
		forward.push_back(Vector3(vals[j+3],vals[j+4],vals[j+5]))
		right.push_back(Vector3(vals[j+6],vals[j+7],vals[j+8]))
		curvature.push_back(vals[j+9])
	if ring:
		title="Nordschleife"
		show_at=12075.
		rise=293.
		profile_data=f.get_buffer(28*count).to_float32_array()
		for row in FileAccess.get_file_as_string(src+"sectors.dat").split("\n",false):
			var data=row.strip_edges().split("|")
			starts.append(float(data[0]))
			areas.append(data[1].to_upper().replace("ß","SS"))

func sample(s:float,col:int)->float:
	var d=fposmod(s,length_m)/stride
	var i=int(d)%count
	return lerpf(profile_data[i*7+col],profile_data[((i+1)%count)*7+col],d-floor(d))

# Half-width in metres, left and right kerb strength and banked concrete lane.
func profile(s:float)->Vector4:
	if !ring:return Vector4(6.68,1.,1.,.0)
	var d=fposmod(s,length_m)/stride
	var i=int(d)%count
	var j=((i+1)%count)*7
	var k=i*7
	var a=Vector4(profile_data[k],profile_data[k+3],profile_data[k+4],profile_data[k+5])
	var b=Vector4(profile_data[j],profile_data[j+3],profile_data[j+4],profile_data[j+5])
	return a.lerp(b,d-floor(d))

func rail(s:float,sign_x:float)->float:
	if ring:return sample(s,1 if sign_x<0. else 2)
	var t=fposmod(s,length_m)
	return 8.052 if t<98. or t>length_m-148. else 8.193

func half_width(s:float)->float:
	return sample(s,0) if ring else 6.68

func carrousel_height(x:float,strength:float)->float:
	return clampf(x,-3.8,.0)*.162*strength

func carrousel_slope(x:float,strength:float)->float:
	return .162*strength*smoothstep(-4.3,-3.3,x)*(1.-smoothstep(-.6,.6,x))

func pos(s:float,x:float=0.0,h:float=0.0)->Vector3:
	var d=fposmod(s,length_m)/stride
	var i=int(d)%count
	var j=(i+1)%count
	var a=d-floor(d)
	var p=center[i].lerp(center[j],a)
	var b=right[i].lerp(right[j],a)
	if ring and x<0.:p.y+=carrousel_height(x,sample(s,5))
	return p+x*b+h*b.cross(forward[i])

func travel(s:float)->Vector3:
	var d=fposmod(s,length_m)/stride
	var i=int(d)%count
	return forward[i].lerp(forward[(i+1)%count],d-floor(d)).normalized()

func bend(s:float)->float:
	var d=fposmod(s,length_m)/stride
	var i=int(d)%count
	return lerpf(curvature[i],curvature[(i+1)%count],d-floor(d))

# Evaluate a sub-tick display pose at the current rendering time. Project the
# next few milliseconds of horizontal motion back onto the correct camber.
# Never write the prediction to the physics or timing state.
func view_frame(driver)->Transform3D:
	var base=frame(driver.s,driver.x)
	var t=driver.visual_dt
	if t<.000001 or driver.speed<.01:return base
	var delta=(driver.velocity+driver.right*driver.yaw_rate*driver.spec.center_offset)*t
	var f=Vector2(-base.basis.z.x,-base.basis.z.z)
	var r=Vector2(base.basis.x.x,base.basis.x.z)
	var det=f.cross(r)
	var ds=delta.cross(r)/(det*clampf(1.-driver.x*bend(driver.s),.52,1.48))
	var dx=f.cross(delta)/det
	return frame(driver.s+ds,driver.x+dx)

func frame(s:float,x:float=0.0,h:float=0.0)->Transform3D:
	var d=fposmod(s,length_m)/stride
	var i=int(d)%count
	var j=(i+1)%count
	var a=d-floor(d)
	var p=center[i].lerp(center[j],a)
	var f=forward[i].lerp(forward[j],a).normalized()
	var r=right[i].lerp(right[j],a).normalized()
	p+=r*x
	if ring and x!=0.:
		var groove=sample(s,5)
		if groove>.0:
			p.y+=carrousel_height(x,groove)
			r=(r+Vector3.UP*carrousel_slope(x,groove)).normalized()
	var u=r.cross(f).normalized()
	return Transform3D(Basis(r,u,-f).orthonormalized(),p+u*h)

func sector(s:float)->String:
	var t=fposmod(s,length_m)
	if ring:return areas[maxi(0,starts.bsearch(t,false)-1)]
	if t<315.:return "SEEPROMENADE"
	if t<763.:return "LERCHENBOGEN"
	if t<1095.:return "PASSHÖHE"
	if t<1365.:return "FELSGALERIE"
	if t<1785.:return "TALFAHRT"
	if t<2161.:return "WALDGERADE"
	if t<2652.:return "DOPPELKEHRE"
	if t<2950.:return "KARUSSELL"
	return "ZIELGERADE"

func shelter(s:float)->float:
	if ring:return .0
	var t=fposmod(s,length_m)
	return smoothstep(1192.,1207.,t)*(1.-smoothstep(1338.,1357.,t))

func line_x(s:float)->float:
	if ring:return sample(s,6)
	var k=bend(s)
	return clampf(434.*k-193.*bend(s+44.)-130.*bend(s-39.),-4.1,4.1)

