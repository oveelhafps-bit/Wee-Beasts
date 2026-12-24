## Fotos do lobby (com rival liberado e trancado), das ligas e do Como jogar; confere as abas e o toque numa fera do seu time.
extends SceneTree
var n := 0
var j
var pasta := ""
var fila: Array = []      # [espera em segundos de j.tv, função]
var t0 := 0.0
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	pasta = a[0] if a.size() > 0 and a[0] != "teste" else "user://"
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
	fila = [
		# o perfil_teste.json é de todos: não confia nele (outro teste pode ter deixado cartas por apresentar)
		[0.0, func():
			j.perfil.novas = []; j.perfil.venceu = {"mossa": true}
			j.perfil.baralho = j.D.BARALHO_PADRAO.duplicate()
			j.rival_i = 0; j.rival_ver = 0
			j.perfil.trofeus = 340; j.perfil.moedas = 215],
		[2.2, func(): foto("l_lobby"); j.abre_missoes()],
		[0.5, func(): foto("l_missoes"); j.missoes_abertas = false; j.abre_bau_dia()],
		[0.75, func(): foto("l_bau1")],
		[0.55, func(): foto("l_bau2")],
		[0.5, func(): foto("l_bau")],
		[2.2, func(): pass],
		[0.0, func():
			var fera: Array = j.botoes.filter(func(b): return b.has("fera") and b.r.position.y > 600)
			fera[0].f.call()
			print("tocou numa fera: ", j.cutucada.k, " | feras que respondem: ", fera.size())],
		[0.3, func(): foto("l_toque")],
		[0.0, func(): j.ve_rival(2)],
		[0.5, func():
			print("rival mostrado 2, liberado? ", j.perfil.rival_liberado(2), " | rival da partida continua ", j.rival_i)
			foto("l_trancado")
			j.ve_rival(0)],
		[0.1, func():
			var nomes := []
			for b in j.botoes:
				if b.r.position.y > 1100: nomes.append(b.r.position.x)
			print("abas embaixo: ", nomes.size())
			j.vai_aba("ligas")],
		[1.9, func(): foto("l_ligas"); j.vai_aba("guia")],
		[0.5, func(): foto("l_guia"); j.vai_aba("menu")],
		[0.1, func(): print("voltou para: ", j.tela)],
	]
func foto(nome: String) -> void:
	root.get_texture().get_image().save_png(pasta.path_join(nome + ".png"))
func _process(_dt: float) -> bool:
	n += 1
	if n < 3 or fila.is_empty(): return fila.is_empty()
	if n == 3: t0 = j.tv
	if j.tv - t0 >= fila[0][0]:
		t0 = j.tv
		fila.pop_front()[1].call()
	return n >= 60000
