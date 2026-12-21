## Converte as imagens do Blender (512) nas imagens do jogo: fera 256 com contorno e carta 192.
## Uso: ver ferramentas/LEIAME.md
extends SceneTree
const D := preload("res://regras/dados.gd")

func alfa_caixa(im: Image) -> Rect2i:
	var x0 := im.get_width(); var y0 := im.get_height(); var x1 := -1; var y1 := -1
	for y in im.get_height():
		for x in im.get_width():
			if im.get_pixel(x, y).a > 0.1:
				x0 = mini(x0, x); y0 = mini(y0, y); x1 = maxi(x1, x); y1 = maxi(y1, y)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)

## contorno escuro de 'g' pixels em volta da silhueta
func contorno(im: Image, g: int, cor: Color) -> Image:
	var w := im.get_width(); var h := im.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var a := 0.0
			for dy in range(-g, g + 1):
				for dx in range(-g, g + 1):
					if dx * dx + dy * dy > g * g: continue
					var xx := x + dx; var yy := y + dy
					if xx >= 0 and yy >= 0 and xx < w and yy < h: a = maxf(a, im.get_pixel(xx, yy).a)
			if a > 0: out.set_pixel(x, y, Color(cor, a))
	out.blend_rect(im, Rect2i(0, 0, w, h), Vector2i.ZERO)
	return out

## põe a figura dentro de 'caixa' (largura e altura máximas), apoiada no 'chao', centrada em 'cx'
func encaixa(src: Image, lado: int, alt_max: float, larg_max: float, chao: float, cx: float) -> Image:
	var bb := alfa_caixa(src)
	var fig := src.get_region(bb)
	var s := minf(alt_max / bb.size.y, larg_max / bb.size.x)
	fig.resize(maxi(1, int(bb.size.x * s)), maxi(1, int(bb.size.y * s)), Image.INTERPOLATE_LANCZOS)
	var out := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	out.blend_rect(fig, Rect2i(Vector2i.ZERO, fig.get_size()), Vector2i(int(cx - fig.get_width() / 2.0), int(chao - fig.get_height())))
	return out

func carta(src: Image, el: String) -> Image:
	var lado := 192
	var cor: Color = D.COR[el]
	var out := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	for y in lado:
		for x in lado:
			var d := Vector2(x - 96, y - 80).length() / 130.0
			out.set_pixel(x, y, cor.lightened(0.55).lerp(cor.darkened(0.15), clampf(d, 0, 1)))
	var fig := encaixa(src, 192, 168, 176, 188, 96)
	out.blend_rect(contorno(fig, 3, Color(0.07, 0.05, 0.08)), Rect2i(0, 0, lado, lado), Vector2i.ZERO)
	return out

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var pasta: String = a[0]
	var elenco: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
	var reserva: String = a[2]
	# enquadramento médio das imagens antigas, para as feras novas
	var ref := {}
	for k in elenco:
		if k.begins_with("_"): continue
		var velho := "res://arte/feras/%s.png" % k
		if FileAccess.file_exists(velho):
			ref[k] = alfa_caixa(Image.load_from_file(ProjectSettings.globalize_path(velho)))
	var media := Rect2i(48, 50, 160, 176)
	for k in elenco:
		if k.begins_with("_"): continue
		var info: Dictionary = elenco[k]
		var bb: Rect2i = ref.get(k, media)
		var no_jogo: bool = info.get("jogo", false)
		for suf in ["", "_pisca", "_costas"]:
			if not FileAccess.file_exists(pasta.path_join(k + suf + ".png")): continue
			var src := Image.load_from_file(pasta.path_join(k + suf + ".png"))
			src.convert(Image.FORMAT_RGBA8)
			var alt := float(bb.size.y) * 1.02
			var fera := encaixa(src, 256, alt, 236, bb.end.y, 128)
			fera = contorno(fera, 2, Color(0.07, 0.05, 0.08))
			if no_jogo:
				fera.save_png(ProjectSettings.globalize_path("res://arte/feras/%s%s.png" % [k, suf]))
			else:
				fera.save_png(reserva.path_join(k + suf + ".png"))
			if suf == "":
				var c := carta(src, info.el)
				if no_jogo: c.save_png(ProjectSettings.globalize_path("res://arte/cartas/%s.png" % k))
				else: c.save_png(reserva.path_join(k + "_carta.png"))
		print("ok ", k, " ", bb)
	quit()
