## Monta a arte das cartas (256 px) a partir dos retratos do Blender:
## fundo com brilho na cor do elemento, raios de luz, a fera grande com contorno, vinheta e sombra embaixo.
## Uso: Godot --headless --path . -s res://testes/cartas.gd -- <pasta_retratos> <elenco.json> <pasta_reserva>
extends SceneTree
const D := preload("res://regras/dados.gd")
const L := 256

func caixa_alfa(im: Image) -> Rect2i:
	var x0 := im.get_width(); var y0 := im.get_height(); var x1 := -1; var y1 := -1
	for y in im.get_height():
		for x in im.get_width():
			if im.get_pixel(x, y).a > 0.1:
				x0 = mini(x0, x); y0 = mini(y0, y); x1 = maxi(x1, x); y1 = maxi(y1, y)
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)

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

func fundo(el: String) -> Image:
	var cor: Color = D.COR[el]
	var im := Image.create(L, L, false, Image.FORMAT_RGBA8)
	var centro := Vector2(L * 0.5, L * 0.36)
	for y in L:
		for x in L:
			var p := Vector2(x, y)
			var d := (p - centro).length() / (L * 0.72)
			var c := cor.lightened(0.42).lerp(cor.darkened(0.5), clampf(d, 0, 1))
			# raios de luz saindo de trás da fera
			var ang := (p - centro).angle()
			var raio := 0.5 + 0.5 * sin(ang * 9.0)
			c = c.lerp(cor.lightened(0.8), raio * 0.24 * clampf(1.2 - d, 0, 1))
			# brilho central forte atrás da cabeça
			c = c.lerp(Color(1, 1, 0.92), clampf(0.45 - d, 0, 1) * 0.9)
			# vinheta e chão escurecido embaixo
			var vin := clampf((Vector2(x, y) / L - Vector2(0.5, 0.5)).length() * 1.5 - 0.35, 0, 1)
			c = c.darkened(vin * 0.35)
			im.set_pixel(x, y, Color(c, 1))
	return im

func carta(src: Image, el: String) -> Image:
	var out := fundo(el)
	var bb := caixa_alfa(src)
	var fig := src.get_region(bb)
	# retrato grande: ocupa a largura e sai pela borda de baixo
	var s := minf(200.0 / bb.size.x, 236.0 / bb.size.y)
	fig.resize(maxi(1, int(bb.size.x * s)), maxi(1, int(bb.size.y * s)), Image.INTERPOLATE_LANCZOS)
	var camada := Image.create(L, L, false, Image.FORMAT_RGBA8)
	# encostada embaixo: o retrato "sai" da borda de baixo
	camada.blend_rect(fig, Rect2i(Vector2i.ZERO, fig.get_size()), Vector2i((L - fig.get_width()) / 2, maxi(10, L - 4 - fig.get_height())))
	# sombra suave atrás
	var sombra := Image.create(L, L, false, Image.FORMAT_RGBA8)
	for y in L:
		for x in L:
			var a := camada.get_pixel(x, y).a
			if a > 0: sombra.set_pixel(mini(L - 1, x + 5), mini(L - 1, y + 4), Color(0, 0, 0, a * 0.35))
	out.blend_rect(sombra, Rect2i(0, 0, L, L), Vector2i.ZERO)
	out.blend_rect(contorno(camada, 3, Color(0.06, 0.04, 0.07)), Rect2i(0, 0, L, L), Vector2i.ZERO)
	# faixa escura embaixo, para o nome ler bem
	for y in range(L - 56, L):
		var k := float(y - (L - 56)) / 56.0
		for x in L:
			var c := out.get_pixel(x, y)
			out.set_pixel(x, y, c.darkened(k * k * 0.55))
	return out

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var elenco: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
	for k in elenco:
		if k.begins_with("_"): continue
		var arq: String = a[0].path_join(k + "_retrato.png")
		if not FileAccess.file_exists(arq): continue
		var src := Image.load_from_file(arq); src.convert(Image.FORMAT_RGBA8)
		var c := carta(src, elenco[k].el)
		if elenco[k].get("jogo", false): c.save_png(ProjectSettings.globalize_path("res://arte/cartas/%s.png" % k))
		else: c.save_png(a[2].path_join(k + "_carta.png"))
		print("ok ", k)
	quit()
