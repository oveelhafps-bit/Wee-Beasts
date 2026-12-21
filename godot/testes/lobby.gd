## Fotos do lobby (com rival liberado e trancado), das ligas e do Como jogar; confere as abas.
extends SceneTree
var n := 0
var j
var pasta := ""
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	pasta = a[0] if a.size() > 0 and a[0] != "teste" else "user://"
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
func foto(nome: String) -> void:
	root.get_texture().get_image().save_png(pasta.path_join(nome + ".png"))
func _process(_dt: float) -> bool:
	n += 1
	if n == 3:
		j.perfil.trofeus = 340; j.perfil.moedas = 215
	if n == 30: foto("l_lobby")
	if n == 32: j.ve_rival(2)
	if n == 36:
		print("rival mostrado 2, liberado? ", j.perfil.rival_liberado(2), " | rival da partida continua ", j.rival_i)
		foto("l_trancado")
		j.ve_rival(0)
	if n == 38:
		var nomes := []
		for b in j.botoes:
			if b.r.position.y > 1100: nomes.append(b.r.position.x)
		print("abas embaixo: ", nomes.size())
		j.vai_aba("ligas")
	if n == 42: foto("l_ligas"); j.vai_aba("guia")
	if n == 46: foto("l_guia"); j.vai_aba("menu")
	if n == 48:
		print("voltou para: ", j.tela)
		return true
	return false
