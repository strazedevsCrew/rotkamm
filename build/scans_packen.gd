extends SceneTree
# godot --headless --path game --script ../build/scans_packen.gd -- FOLDER_WITH_PNG [name ...]
func _initialize():
	var a=OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/boden"))
	for f in DirAccess.get_files_at(a[0]):
		if !f.ends_with(".png") or (a.size()>1 and !f.get_basename() in a.slice(1)):continue
		var t=Time.get_ticks_msec()
		var im=Image.load_from_file(a[0].path_join(f))
		im.convert(Image.FORMAT_RGBA8)
		im.generate_mipmaps()
		var e=im.compress(Image.COMPRESS_BPTC,Image.COMPRESS_SOURCE_GENERIC)
		ResourceSaver.save(im,"res://assets/boden/"+f.get_basename()+".res",ResourceSaver.FLAG_COMPRESS)
		print("PACK ",f," ",e," ",im.get_format()," ",im.get_mipmap_count()," ",Time.get_ticks_msec()-t," ms")
	quit()
