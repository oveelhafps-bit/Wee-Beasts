extends SceneTree
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[1])
	for f in DirAccess.get_files_at(a[0]):
		if not f.ends_with(".png"): continue
		var im := Image.load_from_file(a[0].path_join(f)); im.convert(Image.FORMAT_RGBA8)
		# contorno rápido: a silhueta escura desenhada em volta, em 16 direções
		var w := im.get_width()
		var sil := im.duplicate() as Image
		for y in w:
			for x in w:
				var c := im.get_pixel(x, y)
				if c.a > 0: sil.set_pixel(x, y, Color(0.07, 0.05, 0.08, c.a))
		var out := Image.create(w, w, false, Image.FORMAT_RGBA8)
		for k in 16:
			var d := Vector2.from_angle(k * TAU / 16) * 4.5
			out.blend_rect(sil, Rect2i(0, 0, w, w), Vector2i(d.round()))
		out.blend_rect(im, Rect2i(0, 0, w, w), Vector2i.ZERO)
		out.save_png(a[1].path_join(f))
	print("ok"); quit()
