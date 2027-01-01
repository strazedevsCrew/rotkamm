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
var mechanics=[]
var jacks=[]
var mesh_bank={}
var previous_car:=0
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
		var frame=Node3D.new()
		frame.name="Mechaniker"+str(i+1)
		add_child(frame)
		var m={"base":frame,"arms":[],"legs":[]}
		for key in ["new","used","rotor"]:
			var part=MeshInstance3D.new()
			part.name=key+str(i)
			part.layers=2
			part.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			add_child(part)
			m[key]=part
		m.hub=item("Nabe",self)
		m.Schrauber=item("Schrauber",frame)
		for key in ["Becken","Anzug","Kopf"]:m[key]=joint(key,frame)
		for j in 2:
			m.arms.append([joint("Oberarm",frame),joint("Unterarm",frame),joint("Hand",frame)])
			m.legs.append([joint("Schenkel",frame),joint("Wade",frame),joint("Schuh",frame)])
		dress(m,frame)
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

func dress(m,frame:Node3D):
	# One skinned body. Each joint node drives the bone of the same name.
	var body=BODY.instantiate()
	frame.add_child(body)
	var skeleton:Skeleton3D=body.find_children("*","Skeleton3D",true,false)[0]
	for mesh in skeleton.find_children("*","MeshInstance3D",true,false):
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

static func wheel_route(t:float,end:float)->Vector2:
	# Distance of the wheel in the mechanic's hands from the hub, outwards and along the car.
	var out=smoothstep(2.65,3.54,t)
	var old=Vector2(.779*smoothstep(2.07,2.83,t)+.16*out,end*.93*out)
	var next=Vector2(.779*(1.-smoothstep(4.84,5.64,t)),-end*.931*(1.-smoothstep(3.82,4.87,t)))
	return old.lerp(next,smoothstep(3.21,4.19,t))

static func stand(t:float,end:float)->Vector2:
	# Where the hips are, outwards and along the car, measured from the hub.
	var inward=span(.03,1.12,6.89,7.91,t)
	var busy=span(1.9,2.6,5.3,5.9,t)
	var wheel=wheel_route(t,end)
	return Vector2(.845+.79*(1.-inward)+minf(wheel.x,.78)*.60*busy,wheel.y*.60*busy)

static func footfall(t:float,end:float,phase:float)->Vector3:
	# Feet stay planted and catch up with the hips in separate steps.
	var beat=(t-phase)/STEP
	var n=floorf(beat)
	var f=beat-n
	var from=stand((n-.25)*STEP+phase,end)
	var to=stand((n+.75)*STEP+phase,end)
	var w=smoothstep(.0,.56,f)
	var p=from.lerp(to,w)
	return Vector3(p.x,sin(PI*clampf(f/.56,0.,1.))*minf(.085,from.distance_to(to)*.45),p.y)

func pose(m,at:Vector3,side:float,end:float,t:float,tyre:Vector3,radius:float):
	var inward=span(.03,1.12,6.89,7.91,t)
	var unbolt=span(.72,1.16,1.72,1.98,t)
	var bolt=span(5.43,5.86,6.55,6.98,t)
	var clutch=maxf(unbolt,bolt)
	var kneel=maxf(span(.52,1.12,1.86,2.36,t),span(5.05,5.64,6.72,7.22,t))
	var crouch=span(.35,1.05,6.85,7.55,t)
	var busy=span(1.9,2.6,5.3,5.9,t)
	var holster=span(1.93,2.3,5.16,5.52,t)
	var axis=Basis(Vector3.UP,side*PI*.5)
	var place=stand(t,end)
	var moving=(stand(t+.05,end)-stand(t-.05,end)).length()*10.
	var hips=Vector3(at.x+side*place.x,.893-.345*crouch-.075*kneel,at.z+place.y)
	hips.y+=.012*sin(t*TAU/STEP)*clampf(moving,0.,1.)*(1.-crouch)
	# The trunk turns towards the wheel that is being moved.
	var off=tyre-hips
	var aim=atan2(off.dot(axis.x),maxf(.2,off.dot(-axis.z)))
	var yaw=-clampf(aim,-.62,.62)*busy
	var lean=.10+.20*crouch+.17*kneel+.20*busy
	var heading=axis*Basis(Vector3.UP,yaw*.55)
	var hipbone=heading*Basis(Vector3.RIGHT,-lean*.55)
	m.Becken.transform=Transform3D(hipbone,hips)
	var trunk=axis*Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-lean*1.28)
	var chest=Transform3D(trunk,hips+hipbone*(m.at.Anzug-m.at.Becken))
	m.Anzug.transform=chest
	# Nose on the wheel nut, carried in front of the body, or on the belt hook.
	var gun=m.Schrauber
	var nut=Transform3D(axis*Basis(Vector3.FORWARD,.05*sin(t*63.)*clutch),at+Vector3(side*(.131+.085*(1.-clutch)),.03*(1.-clutch)+.003*sin(174.*t)*clutch,0.))
	var carried=Transform3D(axis*Basis(Vector3.UP,.42)*Basis(Vector3.RIGHT,-.52),hips+axis*Vector3(-.10,.235,-.435))
	var hook=Transform3D(hipbone*Basis(Vector3.UP,.12)*Basis(Vector3.RIGHT,-1.43),hips+hipbone*Vector3(.232,-.19,.03))
	var tool=carried.interpolate_with(nut,span(.34,.98,7.0,7.62,t)).interpolate_with(hook,holster)
	gun.transform=tool
	# Head follows the work.
	var head_at=chest*(m.at.Kopf-m.at.Anzug)
	var goal=at.lerp(tyre,busy)-head_at
	var nod=atan2(goal.y,Vector2(goal.x,goal.z).length())
	m.Kopf.transform=Transform3D(axis*Basis(Vector3.UP,clampf(-atan2(goal.dot(axis.x),maxf(.1,goal.dot(-axis.z))),-.95,.95))*Basis(Vector3.RIGHT,clampf(nod*.78*inward-.1,-.95,.1)),head_at)
	for j in 2:
		var s=-1. if j==0 else 1.
		var n=str(j)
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
		var radial=(axis.x*s*.96-Vector3.UP*.26).normalized()
		fore=(-axis.z-radial*.13).normalized()
		var tyre_hand=Transform3D(grip_basis(fore,-radial),tyre+radial*(radius+.037)+axis.z*.072)
		var hand=tyre_hand.interpolate_with(tool_hand,smoothstep(0.,1.,on_tool))
		var arm=m.arms[j]
		var shoulder=chest*(m.at["Oberarm"+n]-m.at.Anzug)
		var l1=m.at["Oberarm"+n].distance_to(m.at["Unterarm"+n])
		var l2=m.at["Unterarm"+n].distance_to(m.at["Hand"+n])
		var pole=trunk*Vector3(s*.62,-.72,.34)
		var elbow=hinge(shoulder,hand.origin,pole,l1,l2)
		var x=(elbow-shoulder).cross(-pole)
		arm[0].transform=limb(shoulder,elbow,x,l1)
		# Half of the wrist's turn happens in the forearm.
		var turned=(hand.basis*(m.rest["Hand"+n].basis.inverse()*m.rest["Unterarm"+n].basis)).x.normalized()
		var y=(hand.origin-elbow).normalized()
		var x1=(x-y*x.dot(y)).normalized()
		var x2=(turned-y*turned.dot(y)).normalized()
		if x1.dot(x2)<-.6:x2=x1
		arm[1].transform=limb(elbow,hand.origin,x1+x2,l2)
		arm[2].transform=hand
		var leg=m.legs[j]
		var hip=hips+hipbone*(m.at["Schenkel"+n]-m.at.Becken)
		var knees=side*end*s>0.
		var fall=footfall(t,end,0. if j==0 else STEP*.5)
		var flat=Vector3(at.x+side*fall.x,.092+fall.y,at.z+fall.z)+heading*Vector3(s*(.135+.055*crouch),0.,-.10*crouch+(.05 if j==0 else -.05))
		var pitch=clampf(fall.y*5.,0.,.5)
		if knees:
			flat=flat.lerp(hips*Vector3(1,0,1)+heading*Vector3(s*.135,.148,.288),kneel)
			pitch=lerpf(pitch,1.02,kneel)
		else:flat+=heading*Vector3(s*.035,0.,-.215)*kneel
		var thigh=m.at["Schenkel"+n].distance_to(m.at["Wade"+n])
		var shin=m.at["Wade"+n].distance_to(m.at["Schuh"+n])
		pole=heading*Vector3(s*(.20+.24*crouch*(1.-kneel)),.0 if !knees else -.25*kneel,-1.)
		var knee=hinge(hip,flat,pole,thigh,shin)
		x=(knee-hip).cross(pole)
		leg[0].transform=limb(hip,knee,x,thigh)
		leg[1].transform=limb(knee,flat,x,shin)
		leg[2].transform=Transform3D(heading*Basis(Vector3.UP,-s*.10)*Basis(Vector3.RIGHT,-pitch),flat)
	for link in m.links:m.skeleton.set_bone_pose(link[0],link[1].transform*link[2])
	# Air line from the reel on the gantry to the tool.
	var reel=Vector3(side*1.85,3.28,end*3.26)
	var plug=tool*HOSE_END
	var hose=m.hose
	hose.set_instance_shader_parameter("p0",reel)
	hose.set_instance_shader_parameter("p1",reel+Vector3(side*.05,-2.55,-end*.12))
	var back=plug-tool.basis.y*.42+axis.z*.34
	back.y=maxf(back.y,-.12)
	hose.set_instance_shader_parameter("p2",back)
	hose.set_instance_shader_parameter("p3",plug)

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

func animate(car,p):
	var b=p.pit
	var h=b.height()
	var tf=car.global_transform
	tf.origin-=tf.basis.y*h
	global_transform=tf
	visible=true
	for i in 4:
		var side=-1. if i%2==0 else 1.
		var end=-1. if i<2 else 1.
		var m=mechanics[i]
		var wheel=car.wheels[i]
		var fresh=m.new
		if previous_car!=car.car.get_instance_id():fit_wheels(m,car,i)
		var t=b.wheel_time(i)
		var at=wheel.position+Vector3.UP*h
		var rim=wheel.basis
		var pull=smoothstep(2.07,2.83,t)
		var out=smoothstep(2.65,3.54,t)
		var bring=smoothstep(3.82,4.87,t)
		var seat=smoothstep(4.84,5.64,t)
		var rad=car.wheel_base[i].y if car.model==car.Spec.LC else car.wheel_radius
		var dx=side*.779
		var old=at+Vector3(dx*pull+side*.16*out,.024*sin(PI*pull),end*.93*out)
		old.y=lerpf(old.y,rad,out)
		var next=at+Vector3(dx*(1.-seat),.0,-end*.931*(1.-bring))
		next.y=lerpf(rad,at.y,smoothstep(4.27,4.99,t))+.026*sin(PI*seat)
		wheel.visible=false
		wheel.position=old-Vector3.UP*h
		wheel.basis=rim*Basis(Vector3.RIGHT,end*.93*out/rad)
		m.used.transform=Transform3D(wheel.basis,old)
		m.rotor.transform=Transform3D(rim,at)
		m.hub.transform=Transform3D(rim*Basis(Vector3.UP,PI if side<.0 else .0),at)
		fresh.transform=Transform3D(rim*Basis(Vector3.RIGHT,-end*.931*(1.-bring)/rad),next)
		pose(m,at,side,end,t,old.lerp(next,smoothstep(3.21,4.19,t)),rad)
		var jack=jacks[i]
		jack.position=Vector3(side*.581,.0,at.z-end*.39)
		jack.scale.y=.39+h/.23
		jack.visible=b.clock>.19 and b.clock<8.18
	previous_car=car.car.get_instance_id()
