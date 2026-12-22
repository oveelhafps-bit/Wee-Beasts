extends SceneTree
# uso: -- origem.png destino.png [x y lado]
# Corta um quadrado da pintura (frações do lado da imagem; padrão 0.08 0.03 0.84: tira as assinaturas falsas dos cantos) e reduz para 512.
func _init():
	var a := OS.get_cmdline_user_args()
	var im := Image.load_from_file(a[0]); im.convert(Image.FORMAT_RGBA8)
	var s := im.get_width()
	var fx := float(a[2]) if a.size() > 4 else 0.08
	var fy := float(a[3]) if a.size() > 4 else 0.03
	var fl := float(a[4]) if a.size() > 4 else 0.84
	fl = clampf(fl, 0.3, 1.0); fx = clampf(fx, 0.0, 1.0 - fl); fy = clampf(fy, 0.0, 1.0 - fl)
	var c := im.get_region(Rect2i(int(s * fx), int(s * fy), int(s * fl), int(s * fl))); c.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	c.convert(Image.FORMAT_RGB8)
	c.save_png(a[1]); quit()
