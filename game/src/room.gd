extends RefCounted

# A party is hosted by one game. The optional helper only carries WebSockets
# to a loopback listener. Starting the game never opens a port or a tunnel.
const Wire=preload("res://src/network_car.gd")
const Traffic=preload("res://src/traffic.gd")
const TUNNEL_HASH="6957105acaf646bd45a85f651057bde93738a7124dc41d6324f8abfe530a7264"
const CONFIG_HASH="86d75eb6eba50820b9167e17db03447c303db744432361b122194f14be0c62ce"
const VERSION=9
const CarSpec=preload("res://src/spec.gd")
const MAX=6
const CODE_BYTES=10
const CLIENT_HEADERS=["User-Agent: Rotkamm/4.2","Cache-Control: no-cache"]
const TIMEOUT=14.
const LABEL="abcdefghijklmnopqrstuvwxyz0123456789-"
const HEX="0123456789abcdef"
const NAMES="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZäöüÄÖÜß0123456789 ._-"
enum {OFF,OPENING,JOINING,LOBBY,STAGING,LIVE}
var phase:=OFF
var owner:=false
var local:=false
var me:=-1
var heat:=0
var port:=0
var invite:=""
var roster:Dictionary={}
var samples:Dictionary={}
var revisions:=PackedInt32Array([0,0,0,0,0,0])
var impacts:Array=[]
var rules:Array=[1,3,0]
var level:=1
const BOT_NAMES=["","L. Wolf","J. Hahn","N. Costa","S. Kern","A. Sato"]
var problem:=""
var server:TCPServer
var peers:Array=[]
var user:Dictionary={}
var secret:=PackedByteArray()
var started:=.0
var deadline:=.0
var offset:=.0
var ping:=-1
var next_ping:=.0
var retry_at:=.0
var attempts:=0
var connect_url:=""
var opens:=false
var bridge_tick:=.0
var clock_good:=false
var pending_label:=""
var check_ws:WebSocketPeer
var check_at:=.0
var check_start:=.0
var check_since:=.0
var check_tries:=0
var entropy=Crypto.new()

static func now()->float:
	return Time.get_ticks_usec()*.000001

static func clean_name(value:String)->String:
	var result=""
	for c in value.left(24):
		if c in NAMES:result+=c
	return result.left(14).strip_edges()

static func valid_code(value:String)->bool:
	var sections=value.strip_edges().to_lower().split(".")
	if sections.size()!=2 or sections[0].length()<6 or sections[0].length()>63 or sections[1].length()!=CODE_BYTES*2:return false
	if sections[0].begins_with("-") or sections[0].ends_with("-"):return false
	for c in sections[0]:
		if !(c in LABEL):return false
	for c in sections[1]:
		if !(c in HEX):return false
	return true

static func car(display_name:String,model:int,paint:int)->Dictionary:
	var label=clean_name(display_name)
	return {"name":label if !label.is_empty() else "Pilot","model":clampi(model,0,CarSpec.NAMES.size()-1),"paint":clampi(paint,0,7),
		"ready":false,"live":true,"loaded":false,"done":false,"finish":.0,"bot":false}

static func index_ok(value:Variant,top:int)->bool:
	return numeric(value) and value>=0 and value<top and value==floorf(value)

static func valid_rules(a:Variant)->bool:
	return typeof(a)==TYPE_ARRAY and a.size()==3 and index_ok(a[0],2) and index_ok(a[1],6) and int(a[1]) in [1,3,5] and index_ok(a[2],3)

func bridge(action:int)->String:
	if !ClassDB.class_exists("RotkammTunnel"):return "MISSING"
	return ClassDB.class_call_static("RotkammTunnel","status",action,port,0)

func host_room(display_name:String,model:int,paint:int,settings:Array,on_machine:bool=false,skill:int=1):
	shutdown()
	if !valid_rules(settings):return fail("Ungültige Rennregeln.")
	owner=true
	local=on_machine
	server=TCPServer.new()
	if server.listen(0,"127.0.0.1")!=OK:return fail("Spielserver konnte nicht starten.")
	port=server.get_local_port()
	secret=entropy.generate_random_bytes(CODE_BYTES)
	if secret.size()!=CODE_BYTES:return fail("Raumcode konnte nicht erzeugt werden.")
	me=0
	roster[0]=car(display_name,model,paint)
	roster[0].ready=true
	rules=settings.duplicate()
	level=clampi(skill,0,2)
	phase=OPENING
	deadline=now()+32.
	if local:
		registered("test-local-room")
		return
	var dir=ProjectSettings.globalize_path("res://bin") if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()
	var path=dir.path_join("Online/cloudflared.exe")
	var config=dir.path_join("Online/spiel.yml")
	if !FileAccess.file_exists(path) or !FileAccess.file_exists(config) or FileAccess.get_sha256(config).to_lower()!=CONFIG_HASH or FileAccess.get_sha256(path).to_lower()!=TUNNEL_HASH:
		return fail("Online-Dateien fehlen. Entpacke das vollständige Windows-Paket.")
	var result=bridge(1)
	if result!="WAIT":return fail("Online-Dienst fehlt oder lässt sich nicht starten.")
	opens=true

func begin_check(slug:String):
	# A registered tunnel may not have a DNS record yet. Never display
	# an invitation until our own nonce comes back over the public route.
	if !valid_code(slug+"."+secret.hex_encode()):return fail("Raumadresse ungültig.")
	phase=OPENING
	invite=""
	pending_label=slug
	check_at=.0
	check_start=now()
	check_tries=0
	deadline=check_start+900.

func drop_check():
	if check_ws:check_ws.close(-1)
	check_ws=null

func check_path(t:float):
	if check_ws==null:
		if t<check_at:return
		check_tries+=1
		check_since=t
		var domain=pending_label+".trycloudflare.com"
		var url="ws://127.0.0.1:%d/rk4"%port if local else "wss://"+domain+"/rk4"
		if !local and check_tries>1:IP.clear_cache(domain)
		check_ws=WebSocketPeer.new()
		check_ws.inbound_buffer_size=8192
		check_ws.handshake_headers=CLIENT_HEADERS
		if check_ws.connect_to_url(url)!=OK:
			drop_check()
			check_at=t+3.
			return
	check_ws.poll()
	var status=check_ws.get_ready_state()
	if status==WebSocketPeer.STATE_OPEN and check_ws.get_available_packet_count()>0:
		var message=check_ws.get_packet()
		if check_ws.was_string_packet() and message.size()<=128:
			var a=JSON.parse_string(message.get_string_from_utf8())
			if typeof(a)==TYPE_ARRAY and a.size()==3 and a[0]=="hello" and a[1]==VERSION and typeof(a[2])==TYPE_STRING and a[2].length()==32:
				for peer in peers:
					if peer.id<0 and peer.nonce==a[2]:
						drop_check()
						registered(pending_label)
						pending_label=""
						return
		drop_check()
		check_at=t+1.5
	elif status==WebSocketPeer.STATE_CLOSED or t-check_since>7.5:
		drop_check()
		check_at=t+minf(8.,1.2+check_tries*.88)

func registered(slug:String):
	invite=slug+"."+secret.hex_encode()
	if !valid_code(invite):return fail("Raumadresse ungültig.")
	phase=LOBBY

func join_room(code:String,display_name:String,model:int,paint:int,local_port:int=0):
	shutdown()
	if !valid_code(code):return fail("Code unvollständig. Kopiere den ganzen Raumcode.")
	invite=code.strip_edges().to_lower()
	var parts=invite.split(".")
	secret=parts[1].hex_decode()
	user=car(display_name,model,paint)
	local=local_port>0
	connect_url=("ws://127.0.0.1:%d/rk4"%local_port) if local else ("wss://"+parts[0]+".trycloudflare.com/rk4")
	phase=JOINING
	deadline=now()+24.
	connect_host()

func new_peer()->Dictionary:
	var ws=WebSocketPeer.new()
	ws.inbound_buffer_size=32768
	ws.outbound_buffer_size=32768
	ws.max_queued_packets=64
	ws.heartbeat_interval=3.
	return {"ws":ws,"id":-1,"nonce":"","opened":false,"last":now(),"count":0,"limit":now()+1.,"drop":false,"denied":.0}

func connect_host():
	attempts+=1
	retry_at=.0
	var peer=new_peer()
	# Make the client identity explicit. Reverse proxies may otherwise
	# forward an empty User-Agent line to the engine's handshake parser.
	peer.ws.handshake_headers=CLIENT_HEADERS
	if peer.ws.connect_to_url(connect_url)!=OK:
		fail("Verbindung fehlgeschlagen. Prüfe den Code.")
		return
	peers.append(peer)

func clear_streams():
	samples.clear()
	revisions.fill(0)
	impacts.clear()

func shutdown():
	drop_check()
	pending_label=""
	check_tries=0
	if opens:bridge(0)
	opens=false
	if server:server.stop()
	server=null
	for peer in peers:peer.ws.close()
	peers.clear()
	roster.clear()
	clear_streams()
	secret=PackedByteArray()
	invite=""
	user.clear()
	connect_url=""
	owner=false
	me=-1
	port=0
	ping=-1
	attempts=0
	heat=0
	offset=.0
	retry_at=.0
	bridge_tick=.0
	next_ping=.0
	clock_good=false
	problem=""
	phase=OFF

func fail(reason:String):
	shutdown()
	problem=reason

func active()->bool:
	return phase==STAGING or phase==LIVE

func left()->float:
	return started-now()-offset

func server_time()->float:
	return now()+offset

func ready_up():
	if owner or phase!=LOBBY or !roster.has(me):return
	send(peers[0],["ready",!roster[me].ready])

# Lobby reservations belong to people. The same deterministic preview is
# shown on every PC. Only the starter locks the grid when loading begins.
func lineup()->Dictionary:
	var grid=roster.duplicate()
	if !grid.has(0) or grid.size()==MAX:return grid
	var used=[]
	var colours=[]
	# Packed arrays have no min(). Keep a plain array for the even spread.
	var models=[]
	models.resize(CarSpec.NAMES.size())
	models.fill(0)
	for r in grid.values():
		used.append(r.name.to_lower())
		colours.append(r.paint)
		models[r.model]+=1
	for seat in range(1,MAX):
		if grid.has(seat):continue
		var label=BOT_NAMES[seat]
		var suffix=2
		while label.to_lower() in used:
			label=BOT_NAMES[seat]+" "+str(suffix)
			suffix+=1
		var model=(grid[0].model+seat)%CarSpec.NAMES.size()
		while models[model]>models.min():model=(model+1)%CarSpec.NAMES.size()
		var paint=(seat*3+1)%8
		while paint in colours:paint=(paint+1)%8
		var bot=car(label,model,paint)
		bot.bot=true
		bot.ready=true
		bot.loaded=true
		grid[seat]=bot
		used.append(label.to_lower())
		colours.append(paint)
		models[model]+=1
	return grid

func can_start()->bool:
	if !owner or phase!=LOBBY or !roster.has(me):return false
	for r in roster.values():
		if !r.ready or !r.live:return false
	return true

func prepare()->bool:
	if !can_start():return false
	phase=STAGING
	heat+=1
	deadline=now()+32.
	clear_streams()
	roster=lineup()
	for r in roster.values():r.loaded=r.bot
	post_roster()
	broadcast(["load",heat])
	return true

func loaded():
	if phase!=STAGING or roster[me].loaded:return
	roster[me].loaded=true
	if owner:go_if_loaded()
	else:send(peers[0],["loaded",heat])

func go_if_loaded():
	if !owner or phase!=STAGING:return
	for r in roster.values():
		if r.live and !r.loaded:return
	started=now()+3.72
	phase=LIVE
	broadcast(["go",heat,started])

func lobby_again(note:String=""):
	if !owner or !active():return
	phase=LOBBY
	clear_streams()
	problem=note
	for i in roster.keys():
		var r=roster[i]
		if r.bot or !r.live:
			roster.erase(i)
			continue
		r.ready=i==0
		r.loaded=false
		r.done=false
		r.finish=.0
	broadcast(["return",note])
	post_roster()

func send(peer:Dictionary,data:Array):
	if peer.ws.get_ready_state()==WebSocketPeer.STATE_OPEN:
		if peer.ws.send_text(JSON.stringify(data))!=OK:peer.drop=true

func broadcast(data:Array):
	for peer in peers:
		if peer.id>=0 and !peer.drop:send(peer,data)

func post_roster():
	var list=[]
	for i in roster.keys():
		var r=roster[i]
		list.append([i,r.name,r.model,r.paint,r.ready,r.live,r.done,r.finish,r.bot])
	broadcast(["drivers",list])

func proof(nonce:String,role:String)->PackedByteArray:
	return entropy.hmac_digest(HashingContext.HASH_SHA256,secret,(role+"-rk4-"+nonce).to_utf8_buffer())

func reject(peer:Dictionary,why:String):
	send(peer,["no",why])
	peer.denied=now()+.45

func accept_player(peer:Dictionary,a:Array):
	if a.size()!=6 or a[0]!="join" or a[1]!=VERSION:return reject(peer,"version")
	if typeof(a[2])!=TYPE_STRING or a[2].length()!=64 or !a[2].is_valid_hex_number(false):return reject(peer,"code")
	if !entropy.constant_time_compare(a[2].hex_decode(),proof(peer.nonce,"driver")):return reject(peer,"code")
	if phase!=LOBBY:return reject(peer,"running")
	if roster.size()>=MAX:return reject(peer,"full")
	if typeof(a[3])!=TYPE_STRING or !index_ok(a[4],CarSpec.NAMES.size()) or !index_ok(a[5],8):return reject(peer,"car")
	var id=1
	while roster.has(id):id+=1
	peer.id=id
	var who=car(a[3],int(a[4]),int(a[5]))
	var names=[]
	for r in roster.values():names.append(r.name.to_lower())
	var suffix=2
	while who.name.to_lower() in names:
		who.name=clean_name(a[3]).left(11)+" "+str(suffix)
		suffix+=1
	roster[id]=who
	problem=""
	send(peer,["in",id,rules,proof(peer.nonce,"host").hex_encode(),level])
	post_roster()

func read_roster(list:Variant)->bool:
	if typeof(list)!=TYPE_ARRAY or list.size()>MAX:return false
	var copy={}
	for a in list:
		if typeof(a)!=TYPE_ARRAY or a.size()!=9 or !index_ok(a[0],MAX) or typeof(a[1])!=TYPE_STRING:return false
		if copy.has(int(a[0])) or typeof(a[8])!=TYPE_BOOL or (a[8] and int(a[0]) in [0,me]):return false
		if !index_ok(a[2],CarSpec.NAMES.size()) or !index_ok(a[3],8) or !numeric(a[7]) or a[7]<.0 or a[7]>86400.:return false
		if typeof(a[4])!=TYPE_BOOL or typeof(a[5])!=TYPE_BOOL or typeof(a[6])!=TYPE_BOOL:return false
		var r=car(a[1],int(a[2]),int(a[3]))
		r.bot=a[8]
		r.ready=a[4]
		r.live=a[5]
		r.done=a[6]
		# The roster uses decimal JSON. Recover the exact binary32 time
		# also carried by the car packet, including on a dead heat.
		r.finish=PackedFloat32Array([a[7]])[0]
		if r.bot:r.loaded=true
		elif roster.has(int(a[0])):r.loaded=roster[int(a[0])].loaded
		copy[int(a[0])]=r
	if !copy.has(0) or !copy.has(me) or (active() and copy.size()!=MAX):return false
	roster=copy
	return true

static func numeric(x:Variant)->bool:
	return (typeof(x)==TYPE_FLOAT or typeof(x)==TYPE_INT) and is_finite(float(x))

func control(peer:Dictionary,a:Array):
	if a.is_empty() or typeof(a[0])!=TYPE_STRING:
		peer.drop=true
		return
	if owner:
		if peer.id<0:return accept_player(peer,a)
		match a[0]:
			"ping":
				if a.size()==2 and numeric(a[1]):send(peer,["pong",a[1],now()])
			"ready":
				if a.size()==2 and typeof(a[1])==TYPE_BOOL and phase==LOBBY:
					roster[peer.id].ready=a[1]
					post_roster()
			"loaded":
				if phase==STAGING and a.size()==2 and a[1]==heat:
					roster[peer.id].loaded=true
					go_if_loaded()
			"leave":peer.drop=true
		return
	if peer.id<0:
		match a[0]:
			"hello":
				if a.size()!=3 or a[1]!=VERSION or typeof(a[2])!=TYPE_STRING or a[2].length()!=32:return fail("Andere Spielversion. Bitte aktualisieren.")
				peer.nonce=a[2]
				send(peer,["join",VERSION,proof(peer.nonce,"driver").hex_encode(),user.name,user.model,user.paint])
			"in":
				if a.size()!=5 or !index_ok(a[4],3) or (!index_ok(a[1],MAX) or a[1]<1) or !valid_rules(a[2]) or peer.nonce=="" or typeof(a[3])!=TYPE_STRING or a[3]!=proof(peer.nonce,"host").hex_encode():
					return fail("Antwort passt nicht zum Raumcode.")
				peer.id=0
				me=int(a[1])
				rules=[int(a[2][0]),int(a[2][1]),int(a[2][2])]
				level=int(a[4])
				send_ping(peer)
			"no":
				var reasons={"code":"Falscher Raumcode.","version":"Andere Spielversion. Bitte aktualisieren.","running":"Das Rennen läuft bereits.","full":"Alle sechs Boxen sind belegt."}
				return fail(reasons.get(a[1] if a.size()==2 and typeof(a[1])==TYPE_STRING else "","Beitritt abgelehnt."))
		return
	match a[0]:
		"drivers":
			if a.size()!=2 or !read_roster(a[1]):return fail("Ungültige Teilnehmerliste.")
			if phase==JOINING:phase=LOBBY
		"hit":
			if phase!=LIVE or a.size()!=4 or !numeric(a[1]) or a[1]!=heat or !numeric(a[2]) or a[2]<.0 or a[2]>86400.:return
			if mark_contacts(a[3]):impacts.append([float(a[2]),a[3]])
		"pong":
			if a.size()!=3 or !numeric(a[1]) or !numeric(a[2]):return
			var recv=now()
			var delta=recv-a[1]
			if delta<0. or delta>TIMEOUT:return
			var msec=roundi(delta*1000.)
			if !clock_good or msec<=ping+20:
				var estimate=a[2]-(recv+a[1])*.5
				offset=estimate if !clock_good else lerpf(offset,estimate,.21)
				clock_good=true
			ping=msec if ping<0 else roundi(lerpf(ping,msec,.31))
		"load":
			if phase!=LOBBY or a.size()!=2 or !numeric(a[1]) or a[1]<1 or a[1]>100000:return
			if roster.size()!=MAX:return fail("Startfeld unvollständig.")
			heat=int(a[1])
			phase=STAGING
			deadline=now()+41.
			clear_streams()
			roster[me].loaded=false
			send_ping(peer)
		"go":
			if phase==STAGING and a.size()==3 and a[1]==heat and numeric(a[2]):
				started=a[2] if clock_good else now()+3.57
				if absf(left())>12.:return fail("Startzeit ungültig.")
				phase=LIVE
		"return":
			phase=LOBBY
			clear_streams()
			problem="Zurück im Raum."
			if a.size()==2 and a[1]!="":problem="Start abgebrochen. Prüfe, ob alle bereit sind."

func send_ping(peer:Dictionary):
	send(peer,["ping",now()])
	next_ping=now()+(1.75 if clock_good else .38)

# Movement and contact revisions share the same ordered connection. A
# pre-impact sample in flight must not put a car back inside its opponent.
func mark_contacts(rows:Variant)->bool:
	if !Traffic.valid(rows):return false
	for row in rows:
		var seat=int(row[0])
		if !roster.has(seat) or int(row[1])!=revisions[seat]+1:return false
	for row in rows:
		var seat=int(row[0])
		revisions[seat]=int(row[1])
		samples.erase(seat)
	return true

func send_contacts(t:float,rows:Array):
	if !owner or phase!=LIVE or !mark_contacts(rows):return
	broadcast(["hit",heat,t,rows])

func forward_values(a:PackedFloat32Array):
	var packet=a.to_byte_array()
	for q in peers:
		if q.id>=0 and q.id!=int(a[1]) and !q.drop and q.ws.get_ready_state()==WebSocketPeer.STATE_OPEN and q.ws.get_current_outbound_buffered_amount()<8192:
			q.ws.put_packet(packet)
	var entry=roster[int(a[1])]
	if a[18]>.0 and !entry.done:
		entry.done=true
		entry.finish=a[18]
		post_roster()

func publish(p,t:float,seat:int=-1):
	if seat==-1:seat=me
	if phase!=LIVE or !roster.has(seat) or roster[seat].done:return
	if seat!=me and (!owner or !roster[seat].bot):return
	var a=Wire.pack(p,seat,heat,t)
	if !Wire.valid(a,heat,rules[1]):return
	if owner:forward_values(a)
	elif !peers.is_empty() and peers[0].ws.get_ready_state()==WebSocketPeer.STATE_OPEN and peers[0].ws.get_current_outbound_buffered_amount()<8192:
		peers[0].ws.put_packet(a.to_byte_array())

func read_values(peer:Dictionary,bytes:PackedByteArray):
	if phase!=LIVE or peer.id<0 or bytes.size()!=Wire.SIZE:return
	var a=bytes.to_float32_array()
	if !Wire.valid(a,heat,rules[1]):return
	var seat=int(a[1])
	if seat==me or (owner and seat!=peer.id) or !roster.has(seat) or !roster[seat].live:return
	if roster[seat].done:return
	# A human can cross the finish just before receiving the final bump.
	# In that case the result still counts and the car is no longer solid.
	if a[77]!=revisions[seat]:
		if a[18]<=.0 or a[77]>revisions[seat]:return
		a[77]=revisions[seat]
	if Wire.keep(samples,a) and owner:forward_values(a)

func present(p,seat:int,t:float,dynamics):
	if samples.has(seat):Wire.present(p,samples[seat],t,dynamics)

func lost(peer:Dictionary):
	peers.erase(peer)
	if owner:
		if peer.id>=0 and roster.has(peer.id):
			samples.erase(peer.id)
			if phase==LOBBY:roster.erase(peer.id)
			else:roster[peer.id].live=false
			if phase==STAGING:lobby_again("Fahrer hat den Raum verlassen.")
			post_roster()
	elif phase==JOINING and peer.nonce=="" and !local and attempts<7 and now()<deadline-1.:
		retry_at=now()+minf(2.4,.69+.38*attempts)
	elif phase==JOINING:fail("Raum nicht erreichbar. Prüfe den Code und die Verbindung.")
	elif phase!=OFF:fail("Verbindung zum Gastgeber beendet.")

func handle_peer(peer:Dictionary,t:float):
	var ws:WebSocketPeer=peer.ws
	ws.poll()
	var status=ws.get_ready_state()
	if peer.denied>0.:
		if t<peer.denied and status==WebSocketPeer.STATE_OPEN:return
		peer.drop=true
	if !peer.drop and status==WebSocketPeer.STATE_OPEN:
		if !peer.opened:
			peer.opened=true
			ws.set_no_delay(true)
			if owner:
				peer.nonce=entropy.generate_random_bytes(16).hex_encode()
				send(peer,["hello",VERSION,peer.nonce])
		if !owner and peer.id==0 and t>=next_ping:send_ping(peer)
		if t>peer.limit:
			peer.count=0
			peer.limit=t+1.
		for i in mini(32,ws.get_available_packet_count()):
			var bytes=ws.get_packet()
			peer.last=t
			peer.count+=1
			if bytes.size()>3072 or peer.count>(120 if owner else 490):
				peer.drop=true
				break
			if ws.was_string_packet():
				var a=JSON.parse_string(bytes.get_string_from_utf8())
				if typeof(a)!=TYPE_ARRAY:
					peer.drop=true
					break
				control(peer,a)
			else:read_values(peer,bytes)
			if phase==OFF:return
			if peer.drop or peer.denied>0.:break
	if peer.drop or status==WebSocketPeer.STATE_CLOSED or t-peer.last>(TIMEOUT if peer.id>=0 else 6.):
		if status!=WebSocketPeer.STATE_CLOSED:ws.close()
		lost(peer)

func tick():
	if phase==OFF:return
	var t=now()
	if opens and t>=bridge_tick:
		bridge_tick=t+.15
		var stage=bridge(2)
		if stage=="ENDED" or stage=="OFF":return fail("Raumdienst nicht erreichbar. Prüfe deine Verbindung.")
		if stage=="LIMIT":return fail("Raumdienst ausgelastet. Versuche es später erneut.")
		if stage!="WAIT" and phase==OPENING and pending_label=="":begin_check(stage)
	if phase==OPENING and pending_label!="":
		if t>deadline:return fail("Raumadresse nicht verfügbar. Versuche es später erneut.")
		check_path(t)
	if phase in [OPENING,JOINING,STAGING] and t>deadline:
		if owner and phase==STAGING:lobby_again("Start abgebrochen. Ein Wagen fehlt.")
		else:return fail("Zeitüberschreitung beim Verbindungsaufbau.")
	if server and server.is_listening():
		for i in 6:
			if !server.is_connection_available():break
			var stream=server.take_connection()
			if !stream:continue
			if peers.size()>=12:
				stream.disconnect_from_host()
				continue
			var peer=new_peer()
			if peer.ws.accept_stream(stream)==OK:peers.append(peer)
	if !owner and phase==JOINING and retry_at>0. and t>=retry_at:connect_host()
	for peer in peers.duplicate():
		handle_peer(peer,t)
		if phase==OFF:break

