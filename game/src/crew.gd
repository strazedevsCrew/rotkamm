extends Node3D
# Four mechanics, posed at the real hub positions of each car. The original
# wheels are taken off, the spare set moves onto the hubs and the calipers stay
# on the uprights. Every pose is a pure function of the wheel's service time.
const BODY=preload("res://assets/models/mechaniker.glb")
const HOSE=preload("res://shaders/schlauch.gdshader")
# The curled hand of the model: from the wrist to the knuckles, and out of the palm.
const KNUCKLES=Vector3(.394,-.861,-.321)
const PALM=Vector3(-.917,-.395,-.065)
const GRIP=Vector3(.0,-.128,.279)
const BARREL=Vector3(.0,-.004,.135)
const HOSE_END=Vector3(.0,-.232,.301)
const STEP=.43
const LETTERS=preload("res://assets/typography/BarlowCondensed-BoldItalic.res")
var mechanics=[]
var jacks=[]
var mesh_bank={}
var previous_car:=0
var helpers=[]
var paints={}
var shade:StandardMaterial3D
var board:Node3D
var board_stop:Node3D
var board_go:Node3D
var bottle:Node3D
var lance:Node3D
static var tube:ArrayMesh
static var tube_mat:ShaderMaterial

func item(key:String,parent:Node3D)->MeshInstance3D:
	var part=MeshInstance3D.new()
	part.name=key
	part.mesh=mesh_bank[key]
	part.layers=2
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(part)
	return part

func joint(key:String,parent:Node3D)->Node3D:
	var n=Node3D.new()
	n.name=key
	parent.add_child(n)
	return n

func hose_mesh()->ArrayMesh:
	if tube:return tube
	tube_mat=ShaderMaterial.new()
	tube_mat.shader=HOSE
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings=56
	var sides=9
	for i in rings+1:
		for j in sides:
			var a=TAU*j/sides
			surface.set_normal(Vector3(cos(a),0.,sin(a)))
			surface.add_vertex(Vector3(cos(a)*.0105,float(i)/rings,sin(a)*.0105))
	for i in rings:
		for j in sides:
			var a=i*sides+j
			var b=i*sides+(j+1)%sides
			for k in [a,b,a+sides,b,b+sides,a+sides]:surface.add_index(k)
	surface.set_material(tube_mat)
	tube=surface.commit()
	return tube

func setup(bank:Dictionary):
	mesh_bank=bank
	for i in 4:
		var m=person("Mechaniker"+str(i+1))
		character(m,i)
		m.new_shadow=blob(Vector2(.50,.84))
		m.used_shadow=blob(Vector2(.50,.84))
		for key in ["new","used","rotor"]:
			var part=MeshInstance3D.new()
			part.name=key+str(i)
			part.layers=2
			part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			add_child(part)
			m[key]=part
		m.hub=item("Nabe",self)
		m.Schrauber=item("Schrauber",m.base)
		var hose=MeshInstance3D.new()
		hose.name="Schlauch"
		hose.mesh=hose_mesh()
		hose.layers=2
		hose.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		hose.custom_aabb=AABB(Vector3(-4,-.5,-5),Vector3(8,5,10))
		add_child(hose)
		m.hose=hose
		mechanics.append(m)
		jacks.append(item("Luftheber",self))
	recruit()

func dress(m,frame:Node3D):
	# One skinned body. Each joint node drives the bone of the same name.
	var body=BODY.instantiate()
	frame.add_child(body)
	var skeleton:Skeleton3D=body.find_children("*","Skeleton3D",true,false)[0]
	for mesh in skeleton.find_children("*","MeshInstance3D",true,false):
		mesh.skeleton=mesh.get_path_to(skeleton) # no longer the default since Godot 4.6
		mesh.layers=2
		mesh.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	m.skeleton=skeleton
	var at={}
	for b in skeleton.get_bone_count():at[skeleton.get_bone_name(b)]=skeleton.get_bone_global_rest(b).origin
	var rest={"Becken":Transform3D(Basis.IDENTITY,at.Becken),"Anzug":Transform3D(Basis.IDENTITY,at.Anzug),"Kopf":Transform3D(Basis.IDENTITY,at.Kopf)}
	var nodes={"Becken":m.Becken,"Anzug":m.Anzug,"Kopf":m.Kopf}
	for j in 2:
		var s=-1. if j==0 else 1.
		var n=str(j)
		var mirror=Vector3(s,1.,1.)
		var up=at["Oberarm"+n]
		var low=at["Unterarm"+n]
		var hand=at["Hand"+n]
		var x=(low-up).cross(Vector3.FORWARD)
		rest["Oberarm"+n]=limb(up,low,x,up.distance_to(low))
		rest["Unterarm"+n]=limb(low,hand,x,low.distance_to(hand))
		rest["Hand"+n]=Transform3D(grip_basis(KNUCKLES*mirror,PALM*mirror),hand)
		var hip=at["Schenkel"+n]
		var knee=at["Wade"+n]
		var ankle=at["Schuh"+n]
		x=(knee-hip).cross(Vector3.FORWARD)
		rest["Schenkel"+n]=limb(hip,knee,x,hip.distance_to(knee))
		rest["Wade"+n]=limb(knee,ankle,x,knee.distance_to(ankle))
		rest["Schuh"+n]=Transform3D(Basis.IDENTITY,ankle)
		for k in 3:
			nodes[["Oberarm","Unterarm","Hand"][k]+n]=m.arms[j][k]
			nodes[["Schenkel","Wade","Schuh"][k]+n]=m.legs[j][k]
	m.at=at
	m.rest=rest
	m.links=[]
	for key in rest:
		var b=skeleton.find_bone(key)
		m.links.append([b,nodes[key],rest[key].affine_inverse()*skeleton.get_bone_global_rest(b)])

func limb(a:Vector3,b:Vector3,hinge_axis:Vector3,length:float)->Transform3D:
	var v=b-a
	var y=v.normalized()
	var x=(hinge_axis-y*hinge_axis.dot(y)).normalized()
	return Transform3D(Basis(x,v/length,x.cross(y)),a)

func grip_basis(fore:Vector3,palm:Vector3)->Basis:
	var y=fore.normalized()
	var z=-(palm-y*palm.dot(y)).normalized()
	return Basis(y.cross(z),y,z)

func hinge(a:Vector3,b:Vector3,pole:Vector3,l1:float,l2:float)->Vector3:
	var d=b-a
	var dist=maxf(.0001,d.length())
	var along=d/dist
	var flat=pole-along*pole.dot(along)
	var mid=clampf((dist*dist+l1*l1-l2*l2)/(2.*dist),-l1,dist)
	var depth=sqrt(maxf(.0,l1*l1-mid*mid))
	return a+along*mid+flat.normalized()*depth

static func span(a:float,b:float,c:float,d:float,t:float)->float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

# A body arrives a little too far and settles back.
static func settle_in(a:float,b:float,t:float)->float:
	var x=clampf((t-a)/(b-a),0.,1.)
	var over=sin(PI*clampf((x-.5)*2.,0.,1.))
	return smoothstep(0.,.8,x)+.055*over*over

static func hump(a:float,b:float,c:float,d:float,t:float)->float:
	return settle_in(a,b,t)*(1.-settle_in(c,d,t))

static func bump(a:float,b:float,t:float)->float:
	var v=sin(PI*clampf((t-a)/(b-a),0.,1.))
	return v*v

static func wheel_route(t:float,end:float)->Vector2:
	# Distance of the wheel in the mechanic's hands from the hub, outwards and along the car.
	var out=smoothstep(2.65,3.54,t)
	var old=Vector2(.779*smoothstep(2.07,2.83,t)+.16*out,end*.93*out)
	var next=Vector2(.779*(1.-smoothstep(4.84,5.64,t)),-end*.931*(1.-smoothstep(3.82,4.87,t)))
	return old.lerp(next,smoothstep(3.21,4.19,t))

static func stand(t:float,end:float)->Vector2:
	# Where the hips are, outwards and along the car, measured from the hub.
	var inward=span(.03,1.12,6.95,8.05,t)
	var busy=span(1.9,2.6,5.3,5.9,t)
	var wheel=wheel_route(t,end)
	return Vector2(.845+.79*(1.-inward)+minf(wheel.x,.78)*.60*busy,wheel.y*.60*busy)

static func footfall(t:float,end:float,phase:float,step:float=STEP)->Vector4:
	# Feet stay planted and catch up with the hips in separate steps.
	# The fourth number is the roll of the foot: heel up first, then toes up.
	var beat=(t-phase)/step
	var n=floorf(beat)
	var f=beat-n
	var from=stand((n-.25)*step+phase,end)
	var to=stand((n+.75)*step+phase,end)
	var far=from.distance_to(to)
	var p=from.lerp(to,smoothstep(.06,.56,f))
	var roll=minf(.62,far*2.3)*(sin(PI*clampf(f/.36,0.,1.))-.42*sin(PI*clampf((f-.38)/.24,0.,1.)))
	return Vector4(p.x,sin(PI*clampf(f/.56,0.,1.))*minf(.095,far*.42),p.y,roll)

# Shoulder to hand. The shoulder blade slides before the arm is fully stretched.
func reach(m,j:int,chest:Transform3D,hand:Transform3D,pole:Vector3):
	var n=str(j)
	var shoulder=chest*(m.at["Oberarm"+n]-m.at.Anzug)
	var l1=m.at["Oberarm"+n].distance_to(m.at["Unterarm"+n])
	var l2=m.at["Unterarm"+n].distance_to(m.at["Hand"+n])
	var line=hand.origin-shoulder
	shoulder+=line.normalized()*clampf(line.length()-(l1+l2)*.93,0.,.07)
	line=hand.origin-shoulder
	# No arm grows longer than it is.
	hand.origin=shoulder+line.limit_length((l1+l2)*.998)
	var elbow=hinge(shoulder,hand.origin,pole,l1,l2)
	var x=(elbow-shoulder).cross(-pole)
	var arm=m.arms[j]
	arm[0].transform=limb(shoulder,elbow,x,l1)
	# Half of the wrist's turn happens in the forearm.
	var turned=(hand.basis*(m.rest["Hand"+n].basis.inverse()*m.rest["Unterarm"+n].basis)).x.normalized()
	var y=(hand.origin-elbow).normalized()
	var x1=(x-y*x.dot(y)).normalized()
	var x2=(turned-y*turned.dot(y)).normalized()
	if x1.dot(x2)<-.6:x2=x1
	arm[1].transform=limb(elbow,hand.origin,x1+x2,l2)
	arm[2].transform=hand

func step_to(m,j:int,pelvis:Transform3D,ankle:Vector3,sole:Basis,pole:Vector3):
	var n=str(j)
	var hip=pelvis*(m.at["Schenkel"+n]-m.at.Becken)
	var thigh=m.at["Schenkel"+n].distance_to(m.at["Wade"+n])
	var shin=m.at["Wade"+n].distance_to(m.at["Schuh"+n])
	var knee=hinge(hip,ankle,pole,thigh,shin)
	var x=(knee-hip).cross(pole)
	m.legs[j][0].transform=limb(hip,knee,x,thigh)
	m.legs[j][1].transform=limb(knee,ankle,x,shin)
	m.legs[j][2].transform=Transform3D(sole,ankle)

func face(m,chest:Transform3D,axis:Basis,goal:Vector3,tilt:float):
	var head_at=chest*(m.at.Kopf-m.at.Anzug)
	var v=goal-head_at
	var turn=clampf(-atan2(v.dot(axis.x),maxf(.62,v.dot(-axis.z))),-1.05,1.05)
	var nod=clampf(atan2(v.y,Vector2(v.x,v.z).length())*.82,-.95,.25)
	m.Kopf.transform=Transform3D(axis*Basis(Vector3.UP,turn)*Basis(Vector3.RIGHT,nod)*Basis(Vector3.BACK,tilt),head_at)

func show_body(m):
	ground(m.shadow,(m.legs[0][2].position+m.legs[1][2].position+m.Becken.position)/3.,.10)
	for link in m.links:m.skeleton.set_bone_pose(link[0],link[1].transform*link[2])

# t is the time of this wheel. Below zero the car is still rolling in, above
# 8.6 it is leaving. The eyes lead, the hips follow, the chest comes last.
func pose(m,at:Vector3,side:float,end:float,t:float,tyre:Vector3,radius:float,watch:Vector3):
	var ph:float=m.phase
	var late=t-.07-m.lag
	var early=t+.20
	var unbolt=span(.72,1.16,1.72,1.98,t)
	var bolt=span(5.43,5.86,6.55,6.98,t)
	var clutch=maxf(unbolt,bolt)
	var kneel=maxf(hump(.52,1.16,1.86,2.40,t),hump(5.05,5.68,6.72,7.26,t))
	var crouch=maxf(hump(.32,1.08,6.88,7.66,t),.20*span(-1.5,-.5,.6,1.2,t))
	var busy=span(1.9,2.6,5.3,5.9,t)
	var bent=span(1.9,2.6,5.3,5.9,late)
	var holster=span(1.93,2.3,5.16,5.52,t)
	# The tyre weighs something only while it is off the ground.
	var load=span(2.35,2.75,3.1,3.5,late)+span(4.3,4.75,5.3,5.66,late)
	var calm=1.-span(.1,.8,7.3,8.3,t)
	var axis=Basis(Vector3.UP,side*PI*.5)
	var place=stand(t,end)
	var moving=clampf((stand(t+.05,end)-stand(t-.05,end)).length()*10.,0.,1.)
	var beat=TAU*t/m.step
	var shift=sin(beat+.9)*.024*moving+sin(t*1.27+ph)*.021*calm+sin(t*2.3+ph*2.)*.006
	var breath=sin(t*3.3+ph)*(.010+.012*smoothstep(3.,7.5,t))
	var hips=Vector3(at.x+side*place.x,.893-.345*crouch-.072*kneel-.022*load,at.z+place.y)
	hips.y+=.013*sin(beat*2.)*moving*(1.-.6*crouch)-.010*calm
	hips+=axis.x*shift-axis.z*(.028*clutch-.05*load)
	# The trunk turns towards the wheel that is being moved.
	var route=wheel_route(late,end)
	var off=Vector3(at.x+side*route.x,tyre.y,at.z+route.y)-hips
	var aim=atan2(off.dot(axis.x),maxf(.2,off.dot(-axis.z)))
	var signal_at=Vector3(1.5,1.5,-3.2)
	var done=smoothstep(7.15,7.75,late)
	var call_to=signal_at-hips
	var turn_out=-clampf(atan2(call_to.dot(axis.x),maxf(.2,call_to.dot(-axis.z))),-.9,.9)*.42*done
	var yaw=-clampf(aim,-.66,.66)*bent+turn_out+.035*sin(t*.9+ph)*calm
	yaw+=.055*side*bump(.95,1.5,t)-.055*side*bump(5.65,6.2,t)
	var lean=.09+.20*hump(.32,1.08,6.88,7.66,late)+.16*maxf(hump(.52,1.16,1.86,2.40,late),hump(5.05,5.68,6.72,7.26,late))+.21*bent-.15*load
	lean+=.10*bump(.10,.75,t)+.13*bump(6.65,7.35,t)+.10*bump(1.95,2.45,t)+.08*bump(4.95,5.4,t)+breath
	var heading=axis*Basis(Vector3.UP,yaw*.55)
	var drop=sin(beat+.5)*.055*moving+shift*1.1
	var hipbone=heading*Basis(Vector3.BACK,drop)*Basis(Vector3.RIGHT,-lean*.55)
	var pelvis=Transform3D(hipbone,hips)
	m.Becken.transform=pelvis
	var shake=sin(63.*t)*.0035*clutch
	var trunk=axis*Basis(Vector3.UP,yaw+sin(beat+.2)*.05*moving)*Basis(Vector3.BACK,-drop*.8+m.slouch+shake)*Basis(Vector3.RIGHT,-lean*1.28)
	var chest=Transform3D(trunk,hips+hipbone*(m.at.Anzug-m.at.Becken)+axis.z*shake)
	m.Anzug.transform=chest
	# Nose on the wheel nut, carried in front of the body, or on the belt hook.
	var gun=m.Schrauber
	var kick=.16*(bump(1.05,1.35,t)-bump(5.72,6.05,t))
	var wobble=Vector3(.006*sin(2.1*t+ph),.010*sin(1.7*t+ph*.7),0.)
	var nut=Transform3D(axis*Basis(Vector3.FORWARD,.05*sin(t*63.)*clutch+kick),at+Vector3(side*(.131+.085*(1.-clutch)),.03*(1.-clutch)+.003*sin(174.*t)*clutch,0.))
	var carried=Transform3D(trunk*Basis(Vector3.UP,.42)*Basis(Vector3.RIGHT,-.44+breath*2.),hips+trunk*(Vector3(-.10,.235,-.435)+wobble))
	var swing=.13*sin(t*7.4+ph)*moving+.05*sin(t*4.1)
	var hook=Transform3D(hipbone*Basis(Vector3.UP,.12)*Basis(Vector3.RIGHT,-1.43+swing),hips+hipbone*Vector3(.232,-.19,.03))
	var to_nut=span(.34,.98,7.0,7.62,t)
	var tool=carried.interpolate_with(nut,to_nut).interpolate_with(hook,holster)
	# Hands travel in an arc, never straight through the air.
	tool.origin+=axis.z*.05*sin(PI*holster)+Vector3.UP*.045*sin(PI*to_nut)*(1.-holster)
	gun.transform=tool
	# Eyes: the car, the nut, the tyre that comes next, the hub, the signal.
	var ahead=wheel_route(early+.12,end)
	var goal=watch.lerp(at,smoothstep(-.1,.28,early))
	goal=goal.lerp(Vector3(at.x+side*ahead.x,tyre.y,at.z+ahead.y),span(1.72,2.0,5.0,5.3,early))
	goal=goal.lerp(signal_at,smoothstep(6.95,7.65,early)).lerp(watch,smoothstep(8.9,9.5,t))
	face(m,chest,axis*Basis(Vector3.UP,yaw*.5),goal,.05*sin(t*1.1+ph)+drop*.4)
	# Between the old and the new tyre the hands are free.
	for j in 2:
		var s=-1. if j==0 else 1.
		var shifted=t-(.06 if j==0 else 0.)-m.lag
		# The right hand owns the trigger, the left one steadies the barrel.
		var on_tool=1.-(span(2.22,2.58,4.92,5.2,t) if j==1 else span(1.84,2.14,5.52,5.92,t))
		var b=tool.basis
		var fore:Vector3
		var palm:Vector3
		var wrist:Vector3
		if j==1:
			fore=(-b.z-.28*b.y).normalized()
			palm=-b.x
			wrist=tool*GRIP-fore*.083-palm*.034
		else:
			fore=(b.x*.9-b.z*.32).normalized()
			palm=(b.y*.88+b.x*.32).normalized()
			wrist=tool*BARREL-fore*.088-palm*.083
		var tool_hand=Transform3D(grip_basis(fore,palm),wrist)
		# One hand low and one high. On the ground both push the tyre from above.
		var ground=span(3.0,3.4,4.2,4.65,t)
		var a=lerpf(-.27+s*m.grip,.50+s*m.grip*.6,ground)
		var radial=(axis.x*s*cos(a)+Vector3.UP*sin(a)).normalized()
		fore=(-axis.z-radial*.13).normalized()
		var tyre_hand=Transform3D(grip_basis(fore,-radial),tyre+radial*(radius+.037)+axis.z*.072)
		var loose=span(3.24,3.52,3.74,4.06,shifted)
		fore=(-axis.z*.8-Vector3.UP*.45-axis.x*s*.25).normalized()
		var free_hand=Transform3D(grip_basis(fore,(-axis.x*s-Vector3.UP*.3).normalized()),hips+trunk*Vector3(s*.27,.16+.03*s,-.36))
		tyre_hand=tyre_hand.interpolate_with(free_hand,loose)
		var hand=tyre_hand.interpolate_with(tool_hand,smoothstep(0.,1.,on_tool))
		hand.origin+=(axis.z*.075+Vector3.UP*.035)*sin(PI*smoothstep(0.,1.,on_tool))
		if j==0:
			# Ready: one arm up for the person with the board.
			var up=hump(7.28+m.lag*2.,7.92+m.lag*2.,9.3,10.1,t)
			if up>0.:
				fore=(Vector3.UP-axis.z*.12+axis.x*.16*sin(t*2.2+ph)).normalized()
				var shoulder=chest*(m.at.Oberarm0-m.at.Anzug)
				var high=Transform3D(grip_basis(fore,-trunk.z),shoulder+trunk*Vector3(-.13,lerpf(.02,.42,m.proud),-.25+.10*m.proud))
				hand=hand.interpolate_with(high,clampf(up,0.,1.))
		var pole=trunk*Vector3(s*(.62+.12*sin(t*1.3+ph)*calm),-.72,.34)
		reach(m,j,chest,hand,pole)
		var knees=side*end*s>0.
		var fall=footfall(t,end,0. if j==0 else m.step*.5,m.step)
		var flat=Vector3(at.x+side*fall.x,.092+fall.y+.055*maxf(0.,fall.w),at.z+fall.z)+heading*Vector3(s*(.135+.055*crouch),0.,-.10*crouch+(.06 if (j==0)==(m.slouch>0.) else -.06))
		var pitch=fall.w
		if knees:
			flat=flat.lerp(hips*Vector3(1,0,1)+heading*Vector3(s*.135,.148,.288),clampf(kneel,0.,1.))
			pitch=lerpf(pitch,1.02,clampf(kneel,0.,1.))
		else:flat+=heading*Vector3(s*.035,0.,-.215)*clampf(kneel,0.,1.)
		pole=heading*Vector3(s*(.24+.24*crouch*(1.-kneel)),.0 if !knees else -.25*kneel,-1.)
		step_to(m,j,pelvis,flat,heading*Basis(Vector3.UP,-s*(.13+.10*calm))*Basis(Vector3.RIGHT,-pitch),pole)
	show_body(m)
	# Air line from the reel on the gantry to the tool.
	var line=-1. if at.z<0. else 1.
	var reel=Vector3(side*1.85,3.28,line*3.26)
	var plug=tool*HOSE_END
	var hose=m.hose
	hose.set_instance_shader_parameter("p0",reel)
	hose.set_instance_shader_parameter("p1",reel+Vector3(side*.05,-2.55,-line*.12))
	var back=plug-tool.basis.y*.42+axis.z*.34
	back.y=maxf(back.y,-.12)
	hose.set_instance_shader_parameter("p2",back)
	hose.set_instance_shader_parameter("p3",plug)

# Somebody who stands and holds something: the board or the extinguisher.
func attend(m,spot:Vector3,yaw:float,t:float,lean:float,grips:Array,goal:Vector3):
	var ph:float=m.phase
	var axis=Basis(Vector3.UP,yaw+.04*sin(t*.8+ph))
	var shift=.024*sin(t*1.13+ph)+.007*sin(t*2.7)
	var hips=spot+Vector3(0.,.872-.010*absf(sin(t*1.13+ph)),0.)+axis.x*shift
	var hipbone=axis*Basis(Vector3.BACK,shift*1.3)*Basis(Vector3.RIGHT,-lean*.5)
	var pelvis=Transform3D(hipbone,hips)
	m.Becken.transform=pelvis
	var trunk=axis*Basis(Vector3.UP,.03*sin(t*.7+ph))*Basis(Vector3.BACK,-shift)*Basis(Vector3.RIGHT,-lean-.012*sin(t*3.1+ph))
	var chest=Transform3D(trunk,hips+hipbone*(m.at.Anzug-m.at.Becken))
	m.Anzug.transform=chest
	face(m,chest,axis,goal,.04*sin(t*.9+ph))
	for j in 2:
		var s=-1. if j==0 else 1.
		# grips: point on the bar and its direction
		var along:Vector3=grips[j][1].normalized()
		var shoulder=chest*(m.at["Oberarm"+str(j)]-m.at.Anzug)
		var fore=grips[j][0]-shoulder
		fore=(fore-along*fore.dot(along)).normalized()
		var palm=along.cross(fore)
		if palm.dot(axis.x)*s>0.:palm=-palm
		reach(m,j,chest,Transform3D(grip_basis(fore,palm),grips[j][0]-fore*.083-palm*.034),trunk*Vector3(s*.7,-.8,.25))
		var flat=spot+axis*Vector3(s*.15,.092,.07*s*(1. if m.slouch>0. else -1.))
		step_to(m,j,pelvis,flat,axis*Basis(Vector3.UP,-s*.2),axis*Vector3(s*.22,0.,-1.))
	show_body(m)

func assist(t:float,watch:Vector3,sign_go:bool):
	# The board hangs in front of the nose and swings up when everybody is ready.
	var m=helpers[0]
	var spot=Vector3(1.78,0.,-3.28)
	var yaw=PI*.5+.42
	var axis=Basis(Vector3.UP,yaw)
	var up=settle_in(8.02,8.62,t)
	var hand=spot+axis*Vector3(.14,.98+.10*up,-.27)
	var low=(Vector3(.10,1.16+.012*sin(t*1.9),-3.18)-hand).normalized()
	var high=Vector3(-.16,1.,.10).normalized()
	var along=low.slerp(high,clampf(up,0.,1.1))
	var front=(Vector3.BACK-along*along.z).normalized()
	board.transform=Transform3D(Basis(along.cross(front),along,front),hand)
	board_stop.visible=!sign_go
	board_go.visible=sign_go
	attend(m,spot,yaw,t,.05-.10*up,[[hand+along*.44,along],[hand,along]],watch if t>-.2 and t<8.9 else Vector3(watch.x,1.,watch.z))
	# The other one keeps the extinguisher ready behind the car.
	m=helpers[1]
	spot=Vector3(1.62,0.,3.95)
	yaw=.34
	axis=Basis(Vector3.UP,yaw)
	hand=spot+axis*Vector3(-.285,.80+.006*sin(t*2.2),-.14)
	bottle.transform=Transform3D(axis*Basis(Vector3.UP,PI*.5+.05*sin(t*1.3))*Basis(Vector3.BACK,.05*sin(t*1.1)),hand)
	var nozzle=spot+axis*Vector3(.19,1.03+.01*sin(t*1.7),-.33)
	var out=(Vector3(.3,.5,1.6)-nozzle).normalized()
	lance.transform=Transform3D(Basis.looking_at(out,Vector3.UP),nozzle)
	attend(m,spot,yaw,t+1.7,.08,[[hand,axis.z],[nozzle,lance.basis.y]],Vector3(0.,.6,1.5).lerp(watch,smoothstep(8.2,8.8,t)))

func solid(parent:Node3D,mesh:Mesh,tf:Transform3D,ink:Color,metal:=0.,rough:=.5)->MeshInstance3D:
	var key="%s %.2f %.2f"%[ink.to_html(),metal,rough]
	if !paints.has(key):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=ink
		mat.metallic=metal
		mat.roughness=rough
		paints[key]=mat
	var part=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=paints[key]
	part.transform=tf
	part.layers=2
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.visibility_range_end=60.
	parent.add_child(part)
	return part

# Soft contact shadow on the floor of the box, where the lamps cast none.
func blob(size:Vector2)->MeshInstance3D:
	if !shade:
		shade=StandardMaterial3D.new()
		shade.albedo_texture=preload("res://assets/surface/contact.png")
		shade.albedo_color=Color(.015,.021,.028,.92)
		shade.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		shade.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var plane=PlaneMesh.new()
	plane.size=size
	var part=MeshInstance3D.new()
	part.mesh=plane
	part.material_override=shade
	part.layers=2
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	part.visibility_range_end=60.
	add_child(part)
	return part

func ground(part:MeshInstance3D,at:Vector3,lift:float):
	# Farther from the floor the shadow gets wider and lighter.
	part.position=Vector3(at.x,.037,at.z)
	part.transparency=clampf(lift*2.6,0.,.94)
	var k=1.+lift*.9
	part.scale=Vector3(k,1.,k)

static func rod(radius:float,length:float,sides:=14,top:=-1.)->CylinderMesh:
	var c=CylinderMesh.new()
	c.bottom_radius=radius
	c.top_radius=radius if top<0. else top
	c.height=length
	c.radial_segments=sides
	c.rings=1
	return c

static func brick(size:Vector3)->BoxMesh:
	var b=BoxMesh.new()
	b.size=size
	return b

static func at_point(p:Vector3,turned:=Vector3.ZERO)->Transform3D:
	return Transform3D(Basis.from_euler(turned),p)

func gear(m,i:int):
	# Radio on the belt with its cable, ear cups, microphone, cloth and number.
	var black=Color("15181c")
	var belt=m.Becken
	solid(belt,brick(Vector3(.062,.115,.036)),at_point(Vector3(-.085,.045,.148),Vector3(.10,0.,.06)),black)
	solid(belt,rod(.006,.10,8),at_point(Vector3(-.108,.145,.152),Vector3(0.,0.,.08)),black)
	solid(belt,brick(Vector3(.018,.010,.004)),at_point(Vector3(-.075,.075,.168),Vector3(.10,0.,.06)),Color("49e07c"),0.,.3)
	if i%2==0:solid(belt,brick(Vector3(.085,.16,.012)),at_point(Vector3(.075,-.055,.118),Vector3(-.16,.22,-.10)),Color("d9601d") if i%4==0 else Color("c9ccd0"),0.,.95)
	for s in [-1.,1.]:
		solid(m.Kopf,rod(.044,.030,20),at_point(Vector3(s*.142,.085,.012),Vector3(0.,0.,PI*.5)),black,.1,.4)
		solid(m.Kopf,rod(.030,.036,18),at_point(Vector3(s*.143,.085,.012),Vector3(0.,0.,PI*.5)),Color("d9601d"),.2,.35)
	solid(m.Kopf,rod(.0045,.13,8),at_point(Vector3(-.128,.030,-.055),Vector3(1.15,0.,.12)),black)

func person(title:String)->Dictionary:
	var frame=Node3D.new()
	frame.name=title
	add_child(frame)
	var m={"base":frame,"arms":[],"legs":[]}
	for key in ["Becken","Anzug","Kopf"]:m[key]=joint(key,frame)
	for j in 2:
		m.arms.append([joint("Oberarm",frame),joint("Unterarm",frame),joint("Hand",frame)])
		m.legs.append([joint("Schenkel",frame),joint("Wade",frame),joint("Schuh",frame)])
	dress(m,frame)
	return m

func character(m,i:int):
	# Nobody in the team moves exactly like the others.
	m.phase=[.3,2.1,4.4,5.6,1.2,3.4][i]
	m.lag=[.0,.035,.015,.05,0.,0.][i]
	m.step=[.43,.40,.46,.42,.43,.43][i]
	m.slouch=[.035,-.03,-.04,.03,.02,-.03][i]
	m.grip=[.20,-.24,-.18,.26,0.,0.][i]
	m.proud=[1.,.25,.6,.9,0.,0.][i]
	m.shadow=blob(Vector2(.86,.74))
	gear(m,i)

func recruit():
	for i in 2:
		var m=person(["Signal","Brandwache"][i])
		character(m,4+i)
		helpers.append(m)
	# Origin of the board: the lower hand.
	board=joint("Stopptafel",self)
	solid(board,rod(.0125,1.52,12),at_point(Vector3(0.,.56,0.)),Color("d8dadd"),.7,.32)
	solid(board,rod(.0155,.34,12),at_point(Vector3(0.,.0,0.)),Color("15181c"),0.,.8)
	var flat=Vector3(PI*.5,0.,0.)
	solid(board,rod(.262,.010,40),at_point(Vector3(0.,1.56,0.),flat),Color("e8eaec"),0.,.45)
	board_stop=joint("Stopp",board)
	board_go=joint("Los",board)
	for k in 2:
		var sheet=[board_stop,board_go][k]
		solid(sheet,rod(.240,.014,40),at_point(Vector3(0.,1.56,0.),flat),[Color("c8141c"),Color("12913f")][k],0.,.42)
		for face_side in 2:
			var text=Label3D.new()
			text.text=["STOP","GO"][k]
			text.font=LETTERS
			text.font_size=112
			text.outline_size=0
			text.pixel_size=.21/112.
			text.double_sided=false
			text.layers=2
			# STOP is read with the pole lying across, GO with the pole upright.
			var lie=0. if k==1 else (-PI*.5 if face_side==0 else PI*.5)
			text.transform=at_point(Vector3(0.,1.56,.0085 if face_side==0 else -.0085),Vector3(0.,PI*face_side,lie))
			sheet.add_child(text)
	# Origin of the bottle: its handle.
	bottle=joint("Feuerloescher",self)
	solid(bottle,rod(.078,.40,26),at_point(Vector3(0.,-.30,0.)),Color("b8121a"),.1,.28)
	var dome=SphereMesh.new()
	dome.radius=.078
	dome.height=.10
	dome.radial_segments=26
	dome.rings=10
	for y in [-.10,-.50]:solid(bottle,dome,at_point(Vector3(0.,y,0.)),Color("b8121a"),.1,.28)
	solid(bottle,rod(.0795,.10,26),at_point(Vector3(0.,-.29,0.)),Color("eceeee"),0.,.5)
	solid(bottle,rod(.020,.075,14),at_point(Vector3(0.,-.045,0.)),Color("8d9196"),.9,.3)
	solid(bottle,brick(Vector3(.15,.016,.026)),at_point(Vector3(.01,0.,0.)),Color("15181c"),.3,.5)
	solid(bottle,brick(Vector3(.13,.012,.022)),at_point(Vector3(.02,.030,0.),Vector3(0.,0.,.14)),Color("15181c"),.3,.5)
	lance=joint("Duese",self)
	solid(lance,rod(.014,.19,12),at_point(Vector3(0.,0.,-.02),flat),Color("15181c"),0.,.6)
	solid(lance,rod(.034,.11,16,.015),at_point(Vector3(0.,0.,-.15),flat),Color("15181c"),0.,.5)

func fit_wheels(m,car,i:int):
	var original=car.wheels[i]
	var materials={}
	for k in original.mesh.get_surface_count():
		materials[original.mesh.surface_get_material(k).resource_name]=original.get_active_material(k)
	var suffix=str(car.model)+car.CORNERS[i]
	for part in [m.new,m.used,m.rotor]:
		part.mesh=mesh_bank[("Rotor" if part==m.rotor else "Rad")+suffix]
		for k in part.mesh.get_surface_count():
			var key=part.mesh.surface_get_material(k).resource_name
			if materials.has(key):part.set_surface_override_material(k,materials[key])
			else:push_error("Fehlendes Radmaterial "+key)

# The frame of the box: the car stands in it, or will stand or has stood in it.
func animate(car,p,box:Transform3D):
	var b=p.pit
	var h=b.height()
	var work=b.working()
	global_transform=box
	visible=true
	var time=b.clock
	if b.state==b.INBOUND:time=-sqrt(maxf(0.,b.anchor+b.bay()-p.s)*2./6.3)-.02
	elif !work:time=b.TIME+2.4-b.release_time
	var local=box.affine_inverse()*car.global_transform
	var watch=local*Vector3(0.,.75,-.4)
	for i in 4:
		var side=-1. if i%2==0 else 1.
		var m=mechanics[i]
		var wheel=car.wheels[i]
		var fresh=m.new
		if previous_car!=car.car.get_instance_id():fit_wheels(m,car,i)
		var t=b.wheel_time(i) if work else time-(b.offset(i) if time>0. else 0.)
		var at=(wheel.position if work else car.wheel_base[i])+Vector3.UP*h
		var rim=wheel.basis if work else Basis.IDENTITY
		var pull=smoothstep(2.07,2.83,t)
		var out=smoothstep(2.65,3.54,t)
		var bring=smoothstep(3.82,4.87,t)
		var seat=smoothstep(4.84,5.64,t)
		var rad=car.wheel_base[i].y if car.model==car.Spec.LC else car.wheel_radius
		var dx=side*.779
		# Old wheels end up behind their hub: the way out of the box stays free.
		var old=at+Vector3(dx*pull+side*.16*out,.024*sin(PI*pull),.93*out)
		old.y=lerpf(old.y,rad,out)
		var next=at+Vector3(dx*(1.-seat),.0,-.931*(1.-bring))
		next.y=lerpf(rad,at.y,smoothstep(4.27,4.99,t))+.026*sin(PI*seat)
		var old_basis=rim*Basis(Vector3.RIGHT,.93*out/rad)
		if work:
			wheel.visible=false
			wheel.position=old-Vector3.UP*h
			wheel.basis=old_basis
		ground(m.new_shadow,next,maxf(0.,next.y-rad))
		ground(m.used_shadow,old,maxf(0.,old.y-rad))
		m.new_shadow.visible=(work or t<0.) and seat<.5
		m.used_shadow.visible=t>0. and pull>.5
		m.used.visible=t>0.
		m.rotor.visible=work
		m.hub.visible=work
		fresh.visible=work or t<0.
		m.used.transform=Transform3D(old_basis,old)
		m.rotor.transform=Transform3D(rim,at)
		m.hub.transform=Transform3D(rim*Basis(Vector3.UP,PI if side<.0 else .0),at)
		fresh.transform=Transform3D(rim*Basis(Vector3.RIGHT,-.931*(1.-bring)/rad),next)
		pose(m,at,side,1.,t,old.lerp(next,smoothstep(3.21,4.19,t)),rad,watch)
		var jack=jacks[i]
		jack.position=Vector3(side*.581,.0,at.z-(-.39 if i<2 else .39))
		jack.scale.y=.39+h/.23
		jack.visible=work and b.clock>.19 and b.clock<8.18
	assist(time,watch,b.clock>=8.04 and time>0.)
	previous_car=car.car.get_instance_id()
