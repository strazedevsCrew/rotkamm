extends SceneTree
# Frame rate control: limits, no swinging, settings saved. The card's time is simulated.
var bad:=0
func check(ok,msg):
	print("OK   " if ok else "FAIL ",msg)
	if !ok:bad+=1
func _initialize():call_deferred("run")
# A card that needs "base" ms plus "full" ms for one picture of the size of the window.
func drive(w,base:float,full:float,seconds:float)->Array:
	var t=0.
	var changes=0
	var least=9.
	while t<seconds:
		var scale=root.scaling_3d_scale
		var gpu=(base+full*scale*scale)*.001
		var dt=maxf(gpu+.0008,1./144.)
		w.regulate(dt,gpu)
		if root.scaling_3d_scale!=scale:changes+=1
		least=minf(least,root.scaling_3d_scale)
		t+=dt
	var s=root.scaling_3d_scale
	return [maxf((base+full*s*s)+.8,1000./144.),changes,least,s]
func run():
	var g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var w=g.weather
	w.quality=2
	w.render_height=0
	w.set_steady(60)
	w.scale_view()
	check(is_equal_approx(root.scaling_3d_scale,1.) and root.msaa_3d==Viewport.MSAA_4X,"full size to begin with")
	var r=drive(w,5.,8.,20.)
	check(r[1]==0 and r[3]==1.,"fast enough: nothing changes")
	r=drive(w,6.,14.,20.)
	check(r[0]<17.9 and r[3]<1. and r[1]<6,"slow: smaller until 60 is held, %.1f ms at %.2f after %d steps"%[r[0],r[3],r[1]])
	check(root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR,"enlarged with FSR")
	r=drive(w,6.,14.,60.)
	check(r[1]<=2,"no swinging up and down: %d steps in a minute"%r[1])
	r=drive(w,20.,60.,20.)
	check(r[2]>=.749,"never below three quarters: %.2f"%r[2])
	r=drive(w,3.,5.,60.)
	check(r[3]==1.,"back to full size when there is room: %.2f"%r[3])
	# Above the size of the screen
	w.render_height=int(root.size.y*1.5)
	w.scale_view()
	check(absf(root.scaling_3d_scale-1.5)<.01 and root.msaa_3d==Viewport.MSAA_2X,"one and a half times the size needs less edge smoothing")
	r=drive(w,6.,9.,20.)
	check(r[0]<17.9 and r[3]>.95,"comes down to about the screen's own size: %.2f"%r[3])
	check(root.msaa_3d==Viewport.MSAA_4X,"full edge smoothing again at the screen's own size")
	w.set_steady(0)
	check(absf(root.scaling_3d_scale-1.5)<.01,"switched off: full size at once")
	r=drive(w,20.,60.,5.)
	check(r[1]==0,"switched off: never changes")
	# Held up by the processor: a smaller picture would not help.
	w.render_height=0
	w.set_steady(60)
	w.scale_view()
	for i in 200:w.regulate(.03,.006)
	check(root.scaling_3d_scale==1.,"processor too slow: picture stays as it is")
	for page in 3:
		g.screen="graphics"
		g.hud.page=page
		for key in g.hud.available():check(key=="back" or key in g.hud.PAGES[page],"page %d %s"%[page,key])
	g.action("steady")
	check(w.steady==75,"setting goes on to 75")
	print("BILDRATE ","FAIL" if bad else "[]")
	quit(bad)
