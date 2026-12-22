## Monta a arte principal do jogo: abertura em pé (carregamento no navegador, no Android e no PC) e a imagem de
## compartilhar (prévia do link no WhatsApp). Rodar com janela, sem --headless:
##   godot --path . -s res://testes/monta_abertura.gd -- <pasta de saída>
## O logotipo sem as feras (web/logo_limpo.png) vem de: monta_logo.gd -- web/logo_limpo.png limpo
## Sai: abertura.png e abertura.webp (1080 x 1920), abertura_app.png (720 x 1280) e compartilhar.jpg (1200 x 630).
extends SceneTree
const FUNDO := "res://arte/palcos/vale.png"
var vps: Array = []
var n := 0

func _initialize() -> void:
	vps = [_cena(Vector2i(1080, 1920), "em_pe"), _cena(Vector2i(1200, 630), "deitada")]

func _imagem(caminho: String) -> Texture2D:
	return ImageTexture.create_from_image(Image.load_from_file(ProjectSettings.globalize_path(caminho)))

func _poe(pai: Node, tx: Texture2D, r: Rect2, cor := Color.WHITE, vira := false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tx; t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_SCALE
	t.flip_h = vira; t.modulate = cor; t.position = r.position; t.size = r.size
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pai.add_child(t)
	return t

## Uma fera com a sombra dela: pé em (x, y), altura em pixels da imagem de 512.
func _fera(pai: Node, k: String, x: float, y: float, alt: float, vira := false, clara := 1.0, sombra := true) -> void:
	var disco := _imagem("res://arte/ui/disco.png")
	if sombra: _poe(pai, disco, Rect2(x - alt * 0.36, y - alt * 0.06, alt * 0.72, alt * 0.13), Color(0.02, 0.05, 0.05, 0.42))
	var im := Image.load_from_file(ProjectSettings.globalize_path("res://arte/feras/g/%s.png" % k))
	var pe := im.get_used_rect().end.y / 512.0
	im.generate_mipmaps()
	_poe(pai, ImageTexture.create_from_image(im), Rect2(x - alt / 2, y - alt * pe, alt, alt), Color(clara, clara, clara), vira)

## Degradê vertical: cor de cima até a de baixo.
func _degrade(pai: Node, r: Rect2, de: Color, ate: Color) -> void:
	var g := Gradient.new(); g.colors = PackedColorArray([de, ate]); g.offsets = PackedFloat32Array([0.0, 1.0])
	var tx := GradientTexture2D.new(); tx.gradient = g; tx.fill_from = Vector2(0, 0); tx.fill_to = Vector2(0, 1); tx.width = 8; tx.height = 256
	_poe(pai, tx, r)

func _cena(tam: Vector2i, qual: String) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = tam; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var fundo := _imagem(FUNDO)
	var fz := fundo.get_size()
	var L := float(tam.x); var A := float(tam.y)
	var esc := maxf(L / fz.x, A / fz.y) * (1.0 if qual == "em_pe" else 1.06)
	var fs := fz * esc
	_poe(vp, fundo, Rect2((L - fs.x) / 2, (A - fs.y) * (0.5 if qual == "em_pe" else 0.42), fs.x, fs.y))
	var logo := _imagem("res://web/logo_limpo.png")
	var lz := logo.get_size()
	if qual == "em_pe":
		_degrade(vp, Rect2(0, 0, L, 620), Color(0.02, 0.05, 0.08, 0.62), Color(0.02, 0.05, 0.08, 0.0))
		_fera(vp, "pedregao", 330, 1130, 860, false, 0.93)
		_fera(vp, "nevasco", 800, 1120, 640, true, 0.95)
		_fera(vp, "cascudo", 170, 1270, 430)
		_fera(vp, "cogumago", 930, 1290, 470)
		_fera(vp, "zunivolt", 880, 700, 350, true, 1.0, false)
		_fera(vp, "javabrasa", 330, 1420, 480)
		_fera(vp, "fagulhas", 760, 1420, 430)
		_fera(vp, "coralina", 545, 1480, 520)
		_degrade(vp, Rect2(0, 1380, L, 260), Color(0.055, 0.09, 0.08, 0.0), Color(0.055, 0.09, 0.08, 1.0))
		_poe(vp, null, Rect2(0, 1640, L, 280)).texture = _chapada(Color(0.055, 0.09, 0.08, 1.0))
		var w := 940.0
		_poe(vp, logo, Rect2((L - w) / 2, 130, w, w * lz.y / lz.x))
	else:
		_degrade(vp, Rect2(0, 0, L, 330), Color(0.02, 0.05, 0.08, 0.55), Color(0.02, 0.05, 0.08, 0.0))
		_fera(vp, "pedregao", 1010, 545, 420, true)
		_fera(vp, "nevasco", 180, 530, 330)
		_fera(vp, "cogumago", 350, 590, 270)
		_fera(vp, "zunivolt", 930, 235, 190, true, 1.0, false)
		_fera(vp, "javabrasa", 520, 604, 270)
		_fera(vp, "fagulhas", 840, 604, 250)
		_fera(vp, "coralina", 680, 616, 290)
		_degrade(vp, Rect2(0, 560, L, 70), Color(0.055, 0.09, 0.08, 0.0), Color(0.055, 0.09, 0.08, 0.75))
		var w := 640.0
		_poe(vp, logo, Rect2((L - w) / 2, 34, w, w * lz.y / lz.x))
	return vp

func _chapada(cor: Color) -> Texture2D:
	var im := Image.create(4, 4, false, Image.FORMAT_RGBA8); im.fill(cor)
	return ImageTexture.create_from_image(im)

func _process(_dt: float) -> bool:
	n += 1
	if n < 4: return false
	var pasta: String = OS.get_cmdline_user_args()[0]
	var em_pe: Image = vps[0].get_texture().get_image()
	em_pe.convert(Image.FORMAT_RGB8)
	em_pe.save_png(pasta.path_join("abertura.png"))
	em_pe.save_webp(pasta.path_join("abertura.webp"), true, 0.82)
	var app: Image = em_pe.duplicate()      # abertura do Android e do PC (arte/marca/abertura.png)
	app.resize(720, 1280, Image.INTERPOLATE_LANCZOS)
	app.save_png(pasta.path_join("abertura_app.png"))
	var deitada: Image = vps[1].get_texture().get_image()
	deitada.convert(Image.FORMAT_RGB8)
	deitada.save_jpg(pasta.path_join("compartilhar.jpg"), 0.88)
	print("LINHA|gravado em ", pasta)
	return true
