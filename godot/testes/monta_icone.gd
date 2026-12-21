## Monta os ícones (arte/marca/icone_*.png e os do Android) a partir de uma arte quadrada pintada.
## uso: godot --headless --path . -s res://testes/monta_icone.gd -- <arte.png> <x> <y> <lado>   (recorte da arte)
extends SceneTree
const L := 1024
func dentro(x: float, y: float, m: float, r: float) -> float:
	# distância com sinal até um quadrado arredondado de margem m e raio r (negativa = dentro)
	var cx := clampf(x, m + r, L - m - r)
	var cy := clampf(y, m + r, L - m - r)
	return Vector2(x - cx, y - cy).length() - r
func _init():
	var a := OS.get_cmdline_user_args()
	var arte := Image.load_from_file(a[0]); arte.convert(Image.FORMAT_RGBA8)
	var rec := arte.get_region(Rect2i(int(a[1]), int(a[2]), int(a[3]), int(a[3])))
	var meio := rec.duplicate(); meio.resize(L, L, Image.INTERPOLATE_LANCZOS)
	var ic := Image.create(L, L, false, Image.FORMAT_RGBA8)
	var ouro1 := Color("#f6d77e"); var ouro2 := Color("#9a6424"); var escuro := Color("#0b1210")
	for y in L:
		for x in L:
			var d := dentro(x + 0.5, y + 0.5, 8.0, 190.0)
			if d > 1.0: continue
			var c: Color
			if d > -36.0:     # moldura dourada com luz em cima
				c = ouro1.lerp(ouro2, clampf(y / float(L) * 0.9 + (d + 36.0) / 36.0 * 0.25, 0.0, 1.0))
				if d > -3.0: c = escuro
			elif d > -44.0:
				c = escuro
			else:
				c = meio.get_pixel(x, y)
				var v := clampf((-d - 44.0) / 60.0, 0.0, 1.0)   # sombra interna junto à moldura
				c = c.darkened(0.35 * (1.0 - v))
			c.a = clampf(1.0 - d, 0.0, 1.0)
			ic.set_pixel(x, y, c)
	for t in [1024, 512, 192, 180, 144]:
		var im := ic.duplicate(); if t != L: im.resize(t, t, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://arte/marca/icone_%d.png" % t)
	# Android adaptativo: fundo = a arte inteira (o celular recorta), frente vazia
	var fundo := rec.duplicate(); fundo.resize(432, 432, Image.INTERPOLATE_LANCZOS); fundo.save_png("res://arte/marca/android_fundo.png")
	Image.create(432, 432, false, Image.FORMAT_RGBA8).save_png("res://arte/marca/android_frente.png")
	quit()
