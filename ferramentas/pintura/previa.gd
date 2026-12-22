extends SceneTree
# uso: -- saida.png x y lado img1 img2 ...     (x y lado: o corte quadrado, em frações, igual ao instala.gd; "p" usa o padrão 0.08 0.03 0.84)
# Para cada pintura: como ela fica DENTRO da carta do jogo. À esquerda a carta do baralho (o jogo mostra só os 68 % do meio da largura
# e a placa do nome cobre o quinto de baixo); à direita, em cima, a carta da mão (90 % da largura) e, embaixo, a do baralho no tamanho
# pequeno do celular. 4 por linha, na ordem dos nomes.
const CEL := Vector2i(340, 316)
func carta(src: Image, frac: float, w: int, h: int) -> Image:
	var s := src.get_width()
	var lw := int(s * frac)
	var c := src.get_region(Rect2i((s - lw) / 2, 0, lw, s)); c.resize(w, h, Image.INTERPOLATE_LANCZOS)
	var ph := int(h * 0.2); var m := int(maxf(1.0, w * 0.035))
	c.fill_rect(Rect2i(m, h - ph - m, w - 2 * m, ph), Color("#121318"))
	c.fill_rect(Rect2i(m, h - ph - m, w - 2 * m, ph / 2), Color("#1d2430"))
	var ls := int(maxf(3.0, w * 0.075))
	c.fill_rect(Rect2i(w / 2 - ls, h - ph - m - ls, ls * 2, ls * 2), Color("#08090c"))
	return c
func _init():
	var a := OS.get_cmdline_user_args()
	var padrao: bool = a[1] == "p"
	var fx := 0.08 if padrao else float(a[1]); var fy := 0.03 if padrao else float(a[2]); var fl := 0.84 if padrao else float(a[3])
	var imgs := a.slice(2 if padrao else 4)
	var col := mini(4, imgs.size()); var lin := int(ceil(imgs.size() / float(col)))
	var out := Image.create(col * CEL.x, lin * CEL.y, false, Image.FORMAT_RGBA8); out.fill(Color("#2a2d34"))
	for i in imgs.size():
		var im := Image.load_from_file(imgs[i]); im.convert(Image.FORMAT_RGBA8)
		var s := im.get_width()
		var q := im.get_region(Rect2i(int(s * fx), int(s * fy), int(s * fl), int(s * fl))); q.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		var o := Vector2i((i % col) * CEL.x + 8, (i / col) * CEL.y + 8)
		var g := carta(q, 0.68, 204, 300); out.blit_rect(g, Rect2i(0, 0, 204, 300), o)
		var mao := carta(q, 0.9, 108, 120); out.blit_rect(mao, Rect2i(0, 0, 108, 120), o + Vector2i(214, 0))
		var p := carta(q, 0.68, 54, 80); out.blit_rect(p, Rect2i(0, 0, 54, 80), o + Vector2i(214, 132))
		var p2 := carta(q, 0.9, 54, 60); out.blit_rect(p2, Rect2i(0, 0, 54, 60), o + Vector2i(214 + 62, 132))
	out.save_png(a[0]); quit()
