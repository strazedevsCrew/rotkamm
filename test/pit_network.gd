extends SceneTree
# Check the host's route validation on loopback with the real WebSocket handshake.
const Room=preload("res://src/room.gd")
var fails=[]
var checks:=0
func check(ok,msg):
	checks+=1
	if !ok:
		fails.append(msg)
		print("FAIL ",msg)
func _initialize():call_deferred("begin")
func begin():
	Engine.max_fps=100
	var host=Room.new()
	var other=Room.new()
	if !host.has_method("begin_check"):
		print("FAIL room shows code before return path exists")
		quit(1)
		return
	host.host_room("A",1,2,[0,3,1],true)
	other.host_room("B",1,2,[0,3,1],true)
	host.begin_check("local-return-test")
	check(host.phase==Room.OPENING and host.invite.is_empty(),"hide invite before socket roundtrip")
	var port=host.port
	host.port=other.port
	for j in 35:
		host.tick()
		other.tick()
		await process_frame
	check(host.phase==Room.OPENING and host.invite.is_empty(),"a different server cannot verify this address")
	host.port=port
	host.check_at=.0
	for j in 200:
		host.tick()
		await process_frame
		if host.phase==Room.LOBBY and host.peers.is_empty():break
	check(host.phase==Room.LOBBY and Room.valid_code(host.invite),"show code after verified return")
	check(host.roster.size()==1 and host.peers.is_empty(),"test does not take a driver's seat")
	host.begin_check("local-return-again")
	host.tick()
	host.shutdown()
	check(host.check_ws==null and host.invite=="" and !host.server,"cancel while publishing")
	other.shutdown()
	print("RETURN PATH ",checks," FAILURES ",fails)
	quit(0 if fails.is_empty() else 1)
