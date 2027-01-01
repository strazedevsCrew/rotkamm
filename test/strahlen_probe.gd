extends SceneTree
# Controlled end-to-end check. The light source and blocker are behind the camera.
const Strahlen=preload("res://src/strahlen.gd")
var world=Node3D.new()
var view=Camera3D.new()
var sun=DirectionalLight3D.new()
var we=WorldEnvironment.new()
var rt=Strahlen.new()
var failures=[]

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../captures/runde2"))
	call_deferred("run")

func panel(pos:Vector3,dim:Vector3,m:StandardMaterial3D)->MeshInstance3D:
	var o=MeshInstance3D.new()
	o.mesh=BoxMesh.new()
	o.mesh.size=dim
	o.material_override=m
	o.position=pos
	world.add_child(o)
	return o

func capture(label:String)->Color:
	for j in 18:await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image()
	var c=im.get_pixelv(im.get_size()/2)
	print("PROBE ",label," center ",c," instances ",rt.stats().instances)
	im.save_png(ProjectSettings.globalize_path("res://../captures/runde2/probe_"+label+".png"))
	return c

func run():
	if !Strahlen.supported():quit(1);return
	root.add_child(world)
	we.environment=Environment.new()
	var env=we.environment
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(.04,.04,.04)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.38,.38,.38)
	sun.light_energy=0.
	sun.shadow_enabled=true
	sun.set_shadow_caster_mask(16)
	view.position.z=3.
	for n in [we,view,sun,rt]:world.add_child(n)
	sun.look_at(Vector3(-.8,0.,-.6))
	var m=StandardMaterial3D.new()
	m.metallic=1.
	m.roughness=.04
	var mirror=panel(Vector3.ZERO,Vector3(6.,3.,.1),m)
	var glow=StandardMaterial3D.new()
	glow.albedo_color=Color.RED
	glow.emission_enabled=true
	glow.emission=Color.RED
	glow.emission_energy_multiplier=2.
	var lamp=panel(Vector3(0.,0.,4.),Vector3(2.,2.,.25),glow)
	rt.setup(world,env,sun,we)
	rt.attach(view)
	var off=await capture("spiegel_aus")
	rt.configure(true,false,false,2)
	var on=await capture("spiegel_an")
	if on.r<off.r+.2 or on.r<on.g+.25:failures.append("emitter")
	lamp.position.x=5.333
	var moved=await capture("bewegt")
	if moved.r>on.r-.22:failures.append("movement")
	# Sample two regions of the same off-screen material. Its mean is yellow.
	var stripes=Image.create_empty(64,32,false,Image.FORMAT_RGBA8)
	stripes.fill(Color.RED)
	stripes.fill_rect(Rect2i(32,0,32,32),Color.GREEN)
	var sign=StandardMaterial3D.new()
	sign.albedo_texture=ImageTexture.create_from_image(stripes)
	sign.emission_enabled=true
	sign.emission_texture=sign.albedo_texture
	sign.emission_energy_multiplier=2.
	# The far side of a box only shows one third of a texture, so use a plain quad from the start.
	var board=MeshInstance3D.new()
	board.mesh=QuadMesh.new()
	board.mesh.size=Vector2(2.,2.)
	board.material_override=sign
	board.position.z=4.
	world.add_child(board)
	await capture("uv")
	var im=root.get_texture().get_image()
	var center=im.get_size()/2
	var offset=Vector2i(int(im.get_height()*.044),0)
	var a=im.get_pixelv(center-offset)
	var b=im.get_pixelv(center+offset)
	print("UV ",a," ",b)
	if (a.r-a.g)*(b.r-b.g)>-.12:failures.append("UV")
	board.free()
	m.metallic=0.
	m.roughness=.94
	sun.light_energy=1.3
	rt.configure(false,false,false,0)
	off=await capture("sonne_aus")
	rt.configure(false,true,false,2)
	on=await capture("sonne_an")
	if on.r>off.r-.08:failures.append("shadow")
	lamp.visible=false
	var restored=await capture("sonne_frei")
	if restored.r<on.r+.08:failures.append("visibility")
	# Place the camera between the diffuse receiver and the red emitter.
	view.position.z=.85
	sun.light_energy=0.
	lamp.position=Vector3(0.,0.,1.02)
	lamp.visible=true
	rt.configure(false,false,false,0)
	off=await capture("licht_aus")
	rt.configure(false,false,true,2)
	on=await capture("licht_an")
	if on.r<off.r+.025 or on.r<on.g+.05:failures.append("bounce")
	if on.g>off.g-.01:failures.append("occlusion")
	rt.free()
	world.free()
	for j in 3:await process_frame
	print("PROBE FAILURES ",failures)
	quit(0 if failures.is_empty() else 1)
