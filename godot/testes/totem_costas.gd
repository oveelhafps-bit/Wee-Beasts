## Faz a versão de costas do seu totem: apaga olhos, boca e o zigue-zague, deixando a pedra lisa e o musgo.
extends SceneTree
func rosto(c: Color) -> bool:
	if c.a < 0.9: return false
	if c.r > 0.82 and c.g > 0.78: return true                 # olhos e zigue-zague creme
	return c.v < 0.42 and not (c.g > c.r * 1.25)                # traços escuros (não o musgo)
func _initialize() -> void:
	for nome in ["totem0", "totem0_rachado"]:
		var cam := ProjectSettings.globalize_path("res://arte/estruturas/%s.png" % nome)
		var im := Image.load_from_file(cam)
		im.convert(Image.FORMAT_RGBA8)
		var out := im.duplicate()
		for y in range(148, 213):
			if y > 184 and y < 193: continue
			# limites do bloco nesta linha (entre os contornos escuros)
			var x0 := -1; var x1 := -1
			for x in im.get_width():
				if im.get_pixel(x, y).a > 0.5:
					if x0 < 0: x0 = x
					x1 = x
			if x0 < 0: continue
			x0 += 6; x1 -= 6
			var ca := im.get_pixel(x0, y)
			var cb := im.get_pixel(x1, y)
			for x in range(x0, x1 + 1):
				var c := im.get_pixel(x, y)
				if c.g > c.r * 1.25 and c.g > c.b * 1.25: continue      # musgo fica
				out.set_pixel(x, y, ca.lerp(cb, float(x - x0) / maxf(1, x1 - x0)))
		out.save_png(cam.replace(".png", "_costas.png"))
		print("ok ", nome)
	quit()
