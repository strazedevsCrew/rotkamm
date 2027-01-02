extends SceneTree
# FSR levels (FSR 4 or FSR 2, whatever the card can do), together with resolution and quality, and nothing set again without need.
var bad:=0
func check(ok,msg):
	print("OK   " if ok else "FAIL ",msg)
	if !ok:bad+=1
func _initialize():call_deferred("run")
func run():
	var g=load("res://main.tscn").instantiate()
	g.testing=true
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var w=g.weather
	w.render_height=0
	for q in 3:
		w.fsr=-1
		w.quality=q
		w.configure()
		check(w.fsr_level()==([5,3,3] if w.fsr4() else [0,3,2])[q],"quality %d starts with %s"%[q,w.FSR[w.fsr_level()]])
	for level in w.FSR.size():
		w.fsr=level
		w.scale_view()
		var on=level>0
		check(absf(root.scaling_3d_scale-w.FSR_SCALE[level])<.001,"%s draws %.0f %%"%[w.FSR[level],root.scaling_3d_scale*100.])
		var wanted=w.FSR4 if w.fsr4() else Viewport.SCALING_3D_MODE_FSR2
		check((root.scaling_3d_mode==wanted)==on and (root.msaa_3d==Viewport.MSAA_DISABLED)==on,"%s method and edge smoothing"%w.FSR[level])
		check(!root.use_taa,"%s no second temporal filter"%w.FSR[level])
	w.fsr=2
	w.render_height=int(root.size.y*1.5)
	w.scale_view()
	check(absf(root.scaling_3d_scale-.77)<.001,"more than the screen counts as the screen")
	w.render_height=int(root.size.y*.5)
	w.scale_view()
	check(absf(root.scaling_3d_scale-.385)<.01,"smaller resolution and FSR multiply")
	w.fsr=0
	w.scale_view()
	check(root.scaling_3d_mode==Viewport.SCALING_3D_MODE_FSR and absf(root.scaling_3d_scale-.5)<.01,"without FSR 2 as before")
	w.render_height=int(root.size.y*1.5)
	w.scale_view()
	check(root.scaling_3d_mode==Viewport.SCALING_3D_MODE_BILINEAR and root.scaling_3d_scale>1.4 and root.msaa_3d==Viewport.MSAA_2X,"more than the screen without FSR 2")
	g.screen="graphics"
	g.hud.page=0
	check("fsr" in g.hud.available(),"offered on the first page")
	w.fsr=2
	g.action("fsr")
	check(w.fsr==3,"setting goes on from the level in use")
	for i in 3:g.action("fsr")
	check(w.fsr==0,"list wraps around")
	# The picture's size must never change by itself while driving.
	w.fsr=2
	w.render_height=0
	w.scale_view()
	g.start_grid()
	g.countdown=0.
	g.screen="drive"
	var before=root.scaling_3d_scale
	var same=true
	g.set_process(true)
	for i in 120:
		await process_frame
		same=same and root.scaling_3d_scale==before
	check(same,"size stays the same while driving")
	print("FSR ","FAIL" if bad else "[]")
	quit(bad)
