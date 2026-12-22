## Monta o logotipo (arte/marca/logo.png) com as feras atuais atrás do nome.
## Com "limpo" no fim dos argumentos sai só o nome e a faixa, sem as feras (usado na abertura: web/logo_limpo.png).
## Rodar com janela (sem --headless):  godot --path . -s res://testes/monta_logo.gd -- <saida.png> [pasta das feras em png; vazio = arte/feras/g]
extends SceneTree
const W := 1600
const H := 820
var n := 0
var vp: SubViewport
func fonte_titulo() -> Font:
	var f: FontFile = load("res://fontes/GrenzeGotisch.ttf")
	var g := FontVariation.new()
	g.base_font = f
	g.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 900}
	g.variation_embolden = 0.0      # engrossar por software abria fendas onde os traços da letra se cruzam (W e B)
	return g
func pasta_feras() -> String:
	var a := OS.get_cmdline_user_args()
	return a[1] if a.size() > 1 and a[1] != "limpo" else ProjectSettings.globalize_path("res://arte/feras/g")
func fera(pai: Node, k: String, centro: Vector2, alt: float, espelha := false) -> void:
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(Image.load_from_file(pasta_feras().path_join(k + ".png")))
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.flip_h = espelha
	tr.size = Vector2(alt, alt)
	tr.position = centro - tr.size / 2
	pai.add_child(tr)
func _initialize() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var f := fonte_titulo()
	var txt := "Wee Beasts"
	var tam := 330
	var larg := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var base := Vector2((W - larg) / 2, 590)
	var asc := f.get_ascent(tam)
	if not "limpo" in OS.get_cmdline_user_args():      # atrás: as feras
		fera(vp, "javabrasa", Vector2(250, 290), 540)
		fera(vp, "cogumago", Vector2(600, 250), 540)
		fera(vp, "fagulhas", Vector2(835, 285), 380)
		fera(vp, "zunivolt", Vector2(1060, 215), 440)
		fera(vp, "coralina", Vector2(1355, 285), 500, true)
	# o nome: sombra, contorno, laranja embaixo e amarelo em cima
	var nome := Control.new(); nome.size = Vector2(W, H); vp.add_child(nome)
	nome.draw.connect(func():
		nome.draw_string_outline(f, base + Vector2(0, 16), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 44, Color("#0b1210"))
		nome.draw_string(f, base + Vector2(0, 16), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color("#7a3d12"))
		nome.draw_string_outline(f, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 40, Color("#0b1210"))
		nome.draw_string_outline(f, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 10, Color("#ff9d2e"))
		nome.draw_string(f, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color("#ff9d2e")))
	var passos := 64
	for q in passos:   # degradê: faixas recortadas do laranja (embaixo) ao creme (no topo)
		var corte := Control.new(); corte.clip_contents = true
		var frac := 0.15 + q * 0.75 / passos
		corte.size = Vector2(W, base.y - asc * frac); vp.add_child(corte)
		var cor := Color("#ff9d2e").lerp(Color("#fff3c4"), (q + 1) / float(passos))
		corte.draw.connect(func():
			corte.draw_string_outline(f, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 10, cor)
			corte.draw_string(f, base, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor))
	# faixa de baixo
	var fx := Control.new(); fx.size = Vector2(W, H); vp.add_child(fx)
	var fs: Font = load("res://fontes/AlegreyaSans-ExtraBold.ttf")
	fx.draw.connect(func():
		var r := Rect2(420, 668, 760, 86)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#6a3fd0"); sb.set_corner_radius_all(18)
		sb.border_color = Color("#0b1210"); sb.set_border_width_all(7)
		fx.draw_style_box(sb, r)
		fx.draw_rect(Rect2(r.position + Vector2(10, 9), Vector2(r.size.x - 20, r.size.y * 0.36)), Color(1, 1, 1, 0.12))
		var s := "ARENA DE FERAS E CARTAS"
		var sw := fs.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		fx.draw_string(fs, Vector2(r.get_center().x - sw / 2, r.get_center().y + 16), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color("#f1e9ff")))
func _process(_dt: float) -> bool:
	n += 1
	if n == 6:
		var im := vp.get_texture().get_image()
		if "limpo" in OS.get_cmdline_user_args(): im = im.get_region(im.get_used_rect())
		im.save_png(OS.get_cmdline_user_args()[0])
		return true
	return false
