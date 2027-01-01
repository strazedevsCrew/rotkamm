extends SceneTree
# Contact sheets, left to right: stock, first iteration, second iteration.
const ROWS=["garage","front","heck","abend","verkehr","cockpit","galerie","see","ring","eklasse","eregen","delle"]
const W=720
const H=405

func _initialize():
	var args=OS.get_cmdline_user_args()
	var dir=args[0]
	var base=ProjectSettings.globalize_path("res://../captures")
	var page:Image
	for i in ROWS.size():
		if i%3==0:page=Image.create_empty(W*3,H*3,false,Image.FORMAT_RGB8)
		var view=ROWS[i]
		var compare=Image.create_empty(W*3,H,false,Image.FORMAT_RGB8)
		var crop=Image.create_empty(W*3,H,false,Image.FORMAT_RGB8)
		var pos={"garage":Vector2i(848,523),"front":Vector2i(548,515),"heck":Vector2i(1060,524),"abend":Vector2i(984,779),"delle":Vector2i(329,655)}.get(view,Vector2i(960,554))
		var prev=base.path_join("vergleich" if i<9 else "runde2/alt")
		var current=dir.path_join(view)
		var paths=[current+"_aus",prev.path_join(view+"_an"),current+"_an"]
		if !FileAccess.file_exists(paths[0]+".png"):paths[0]=prev.path_join(view+"_aus")
		if FileAccess.file_exists(paths[2]+".png"):
			for x in 3:
				var im=Image.load_from_file(paths[x]+".png")
				im.convert(Image.FORMAT_RGB8)
				if view=="abend":
					for area in [Rect2i(1050,1090,250,134),Rect2i(1650,1290,260,116),Rect2i(1840,840,180,76)]:
						var total=.0
						for y in range(area.position.y,area.end.y):
							for px in range(area.position.x,area.end.x):
								total+=im.get_pixel(px,y).get_luminance()
						print(paths[x].get_file()," ",area.position," luma ",snappedf(total*255./area.get_area(),.01))
				crop.blit_rect(im,Rect2i(pos,Vector2i(W,H)),Vector2i(x*W,0))
				im.resize(W,H,Image.INTERPOLATE_LANCZOS)
				compare.blit_rect(im,Rect2i(0,0,W,H),Vector2i(x*W,0))
			compare.save_png(current+"_vergleich.png")
			crop.save_png(current+"_detail.png")
			page.blit_rect(compare,Rect2i(0,0,W*3,H),Vector2i(0,(i%3)*H))
		if i%3==2:page.save_png(dir.path_join("vergleich%d.png"%(i/3+1)))
	quit()
