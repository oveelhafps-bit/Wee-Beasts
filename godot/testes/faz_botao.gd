## faz_botao.gd -- <saida>: peça de botão 96×96 com degradê contínuo, luz de cima, beiço embaixo e contorno (9 pedaços)
extends SceneTree
func dist(p: Vector2, meio: Vector2, r: float) -> float:      # distância até a borda do retângulo redondo (negativa dentro)
	var q := p.abs() - meio + Vector2(r, r)
	return Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() + minf(maxf(q.x, q.y), 0.0) - r
func _initialize() -> void:
	var L := 96
	var im := Image.create(L, L, false, Image.FORMAT_RGBA8)
	for y in L:
		for x in L:
			var c := Vector2(x + 0.5 - L / 2.0, y + 0.5 - L / 2.0)
			var fora := dist(c, Vector2(47, 47), 20)              # contorno escuro
			var beico := dist(c, Vector2(44, 44), 17)             # beiço de baixo (a cor mais escura)
			var tampo := dist(c + Vector2(0, 4), Vector2(44, 40), 17)   # tampo, 8 px mais curto embaixo
			var cor := Color(0.05, 0.05, 0.08, clampf(0.5 - fora, 0, 1))
			var v := float(y) / L
			cor = cor.blend(Color(0.55, 0.55, 0.6, clampf(0.5 - beico, 0, 1)))
			var g := lerpf(1.0, 0.8, smoothstep(0.08, 0.86, v))
			cor = cor.blend(Color(g, g, g, clampf(0.5 - tampo, 0, 1)))
			var luz := clampf(0.5 - absf(tampo + 2.5) + 1.0, 0, 1) * clampf(1.0 - v * 2.2, 0, 1)      # filete claro na borda de cima
			cor = cor.blend(Color(1.0, 1.0, 1.0, 0.9 * luz * clampf(0.5 - tampo, 0, 1)))
			im.set_pixel(x, y, cor)
	im.save_png(OS.get_cmdline_user_args()[0])
	print("ok"); quit()
