## Confere o progresso do jogador: o sorteio e a contagem das missões, o que a partida paga, o save antigo e o que falta apresentar; e, com
## toques de verdade, a fera do lobby, a subida de nível, a carta nova, o baú e a fenda entre as telas.
## Uso: Godot --path . -s res://testes/progresso.gd -- pasta teste
extends SceneTree
const D := preload("res://regras/dados.gd")
const Perfil := preload("res://jogo/perfil.gd")

## O resumo de uma partida, com só o que perfil.encerra() olha.
class Falsa:
	var rival = D.RIVAIS[0]
	var fim := {"vencedor": 0, "motivo": "coracao"}
	var stats := {"cartas": [30, 28], "dano_estr": [2600.0, 0.0], "uso": [{}, {}]}
	var baralhos := [D.BARALHO_PADRAO.duplicate(), D.RIVAIS[0].baralho.duplicate()]
	var pts := [2, 0]
	func pontos() -> Array: return pts

var j
var fila: Array = []      # [espera em segundos de j.tv, função]
var t0 := 0.0
var n := 0
var certos := 0
var errados := 0

func confere(nome: String, ok: bool, extra = "") -> void:
	if ok: certos += 1
	else: errados += 1
	print("%s: %s %s" % ["ok " if ok else "ERRO", nome, "" if ok else str(extra)])

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("teste"):
		print("rode com 'teste' depois de --, para não mexer no save de quem joga"); quit(); return
	missoes()
	saves()
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
	telas()

# ---------- contas ----------
func missoes() -> void:
	var p = Perfil.new()
	p.venceu = {"mossa": true, "fagul": true}
	var tres := true; var familias := true; var elementos := true; var repetiu := 0; var iguais := true
	var antes := []
	var saiu := {}
	for d in 400:
		var t := Time.get_datetime_dict_from_unix_time(1798000000 + d * 86400)
		var dia := "%d-%d-%d" % [t.year, t.month, t.day]
		var l: Array = p.sorteia_missoes(dia)
		if str(l) != str(p.sorteia_missoes(dia)): iguais = false
		if l.size() != 3 or l.any(func(m): return p.nome_missao(m) == "" or p.texto_missao(m) == "" or not p._missao_ok(m)): tres = false
		var fs := {}; var es := {}; var com_el := 0
		for m in l:
			for f in p.FAMILIAS.size():
				if p.FAMILIAS[f].has(m.k): fs[f] = true
			if m.el != null: es[m.el] = true; com_el += 1
			saiu[m.k] = true
			if antes.has(m.k): repetiu += 1
		if fs.size() != 3: familias = false
		if es.size() != com_el: elementos = false
		antes = l.map(func(m): return m.k)
	confere("três missões por dia, sempre com nome e texto", tres)
	confere("a mesma data dá as mesmas missões", iguais)
	confere("nunca duas da mesma família no dia", familias)
	confere("duas de elemento no dia pedem elementos diferentes", elementos)
	confere("nenhuma repete no dia seguinte", repetiu == 0, repetiu)
	confere("todos os tipos aparecem em 400 dias", saiu.size() == p.MISSOES.size(), saiu.keys())
	# contagem de cada tipo numa partida conhecida
	var f := Falsa.new()
	f.stats.uso[0] = {"fagulhas": 6, "javabrasa": 3, "coralina": 4, "geiser": 4, "cogumago": 3, "enraizar": 5, "zunivolt": 4, "pedregao": 2}
	var espera := {"vitoria": 1, "seguidas": 1, "intacto": 1, "totens": 2, "dano": 2600, "avalanche": 2600, "coracao": 1, "cartas": 30, "todas": 1, "caras": 2, "partidas": 1,
		"feiticos": 9, "voa": 4}
	for k in espera: confere("conta %s" % k, p.conta_missao({"k": k}, f) == espera[k], p.conta_missao({"k": k}, f))
	confere("conta cartas do elemento", p.conta_missao({"k": "el", "el": "fogo"}, f) == 9)
	confere("conta cartas fortes contra Água (as de Elétrico)", p.conta_missao({"k": "forte", "el": "agua"}, f) == 4)
	confere("time de Fogo vale com 2 cartas no baralho", p.conta_missao({"k": "time", "el": "fogo"}, f) == 1)
	confere("time de Pedra não vale com 1 carta no baralho", p.conta_missao({"k": "time", "el": "pedra"}, f) == 0)
	confere("duelo com Mossa vale contra Mossa", p.conta_missao({"k": "rival", "rv": "mossa"}, f) == 1)
	confere("duelo com Fagul não vale contra Mossa", p.conta_missao({"k": "rival", "rv": "fagul"}, f) == 0)
	f.fim = {"vencedor": 1, "motivo": "desistiu"}; f.pts = [0, 1]
	confere("desistir não conta partida nem vitória", p.conta_missao({"k": "partidas"}, f) == 0 and p.conta_missao({"k": "vitoria"}, f) == 0 and p.conta_missao({"k": "intacto"}, f) == 0)

func ganha(p) -> Dictionary: return p.encerra(Falsa.new())

func perde(p) -> Dictionary:
	var f := Falsa.new()
	f.fim = {"vencedor": 1, "motivo": "tempo"}; f.pts = [0, 1]; f.stats.dano_estr = [1000.0, 900.0]
	return p.encerra(f)

func saves() -> void:
	# save da versão antiga: sem o campo das cartas novas e com missões do tipo antigo, hoje
	var velho := {"rival": "fagul", "venceu": {"mossa": true}, "audio": 1, "v": 5, "d": 2, "e": 0, "seq": 1, "baralho": D.BARALHO_PADRAO, "moedas": 333, "niveis": {"fagulhas": 3.0},
		"missoes": {"dia": Perfil.hoje(), "lista": [{"k": "cartas", "el": null, "prog": 12.0, "ok": false}, {"k": "el", "el": "fogo", "prog": 8.0, "ok": true}, {"k": "vitoria", "el": null, "prog": 0.0, "ok": false}]},
		"trofeus": 310, "ligaMax": 1, "tutor": true}
	var p = Perfil.new()
	var a := FileAccess.open(p.ARQUIVO, FileAccess.WRITE)
	a.store_string(JSON.stringify(velho)); a.close()
	p.carrega()
	confere("save antigo: moedas, níveis, troféus e rival continuam", p.moedas == 333 and p.nivel("fagulhas") == 3 and p.trofeus == 310 and p.liga_max == 1 and p.rival == "fagul")
	confere("save antigo: nada para apresentar", p.novas.is_empty())
	confere("save antigo: as cartas de liga que ele já tinha ganham o nível de chegada", p.nivel("faiscol") == 2 and p.nivel("cogulinhos") == 2 and p.nivel("fornalha") == 1 and p.nivel("coralina") == 1)
	confere("save antigo: as missões de hoje continuam de onde estavam", p.missoes_do_dia().size() == 3 and int(p.missoes_do_dia()[0].prog) == 12)
	# missão estragada no arquivo: o dia é sorteado de novo em vez de quebrar a tela
	velho.missoes.lista[1] = {"k": "forte", "prog": 0, "ok": false}
	a = FileAccess.open(p.ARQUIVO, FileAccess.WRITE); a.store_string(JSON.stringify(velho)); a.close()
	p = Perfil.new(); p.carrega()
	confere("missão estragada no arquivo é trocada", p.missoes_do_dia().all(p._missao_ok))
	# o que a partida paga
	p.missoes = {"dia": p.hoje(), "lista": [{"k": "seguidas", "el": null, "prog": 0, "ok": false}, {"k": "avalanche", "el": null, "prog": 0, "ok": false}, {"k": "vitoria", "el": null, "prog": 1, "ok": false}]}
	p.trofeus = 680
	var antes: int = p.moedas
	var r := ganha(p)      # 710 troféus: Liga Ouro
	confere("vitória paga partida, liga, baú e missões cumpridas", p.moedas - antes == r.moedas + r.bau + r.cumpridas.size() * p.MISSAO_PREMIO and r.moedas == p.PAGA.vitoria + 2 * p.PAGA_TOTEM + r.liga_bonus, r)
	confere("a liga nova paga o prêmio dela", r.subiu == "Ouro" and r.liga_bonus == p.LIGAS[2][3])
	confere("avalanche e vitória cumpridas, sequência em 1", r.cumpridas.size() == 2 and int(p.missoes.lista[0].prog) == 1, p.missoes)
	confere("as cartas da liga esperam a apresentação", p.novas == r.novas and p.novas.size() > 0, p.novas)
	confere("e já chegam no nível da liga", p.novas.all(func(k): return p.nivel(k) == 3) and p.nivel("coralina") == 1, p.niveis)
	var outro = Perfil.new(); outro.carrega()
	confere("o que falta apresentar sobrevive a fechar o jogo", outro.novas == p.novas)
	perde(p)
	confere("perder recomeça a sequência", int(p.missoes.lista[0].prog) == 0)
	ganha(p); antes = p.moedas; r = ganha(p)
	confere("duas vitórias seguidas cumprem a sequência", p.missoes.lista[0].ok and r.cumpridas == ["No embalo"])
	r = ganha(p)
	confere("missão cumprida não paga de novo", r.cumpridas.is_empty())

# ---------- telas, com o dedo ----------
func toca(pos: Vector2, aperta: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0; ev.position = root.get_final_transform() * pos; ev.pressed = aperta
	Input.parse_input_event(ev)

func clica(pos: Vector2) -> void:
	for apertado in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = apertado; ev.position = pos; ev.global_position = pos
		root.push_input(ev, true)

func arrasta(pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = 0; ev.position = root.get_final_transform() * pos
	Input.parse_input_event(ev)

func tela() -> Vector2: return j.get_viewport_rect().size

## Toque inteiro (aperta e solta), com a espera antes dele.
func toque(espera: float, onde: Callable) -> void:
	fila.append([espera, func(): toca(onde.call(), true)])
	fila.append([0.05, func(): toca(onde.call(), false)])

func botao(f: Callable) -> Vector2:
	for b in j.botoes:
		if b.f == f: return b.r.get_center()
	return Vector2(-9, -9)

func aba(i: int) -> Vector2: return Vector2(tela().x * (i + 0.5) / 4.0, tela().y - 50)

## Centro da carta k na grade do baralho.
func carta(k: String) -> Vector2:
	var l: Array = j.botoes.filter(func(b): return b.r.size.y > 100 and b.r.position.y > 80)
	var i := D.todas().find(k)
	return l[i].r.get_center() if l.size() > i else Vector2(-9, -9)

func meio() -> Vector2: return tela() / 2

func telas() -> void:
	fila.append([0.0, func():
		j.som.audio = 0
		var p = j.perfil
		p.venceu = {"mossa": true}; p.baralho = D.BARALHO_PADRAO.duplicate(); p.niveis = {}; p.moedas = 650; p.trofeus = 100; p.liga_max = 0; p.novas = []; p.tutor = true
		j.revela = {}
		j.rival_i = 0; j.rival_ver = 0])
	var fera := func() -> Vector2: return j.botoes.filter(func(b): return b.has("fera") and b.r.position.y > tela().y * 0.5)[-1].r.get_center()
	toque(0.6, fera)
	fila.append([0.1, func(): confere("tocar numa fera do time faz ela pular", D.BARALHO_PADRAO.has(j.cutucada.k) and j.tv - j.cutucada.t < 0.5, j.cutucada)])
	fila.append([0.3, func(): toca(fera.call(), true)])
	fila.append([0.05, func(): arrasta(fera.call() - Vector2(150, 0))])
	fila.append([0.05, func(): toca(fera.call() - Vector2(170, 0), false)])
	fila.append([0.3, func(): confere("arrastar a partir de uma fera troca de rival", j.rival_ver == 1, j.rival_ver)])
	# subida de nível
	toque(0.2, aba.bind(0))
	fila.append([0.6, func(): confere("a aba Baralho abre", j.tela == "baralho")])
	toque(0.0, func(): return botao(j.alterna_melhora))
	var melhorar := func() -> Vector2:      # o botão "Melhorar ◆N" da ficha
		for b in j.botoes:
			if b.f.get_method() == &"compra_nivel": return b.r.get_center()
		return Vector2(-9, -9)
	toque(0.3, carta.bind("fagulhas"))
	fila.append([0.1, func(): confere("o primeiro toque só mostra o preço", j.modo_melhora and j.perfil.nivel("fagulhas") == 1 and j.festa_nv.is_empty(), j.info)])
	toque(0.1, carta.bind("fagulhas"))
	fila.append([0.1, func(): confere("o segundo toque na grade também não compra", j.perfil.nivel("fagulhas") == 1 and j.perfil.moedas == 650 and j.festa_nv.is_empty(), j.info)])
	# no PC, com o mouse: clicar na carta vendo os preços não gasta nada, e a ficha tem o botão Melhorar
	fila.append([0.1, func(): clica(carta.call("coralina"))])
	fila.append([0.1, func(): clica(carta.call("fagulhas"))])
	fila.append([0.15, func(): confere("com o mouse, clicar na grade não gasta moedas", not j.toque and j.foco_k == "fagulhas" and j.perfil.nivel("fagulhas") == 1 and j.perfil.nivel("coralina") == 1 and j.perfil.moedas == 650 and j.festa_nv.is_empty(), [j.perfil.moedas, j.foco_k])])
	fila.append([0.0, func(): confere("com o mouse, a ficha tem o botão Melhorar", melhorar.call().x > 0.0)])
	toque(0.1, carta.bind("fagulhas"))
	toque(0.15, melhorar)
	fila.append([0.1, func(): confere("o botão Melhorar da ficha sobe o nível e abre a festa", j.perfil.nivel("fagulhas") == 2 and j.perfil.moedas == 550 and not j.festa_nv.is_empty())])
	toque(0.0, meio)
	fila.append([0.05, func(): confere("um toque adianta até o estouro", not j.festa_nv.is_empty() and j.festa_nv.luz, j.festa_nv)])
	toque(0.05, meio)
	fila.append([0.35, func(): confere("outro toque fecha a festa, sem apertar nada por baixo", j.festa_nv.is_empty() and j.perfil.moedas == 550 and j.tela == "baralho" and j.modo_melhora)])
	toque(0.0, carta.bind("fagulhas")); toque(0.15, melhorar)
	fila.append([3.6, func(): confere("a festa grande do nível 3 fecha sozinha", j.perfil.nivel("fagulhas") == 3 and j.festa_nv.is_empty() and j.perfil.moedas == 50)])
	toque(0.0, carta.bind("coralina")); toque(0.15, melhorar)
	fila.append([0.1, func(): confere("sem moedas não sobe", j.perfil.nivel("coralina") == 1 and j.festa_nv.is_empty() and j.perfil.moedas == 50 and j.info.begins_with("Faltam 50") and j.info.contains("Vença"), j.info)])
	# cartas novas na volta ao lobby
	fila.append([0.1, func(): j.perfil.trofeus = 320; j.perfil.liga_max = 1; j.perfil.novas = ["faiscol", "cogulinhos"]])
	toque(0.1, func(): return botao(j.vai_menu))
	fila.append([0.9, func(): confere("o lobby apresenta a carta nova, ainda virada", j.tela == "menu" and j.revela.get("k", "") == "faiscol" and j.revela.v0 < 0.0, j.revela)])
	toque(0.0, meio)
	fila.append([0.1, func(): confere("um toque vira a carta", j.revela.v0 >= 0.0)])
	toque(0.6, meio)
	fila.append([0.6, func(): confere("outro passa para a próxima", j.revela.get("k", "") == "cogulinhos" and j.perfil.novas == ["cogulinhos"], j.revela)])
	fila.append([1.5, func(): confere("a carta também vira sozinha", j.revela.v0 >= 0.0)])
	toque(0.3, meio)
	fila.append([0.6, func():
		var salvo = JSON.parse_string(FileAccess.get_file_as_string(j.perfil.ARQUIVO))
		confere("no fim da fila o lobby volta e nada fica pendente no arquivo", j.revela.is_empty() and j.perfil.novas.is_empty() and salvo.novas.is_empty())])
	# partida, baú e volta
	toque(0.3, func(): return botao(j.batalha))
	fila.append([0.0, func(): confere("fechando a fenda, ainda é o lobby e ele não responde", j.tela == "menu" and j.fenda_fecha)])
	fila.append([1.2, func():
		confere("a fenda abre na partida", j.tela == "partida" and j.fenda_q == 0.0, [j.tela, j.fenda_q])
		j.contagem = 0.0; j.vai = 0.0
		j.p.encerra(0, "coracao")])
	fila.append([3.6, func():
		confere("painel do fim com o baú fechado", j.tela == "fim" and j.bau.fase == "fechado")
		toca(meio(), false)])
	toque(1.0, func(): return botao(j.abre_bau_clique))
	fila.append([0.05, func(): confere("tocar no baú faz ele chacoalhar", j.bau.fase == "treme")])
	toque(0.05, func(): return botao(j.abre_bau_clique))
	fila.append([0.05, func(): confere("tocar de novo abre na hora", j.bau.fase == "aberto" and j.bau_caiu() == 0)])
	fila.append([1.8, func(): confere("todas as moedas chegam na conta", j.bau_caiu() == j.BAU_MOEDAS)])
	toque(0.1, func(): return botao(j.sai_do_fim))
	fila.append([1.2, func(): confere("o botão Lobby volta pelo mesmo caminho", j.tela == "menu" and j.fenda_q == 0.0 and j.p == null)])

func _process(_dt: float) -> bool:
	n += 1
	if n < 3: return false
	if n == 3: t0 = j.tv
	if fila.is_empty():
		print("progresso: %d certos, %d errados" % [certos, errados])
		return true
	if j.tv - t0 >= fila[0][0]:
		t0 = j.tv
		fila.pop_front()[1].call()
	return n >= 200000
