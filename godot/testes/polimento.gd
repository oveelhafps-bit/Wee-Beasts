## Confere a contagem 3-2-1, os balões de reação, as partículas com forma e o guia da tela de baralho; tira fotos.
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
		j.comeca()
	if n == 20:
		var t0: float = j.p.t
		j.p.ess[0] = 10.0; j.sel = 0
		j.solta(j.w2s(6, 24))
		print("na contagem: tempo da partida ", t0, " | cartas jogadas ", j.p.stats.cartas[0], " (esperado 0 e 0)")
		foto("p_contagem")
	if n == 22:
		j.contagem = 0.0001
	if n == 30:
		print("depois da contagem: contagem=", j.contagem, " vai=", snappedf(j.vai, 0.01), " t=", j.p.t, " tela=", j.tela, " pausa=", j.pausa, " acum=", j.acum)
		for i in 600:
			j.p.passo(0.0333333333333333); j.le_eventos()
		j.reage(1)
		j.balao(1, "Grrr!")
		j.faisca(5, 20, j.D.COR.fogo, 12, 2.0); j.faisca(9, 20, j.D.COR.agua, 12, 2.0); j.faisca(13, 20, j.D.COR.planta, 12, 2.0)
		j.faisca(7, 23, j.D.COR.eletrico, 10, 2.0); j.faisca(11, 23, j.D.COR.pedra, 10, 2.0)
		j.menu_reacao = true; j.vai = 0.0
	if n == 36:
		var formas := {}
		for q in j.parts: formas[q.f] = true
		print("formas de partícula: ", formas.keys())
		foto("p_reacao")
	if n == 40:
		j.menu_reacao = false; j.vai_menu(); j.abre_baralho()
	if n == 44:
		j.mouse = j.botoes[2].r.get_center()
	if n == 48:
		print("guia mostrando: ", j.foco_k)
		foto("p_guia")
		return true
	return false
