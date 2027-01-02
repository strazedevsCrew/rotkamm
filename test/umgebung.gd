extends SceneTree
# Surroundings of the Nordschleife: data complete, nothing stands on the track, the wood follows the camera.
# godot --headless --path game --script ../test/umgebung.gd
var bad:=0
func _initialize():call_deferred("run")
func check(ok:bool,text:String):
	print("OK   " if ok else "FAIL ",text)
	if !ok:bad+=1
func run():
	var g=load("res://main.tscn").instantiate()
	g.testing=true
	g.track_choice=1
	root.add_child(g)
	g.set_process(false)
	await process_frame
	var w=g.world
	var c=g.course
	# Grid of track points, 16 m.
	var grid:={}
	for i in range(0,int(c.length_m),2):
		var t=c.frame(float(i))
		var key=Vector2i(floori(t.origin.x/16.),floori(t.origin.z/16.))
		if !grid.has(key):grid[key]=[]
		grid[key].append([t,float(i)])
	var inside=func(p:Vector3,room:float)->bool:
		var k=Vector2i(floori(p.x/16.),floori(p.z/16.))
		for a in range(-1,2):
			for b in range(-1,2):
				for e in grid.get(k+Vector2i(a,b),[]):
					var d=e[0].affine_inverse()*p
					if absf(d.z)<=1.05 and absf(d.y)<12.:
						var side=1. if d.x>0. else -1.
						if absf(d.x)<c.rail(e[1],side)+room:return true
		return false
	var trees=0
	var blocked=0
	var cells=0
	for cell in w.wood_cells:
		cells+=1
		for entry in w.wood_cells[cell]:
			var d:PackedFloat32Array=entry[1]
			trees+=d.size()/16
			for i in range(0,d.size(),16):
				if inside.call(Vector3(d[i+3],d[i+7],d[i+11]),.45):blocked+=1
	check(trees>100000,"near trees %d in %d cells"%[trees,cells])
	check(blocked==0,"trees inside the guardrails: %d"%blocked)
	var count:={}
	blocked=0
	for o in w.find_children("Umgebung_*","MultiMeshInstance3D",true,false):
		var title=str(o.name).split("_nah")[0].trim_prefix("Umgebung_")
		if !str(o.name).contains("_nah"):continue
		var mm=o.multimesh
		count[title]=count.get(title,0)+mm.instance_count
		for i in mm.instance_count:
			if inside.call(mm.get_instance_transform(i).origin,.6):blocked+=1
	print("     ",count)
	check(count.size()>=18 and count.get("Kompakt",0)>100,"kinds of furniture %d"%count.size())
	check(blocked==0,"objects inside the guardrails: %d"%blocked)
	var worst=0.
	for s in [100.,5000.,11000.,18000.]:
		g.camera.global_position=c.frame(s)*Vector3(0.,1.6,0.)
		w.update_wood(true)
		var n=0
		for node in w.wood_sets:n+=node.multimesh.instance_count if node.visible else 0
		check(n>60,"trees around the camera at %d m: %d"%[s,n])
	for i in 300:
		g.camera.global_position=c.frame(6000.+i*1.5)*Vector3(0.,1.6,0.)
		var a=Time.get_ticks_usec()
		w.update_wood()
		worst=maxf(worst,(Time.get_ticks_usec()-a)/1000.)
	check(worst<8.,"longest refill %.2f ms"%worst)
	print("UMGEBUNG ","FAIL" if bad else "[]")
	quit(bad)
