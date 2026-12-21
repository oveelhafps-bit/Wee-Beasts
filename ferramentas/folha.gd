extends SceneTree
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var pasta: String = a[0]
	var fs := Array(DirAccess.get_files_at(pasta)).filter(func(f): return f.ends_with(".png"))
	fs.sort()
	var c := 9
	var r := (fs.size() + c - 1) / c
	var im := Image.create(c * 180, r * 180, false, Image.FORMAT_RGBA8)
	im.fill(Color(0.16, 0.19, 0.18))
	for i in fs.size():
		var t := Image.load_from_file(pasta.path_join(fs[i]))
		t.resize(180, 180)
		im.blend_rect(t, Rect2i(0, 0, 180, 180), Vector2i((i % c) * 180, (i / c) * 180))
		print(i, " ", fs[i])
	im.save_png(a[1])
	quit()
