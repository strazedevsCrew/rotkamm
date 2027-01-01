extends Node

# Keeps every player on the same release. The game asks GitHub for the newest
# version at the start. It loads only what changed since its own version and puts
# it in place when the player quits. Without the automatic it waits for a click.
enum {OFF,CHECK,CURRENT,OFFER,LOAD,UNPACK,READY,FAILED}
const PACKAGE="Rotkamm-Windows.zip"
const PART="Rotkamm-Teil-%s.zip"
const PROGRAM="Rotkamm.exe"
const TOP="Rotkamm/"
const OLD=".alt"
const LIMIT=1500000000
const PAUSE=600.
# Seconds until the next attempt after an interrupted connection.
const WAITS=[5.,15.,45.,120.]
var phase:=OFF
var repository:=""
var api:="https://api.github.com"
var site:="https://github.com"
var current:=""
var latest:=""
var problem:=""
var folder:=""
var store:="user://update"
var size:=0
var digest:=""
var address:=""
var asked:=-PAUSE
var automatic:=false
var tried:=false
# The player pressed the button, so a missing connection is worth a word.
var wanted:=false
var waits:=WAITS
var attempt:=0
var again:=-1.
# The whole package, kept in reserve while only the changed part is loaded.
var whole:={}
var files:=PackedStringArray()
var ask:HTTPRequest
var load_file:HTTPRequest
var worker:Thread

func _init():
	current=str(ProjectSettings.get_setting("application/config/version",""))
	repository=str(ProjectSettings.get_setting("application/config/repository",""))
	folder=OS.get_executable_path().get_base_dir()

func _ready():
	ask=HTTPRequest.new()
	ask.timeout=12.
	ask.body_size_limit=4000000
	ask.request_completed.connect(answered)
	add_child(ask)
	load_file=HTTPRequest.new()
	load_file.use_threads=true
	load_file.download_chunk_size=262144
	load_file.body_size_limit=LIMIT
	load_file.request_completed.connect(loaded)
	add_child(load_file)

func _exit_tree():
	if worker:worker.wait_to_finish()
	worker=null

static func number(text:String)->Array:
	# "v4.3.0" becomes [4,3,0]. Anything else is no version of this game.
	var parts=text.trim_prefix("v").split(".")
	if parts.size()!=3:return []
	var result=[]
	for p in parts:
		if p.length()>4 or !p.is_valid_int() or p.begins_with("-") or p.begins_with("+"):return []
		result.append(int(p))
	return result

static func newer(a:String,b:String)->bool:
	var x=number(a)
	var y=number(b)
	return !x.is_empty() and !y.is_empty() and x>y

static func safe(path:String)->bool:
	if !path.begins_with(TOP) or path.contains("\\") or path.contains(":") or path.contains("//"):return false
	for part in path.split("/"):
		if part in [".",".."] or part.ends_with(OLD):return false
	return true

func enabled()->bool:
	return repository.split("/").size()==2

func busy()->bool:
	return phase in [LOAD,UNPACK]

func check(force:=false):
	if !enabled() or phase in [CHECK,LOAD,UNPACK,READY]:return
	var t=Time.get_ticks_msec()/1000.
	if !force and t-asked<PAUSE:return
	asked=t
	again=-1.
	problem=""
	phase=CHECK
	if ask.request(api+"/repos/"+repository+"/releases/latest",["User-Agent: Rotkamm","Accept: application/vnd.github+json"])!=OK:phase=OFF

func press()->bool:
	# One button for the whole way: look, load, stop or try again. True asks for the restart.
	match phase:
		READY:return true
		LOAD:cancel()
		OFFER,FAILED:accept()
		OFF,CURRENT:
			wanted=true
			check(true)
	return false

func answered(result:int,status:int,_headers,body:PackedByteArray):
	# Without internet or without a release the game simply stays as it is.
	phase=OFF
	var told=wanted
	wanted=false
	if result!=HTTPRequest.RESULT_SUCCESS or status>=500:
		if told:problem="Keine Verbindung zum Update-Server"
		postpone()
		return
	if status!=200:
		if told:problem="Der Update-Server antwortet gerade nicht"
		return
	attempt=0
	var data=JSON.parse_string(body.get_string_from_utf8())
	if typeof(data)!=TYPE_DICTIONARY:return
	var tag=str(data.get("tag_name",""))
	if number(tag).is_empty():return
	latest=tag.trim_prefix("v")
	if !newer(latest,current):
		phase=CURRENT
		return
	var assets=data.get("assets",[])
	if typeof(assets)!=TYPE_ARRAY:return
	var full=asset(assets,PACKAGE)
	if full.is_empty():return
	var part=asset(assets,PART%current)
	whole={} if part.is_empty() else full
	use(full if part.is_empty() else part)
	phase=OFFER

func postpone()->bool:
	# A dropped line is no reason to stay on an old version until the next start.
	if attempt>=waits.size():return false
	again=Time.get_ticks_msec()/1000.+waits[attempt]
	attempt+=1
	return true

func asset(assets:Array,wanted:String)->Dictionary:
	for a in assets:
		if typeof(a)!=TYPE_DICTIONARY or str(a.get("name",""))!=wanted:continue
		var r={"address":str(a.get("browser_download_url","")),"digest":str(a.get("digest","")).to_lower(),"size":int(a.get("size",0))}
		if r.address.begins_with(site+"/"+repository+"/releases/download/") and r.digest.begins_with("sha256:") and r.digest.length()==71 and r.size>0 and r.size<LIMIT:return r
	return {}

func use(a:Dictionary):
	address=a.address
	digest=a.digest
	size=a.size

func writable()->bool:
	# Asked before every download, nobody should load a package for nothing.
	var probe=folder.path_join("schreibtest.tmp")
	var f=FileAccess.open(probe,FileAccess.WRITE)
	if !f:return false
	f.close()
	return DirAccess.remove_absolute(probe)==OK

func use_whole()->bool:
	if whole.is_empty():return false
	use(whole)
	whole={}
	phase=OFFER
	accept()
	return true

func accept():
	if phase==FAILED:
		phase=OFFER
	if phase!=OFFER:return
	again=-1.
	problem=""
	if !writable():
		fail("Im Spielordner kann nicht geschrieben werden.")
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(store))
	load_file.download_file=store.path_join(PACKAGE)
	phase=LOAD
	if load_file.request(address,["User-Agent: Rotkamm"])!=OK:fail("Der Download konnte nicht starten.")

func cancel():
	if phase!=LOAD:return
	load_file.cancel_request()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path_join(PACKAGE)))
	phase=OFFER

func progress()->float:
	if phase!=LOAD:return 1.
	return clampf(load_file.get_downloaded_bytes()/maxf(1.,size),0.,1.)

func fail(text:String):
	problem=text
	phase=FAILED

func loaded(result:int,status:int,_headers,_body):
	if phase!=LOAD:return
	if result!=HTTPRequest.RESULT_SUCCESS or status!=200:
		if status>=400 and use_whole():return
		if automatic and (status<400 or status>=500) and postpone():
			phase=OFFER
			return
		fail("Der Download wurde unterbrochen.")
		return
	attempt=0
	phase=UNPACK
	worker=Thread.new()
	worker.start((unpack if whole.is_empty() else assemble).bind(ProjectSettings.globalize_path(store.path_join(PACKAGE)),folder.path_join("Update"),digest.substr(7)))

func unpack(archive:String,target:String,hash:String)->Array:
	# Runs in a thread and touches nothing of the installed game.
	if FileAccess.get_sha256(archive)!=hash:return ["Die geladene Datei ist beschädigt."]
	var zip=ZIPReader.new()
	if zip.open(archive)!=OK:return ["Das Paket lässt sich nicht öffnen."]
	var names=PackedStringArray()
	for n in zip.get_files():
		if n.ends_with("/"):continue
		if !safe(n):
			zip.close()
			return ["Das Paket enthält unerwartete Dateien."]
		names.append(n.trim_prefix(TOP))
	if !PROGRAM in names:
		zip.close()
		return ["Im Paket fehlt das Spiel."]
	for n in names:
		var path=target.path_join(n)
		var data=zip.read_file(TOP+n)
		var written=DirAccess.make_dir_recursive_absolute(path.get_base_dir())==OK
		var f=FileAccess.open(path,FileAccess.WRITE) if written else null
		if f:
			written=f.store_buffer(data)
			f.close()
		if !f or !written:
			zip.close()
			return ["Im Spielordner kann nicht geschrieben werden."]
	zip.close()
	return ["",names]

func assemble(archive:String,target:String,hash:String)->Array:
	# Builds the new files from the installed ones and the few changed parts.
	# Every result must match its checksum, otherwise the whole package is used.
	if FileAccess.get_sha256(archive)!=hash:return ["Die geladene Datei ist beschädigt."]
	var zip=ZIPReader.new()
	if zip.open(archive)!=OK:return ["Das Paket lässt sich nicht öffnen."]
	var plan=JSON.parse_string(zip.read_file("teil.json").get_string_from_utf8()) if zip.file_exists("teil.json") else null
	var data=zip.read_file("daten") if zip.file_exists("daten") else PackedByteArray()
	zip.close()
	if typeof(plan)!=TYPE_DICTIONARY or str(plan.get("from",""))!=current or str(plan.get("to",""))!=latest:return ["Das Teilpaket passt nicht."]
	if typeof(plan.get("same"))!=TYPE_ARRAY or typeof(plan.get("files"))!=TYPE_ARRAY:return ["Das Teilpaket passt nicht."]
	for e in plan.same:
		if !safe(TOP+str(e.name)) or FileAccess.get_sha256(folder.path_join(str(e.name)))!=str(e.sha):return ["Eine Spieldatei wurde verändert."]
	var names=PackedStringArray()
	for e in plan.files:
		var n=str(e.name)
		if !safe(TOP+n):return ["Das Paket enthält unerwartete Dateien."]
		var old:FileAccess=null
		if str(e.old)!="":
			if FileAccess.get_sha256(folder.path_join(n))!=str(e.old):return ["Eine Spieldatei wurde verändert."]
			old=FileAccess.open(folder.path_join(n),FileAccess.READ)
			if !old:return ["Eine Spieldatei lässt sich nicht lesen."]
		var path=target.path_join(n)
		if DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK:return ["Im Spielordner kann nicht geschrieben werden."]
		var f=FileAccess.open(path,FileAccess.WRITE)
		if !f:return ["Im Spielordner kann nicht geschrieben werden."]
		for r in e.runs:
			var at=int(r[1])
			var left=int(r[2])
			if at<0 or left<0 or at+left>(old.get_length() if int(r[0])==1 and old else data.size()):return ["Das Teilpaket passt nicht."]
			if int(r[0])==0:
				if left>0 and !f.store_buffer(data.slice(at,at+left)):return ["Im Spielordner kann nicht geschrieben werden."]
				continue
			if !old:return ["Das Teilpaket passt nicht."]
			old.seek(at)
			while left>0:
				var piece=old.get_buffer(mini(left,4194304))
				if piece.is_empty() or !f.store_buffer(piece):return ["Im Spielordner kann nicht geschrieben werden."]
				left-=piece.size()
		f.close()
		if FileAccess.get_sha256(path)!=str(e.sha):return ["Das Teilpaket passt nicht."]
		names.append(n)
	if names.is_empty():return ["Das Teilpaket passt nicht."]
	return ["",names]

func _process(_delta):
	if again>0. and Time.get_ticks_msec()/1000.>=again:
		again=-1.
		if phase==OFF:check(true)
		elif phase==OFFER:accept()
	if automatic and !tried and phase==OFFER:
		tried=true
		accept()
	if phase!=UNPACK or !worker or worker.is_alive():return
	var result=worker.wait_to_finish()
	worker=null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path_join(PACKAGE)))
	if result[0]!="":
		if use_whole():return
		fail(result[0])
		return
	files=result[1]
	phase=READY

func swap()->bool:
	# Windows lets a running program be renamed but not overwritten. The old files
	# stay next to the new ones until the next start, so a failure can be undone.
	# After this step the running game must not load another resource.
	if phase!=READY:return false
	var fresh=folder.path_join("Update")
	var moved=[]
	var left=PackedStringArray()
	var good=true
	for n in files:
		var path=folder.path_join(n)
		var had=FileAccess.file_exists(path)
		if had:
			if FileAccess.file_exists(path+OLD):DirAccess.remove_absolute(path+OLD)
			if DirAccess.rename_absolute(path,path+OLD)!=OK:
				good=false
				break
		moved.append([path,had])
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		if DirAccess.rename_absolute(fresh.path_join(n),path)!=OK:
			good=false
			break
		if had:left.append(n)
	if good:
		var notes=ConfigFile.new()
		notes.set_value("update","folder",folder)
		notes.set_value("update","files",left)
		notes.set_value("update","unpacked",files)
		notes.save(store.path_join("alt.cfg"))
		return true
	moved.reverse()
	for m in moved:
		if FileAccess.file_exists(m[0]) and (!m[1] or FileAccess.file_exists(m[0]+OLD)):DirAccess.remove_absolute(m[0])
		if m[1]:DirAccess.rename_absolute(m[0]+OLD,m[0])
	fail("Die Dateien sind gesperrt. Beende andere Fenster des Spiels.")
	return false

func tidy():
	# Removes only what swap() noted for this folder.
	var path=store.path_join("alt.cfg")
	var notes=ConfigFile.new()
	if notes.load(path)!=OK or str(notes.get_value("update","folder",""))!=folder:return
	var rest=false
	for n in notes.get_value("update","files",PackedStringArray()):
		if !safe(TOP+n):continue
		var old=folder.path_join(n)+OLD
		if FileAccess.file_exists(old) and DirAccess.remove_absolute(old)!=OK:rest=true
	for n in notes.get_value("update","unpacked",PackedStringArray()):
		if !safe(TOP+n):continue
		# Only empty folders can be removed this way.
		var dir=("Update/"+n).get_base_dir()
		while dir!="":
			DirAccess.remove_absolute(folder.path_join(dir))
			dir=dir.get_base_dir()
	if !rest:DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
