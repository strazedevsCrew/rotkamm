extends RefCounted

# A single contact solver runs on the host. Drivers keep their immediate
# local inputs. Replies contain increments, never a new steering request.
const Wire=preload("res://src/network_car.gd")
const HORIZON=.235
const WIDTH=13
const MAX_DELTA=[5.,1000000.,245.,245.,11.5,4.,4.,3.,3.,1.01,1.01,300.,300.]
var engine
var contacts
var pending:Dictionary={}
var awaiting:Dictionary={}
var held:Dictionary={}

func _init(dynamics,solver):
	engine=dynamics
	contacts=solver

# Place road cars on the same simulation tick as the local vehicle. The
# 110 ms pit presentation buffer is too long on the track (5.5 m at 180 km/h).
func sync(p,samples:Array,t:float):
	if samples.is_empty():return
	var newest=samples[-1]
	if newest[77]<p.contact_id:return
	awaiting.erase(p.seat)
	if newest[19]!=0 or newest[26]>.0 or newest[18]>.0:
		Wire.present(p,samples,t,engine)
		p.fresh_until=-1.
		held.erase(p.seat)
		return
	var stamp=minf(t,newest[3])
	Wire.present(p,samples,stamp+Wire.BUFFER,engine)
	p.fresh_until=newest[3]+HORIZON if newest[3]<=t+HORIZON else -1.
	var lead=clampf(t-stamp,.0,HORIZON)
	if lead>.0:predict(p,lead)
	if held.has(p.seat):
		if p.solid(t):
			# Rebase the smaller pushes accumulated since the last confirmed
			# pose, then deliver them together in the next revision.
			var row=promote(p,t)
			contacts.apply_delta(p,Vector2(row[2],row[3]),row[4])
			p.pos+=Vector2(row[5],row[6])
			engine.project(p)
		else:held.erase(p.seat)

func predict(p,dt:float):
	if p.finished or p.retired or p.pit.in_lane() or p.damage.repair_left>.0:return
	p.invuln=maxf(.0,p.invuln-dt)
	if awaiting.has(p.seat) and held.has(p.seat):
		var row=held[p.seat]
		row[5]+=row[2]*dt
		row[6]+=row[3]*dt
	var old=p.forward
	var acc=p.forward*p.accel+p.right*p.lateral
	var dv=acc*dt
	if p.speed<2. and p.velocity.dot(dv)<.0:dv=dv.limit_length(p.speed)
	p.yaw=wrapf(p.yaw+p.yaw_rate*dt,-PI,PI)
	p.forward=Vector2(sin(p.yaw),-cos(p.yaw))
	p.right=Vector2(-p.forward.y,p.forward.x)
	p.pos+=(p.velocity+dv*.5)*dt+(p.forward-old)*p.spec.center_offset
	p.velocity+=dv
	for i in 4:p.wheel_spin[i]=fposmod(p.wheel_spin[i]+p.wheel_omega[i]*dt,TAU)
	engine.project(p)

# Show only solid traffic next to the car. Road coordinates alone would
# swap the two sides when the player spins or drives the wrong way.
func gap(p,other)->float:
	return absf((other.pos-p.pos).dot(p.right))-p.spec.body.x-contacts.extent(other,p.right)

func flanks(drivers:Array,t:float)->Array:
	var neighbours=[null,null]
	var p=drivers[0]
	if !p.solid(t):return neighbours
	var margin=[2.5,2.5]
	for other in drivers:
		if other==p or !other.solid(t):continue
		var delta=other.pos-p.pos
		if delta.length_squared()>90.:continue
		var fore=delta.dot(p.forward)
		var length=p.spec.body.y+contacts.extent(other,p.forward)
		if fore>length-.25 or fore< -length-1.6:continue
		var side=delta.dot(p.right)
		if absf(side)<.95:continue
		var index=1 if side>.0 else 0
		var distance=gap(p,other)
		if distance<margin[index]:
			margin[index]=distance
			neighbours[index]=other
	return neighbours

func solve(a,b,t:float):
	if !a.solid(t) or !b.solid(t):return
	var posa=a.pos
	var posb=b.pos
	var va=a.velocity
	var vb=b.velocity
	var wa=a.yaw_rate
	var wb=b.yaw_rate
	var hit=contacts.pair(a,b,true)
	if hit==null:return
	record(a,t,posa,va,wa,hit[0],hit[1],hit[2] if hit[4] else .0,hit[3])
	record(b,t,posb,vb,wb,hit[0],-hit[1],hit[2] if hit[5] else .0,hit[3])

# Combine the substeps in one frame. Each car gets a single revision and
# the most energetic contact point for sound, damage and camera response.
func promote(p,t:float)->Array:
	var row=held[p.seat]
	held.erase(p.seat)
	p.contact_id=int(row[1])
	pending[p.seat]=row
	if p.remote:
		awaiting[p.seat]=true
		p.fresh_until=maxf(p.fresh_until,t+HORIZON)
	return row

func record(p,t:float,pos:Vector2,v:Vector2,w:float,point:Vector2,n:Vector2,speed:float,slide:float):
	var push=p.velocity-v
	var shift=p.pos-pos
	var row=pending.get(p.seat)
	if row==null:
		if speed<=.0 and push.length_squared()<.0001 and shift.length_squared()<.000009:return
		# Do not keep moving the expected acknowledgement forward every
		# tick during a prolonged rub. A new hard impact still goes at once.
		if !held.has(p.seat):held[p.seat]=[p.seat,p.contact_id+1,.0,.0,.0,.0,.0,.0,.0,.0,.0,.0,.0]
		row=held[p.seat] if awaiting.has(p.seat) and speed<1.6 else promote(p,t)
	row[2]+=push.x
	row[3]+=push.y
	row[4]+=p.yaw_rate-w
	row[5]+=shift.x
	row[6]+=shift.y
	if speed>row[11]:
		var radius=point-pos
		row[7]=radius.dot(p.right)
		row[8]=radius.dot(p.forward)
		row[9]=n.dot(p.right)
		row[10]=n.dot(p.forward)
		row[11]=speed
		row[12]=slide

func flush()->Array:
	var list=pending.values()
	pending.clear()
	for row in list:
		for i in range(2,WIDTH):row[i]=clampf(row[i],-MAX_DELTA[i],MAX_DELTA[i])
	return list

static func valid(rows:Variant)->bool:
	if typeof(rows)!=TYPE_ARRAY or rows.is_empty() or rows.size()>6:return false
	var seen=0
	for row in rows:
		if typeof(row)!=TYPE_ARRAY or row.size()!=WIDTH:return false
		for i in WIDTH:
			var value=row[i]
			if typeof(value) not in [TYPE_FLOAT,TYPE_INT] or !is_finite(value) or absf(value)>MAX_DELTA[i]:return false
		if row[0]<0 or row[1]<1 or row[0]!=floorf(row[0]) or row[1]!=floorf(row[1]) or row[11]<0. or row[12]<0.:return false
		var bit=1<<int(row[0])
		if seen&bit:return false
		seen|=bit
	return true

func apply(drivers:Array,rows:Array,stamp:float,t:float):
	if !valid(rows):return
	for row in rows:
		for p in drivers:
			if p.seat!=int(row[0]) or p.contact_id>=row[1]:continue
			p.contact_id=int(row[1])
			# Do acknowledge a late message, but never push a recovered or
			# serviced car, or replay a hit after a long network interruption.
			if !p.solid(t) or t-stamp>.55:continue
			var push=Vector2(row[2],row[3])
			var shift=Vector2(row[5],row[6])
			var arm=p.right*row[7]+p.forward*row[8]
			var normal=p.right*row[9]+p.forward*row[10]
			contacts.apply_delta(p,push,row[4])
			if row[11]>.0:contacts.register(p,p.pos+arm,normal,row[11],row[12],false)
			var delay=clampf(t-stamp,.0,.12)
			p.pos+=shift+(push*delay).limit_length(1.7)
			engine.project(p)
			if !p.remote:contacts.fence(p)

