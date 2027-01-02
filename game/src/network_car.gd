extends RefCounted

# A fixed set of numbers only. No remote Godot objects, scripts or RPC calls.
const PROTOCOL=412
const WORDS=80
const SIZE=WORDS*4
const BUFFER=.11
const CAP=12
const LINEAR=[4,5,7,8,9,10,11,12,13,23,24,25,27,36,37,38,39,40,41,42,43,78,79]
static func pack(p,seat:int,heat:int,t:float)->PackedFloat32Array:
	var values=PackedFloat32Array([PROTOCOL,seat,heat,t,p.s,p.x,p.heading,p.v,p.side_v,p.yaw_rate,
		p.throttle,p.brake,p.steer,p.rpm,p.gear,p.laps,p.last_lap,p.fastest,p.finish_time if p.finished else .0,
		p.pit.state,p.pit.clock,p.pit.mask,p.pit.stops,p.pitch,p.roll,p.bounce,p.damage.repair_left,p.skid])
	for a in [p.pit.wear,p.wheel_spin,p.road_angles,p.tyre_skid,p.damage.zones]:values.append_array(a)
	# Protection interval and last applied contact revision travel with the
	# pose. Acceleration is used for short predictions on the racing surface.
	values.append_array(PackedFloat32Array([p.invuln,p.contact_id,p.accel,p.lateral]))
	return values

static func valid(a:PackedFloat32Array,heat:int,laps:int)->bool:
	if a.size()!=WORDS or a[0]!=PROTOCOL or a[2]!=heat:return false
	for v in a:
		if !is_finite(v) or absf(v)>1000000.:return false
	for k in [1,14,15,19,21,22,77]:
		if a[k]!=floorf(a[k]):return false
	if a[1]<0 or a[1]>5 or a[3]<0. or a[3]>86400. or absf(a[4])>130000. or absf(a[5])>32.:return false
	if absf(a[6])>3.15 or absf(a[7])>160. or absf(a[8])>135. or absf(a[9])>42.:return false
	if absf(a[12])>3.2 or a[13]<0. or a[13]>19000. or a[14]<0. or a[14]>7 or a[15]<0. or a[15]>laps:return false
	if a[18]<.0 or a[18]>a[3]+.15 or (a[18]>.0 and (a[15]!=laps or (laps>=3 and a[22]<1.))):return false
	if a[19]<0 or a[19]>3 or a[20]<0. or a[20]>9. or a[21]<0 or a[21]>15 or a[22]<0 or a[22]>laps:return false
	if a[76]<0. or a[76]>4.2 or a[77]<0. or absf(a[78])>22. or absf(a[79])>22.:return false
	if absf(a[23])>.9 or absf(a[24])>.9 or absf(a[25])>1. or a[26]<0. or a[26]>3.:return false
	for k in [10,11,27,28,29,30,31,40,41,42,43]:
		if a[k]<-.01 or a[k]>1.05:return false
	for k in range(32,40):
		if absf(a[k])>6.29:return false
	for k in range(44,76):
		if a[k]<0. or a[k]>1.:return false
	return true

static func keep(samples:Dictionary,a:PackedFloat32Array)->bool:
	var who=int(a[1])
	if !samples.has(who):samples[who]=[]
	var queue=samples[who]
	if !queue.is_empty() and queue[-1][3]>=a[3]:return false
	queue.append(a)
	if queue.size()>CAP:queue.pop_front()
	return true

static func present(p,queue:Array,clock:float,dynamics):
	if queue.is_empty():return
	var t=clock-BUFFER
	# The wire stores seconds in binary32, the presentation clock is binary64.
	# Half a binary32 step can put an on-time sample just into the future.
	# At an exact match do not fall back to an old sample before a long gap.
	var edge=t+maxf(.00000012,absf(t)*.00000006)
	var i=queue.size()-1
	while i>0 and queue[i][3]>edge:i-=1
	var a:PackedFloat32Array=queue[i]
	var v=a.duplicate()
	var lead=clampf(t-a[3],.0,.102)
	if i+1<queue.size():
		var b:PackedFloat32Array=queue[i+1]
		var span=maxf(.0001,b[3]-a[3])
		var w=clampf((t-a[3])/span,.0,1.)
		if span<.3 and absf(a[4]-b[4])<42. and a[77]==b[77] and (b[76]<=a[76]+.05):
			for k in LINEAR:v[k]=lerpf(a[k],b[k],w)
			v[6]=lerp_angle(a[6],b[6],w)
			for k in range(32,36):v[k]=lerp_angle(a[k],b[k],w)
			lead=.0
	elif v[19]==0 and v[18]<=0. and v[26]<=0.:
		v[4]+=lead*(v[7]*cos(v[6])-v[8]*sin(v[6]))
		v[5]+=lead*(v[7]*sin(v[6])+v[8]*cos(v[6]))
		v[6]+=lead*v[9]
	for k in range(32,36):v[k]+=lead*v[7]/(p.spec.front_radius if k<34 else p.spec.radius)
	p.s=v[4]
	p.x=v[5]
	p.heading=v[6]
	# v[7] is signed total speed. Reconstruct the longitudinal component
	# before placing the car so lateral speed is not counted twice.
	p.v=signf(v[7])*sqrt(maxf(.0,v[7]*v[7]-v[8]*v[8]))
	p.side_v=v[8]
	dynamics.place(p)
	p.yaw_rate=v[9]
	p.throttle=v[10]
	p.brake=v[11]
	p.steer=v[12]
	p.rpm=v[13]
	p.gear=int(v[14])
	p.laps=int(v[15])
	p.last_lap=v[16]
	p.fastest=v[17]
	p.finish_time=v[18]
	p.finished=p.finish_time>.0
	p.pit.state=int(v[19])
	p.pit.clock=minf(p.pit.TIME,v[20]+(clampf(t-a[3],.0,.13) if p.pit.working() else .0))
	p.pit.mask=int(v[21])
	p.pit.stops=int(v[22])
	p.pitch=v[23]
	p.roll=v[24]
	p.bounce=v[25]
	p.damage.repair_left=v[26]
	p.skid=v[27]
	p.invuln=v[76]
	p.contact_id=int(v[77])
	p.accel=v[78]
	p.lateral=v[79]
	for j in 4:
		p.pit.wear[j]=v[28+j]
		p.wheel_spin[j]=v[32+j]
		p.road_angles[j]=v[36+j]
		p.tyre_skid[j]=v[40+j]
	var changed=false
	for j in 32:
		if p.damage.zones[j]!=v[44+j]:
			p.damage.zones[j]=v[44+j]
			changed=true
	if changed:p.damage.refresh()
