## Fotos das telas (menu, baralho, subida de nível, melhoria, partida, fim com baú, cartas novas e a volta ao lobby) e uma partida
## inteira paga. Uso: Godot --path . -s res://testes/telas.gd -- pasta teste
extends SceneTree
const D := preload("res://regras/dados.gd")
var n := 0
var j
var saida := "user://"
var fila: Array = []      # [espera em segundos de j.tv, função]: pelo relógio, porque os testes rodam sem limite de quadros
var t0 := 0.0
func _initialize() -> void:
	saida = OS.get_cmdline_user_args()[0]
	if FileAccess.file_exists("user://perfil_teste.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://perfil_teste.json"))
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
	fila = [
		[0.0, func():
			print("sons prontos: ", j.som.sons.size())
			j.perfil.moedas = 700
			j.perfil.trofeus = 290],
		[0.4, func(): foto("t_menu")],
		[0.0, func():
			j.abre_baralho()
			j.ficha_baralho("pedregao")          # tira do baralho
			j.ficha_baralho("cascudo")           # põe no lugar
			j.ficha_baralho("faiscol")],         # trancada (Prata)
		[0.6, func(): foto("t_baralho")],
		[0.0, func():
			j.alterna_melhora()
			j.ficha_baralho("cascudo"); j.ficha_baralho("cascudo")],
		[1.5, func(): foto("t_subida")],         # a festa do nível 3
		[0.0, func(): j.pula_festa_nv(0.0)],
		[0.5, func():
			foto("t_melhora")
			print("cascudo nivel ", j.perfil.nivel("cascudo"), " moedas ", j.perfil.moedas, " baralho ", j.perfil.baralho, " | festa fechou: ", j.festa_nv.is_empty())],
		[0.0, func(): j.vai_menu(); j.comeca(); j.contagem = 0.0; joga()],
		# o fim tem um final no vale (1 a 1,6 s) e as linhas do painel entram uma a uma; esta partida sobe de liga, e a foto pega o
		# escudo da liga nova no meio do painel
		[4.8, func():
			foto("t_fim")
			print("premio ", j.premio, " | trofeus ", j.perfil.trofeus, " liga_max ", j.perfil.liga_max, " moedas ", j.perfil.moedas)],
		# depois da subida de liga vêm as outras linhas e, por último, o baú: só então dá para abrir (pelo botão dele, como quem joga)
		[3.0, func():
			var achou := false
			for b in j.botoes:
				if b.f == j.abre_bau_clique: achou = true
			print("baú na tela: ", achou)
			j.abre_bau_clique()],
		[1.4, func(): foto("t_bau")],
		[1.2, func():
			print("moedas depois do bau ", j.perfil.moedas, " | arquivo ", j.perfil.ARQUIVO, " | missoes ", j.perfil.missoes)
			j.vai_menu()],
		# a Liga Prata liberou cartas: o lobby apresenta uma por uma antes de contar os troféus e as moedas
		[2.8, func():
			foto("t_carta_nova")
			print("por apresentar ", j.perfil.novas)
			j.toca_revela()],
		[1.0, func(): j.toca_revela()],          # vira a segunda na hora
		[0.9, func(): j.toca_revela()],
		[2.6, func():
			foto("t_volta")
			print("por apresentar ", j.perfil.novas, " | tela ", j.tela, " | rival no palco ", j.rival_ver)],
	]
func foto(nome: String) -> void:
	root.get_texture().get_image().save_png(saida.path_join(nome + ".png"))
func joga() -> void:
	j.p.demo = true
	var g := 0
	while j.p.fim == null and g < 12000:
		j.p.passo(D.PASSO); g += 1
	j.p.eventos.clear()
	j.p.fim = null
	# força a vitória para ver os prêmios e o baú
	j.p.encerra(0, "coracao")
	j.p.eventos.clear()
func _process(_dt: float) -> bool:
	n += 1
	if n < 3 or fila.is_empty(): return fila.is_empty()
	if n == 3: t0 = j.tv
	if j.tv - t0 >= fila[0][0]:
		t0 = j.tv
		fila.pop_front()[1].call()
	return n >= 60000
