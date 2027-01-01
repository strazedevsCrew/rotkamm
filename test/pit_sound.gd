extends SceneTree
# Verify one lift, four staggered runs on each hub and one release even at 10 fps.
const Sound=preload("res://src/audio.gd")
const Pit=preload("res://src/pit.gd")
class Recorder extends Sound:
	var log={}
	func cue(id:String,amplitude:float=1.,rate:float=1.):
		assert(rate>0. and amplitude>0. and amplitude<1.)
		log[id]=log.get(id,0)+1
func _initialize():
	var sound=Recorder.new()
	if !sound.has_method("mix_tools"):
		print("FAIL missing pit tool sequence")
		sound.free()
		quit(1)
		return
	var b=Pit.new()
	var fails=[]
	for hz in [10,17,30,60,144]:
		sound.log={}
		b.state=b.WORK
		for i in ceili(8.6*hz):
			b.clock=float(i)/hz
			sound.mix_tools(b,true)
			sound.mix_tools(b,true)
			sound.mix_tools(b,false)
		b.state=b.LEAVING
		sound.mix_tools(b,true)
		var expected={"gun_off":4,"gun_on":4,"hub":4,"tyre_drop":4,"jack":2}
		if sound.log!=expected:fails.append([hz,sound.log])
	sound.free()
	print("PIT SFX 5 FRAME RATES FAILURES ",fails)
	quit(0 if fails.is_empty() else 1)
