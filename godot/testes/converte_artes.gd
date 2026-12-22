## converte_artes.gd -- <pasta feras 512> <pasta estr 512> <saida>
extends SceneTree
func alfa_caixa(im: Image) -> Rect2i:
	return im.get_used_rect()
func contorno(im: Image, g: int, cor: Color) -> Image:
	var w := im.get_width(); var h := im.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bb := im.get_used_rect().grow(g + 1).intersection(Rect2i(0, 0, w, h))
	for y in range(bb.position.y, bb.end.y):
		for x in range(bb.position.x, bb.end.x):
			var a := 0.0
			for dy in range(-g, g + 1):
				for dx in range(-g, g + 1):
					if dx * dx + dy * dy > g * g + 1: continue
					var xx := x + dx; var yy := y + dy
					if xx >= 0 and yy >= 0 and xx < w and yy < h: a = maxf(a, im.get_pixel(xx, yy).a)
			if a > 0: out.set_pixel(x, y, Color(cor, a))
	out.blend_rect(im, Rect2i(0, 0, w, h), Vector2i.ZERO)
	return out
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[2].path_join("feras"))
	DirAccess.make_dir_recursive_absolute(a[2].path_join("estruturas"))
	for f in DirAccess.get_files_at(a[0]):
		if not f.ends_with(".png"): continue
		var velho := ProjectSettings.globalize_path("res://arte/feras/" + f)
		var k := f.get_basename().replace("_pisca", "").replace("_costas", "")
		var bb := Image.load_from_file(ProjectSettings.globalize_path("res://arte/feras/%s.png" % k)).get_used_rect()
		var src := Image.load_from_file(a[0].path_join(f)); src.convert(Image.FORMAT_RGBA8)
		var ub := src.get_used_rect()
		var fig := src.get_region(ub)
		var s := minf(bb.size.y * 1.0 / ub.size.y, 236.0 / ub.size.x)
		fig.resize(int(ub.size.x * s), int(ub.size.y * s), Image.INTERPOLATE_LANCZOS)
		var out := Image.create(256, 256, false, Image.FORMAT_RGBA8)
		out.blend_rect(fig, Rect2i(Vector2i.ZERO, fig.get_size()), Vector2i(int(128 - fig.get_width() / 2.0), int(bb.end.y - fig.get_height())))
		contorno(out, 2, Color(0.07, 0.05, 0.08)).save_png(a[2].path_join("feras").path_join(f))
	for f in DirAccess.get_files_at(a[1]):
		if not f.ends_with(".png"): continue
		var src := Image.load_from_file(a[1].path_join(f)); src.convert(Image.FORMAT_RGBA8)
		src.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		contorno(src, 2, Color(0.07, 0.05, 0.08)).save_png(a[2].path_join("estruturas").path_join(f))
	print("ok")
	quit()
