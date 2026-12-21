## Foto com feras dos dois lados: as suas de costas (embaixo), as do rival de frente (em cima).
extends SceneTree
var n := 0
var j
var pasta := ""
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	pasta = a[0]
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
func _process(_dt: float) -> bool:
	n += 1
	if n == 5:
		j.comeca(); j.contagem = 0.0; j.vai = 0.0
	if n == 8:
		var minhas := ["javabrasa", "coralina", "cascudo", "cogumago", "zunivolt", "nevasco"]
		var dele := ["fagulhas", "orvalha", "pedregao", "faiscol", "dentuco", "cogulinhos"]
		for i in 6:
			j.p.unid.append(j.p.cria_unid(minhas[i], 0, 3.0 + i * 2.4, 21.0 + (i % 2) * 2.0))
			j.p.unid.append(j.p.cria_unid(dele[i], 1, 3.0 + i * 2.4, 9.0 + (i % 2) * 2.0))
	if n == 9:
		for q in 40: j.p.passo(0.025)
	if n == 40:
		root.get_texture().get_image().save_png(pasta.path_join("lados.png"))
		return true
	return false
