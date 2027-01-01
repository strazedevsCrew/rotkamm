extends Node

# Keeps every player on the same release. The multiplayer menu asks GitHub for
# the newest version. Nothing is downloaded or replaced before the player agrees.
enum {OFF,CHECK,CURRENT,OFFER,LOAD,UNPACK,READY,FAILED}
const PACKAGE="Rotkamm-Windows.zip"
const PROGRAM="Rotkamm.exe"
const TOP="Rotkamm/"
const OLD=".alt"
const LIMIT=1500000000
const PAUSE=600.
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
	problem=""
	phase=CHECK
	if ask.request(api+"/repos/"+repository+"/releases/latest",["User-Agent: Rotkamm","Accept: application/vnd.github+json"])!=OK:phase=OFF

func answered(result:int,status:int,_headers,body:PackedByteArray):
	# Without internet or without a release the game simply stays as it is.
	phase=OFF
	if result!=HTTPRequest.RESULT_SUCCESS or status!=200:return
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
	for a in assets:
		if typeof(a)!=TYPE_DICTIONARY or str(a.get("name",""))!=PACKAGE:continue
		address=str(a.get("browser_download_url",""))
		digest=str(a.get("digest","")).to_lower()
		size=int(a.get("size",0))
		if address.begins_with(site+"/"+repository+"/releases/download/") and digest.begins_with("sha256:") and digest.length()==71 and size>0 and size<LIMIT:phase=OFFER

func accept():
	if phase==FAILED:
		phase=OFFER
	if phase!=OFFER:return
	problem=""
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
		fail("Der Download wurde unterbrochen.")
		return
	phase=UNPACK
	worker=Thread.new()
	worker.start(unpack.bind(ProjectSettings.globalize_path(store.path_join(PACKAGE)),folder.path_join("Update"),digest.substr(7)))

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

func _process(_delta):
	if phase!=UNPACK or !worker or worker.is_alive():return
	var result=worker.wait_to_finish()
	worker=null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(store.path_join(PACKAGE)))
	if result[0]!="":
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
