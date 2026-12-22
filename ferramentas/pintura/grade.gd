extends SceneTree
# uso: -- saida.png lado img1 img2 ...
func _init():
	var a := OS.get_cmdline_user_args()
	var lado := int(a[1]); var imgs := a.slice(2)
	var col := mini(4, imgs.size()); var lin := int(ceil(imgs.size() / float(col)))
	var out := Image.create(col * lado, lin * lado, false, Image.FORMAT_RGBA8)
	for i in imgs.size():
		var im := Image.load_from_file(imgs[i]); im.convert(Image.FORMAT_RGBA8)
		im.resize(lado, lado, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(im, Rect2i(0, 0, lado, lado), Vector2i((i % col) * lado, (i / col) * lado))
	out.save_png(a[0]); quit()
