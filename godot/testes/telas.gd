## Fotos das telas novas (menu, baralho, melhoria, partida, fim com baú) e uma partida inteira paga.
## Uso: Godot --path . -s res://testes/telas.gd -- pasta teste
extends SceneTree
const D := preload("res://regras/dados.gd")
var n := 0
var j
var saida := "user://"
var fez_bau := false
var t_fim := -1.0     # hora (j.tv) em que o painel de fim apareceu inteiro
func _initialize() -> void:
	saida = OS.get_cmdline_user_args()[0]
	if FileAccess.file_exists("user://perfil_teste.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://perfil_teste.json"))
	var t0 := Time.get_ticks_msec()
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
func foto(nome: String) -> void:
	root.get_texture().get_image().save_png(saida.path_join(nome + ".png"))
func _process(_dt: float) -> bool:
	n += 1
	if n == 2:
		print("sons prontos: ", j.som.sons.size())
		j.perfil.moedas = 300
		j.perfil.trofeus = 290
	if n == 15: foto("t_menu")
	if n == 16:
		j.abre_baralho()
		j.ficha_baralho("pedregao")          # tira do baralho
		j.ficha_baralho("cascudo")           # põe no lugar
		j.ficha_baralho("faiscol")           # trancada (Prata)
	if n == 25: foto("t_baralho")
	if n == 26:
		j.alterna_melhora()
		j.ficha_baralho("cascudo"); j.ficha_baralho("cascudo")
	if n == 35:
		foto("t_melhora")
		print("cascudo nivel ", j.perfil.nivel("cascudo"), " moedas ", j.perfil.moedas, " baralho ", j.perfil.baralho)
	if n == 36:
		j.vai_menu(); j.comeca(); j.contagem = 0.0
		j.p.demo = true
		var g := 0
		while j.p.fim == null and g < 12000:
			j.p.passo(D.PASSO); g += 1
		j.p.eventos.clear()
		j.p.fim = null
		# força a vitória para ver os prêmios e o baú
		j.p.encerra(0, "coracao")
		j.p.eventos.clear()
	# o fim tem um final no vale (1 a 1,6 s) e as linhas do painel entram uma a uma; espera tudo aparecer (pelo relógio,
	# porque os testes rodam sem limite de quadros)
	if n > 36 and t_fim < 0 and j.tela == "fim" and j.tv - j.fim_t0 > 3.0:
		t_fim = j.tv
		foto("t_fim")
		print("premio ", j.premio, " | trofeus ", j.perfil.trofeus, " liga_max ", j.perfil.liga_max, " moedas ", j.perfil.moedas)
		j.abre_bau_clique()
	if t_fim > 0 and not fez_bau and j.tv - t_fim > 2.2:
		fez_bau = true
		foto("t_bau")
		print("moedas depois do bau ", j.perfil.moedas, " | arquivo ", j.perfil.ARQUIVO, " | missoes ", j.perfil.missoes)
	return fez_bau or n >= 6000
