extends SceneTree
# A small local web server plays GitHub. The update is installed into a throwaway folder.
const Update=preload("res://src/update.gd")
var checks:=0
var failures:=[]
var g
var server:=TCPServer.new()
var clients:=[]
var release:={}
var package:=PackedByteArray()
var part:=PackedByteArray()
var seen:=[]
var status:=200
var cut:=false
# Answers that break off half way, one entry for every request.
var breaks:=[]
var base:=""
var game_folder:=""
func ok(value,msg):
	checks+=1
	if !value:
		failures.append(msg)
		print("FAIL ",msg)
func menu_button(u):
	# The button of the main menu leads from the search to the restart.
	g.screen="race"
	u.automatic=false
	u.attempt=0
	u.phase=u.OFF
	put(game_folder.path_join("Rotkamm.exe"),"old program")
	offer("v4.6.0",{"Rotkamm/Rotkamm.exe":"button program"})
	ok("update" in g.hud.available(),"button within reach of keyboard and gamepad")
	g.action("update")
	ok(await wait_for(u,[u.OFFER]),"button looks for a version")
	g.action("update")
	ok(await wait_for(u,[u.READY]),"button loads it")
	g.action("update")
	ok(!g.started and read("Rotkamm.exe")=="button program","button installs it")
	g.started=true
	u.phase=u.OFF
	offer("v1.0.0",{"Rotkamm/Rotkamm.exe":"x"})
	g.action("update")
	ok(await wait_for(u,[u.CURRENT]),"nothing newer")
	status=404
	g.action("update")
	await wait_for(u,[u.OFF])
	ok(u.problem!="","silent server is named")
	status=200
	g.action("update")
	ok(await wait_for(u,[u.CURRENT]) and u.problem=="","message goes away")
func _initialize():call_deferred("begin")
func _process(_d):
	while server.is_connection_available():clients.append([server.take_connection(),""])
	for c in clients.duplicate():
		c[0].poll()
		if c[0].get_available_bytes()>0:c[1]+=c[0].get_utf8_string(c[0].get_available_bytes())
		if c[1].contains("\r\n\r\n"):
			seen.append(c[1])
			var body=part if c[1].contains("Rotkamm-Teil-") else package if c[1].begins_with("GET /site/") else JSON.stringify(release).to_utf8_buffer()
			var head="HTTP/1.1 %d X\r\nContent-Length: %d\r\nConnection: close\r\n\r\n"%[status,body.size()]
			var stop_here=cut or (!breaks.is_empty() and breaks.pop_front())
			c[0].put_data(head.to_utf8_buffer())
			c[0].put_data(body.slice(0,body.size()/2) if stop_here else body)
			c[0].disconnect_from_host()
			clients.erase(c)
	return false
func wait_for(u,phases,limit=8.):
	var end=Time.get_ticks_msec()+limit*1000.
	while !u.phase in phases and Time.get_ticks_msec()<end:await process_frame
	return u.phase in phases
func pack(content:Dictionary)->PackedByteArray:
	var path=base.path_join("server.zip")
	var z=ZIPPacker.new()
	z.open(path)
	for n in content:
		z.start_file(n)
		z.write_file(content[n].to_utf8_buffer())
		z.close_file()
	z.close()
	return FileAccess.get_file_as_bytes(path)
func sha(data:PackedByteArray)->String:
	var h=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish().hex_encode()
func offer(version:String,content:Dictionary):
	package=pack(content)
	release={"tag_name":version,"assets":[{"name":"Rotkamm-Projekt.zip"},{"name":"Rotkamm-Windows.zip","size":package.size(),"digest":"sha256:"+sha(package),"browser_download_url":"http://127.0.0.1:%d/site/a/b/releases/download/%s/Rotkamm-Windows.zip"%[server.get_local_port(),version]}]}
# Adds the small package for players of 4.3.0 to the current offer.
func offer_part(version:String,plan:Dictionary,data:PackedByteArray):
	var path=base.path_join("part.zip")
	var z=ZIPPacker.new()
	z.open(path)
	for e in [["teil.json",JSON.stringify(plan).to_utf8_buffer()],["daten",data]]:
		z.start_file(e[0])
		z.write_file(e[1])
		z.close_file()
	z.close()
	part=FileAccess.get_file_as_bytes(path)
	release.assets.append({"name":"Rotkamm-Teil-4.3.0.zip","size":part.size(),"digest":"sha256:"+sha(part),"browser_download_url":"http://127.0.0.1:%d/site/a/b/releases/download/%s/Rotkamm-Teil-4.3.0.zip"%[server.get_local_port(),version]})
func loads(what:String)->int:
	return seen.filter(func(s):return s.begins_with("GET /site/") and s.contains(what)).size()
func put(path:String,text:String):
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f=FileAccess.open(path,FileAccess.WRITE)
	f.store_string(text)
	f.close()
func read(n:String)->String:
	var path=game_folder.path_join(n)
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "-"
func parts(u):
	# Only the difference is loaded: "old program" becomes "old new program!".
	var result="old new program!"
	var data="new !".to_utf8_buffer()
	var plan={"from":"4.3.0","to":"4.5.0","same":[{"name":"Online/spiel.yml","sha":sha("rules".to_utf8_buffer())}],
		"files":[{"name":"Rotkamm.exe","size":16,"sha":sha(result.to_utf8_buffer()),"old":sha("old program".to_utf8_buffer()),"runs":[[1,0,4],[0,0,4],[1,4,7],[0,4,1]]},
			{"name":"Lizenzen/Zwei.txt","size":3,"sha":sha("new".to_utf8_buffer()),"old":"","runs":[[0,0,3]]}]}
	var content={"Rotkamm/Rotkamm.exe":"whole program"}
	for kind in ["good","changed file","changed program","wrong sum","wild run","bad path","other version","broken"]:
		put(game_folder.path_join("Rotkamm.exe"),"old program" if kind!="changed program" else "odd program")
		put(game_folder.path_join("Online/spiel.yml"),"rules" if kind!="changed file" else "own rules")
		DirAccess.remove_absolute(game_folder.path_join("Lizenzen/Zwei.txt"))
		var p=plan.duplicate(true)
		match kind:
			"wrong sum":p.files[0].sha="0".repeat(64)
			"wild run":p.files[0].runs[2]=[1,4,7000]
			"bad path":p.files[1].name="../Zwei.txt"
			"other version":p.from="4.2.0"
		offer("v4.5.0",content)
		offer_part("v4.5.0",p,data if kind!="broken" else PackedByteArray())
		seen.clear()
		u.phase=u.OFF
		# The automatic starts one download without a click.
		u.automatic=true
		u.tried=false
		u.check(true)
		ok(await wait_for(u,[u.READY]),"ready on its own: "+kind)
		var small=kind=="good"
		ok(loads("Rotkamm-Teil-")==1 and loads("Rotkamm-Windows")==(0 if small else 1),"downloads: "+kind)
		ok(read("Update/Rotkamm.exe")==(result if small else "whole program"),"new program: "+kind)
		ok(!FileAccess.file_exists(base.path_join("Zwei.txt")) and !FileAccess.file_exists(game_folder.path_join("Zwei.txt")),"nothing outside: "+kind)
		ok(u.swap() and read("Rotkamm.exe")==(result if small else "whole program") and read("Lizenzen/Zwei.txt")==("new" if small else "-"),"installed: "+kind)
		u.tidy()
		ok(read("Rotkamm.exe.alt")=="-" and !FileAccess.file_exists(game_folder.path_join("schreibtest.tmp")),"clean: "+kind)
	# A broken line: the question and the download are both repeated without a click.
	put(game_folder.path_join("Rotkamm.exe"),"old program")
	offer("v4.5.0",content)
	u.waits=[.1,.1,.1]
	for kind in ["repeats","gives up"]:
		seen.clear()
		breaks=[true,false,true,false] if kind=="repeats" else [true,true,true,true,true,true]
		u.phase=u.OFF
		u.attempt=0
		u.automatic=true
		u.tried=false
		u.check(true)
		if kind=="repeats":
			ok(await wait_for(u,[u.READY]),"interrupted connection: ready on its own")
			ok(seen.size()==4 and loads("Rotkamm")==2,"interrupted connection: two questions, two downloads")
			ok(read("Update/Rotkamm.exe")=="whole program","interrupted connection: complete file")
		else:
			var end=Time.get_ticks_msec()+1500
			while Time.get_ticks_msec()<end:await process_frame
			ok(seen.size()==4 and u.phase==u.OFF,"interrupted connection: stops after a few attempts")
	breaks=[]
	u.automatic=false
	u.tried=false
	u.phase=u.OFF
	seen.clear()
	u.check(true)
	await wait_for(u,[u.OFFER])
	for i in 20:await process_frame
	ok(u.phase==u.OFFER and loads("Rotkamm")==0,"switched off: waits for a click")
	u.folder=base.path_join("gibt/es/nicht")
	u.accept()
	ok(u.phase==u.FAILED and loads("Rotkamm")==0,"no download into a locked folder")
	u.folder=game_folder
	u.phase=u.OFF

func begin():
	ok(Update.newer("4.3.1","4.3.0") and Update.newer("v4.10.0","4.9.9") and Update.newer("5.0.0","4.99.99"),"newer versions")
	ok(!Update.newer("4.3.0","4.3.0") and !Update.newer("4.2.9","4.3.0"),"same and older versions")
	for bad in ["","4.3","4.3.x","latest","4.3.0.1","4.-3.0","99999.0.0"]:ok(Update.number(bad).is_empty(),"no version "+bad)
	for bad in ["Rotkamm/../x","Rotkamm/a\\b","C:/x","Rotkamm/C:/x","/x","x","Rotkamm//x","Rotkamm/./x","Rotkamm/a.alt"]:ok(!Update.safe(bad),"unsafe path "+bad)
	ok(Update.safe("Rotkamm/Online/spiel.yml"),"safe path")
	base=ProjectSettings.globalize_path("user://update-test-%d"%Time.get_ticks_usec())
	game_folder=base.path_join("Spiel")
	put(game_folder.path_join("Rotkamm.exe"),"old program")
	put(game_folder.path_join("Online/spiel.yml"),"old rules")
	put(game_folder.path_join("Eigenes.txt"),"player file")
	ok(server.listen(0,"127.0.0.1")==OK,"local server")
	g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	g.set_process(false)
	var u=g.updater
	ok(u.current==str(ProjectSettings.get_setting("application/config/version")) and !Update.number(u.current).is_empty(),"own version")
	u.repository=""
	u.check()
	ok(u.phase==u.OFF and !u.enabled(),"no repository, no request")
	u.repository="a/b"
	u.current="4.3.0"
	u.api="http://127.0.0.1:%d/api"%server.get_local_port()
	u.site="http://127.0.0.1:%d/site"%server.get_local_port()
	u.folder=game_folder
	u.store=base.path_join("store")
	g.net.show(g)
	ok(!"room_update" in g.hud.available(),"no button before the check")
	offer("v4.3.0",{"Rotkamm/Rotkamm.exe":"same"})
	u.check(true)
	ok(await wait_for(u,[u.CURRENT]),"current version recognised")
	ok(seen.size()==1 and seen[0].begins_with("GET /api/repos/a/b/releases/latest ") and seen[0].contains("User-Agent: Rotkamm\r\n"),"plain request")
	u.check()
	await process_frame
	ok(seen.size()==1,"asks at most every ten minutes")
	status=404
	u.check(true)
	ok(await wait_for(u,[u.OFF]),"no release is no error")
	status=200
	offer("v4.4.0",{"Rotkamm/Rotkamm.exe":"new"})
	release.assets[1].browser_download_url="http://example.invalid/x.zip"
	u.check(true)
	ok(await wait_for(u,[u.OFF]),"foreign address refused")
	offer("v4.4.0",{"Rotkamm/Rotkamm.exe":"new"})
	release.assets[1].erase("digest")
	u.check(true)
	ok(await wait_for(u,[u.OFF]),"missing checksum refused")
	offer("v4.4.0",{"Rotkamm/Rotkamm.exe":"new"})
	release.assets[1].digest="sha256:"+"0".repeat(64)
	u.check(true)
	ok(await wait_for(u,[u.OFFER]),"new version offered")
	ok(read("Rotkamm.exe")=="old program" and seen.filter(func(s):return s.begins_with("GET /site/")).is_empty(),"nothing loaded without consent")
	ok("room_update" in g.hud.available(),"button offered")
	g.action("room_update")
	ok(await wait_for(u,[u.FAILED]) and read("Rotkamm.exe")=="old program","wrong checksum refused")
	cut=true
	offer("v4.4.0",{"Rotkamm/Rotkamm.exe":"new".repeat(9000)})
	u.check(true)
	await wait_for(u,[u.OFFER,u.OFF])
	cut=false
	u.check(true)
	await wait_for(u,[u.OFFER])
	cut=true
	g.action("room_update")
	ok(await wait_for(u,[u.FAILED]) and read("Rotkamm.exe")=="old program","broken download refused")
	cut=false
	for content in [{"Rotkamm/Rotkamm.exe":"new","Rotkamm/../../x.txt":"x"},{"Rotkamm/Spielanleitung.txt":"x"}]:
		offer("v4.4.0",content)
		u.check(true)
		await wait_for(u,[u.OFFER])
		g.action("room_update")
		ok(await wait_for(u,[u.FAILED]) and read("Rotkamm.exe")=="old program","odd package refused")
	offer("v4.4.0",{"Rotkamm/Rotkamm.exe":"new program","Rotkamm/Online/spiel.yml":"new rules","Rotkamm/Lizenzen/Neu.txt":"licence"})
	u.check(true)
	await wait_for(u,[u.OFFER])
	g.action("room_update")
	ok(await wait_for(u,[u.READY]),"package unpacked")
	ok(read("Rotkamm.exe")=="old program" and read("Update/Rotkamm.exe")=="new program","game untouched until restart")
	if OS.get_name()=="Windows":
		# An open file handle blocks the exchange half way through.
		var lock=FileAccess.open(game_folder.path_join("Online/spiel.yml"),FileAccess.READ_WRITE)
		u.files=PackedStringArray(["Rotkamm.exe","Online/spiel.yml","Lizenzen/Neu.txt"])
		var swapped=u.swap()
		lock.close()
		if !swapped:
			ok(u.phase==u.FAILED and read("Rotkamm.exe")=="old program" and read("Online/spiel.yml")=="old rules" and read("Lizenzen/Neu.txt")=="-","failed exchange undone")
			print("LOCKED exchange undone")
		else:ok(false,"lock had no effect")
	u.phase=u.OFF
	u.check(true)
	await wait_for(u,[u.OFFER])
	g.action("room_update")
	ok(await wait_for(u,[u.READY]),"second attempt ready")
	g.action("room_update")
	ok(!g.started and read("Rotkamm.exe")=="new program" and read("Online/spiel.yml")=="new rules" and read("Lizenzen/Neu.txt")=="licence","new files in place")
	ok(read("Rotkamm.exe.alt")=="old program" and read("Eigenes.txt")=="player file","old program kept until the next start")
	var next=Update.new()
	next.folder=game_folder
	next.store=u.store
	next.tidy()
	ok(read("Rotkamm.exe.alt")=="-" and read("Online/spiel.yml.alt")=="-" and read("Rotkamm.exe")=="new program" and read("Eigenes.txt")=="player file","cleaned up at the next start")
	ok(!DirAccess.dir_exists_absolute(game_folder.path_join("Update")) and !FileAccess.file_exists(u.store.path_join("alt.cfg")),"no leftovers")
	next.free()
	g.started=true
	await parts(u)
	await menu_button(u)
	server.stop()
	print("UPDATE TESTS ",checks," FAILURES ",failures)
	await g.exit_game()
	quit(1 if failures else 0)
