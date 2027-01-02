extends "res://src/crew.gd"
# The driver. From outside a complete figure in the seat with both hands on the
# wheel, in the cockpit only the legs below it. Same body and joints as the crew.
# Per car: hips and recline from outside and inside, wheel centre, its slope and the
# radius of the rim, ankle of the right foot, distance of the knees.
# brake: where the right foot goes to brake, rest: place of the left foot. Everything in metres of the car.
const GT={"hip":Vector3(-.338,.365,.18),"lean":.42,"in":Vector3(-.338,.405,.31),"in_lean":.25,"wheel":Vector3(-.337,.74,-.18),"tilt":-.149,"rim":.159,"foot":Vector3(.125,.33,-.52),"wide":.11}
const SEATS=[GT,GT,GT,
	{"hip":Vector3(-.122,.235,-.10),"lean":.62,"in":Vector3(-.122,.27,.05),"in_lean":.5,"wheel":Vector3(-.12,.50,-.22),"tilt":-.093,"rim":.159,"foot":Vector3(.105,.27,-.76),"wide":.09},
	{"hip":Vector3(-.365,.325,.22),"lean":.32,"in":Vector3(-.365,.46,.36),"in_lean":.24,"wheel":Vector3(-.37,.76,.03),"tilt":-.262,"rim":.139,"foot":Vector3(.125,.27,-.40),"wide":.12},
	{"hip":Vector3(-.381,.57,-.005),"lean":.37,"in":Vector3(-.381,.60,.10),"in_lean":.28,"wheel":Vector3(-.381,.935,-.405),"tilt":-.4014,"rim":.172,"foot":Vector3(.103,.44,-.775),"brake":Vector3(.008,.455,-.775),"rest":Vector3(-.165,.43,-.74),"wide":.10}]
# A racing driver is a little smaller than the crew. The helmet fits the roof.
const HEIGHT=.93
const LEGS=["Becken","Anzug","Schenkel0","Schenkel1","Wade0","Wade1","Schuh0","Schuh1"]
var figure:={}
var inside:=false
var seat:Dictionary=SEATS[0]
var gas:=0.
var stop:=0.
var turn:=0.
var sway:=Vector3.ZERO
const Greifen=preload("res://src/greifen.gd")
var hands=Greifen.new()
# Right foot of the saloon: 0 on the accelerator, 1 on the brake.
var over:=0.
static var lower:ArrayMesh
static var dye:={}

func build(cockpit:bool):
	inside=cockpit
	name="Beine" if inside else "Pilot"
	figure={"base":self,"arms":[],"legs":[]}
	for key in ["Becken","Anzug","Kopf"]:figure[key]=joint(key,self)
	for j in 2:
		figure.arms.append([joint("Oberarm",self),joint("Unterarm",self),joint("Hand",self)])
		figure.legs.append([joint("Schenkel",self),joint("Wade",self),joint("Schuh",self)])
	dress(figure,self)
	for o in figure.skeleton.find_children("*","MeshInstance3D",true,false):
		if inside:
			if !lower:lower=only_legs(o.mesh,o.skin,figure.skeleton)
			o.mesh=lower
			o.layers=4
			o.lod_bias=8.
			o.extra_cull_margin=.5
			o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in o.mesh.get_surface_count():
			var m=o.mesh.surface_get_material(s)
			if m.resource_name!="Stoff":continue
			if !dye.has("suit"):
				dye.suit=m.duplicate()
				dye.suit.albedo_texture=load("res://assets/surface/fahrer_farbe.jpg")
			o.set_surface_override_material(s,dye.suit)

# Hips and legs, with the belly up to where the camera can never see the edge.
static func only_legs(source:ArrayMesh,skin:Skin,skeleton:Skeleton3D)->ArrayMesh:
	var wanted={}
	for b in skin.get_bind_count():
		var n=String(skin.get_bind_name(b))
		if n=="":n=skeleton.get_bone_name(skin.get_bind_bone(b))
		wanted[b]=n in LEGS
	var mesh=ArrayMesh.new()
	for s in source.get_surface_count():
		var a=source.surface_get_arrays(s)
		var bones=a[Mesh.ARRAY_BONES]
		var weights=a[Mesh.ARRAY_WEIGHTS]
		var count=a[Mesh.ARRAY_VERTEX].size()
		var per=bones.size()/count
		var keep=PackedByteArray()
		keep.resize(count)
		for v in count:
			var sum=0.
			for k in per:
				if wanted[bones[v*per+k]]:sum+=weights[v*per+k]
			keep[v]=1 if sum>.55 and a[Mesh.ARRAY_VERTEX][v].y<1.19 else 0
		var index=PackedInt32Array()
		var all:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		for i in range(0,all.size(),3):
			if keep[all[i]]+keep[all[i+1]]+keep[all[i+2]]==3:
				index.append(all[i])
				index.append(all[i+1])
				index.append(all[i+2])
		if index.is_empty():continue
		a[Mesh.ARRAY_INDEX]=index
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},source.surface_get_format(s)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(mesh.get_surface_count()-1,source.surface_get_material(s))
	return mesh

func sit(model:int):
	seat=SEATS[model]
	hands.reset()
	turn=0.
	over=0.

# The figure sits in the frame of the car body.
func place(body:Transform3D):
	transform=body*Transform3D(Basis.from_scale(Vector3.ONE*(1. if inside else HEIGHT)),Vector3.ZERO)

# d is the driver's state, null for the parked car in the menu.
func drive(d,dt:float):
	var angle=0.
	var side=0.
	var push=0.
	var power=0.
	var brake=0.
	var bounce=0.
	if d:
		angle=Greifen.turn_of(d)
		bounce=clampf((d.spring_v[0]+d.spring_v[1]+d.spring_v[2]+d.spring_v[3])*.25,-1.,1.)*smoothstep(1.,8.,d.speed)
		side=clampf(d.lateral/9.81,-1.6,1.6)
		push=clampf(d.accel/9.81,-1.7,1.2)
		power=d.throttle
		brake=d.brake
	var k=1.-exp(-dt*11.) if dt>0. else 1.
	turn=lerpf(turn,angle,1.-exp(-dt*20.) if dt>0. else 1.)
	if dt>0.:hands.advance(turn,dt)
	else:hands.reset(turn)
	if seat.has("brake"):
		# One foot for two pedals: off the first, across, onto the second.
		var want=1. if brake>.03 and brake>=power else (0. if power>.02 else over)
		over=move_toward(over,want,dt/.13) if dt>0. else want
		brake*=smoothstep(.72,1.,over)
		power*=smoothstep(.72,1.,1.-over)
	gas=lerpf(gas,power,1.-exp(-dt*14.) if dt>0. else 1.)
	stop=lerpf(stop,brake,1.-exp(-dt*17.) if dt>0. else 1.)
	sway=sway.lerp(Vector3(-side,-bounce,push),k)
	settle()

func settle():
	var m=figure
	var size=1. if inside else HEIGHT
	var hips:Vector3=(seat["in"] if inside else seat.hip)/size
	var lean:float=seat.in_lean if inside else seat.lean
	var rim:Vector3=seat.wheel/size
	var tilt=Basis(Vector3.RIGHT,seat.tilt)
	var lead=clampf(turn,-1.3,1.3)
	var foot:Vector3=seat.foot/size
	var hipbone=Basis(Vector3.RIGHT,lean*.6)
	m.Becken.transform=Transform3D(hipbone,hips)
	# The belts hold the chest, the head has to work against the forces.
	var trunk=Basis(Vector3.UP,lead*.06)*Basis(Vector3.BACK,-sway.x*.035)*Basis(Vector3.RIGHT,lean-sway.z*.02)
	var chest=Transform3D(trunk,hips+hipbone*(m.at.Anzug-m.at.Becken))
	m.Anzug.transform=chest
	var neck=chest*(m.at.Kopf-m.at.Anzug)
	m.Kopf.transform=Transform3D(Basis(Vector3.UP,clampf(lead*.24,-.3,.3))*Basis(Vector3.BACK,-sway.x*.09)*Basis(Vector3.RIGHT,-.05+sway.z*.06),neck+Vector3(sway.x*.012,sway.y*.012,-.012))
	for j in 2:
		var s=-1. if j==0 else 1.
		var n=str(j)
		if !inside:
			var work=hands.hands[j]
			var at:float=work.at*s
			var radial=tilt*Vector3(s,0.,0.).rotated(Vector3.BACK,at)
			var above=tilt*Vector3.UP.rotated(Vector3.BACK,at)
			var near=tilt*Vector3.BACK
			var fore=(-near*.80+above*.60-radial*.10).normalized()
			var grip=rim+radial*seat.rim/size+(radial*.060+near*.045)*work.lift
			var hand=Transform3D(grip_basis(fore,-radial),grip+radial*.036-fore*.083)
			var shoulder=chest*(m.at["Oberarm"+n]-m.at.Anzug)
			var l1=m.at["Oberarm"+n].distance_to(m.at["Unterarm"+n])
			var l2=m.at["Unterarm"+n].distance_to(m.at["Hand"+n])
			# Shoulder blades slide forward before an arm is fully stretched.
			var line=hand.origin-shoulder
			shoulder+=line.normalized()*maxf(0.,line.length()-(l1+l2)*.985)
			var pole=Vector3(s*.75,-1.,.1)
			var elbow=hinge(shoulder,hand.origin,pole,l1,l2)
			var x=(elbow-shoulder).cross(-pole)
			m.arms[j][0].transform=limb(shoulder,elbow,x,l1)
			var turned=(hand.basis*(m.rest["Hand"+n].basis.inverse()*m.rest["Unterarm"+n].basis)).x.normalized()
			var y=(hand.origin-elbow).normalized()
			var x1=(x-y*x.dot(y)).normalized()
			var x2=(turned-y*turned.dot(y)).normalized()
			if x1.dot(x2)<-.6:x2=x1
			m.arms[j][1].transform=limb(elbow,hand.origin,x1+x2,l2)
			m.arms[j][2].transform=hand
		var pedal=gas if j==1 else stop
		var hip=hips+hipbone*(m.at["Schenkel"+n]-m.at.Becken)
		var ankle=Vector3(hips.x+s*foot.x,foot.y-.008*pedal,foot.z-.035*pedal)
		var point=-s*.07
		var tip=.34
		if seat.has("brake"):
			if j==0:
				ankle=Vector3(hips.x,0.,0.)+seat.rest/size
				pedal=0.
			else:
				pedal=maxf(gas,stop)
				tip=.15
				var go=smoothstep(0.,1.,over)
				ankle=Vector3(hips.x,0.,0.)+foot.lerp(seat.brake/size,go)+Vector3(0.,.030,.022)*sin(PI*over)+Vector3(0.,-.002,-.010)*pedal
				point=lerpf(-.07,.05,go)
		var thigh=m.at["Schenkel"+n].distance_to(m.at["Wade"+n])
		var shin=m.at["Wade"+n].distance_to(m.at["Schuh"+n])
		var bend=Vector3(s*seat.wide*2.2,1.,-.1)
		var knee=hinge(hip,ankle,bend,thigh,shin)
		var axis=(knee-hip).cross(bend)
		m.legs[j][0].transform=limb(hip,knee,axis,thigh)
		m.legs[j][1].transform=limb(knee,ankle,axis,shin)
		m.legs[j][2].transform=Transform3D(Basis(Vector3.UP,point)*Basis(Vector3.RIGHT,.92-tip*pedal),ankle)
	for link in m.links:m.skeleton.set_bone_pose(link[0],link[1].transform*link[2])
