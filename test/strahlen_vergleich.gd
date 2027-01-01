extends SceneTree
# Contact sheets from the untouched engine PNGs. Left: native. Right: ray queries.
const VIEWS=["garage","front","heck","abend","verkehr","cockpit","galerie","see"]
const CELL=Vector2i(736,414)
var dir:String
func _initialize():
	var args=OS.get_cmdline_user_args()
	dir=args[0] if args.size() else ProjectSettings.globalize_path("res://../captures")
	for page in 2:
		var sheet=Image.create_empty(CELL.x*2,CELL.y*4,false,Image.FORMAT_RGB8)
		for y in 4:
			var view=VIEWS[page*4+y]
			var off:Image
			for x in 2:
				var im=load_frame(view+["_aus","_an"][x])
				if !im:continue
				sheet.blit_rect(im,Rect2i(Vector2i.ZERO,CELL),Vector2i(x*CELL.x,y*CELL.y))
				if x==0:off=im
				elif off:
					var stats=off.compute_image_metrics(im,false)
					print(view," ",stats)
		sheet.save_png(dir.path_join("vergleich%d.png"%(page+1)))
	if FileAccess.file_exists(dir.path_join("ring_an.png")):
		var ring=Image.create_empty(CELL.x*2,CELL.y,false,Image.FORMAT_RGB8)
		for x in 2:
			var im=load_frame(["ring_aus","ring_an"][x])
			if im:ring.blit_rect(im,Rect2i(Vector2i.ZERO,CELL),Vector2i(x*CELL.x,0))
		ring.save_png(dir.path_join("vergleich3.png"))
	if FileAccess.file_exists(dir.path_join("fahrt0_an.png")):
		var strip=Image.create_empty(CELL.x,CELL.y*3,false,Image.FORMAT_RGB8)
		for y in 3:
			var im=load_frame("fahrt%d_an"%y)
			if im:strip.blit_rect(im,Rect2i(Vector2i.ZERO,CELL),Vector2i(0,y*CELL.y))
		strip.save_png(dir.path_join("fahrt.png"))
	quit()

func load_frame(key:String)->Image:
	var path=dir.path_join(key+".png")
	if !FileAccess.file_exists(path):return null
	var im=Image.load_from_file(path)
	im.convert(Image.FORMAT_RGB8)
	im.resize(CELL.x,CELL.y,Image.INTERPOLATE_LANCZOS)
	return im
