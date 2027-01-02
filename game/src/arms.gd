extends Node3D

# The driver's arms. Each hand holds the rim exactly where its grip was solved
# on the real wheel, and the arm behind it is posed from the shoulder: two
# bones with an elbow, a forearm that rolls along its length, and fingers that
# tighten, relax and pull the shift paddles. The left arm is the mirrored right.
const Grip=preload("res://src/griffe.gd")
const FINGERS=["Daumen","Zeige","Mittel","Ring","Klein"]
const UPPER=.285
const LOWER=.262
const PADDLES={
	"A":[Vector3(.0575,-.0685,-.0350),Vector3(.1455,.0785,-.0245)],
	"B":[Vector3(.0595,-.0026,-.0366),Vector3(.1185,.0625,-.0260)],
	"C":[Vector3(.0685,-.0140,-.0385),Vector3(.1448,.0685,-.0252)],
}
var grip:="A"
var sides:=[]
var shoulder:=Vector3.ZERO
var gear:=0
var firm:=.3
var rattle:=0.
var travel:=0.
var breath:=0.
var body:=Vector3.ZERO
var body_v:=Vector3.ZERO
var rest_hinge:=Vector3.ZERO
var poses:={}
# Beyond about half a turn no arm can follow the rim. The lower hand lets go and
# waits at its side, takes the other grip when that one arrives, and only then
# the upper hand changes over. There is always a hand on the wheel.
const RELEASE=1.9
const SWAP=2.55
var turned:=0
# A full round rim can be held anywhere, the hands then work in turns.
const Greifen=preload("res://src/greifen.gd")
var shuffle=Greifen.new()
var roam:=false
# Centre of the rim tube at three o'clock. The palm gives way around it.
const TUBE={"A":Vector3(.1590,0.,.0050),"B":Vector3(.1392,0.,-.0006),"C":Vector3(0.1698,0.,0.)}
# The rim of the saloon is flat below and its hub sits low. Distance of its centre line from
# the axis every ten degrees, from the top of the wheel down (build/eklasse/lenkrad.py).
const RIM=[0.1787,0.1787,0.1784,0.1780,0.1773,0.1763,0.1752,0.1739,0.1721,0.1698,0.1669,0.1640,0.1615,0.1588,0.1536,0.1458,0.1390,0.1355,0.1343]
const YIELD=.24
var rolls:=PackedFloat32Array()

func _init():
	name="Arme"
	rest_hinge=vec(Grip.HINGE)
	var table=Grip.new().get_script().get_script_constant_map()
	for wheel in ["A","B","C"]:
		for kind in ["GRIP","PULL","FIRM","LOOSE"]:
			var list=[]
			for q in table[kind+"_"+wheel]:list.append(quat(q))
			poses[kind+wheel]=list

func _ready():
	for i in 2:
		var root=Node3D.new()
		root.name="Links" if i==0 else "Rechts"
		add_child(root)
		var model=preload("res://assets/models/fahrerarm.glb").instantiate()
		root.add_child(model)
		var skeleton=model.find_children("*","Skeleton3D",true,false)[0]
		for o in skeleton.find_children("*","MeshInstance3D",true,false):
			o.skeleton=o.get_path_to(skeleton)
			o.layers=4
			o.lod_bias=8.
			o.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			o.extra_cull_margin=.4
			for s in o.mesh.get_surface_count():
				var m=o.mesh.surface_get_material(s)
				m.rim_enabled=true
				m.rim=.22
				m.rim_tint=.7
				m.metallic_specular=.36
		var bones={}
		var rest={}
		for n in ["Oberarm","Unterarm","Speiche","Elle","Hand"]:
			bones[n]=skeleton.find_bone(n)
			rest[n]=skeleton.get_bone_global_rest(bones[n])
		if i==0:mirror(skeleton)
		var digits=[]
		for f in FINGERS:
			for k in 3:digits.append(skeleton.find_bone(f+str(k)))
		sides.append({"root":root,"skeleton":skeleton,"bones":bones,"rest":rest,"digits":digits,
			"pull":0.,"pull_v":0.,"shift":0.,"curl":[.3,.3,.3,.3,.3],"swing":0.,"swing_v":0.,"push":0.,"push_v":0.,"give":0.,"give_v":0.,"paddle":null,
			"hand":Transform3D.IDENTITY,"elbow":Vector3.ZERO,"twist":0.,"stretch":0.,"left":i==0,"slot":0,"held":true,"at":0.,"from":0.,"lift":0.,"lift_from":0.,"time":1.,"span":.2,"wait":0.,"roll":0.,"grasp":0.,"loose":0.,"cap":cap(root,skeleton)})

# A true left arm: geometry, bind poses and bones reflected at the middle plane.
# A node scaled by minus one would light the fabric from the wrong side.
static func mirror(skeleton:Skeleton3D):
	for b in skeleton.get_bone_count():
		skeleton.set_bone_rest(b,flip(skeleton.get_bone_rest(b)))
	skeleton.reset_bone_poses()
	for o in skeleton.find_children("*","MeshInstance3D",true,false):
		var mesh=ArrayMesh.new()
		for s in o.mesh.get_surface_count():
			var data=o.mesh.surface_get_arrays(s)
			var v:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var n:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
			var t:PackedFloat32Array=data[Mesh.ARRAY_TANGENT]
			for i in v.size():
				v[i].x=-v[i].x
				n[i].x=-n[i].x
				t[i*4]=-t[i*4]
				t[i*4+3]=-t[i*4+3]
			data[Mesh.ARRAY_VERTEX]=v
			data[Mesh.ARRAY_NORMAL]=n
			data[Mesh.ARRAY_TANGENT]=t
			var index:PackedInt32Array=data[Mesh.ARRAY_INDEX]
			for i in range(0,index.size(),3):
				var k=index[i+1]
				index[i+1]=index[i+2]
				index[i+2]=k
			data[Mesh.ARRAY_INDEX]=index
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			mesh.surface_set_material(s,o.mesh.surface_get_material(s))
		o.mesh=mesh
		var skin=o.skin.duplicate()
		for b in skin.get_bind_count():skin.set_bind_pose(b,flip(skin.get_bind_pose(b)))
		o.skin=skin

static func flip(t:Transform3D)->Transform3D:
	var m=Basis.from_scale(Vector3(-1.,1.,1.))
	return Transform3D(m*t.basis*m,Vector3(-t.origin.x,t.origin.y,t.origin.z))

static func vec(a)->Vector3:return Vector3(a[0],a[1],a[2])
static func quat(a)->Quaternion:return Quaternion(a[0],a[1],a[2],a[3]).normalized()

# The sleeve ends at the shoulder. A rounded end closes it, should it come into view.
func cap(root:Node3D,skeleton:Skeleton3D)->MeshInstance3D:
	var o=MeshInstance3D.new()
	var ball=SphereMesh.new()
	ball.radius=.5
	ball.height=1.
	ball.radial_segments=32
	ball.rings=16
	o.mesh=ball
	for part in skeleton.find_children("*","MeshInstance3D",true,false):
		for s in part.mesh.get_surface_count():
			var m=part.mesh.surface_get_material(s)
			if !o.material_override or part.mesh.surface_get_array_len(s)>part.mesh.surface_get_array_len(0):o.material_override=m
	o.layers=4
	o.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(o)
	return o

func seat(prototype:bool,gt3:bool,road:=false):
	roam=road
	shuffle.reset()
	grip="C" if road else ("B" if gt3 else "A")
	gear=0
	turned=0
	# Shoulders sit under the eye point of each car, relative to the wheel.
	shoulder=Vector3(.196,.0,.452) if gt3 else (Vector3(.192,.122,.520) if prototype else vec(Grip.SHOULDER))
	if road:shoulder=Vector3(.198,.047,.548)
	rolls.clear()
	for a in sides:
		a.roll=0.
		a.pull=0.
		a.pull_v=0.
		a.shift=0.
		a.swing=0.
		a.swing_v=0.
		a.push=0.
		a.push_v=0.
		a.give=0.
		a.give_v=0.
		a.paddle=null
		a.slot=0
		a.held=true
		a.at=0.
		a.lift=0.
		a.time=1.
		a.wait=0.

# The shift paddles are part of the wheel mesh. They become two parts of their
# own, so the finger really moves them.
func split_paddles(wheel:MeshInstance3D):
	var limits=PADDLES[grip]
	var source=wheel.mesh
	var body_mesh=ArrayMesh.new()
	var parts=[ArrayMesh.new(),ArrayMesh.new()]
	for s in source.get_surface_count():
		var data=source.surface_get_arrays(s)
		var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var index:PackedInt32Array=data[Mesh.ARRAY_INDEX]
		var mark=PackedByteArray()
		mark.resize(vertices.size())
		var any=false
		for i in vertices.size():
			var v=vertices[i]
			if v.z>limits[1].z or v.z<limits[0].z or v.y<limits[0].y or v.y>limits[1].y:continue
			var x=absf(v.x)
			if x<limits[0].x or x>limits[1].x:continue
			mark[i]=1 if v.x<0. else 2
			any=true
		var lists=[PackedInt32Array(),PackedInt32Array(),PackedInt32Array()]
		if any:
			for i in range(0,index.size(),3):
				var k=mark[index[i]]
				if mark[index[i+1]]!=k or mark[index[i+2]]!=k:k=0
				lists[k].append(index[i])
				lists[k].append(index[i+1])
				lists[k].append(index[i+2])
		else:lists[0]=index
		for k in 3:
			if lists[k].is_empty():continue
			var target=body_mesh if k==0 else parts[k-1]
			var copy=data.duplicate()
			copy[Mesh.ARRAY_INDEX]=lists[k]
			target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,copy)
			target.surface_set_material(target.get_surface_count()-1,source.surface_get_material(s))
	wheel.mesh=body_mesh
	for i in 2:
		var o=MeshInstance3D.new()
		o.name="Wippe"+("L" if i==0 else "R")
		o.mesh=parts[i]
		o.layers=4
		o.lod_bias=8.
		o.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		o.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wheel.add_child(o)
		sides[i].paddle=o

func advance(p,wheel:Node3D,tilt:float,angle:float,dt:float,driving:bool):
	dt=clampf(dt,0.,.1)
	var load_side=clampf(p.lateral/9.81,-1.7,1.7) if driving else 0.
	var load_drive=clampf(p.accel/9.81,-1.8,1.6) if driving else 0.
	var shake=clampf(absf(p.wobble),0.,1.) if driving else 0.
	breath=fposmod(breath+dt*1.55,TAU)
	# Kerb shake stays below 15 Hz, a picture rate of 60 can still show it.
	travel=fposmod(travel+minf(p.speed*2.6,92.)*dt,TAU*100.)
	# Up on the right, down on the left. Automatic changes use the paddles too.
	if p.gear!=gear:
		if gear>0 and p.gear>0 and driving:sides[1 if p.gear>gear else 0].shift=.085
		gear=p.gear
	var busy=clampf(.16+.34*absf(load_side)+.24*absf(load_drive)+.5*shake,0.,1.) if driving else .0
	firm=lerpf(firm,busy,1.-exp(-dt*(9. if busy>firm else 2.6)))
	var count=maxi(1,ceili(dt*120.))
	var h=dt/float(count)
	var lean=Vector3(-.011*load_side,-.004*absf(load_side)+.0012*sin(breath),-.016*load_drive)
	for j in count:
		body_v+=((lean-body)*160.-body_v*19.)*h
		body+=body_v*h
	if roam:shuffle.advance(angle,dt)
	var phase=0. if roam else angle-turned*PI
	var inward=absi(turned+int(signf(phase)))<absi(turned)
	if absf(phase)>(RELEASE if inward else SWAP):
		turned+=int(signf(phase))
		for i in 2:sides[i].wait=.45 if (phase>0.)==(i==1) else 0.
	for i in 2:
		var a=sides[i]
		var s=-1. if i==0 else 1.
		# Both arms are posed as a right arm. In that mirrored space the left
		# one sees the wheel turning the other way round.
		var turn=angle*s
		a.shift=maxf(0.,a.shift-dt)
		var goal=1. if a.shift>0. else 0.
		if roam:
			a.at=shuffle.hands[i].at
			a.lift=shuffle.hands[i].lift
			a.held=shuffle.held(i)
		else:change_grip(a,sides[1-i],turn,int(s)*turned,dt)
		var want=a.at*(.44 if roam else .30)+load_side*s*.05+(0.06 if driving else 0.)*sin(breath*.5+i)
		# In the saloon elbow, shoulder and wrist follow the hand one after the other.
		var loose_k=120. if roam else 230.
		var loose_d=15. if roam else 25.
		for j in count:
			a.pull_v+=((goal-a.pull)*(4200. if goal>0. else 900.)-a.pull_v*(118. if goal>0. else 52.))*h
			a.pull=clampf(a.pull+a.pull_v*h,0.,1.)
			a.swing_v+=((want-a.swing)*loose_k-a.swing_v*loose_d)*h
			a.swing+=a.swing_v*h
			if roam:
				a.push_v+=((clampf(a.at,-1.3,1.6)-a.push)*95.-a.push_v*14.5)*h
				a.push+=a.push_v*h
				# The wrist stays behind the rim while it turns and lines up again when it rests.
				var lag=clampf(-a.at*.20-shuffle.speed*s*.030*(1.-a.lift),-.34,.34)
				a.give_v+=((lag-a.give)*210.-a.give_v*22.)*h
				a.give+=a.give_v*h
		a.root.position=wheel.position
		if a.paddle:a.paddle.position=Vector3(0.,0.,.0038*a.pull)
	for i in 2:
		var a=sides[i]
		# After half a turn each hand has the other paddle under its finger.
		var finger=sides[posmod(i+a.slot,2)].pull*(1.-a.lift)
		if roam and !shuffle.home(i):finger=0.
		a.grasp=maxf(0.,shuffle.hands[i].squeeze*.85-shuffle.hands[i].slip) if roam else 0.
		a.loose=shuffle.hands[i].slip*.35 if roam else 0.
		pose(a,tilt,Vector3(body.x*(-1. if i==0 else 1.),body.y,body.z),finger,dt)

func change_grip(a,other,turn:float,slot:int,dt:float):
	a.wait=maxf(0.,a.wait-dt)
	var safe=other.held and other.time>.85 and other.lift<.1
	if safe and other.slot==-slot:a.wait=0.
	var hold=a.held
	var target=a.slot
	if a.wait<=0. and (safe or !a.held):target=slot
	var reach=turn-target*PI
	# The hand going down opens first. It comes back to the same grip a bit later.
	if a.time>=1. or target!=a.slot:hold=reach>-(RELEASE if a.held else RELEASE-.2) or a.held and target==a.slot and !safe
	if hold!=a.held or target!=a.slot:
		a.held=hold
		a.slot=target
		a.from=a.at
		a.lift_from=a.lift
		a.time=0.
		a.span=.18+.055*absf((reach if hold else -.3)-a.at)
	a.time=minf(1.,a.time+dt/a.span)
	var k=smoothstep(0.,1.,a.time)
	a.at=lerpf(a.from,clampf(reach,-2.9,2.9) if a.held else -.3,k)
	a.lift=lerpf(a.lift_from,0. if a.held else 1.,k)
	if a.held and a.time<1.:a.lift=maxf(a.lift,sin(PI*a.time)*clampf(absf(a.from-reach),0.,1.))

# The shoulder follows a hand that goes over the top and drops back with the low one.
static func carry(turn:float)->Vector3:
	return Vector3(-.006,.006,-.040)*smoothstep(.1,1.7,turn)+Vector3(.004,-.008,.016)*smoothstep(.1,1.3,-turn)

# The palm turned around the rim tube, so the same hold sits a little further round.
func rolled(hold,r:float)->Transform3D:
	var b=Basis(Vector3.UP,r)
	var tube:Vector3=TUBE[grip]
	return Transform3D(b*Basis(quat(hold[1])),tube+b*(vec(hold[0])-tube))

# For each place on the wheel: the roll of the palm that bends the wrist least.
func solve_rolls(tilt:float):
	var hold=Grip.HAND_A if grip=="A" else (Grip.HAND_B if grip=="B" else Grip.HAND_C)
	var rest=sides[1].rest
	var rf=(rest.Hand.origin-rest.Unterarm.origin).normalized()
	rolls.resize(61)
	for i in 61:
		var turn=-3.+i*.1
		var rim=Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,turn)
		var best=1e9
		for j in 25:
			var r=YIELD*(j/12.-1.)
			var palm=rolled(hold,r)
			var wrist=rim*palm.origin
			var start=shoulder+carry(turn)
			var line=wrist-start
			var span=minf(line.length(),UPPER+LOWER-.022)
			var axis=line.normalized()
			var pole=Vector3(.52,-1.,0.)
			pole=(pole-axis*pole.dot(axis)).normalized().rotated(axis,-turn*.30)
			var along=(UPPER*UPPER-LOWER*LOWER+span*span)/(2.*span)
			var elbow=wrist-axis*span+axis*along+pole*sqrt(maxf(0.,UPPER*UPPER-along*along))
			var bend=(wrist-elbow).normalized().angle_to(rim*palm.basis*rest.Hand.basis.transposed()*rf)
			var cost=bend*bend+1.1*r*r
			if cost<best:
				best=cost
				rolls[i]=r
	# Straight ahead the hand keeps its solved grip.
	var zero=rolls[30]
	for i in 61:rolls[i]=clampf((rolls[i]-zero)*smoothstep(0.,.5,absf(-3.+i*.1)),-YIELD,YIELD)
	var smooth=rolls.duplicate()
	for k in 3:
		for i in range(1,60):smooth[i]=(rolls[i-1]+2.*rolls[i]+rolls[i+1])*.25
		rolls=smooth.duplicate()

static func rim_at(place:float)->float:
	# place: angle on the wheel from three o'clock, upwards positive
	var k=clampf(absf(wrapf(PI*.5-place,-PI,PI))*18./PI,0.,17.999)
	var i=int(k)
	return cubic_interpolate(RIM[i],RIM[i+1],RIM[absi(i-1)],RIM[i+2] if i<17 else RIM[17],k-i)

func pose(a,tilt:float,shift:Vector3,finger:float,dt:float):
	var turn:float=a.at
	var rim=Basis(Vector3.RIGHT,tilt)*Basis(Vector3.BACK,turn)
	var wheel=grip
	var hold=Grip.HAND_A if grip=="A" else (Grip.HAND_B if grip=="B" else Grip.HAND_C)
	# A hand leaves the rim outwards, past the finger tips, then towards the driver.
	var away=Vector3(.062*smoothstep(0.,.62,a.lift),0.,.058*smoothstep(.25,1.,a.lift))
	if rolls.is_empty():solve_rolls(tilt)
	var place_at=clampf((turn+3.)*10.,0.,59.)
	var want=lerpf(rolls[int(place_at)],rolls[int(place_at)+1],fposmod(place_at,1.))
	a.roll=lerpf(a.roll,want*(1.-.6*a.lift),1.-exp(-dt*15.))
	var palm=rolled(hold,a.roll)
	if roam:
		# The palm pivots a little on the rim instead of being screwed to it.
		var place=turn-shuffle.last*(-1. if a.left else 1.)
		var here=rim_at(place)
		away.x+=here-TUBE[grip].x
		# and it lies along the rim where this runs flat
		var along_rim=-atan((rim_at(place+.05)-rim_at(place-.05))/(.1*here))
		var pivot=Basis(Vector3.BACK,a.give+along_rim*(1.-.7*a.lift))
		var tube:Vector3=TUBE[grip]
		palm=Transform3D(pivot*palm.basis,tube+pivot*(palm.origin-tube))
	var hand=Transform3D(rim*palm.basis,rim*(palm.origin+away))
	a.hand=hand
	var skeleton:Skeleton3D=a.skeleton
	var wrist=hand.origin
	var start=shoulder+shift+carry(turn)
	# The pushing shoulder comes forward, the other one goes back with the upper body.
	if roam:start+=Vector3(.006*a.push,-.022*maxf(0.,a.push),-.010*a.push)
	# A shoulder blade slides forward before the arm is ever fully stretched.
	var line=wrist-start
	var reach=UPPER+LOWER-.022
	a.stretch=maxf(0.,line.length()-reach)
	if a.stretch>0.:
		start+=line.normalized()*a.stretch
		line=wrist-start
	var span=line.length()
	var axis=line/span
	# Elbow: below and outside, swinging up and out as the forearm rolls inwards.
	var pole=Vector3(.52,-1.,.0)
	pole=(pole-axis*pole.dot(axis)).normalized().rotated(axis,-a.swing)
	var along=(UPPER*UPPER-LOWER*LOWER+span*span)/(2.*span)
	var elbow=start+axis*along+pole*sqrt(maxf(0.,UPPER*UPPER-along*along))
	a.elbow=elbow
	var upper=(elbow-start).normalized()
	var fore=(wrist-elbow).normalized()
	var hinge=upper.cross(fore).normalized()
	var rest=a.rest
	var ru=(rest.Unterarm.origin-rest.Oberarm.origin).normalized()
	var rf=(rest.Hand.origin-rest.Unterarm.origin).normalized()
	var rh=ru.cross(rf).normalized()
	var end=Transform3D(frame(upper,hinge)*Basis.from_scale(Vector3(.150,.130,.150)),start+upper*.004)
	a.cap.transform=flip(end) if a.left else end
	var turn_upper=frame(upper,hinge)*frame(ru,rh).transposed()
	var turn_fore=frame(fore,hinge)*frame(rf,rh).transposed()
	# The roll between elbow and hand runs along the forearm, as the two bones
	# of a real forearm do it.
	var q=(turn_fore.transposed()*hand.basis*rest.Hand.basis.transposed()).get_rotation_quaternion()
	var twist=wrapf(2.*atan2(Vector3(q.x,q.y,q.z).dot(rf),q.w),-PI,PI)
	a.twist=twist
	place(a,a.bones.Oberarm,Transform3D(turn_upper*rest.Oberarm.basis,start))
	place(a,a.bones.Unterarm,Transform3D(turn_fore*rest.Unterarm.basis,elbow))
	for n in ["Speiche","Elle"]:
		var roll=Basis(rf,twist*(.5 if n=="Speiche" else 1.))
		place(a,a.bones[n],Transform3D(turn_fore*roll*rest[n].basis,wrist+turn_fore*(rest[n].origin-rest.Hand.origin)))
	place(a,a.bones.Hand,hand)
	# Fingers close one after another. The little finger leads under load, and a
	# hand that has to roll far opens a little.
	var open=smoothstep(1.05,1.75,absf(turn))*.30*(.4 if roam else 1.)+a.lift+a.loose
	var squeeze=maxf(firm,a.grasp)
	for f in 5:
		var rate=8.+2.2*f
		a.curl[f]=lerpf(a.curl[f],maxf(0.,squeeze-open),1.-exp(-dt*rate))
		for k in 3:
			var n=f*3+k
			var c=a.curl[f]
			var r:Quaternion=poses["GRIP"+wheel][n]
			if c>.3:r=r.slerp(poses["FIRM"+wheel][n],(c-.3)/.7)
			else:r=r.slerp(poses["LOOSE"+wheel][n],minf(1.,(.3-c)*.42+.75*a.lift))
			if f==1 and finger>0.:r=r.slerp(poses["PULL"+wheel][n],finger)
			if a.left:r=Quaternion(r.x,-r.y,-r.z,r.w)
			skeleton.set_bone_pose_rotation(a.digits[n],r)

static func frame(y:Vector3,x:Vector3)->Basis:return Basis(x,y,x.cross(y))

static func place(a,bone:int,t:Transform3D):
	var skeleton:Skeleton3D=a.skeleton
	if a.left:t=flip(t)
	skeleton.set_bone_pose_position(bone,t.origin)
	skeleton.set_bone_pose_rotation(bone,t.basis.get_rotation_quaternion())

func hand_position(i:int)->Vector3:
	var h:Transform3D=sides[i].hand
	return sides[i].root.position+(flip(h) if i==0 else h).origin
