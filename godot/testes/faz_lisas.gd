## Desenha arte/ui/lisas.png: quadradinhos brancos de cantos redondos, um para cada raio de 0 a 23, para caixa_lisa (principal.gd) pintar e
## esticar em 9 fatias. Ficam todos na mesma imagem para o Godot juntar barras e gomos de raios diferentes num desenho só.
## Uso: Godot --headless --path . -s res://testes/faz_lisas.gd ; depois --import.
extends SceneTree
func _initialize() -> void:
	var im := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	im.fill(Color(1, 1, 1, 0))      # branco transparente: na borda suave não entra escuro
	for raio in 24:
		var n := raio * 2 + 4       # 1 px vazio, o canto, 2 px de meio, o canto, 1 px vazio
		var o := Vector2i(raio % 5, raio / 5) * 51
		for y in n:
			for x in n:
				var d := Vector2(maxf(absf(x + 0.5 - n / 2.0) - 1.0, 0), maxf(absf(y + 0.5 - n / 2.0) - 1.0, 0)).length()
				im.set_pixel(o.x + x, o.y + y, Color(1, 1, 1, clampf(raio - d + 0.5, 0, 1)))
	print("LINHA|gravou lisas.png: ", error_string(im.save_png("res://arte/ui/lisas.png")))
	quit()
