## Mede a parte visível de cada imagem de fera e grava jogo/medidas.gd (rodar de novo quando as imagens das feras mudarem).
## Uso: Godot --headless --path . -s res://testes/medidas.gd -- teste
extends SceneTree
func _init() -> void:
	var l := ["## Parte visível de cada imagem de fera, medida por testes/medidas.gd: ler a imagem de volta da placa na hora parava o jogo.", "extends RefCounted", "const USADA := {"]
	for pasta in ["", "g/"]:
		for f in DirAccess.get_files_at("res://arte/feras/" + pasta):
			if not f.ends_with(".png") or f.contains("_costas") or f.contains("_pisca"): continue
			var u := Image.load_from_file(ProjectSettings.globalize_path("res://arte/feras/" + pasta + f)).get_used_rect()
			l.append("\t\"%s%s\": Rect2(%d, %d, %d, %d)," % [pasta, f.get_basename(), u.position.x, u.position.y, u.size.x, u.size.y])
	l.append("}")
	var h := FileAccess.open("res://jogo/medidas.gd", FileAccess.WRITE)
	h.store_string("\n".join(l) + "\n")
	h.close()
	print("medidas gravadas: ", l.size() - 4)
	quit()
