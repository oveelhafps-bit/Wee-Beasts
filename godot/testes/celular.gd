## Confere o que o aplicativo tem de próprio no celular, com toques de verdade: o recorte da câmera (nada que se toca fica embaixo dele e
## tudo continua respondendo), a vibração (quando toca, o descanso entre uma e outra, desligar e guardar no save), o botão voltar, os
## ajustes, os botões da ficha de carta e o Desfazer do baralho. Uso: Godot --path . -s res://testes/celular.gd -- pasta teste
extends SceneTree
const D := preload("res://regras/dados.gd")
const Perfil := preload("res://jogo/perfil.gd")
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

func q(espera: float, f: Callable) -> void: fila.append([espera, f])

func toca(pos: Vector2, aperta: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0; ev.position = root.get_final_transform() * pos; ev.pressed = aperta
	Input.parse_input_event(ev)

## Toque inteiro no lugar que a função diz na hora.
func toque(espera: float, onde: Callable) -> void:
	var em := [Vector2.ZERO]
	q(espera, func(): em[0] = onde.call(); toca(em[0], true))
	q(0.05, func(): toca(em[0], false))

func botao(f: Callable) -> Vector2:
	for i in range(j.botoes.size() - 1, -1, -1):      # o de cima é o que responde
		if j.botoes[i].f == f: return j.botoes[i].r.get_center()
	return Vector2(-9, -9)

func tela() -> Vector2: return j.get_viewport_rect().size
func aba(i: int) -> Vector2: return Vector2(tela().x * (i + 0.5) / 4.0, tela().y - j.ABAS + 40)

## Todos os botões desta tela têm o meio fora do recorte (os que cobrem a tela inteira não contam).
func fora_do_recorte(nome: String) -> void:
	var ruins: Array = j.botoes.filter(func(b): return b.r.size.y < tela().y * 0.9 and (b.r.get_center().y < j.rec_c or b.r.get_center().y > tela().y - j.rec_b))
	confere("recorte: %s, com %d botões" % [nome, j.botoes.size()], j.botoes.size() > 0 and ruins.is_empty(), ruins)

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("teste"):
		print("rode com 'teste' depois de --, para não mexer no save de quem joga"); quit(); return
	var velho := {"rival": "mossa", "venceu": {}, "audio": 1, "v": 3, "d": 1, "e": 0, "seq": 0, "baralho": D.BARALHO_PADRAO, "moedas": 120, "niveis": {}, "trofeus": 40, "ligaMax": 0, "tutor": true, "novas": []}
	var p = Perfil.new()
	var a := FileAccess.open(p.ARQUIVO, FileAccess.WRITE)
	a.store_string(JSON.stringify(velho)); a.close()
	p.carrega()
	confere("save de antes da vibração: ela começa ligada e o resto continua", p.vibrar and p.moedas == 120 and p.trofeus == 40 and p.audio == 1)
	confere("número com ponto de milhar", Perfil.milhar(0) == "0" and Perfil.milhar(999) == "999" and Perfil.milhar(1500) == "1.500" and Perfil.milhar(1234567) == "1.234.567")
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
	q(0.0, func():
		confere("sem recorte no PC", j.rec_c == 0.0 and j.rec_b == 0.0 and j.TOPO == 64.0 and j.MAO == 236.0)
		j.som.audio = 0
		j._e_celular = 1; j._pode_vibrar = 1
		j.perfil.venceu = {"mossa": true}; j.perfil.trofeus = 100; j.perfil.moedas = 260
		j.recuo_px = Vector2(80, 40) * j.escala_px; j.mede_recorte()
		confere("recorte de 80 em cima e 40 embaixo", is_equal_approx(j.rec_c, 80.0) and is_equal_approx(j.rec_b, 40.0) and j.TOPO == 144.0 and j.ABAS == 144.0))
	recorte()
	fichas()
	partida()
	voltar()

func recorte() -> void:
	q(0.5, func(): fora_do_recorte("lobby"))
	toque(0.0, func(): return botao(j.abre_ajustes))
	q(0.4, func():
		confere("a engrenagem abre os ajustes", j.ajustes)
		fora_do_recorte("ajustes"))
	toque(0.0, func(): return Vector2(tela().x / 2, j.rec_c + 30))
	q(0.1, func(): confere("tocar fora fecha os ajustes", not j.ajustes and j.tela == "menu"))
	for i: int in [2, 3, 0]:
		toque(0.2, aba.bind(i))
		q(0.6, func(): fora_do_recorte({2: "ligas", 3: "como jogar", 0: "baralho"}[i]))

## Já na tela de baralho: a ficha com os botões, a compra e o Desfazer.
func fichas() -> void:
	var carta := func(k: String) -> Vector2:
		for b in j.botoes:
			if b.f.get_method() == "ficha_baralho" and b.f.get_bound_arguments()[0] == k: return b.r.get_center()      # == não olha o que foi amarrado
		return Vector2(-9, -9)
	toque(0.2, carta.bind("coralina"))
	q(0.1, func(): confere("um toque na carta só mostra a ficha", j.foco_k == "coralina" and j.perfil.baralho.has("coralina"), [j.foco_k, j.info]))
	toque(0.0, func(): return botao(j.poe_ou_tira.bind("coralina")))
	q(0.1, func(): confere("o botão da ficha tira do baralho", not j.perfil.baralho.has("coralina") and j.perfil.baralho.size() == 7))
	toque(0.0, func(): return botao(j.poe_ou_tira.bind("coralina")))
	q(0.1, func(): confere("e põe de volta", j.perfil.baralho.has("coralina") and j.perfil.baralho.size() == 8))
	toque(0.0, func(): return botao(j.compra_nivel.bind("coralina")))
	q(0.1, func(): confere("o botão de melhorar cobra e abre a festa", j.perfil.nivel("coralina") == 2 and j.perfil.moedas == 160 and not j.festa_nv.is_empty()))
	q(2.6, func(): j.perfil.baralho = ["fagulhas", "coralina", "orvalha", "geiser", "seiva", "cascudo", "bolhuda", "trovoada"])
	toque(0.1, func(): return botao(j.baralho_padrao))
	q(0.1, func(): confere("Padrão troca o baralho e oferece desfazer", j.perfil.baralho == D.BARALHO_PADRAO and j.baralho_antes.size() == 8))
	toque(0.1, func(): return botao(j.baralho_sorteado))
	toque(0.1, func(): return botao(j.desfaz_baralho))
	q(0.1, func(): confere("Desfazer traz de volta o baralho montado, mesmo depois de sortear", j.perfil.baralho[2] == "orvalha" and j.baralho_antes.is_empty(), j.perfil.baralho))
	toque(0.0, func(): return botao(j.vai_menu))
	q(0.4, func(): confere("Pronto volta ao lobby", j.tela == "menu"))

func partida() -> void:
	toque(0.0, func(): return botao(j.batalha))
	q(1.2, func():
		confere("Batalhar abre a partida", j.tela == "partida")
		j.contagem = 0.0; j.vai = 0.0; j.p.ias[1].t = 1e9
		j.p.maos[0] = {"mao": ["coralina", "cogumago", "pedregao", "fagulhas"], "prox": "geiser", "fila": ["javabrasa", "enraizar", "zunivolt"]}
		j.p.ess[0] = 10.0; j.vibrou = {})
	q(0.2, func(): fora_do_recorte("partida"))
	toque(0.0, func(): return j.mao_r[0].get_center())
	toque(0.1, func(): return j.w2s(6, 25))
	q(0.1, func(): confere("jogar uma carta vibra de leve", j.p.stats.cartas[0] == 1 and j.vibrou == {"carta": 1}, j.vibrou))
	q(1.2, func():
		j.vibrou = {}
		for i in 4: machuca())
	q(0.3, func(): confere("o seu Coração apanhando vibra", j.vibrou.get("coracao", 0) == 1, j.vibrou))
	q(0.0, func(): j.vibrou = {}; j.vibra_cd = 0.0; for i in 6: j.vibra("golpe"))
	q(0.0, func(): confere("seis golpes juntos dão uma vibração só", j.vibrou == {"golpe": 1}, j.vibrou))
	q(0.0, func(): j.vibra("queda"); confere("uma queda passa na frente do descanso", j.vibrou.get("queda", 0) == 1, j.vibrou))
	toque(0.2, func(): return botao(j.alterna_pausa))
	q(0.3, func(): confere("pausa pelo botão do alto", j.pausa); fora_do_recorte("pausa"))
	toque(0.0, func(): return botao(j.troca_vibrar))
	q(0.1, func():
		var salvo = JSON.parse_string(FileAccess.get_file_as_string(j.perfil.ARQUIVO))
		confere("desligar a vibração na pausa fica no save", not j.perfil.vibrar and salvo.vibrar == false)
		j.vibrou = {}; j.vibra_cd = 0.0; j.vibra("queda")
		confere("desligada, não vibra mais", j.vibrou.is_empty())
		var outro = Perfil.new(); outro.carrega()
		confere("e continua desligada ao abrir o jogo de novo", not outro.vibrar)
		j.troca_vibrar(); j.vibrou = {})
	toque(0.1, func(): return botao(j.continua))
	q(0.2, func(): j.vibra_cd = 0.0; j.p.encerra(0, "coracao"))
	q(3.6, func():
		confere("vencer vibra", j.tela == "fim" and j.vibrou.get("vitoria", 0) == 1 and j.vibrou.get("vitoria_fim", 0) == 1, j.vibrou)
		fora_do_recorte("painel do fim"))
	toque(0.5, func(): return botao(j.abre_bau_clique))
	q(0.1, func(): confere("o baú responde ao dedo no painel aumentado", j.bau.fase == "treme", j.bau))

## Um golpe de verdade no seu Coração: o evento que a partida manda.
func machuca() -> void:
	var c: Dictionary = j.p.estr.filter(func(s): return s.lado == 0 and s.tipo == "coracao")[0]
	c.hp -= 10.0
	j.p.eventos.append({"tipo": "dano", "alvo": c, "valor": 10.0, "el": "fogo", "forte": false, "lado_atk": 1, "ox": c.x, "oy": c.y - 1.0})
	j.le_eventos()

func volta_do_aparelho() -> void: j.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)

func voltar() -> void:
	q(2.0, volta_do_aparelho)
	q(1.2, func(): confere("voltar no painel do fim leva ao lobby", j.tela == "menu" and j.p == null, j.tela))
	q(0.0, func(): j.perfil.novas = []; j.revela = {}; j.vai_aba("ligas"))
	q(0.2, volta_do_aparelho)
	q(0.1, func(): confere("voltar nas Ligas leva ao lobby", j.tela == "menu"); j.abre_ajustes())
	q(0.1, volta_do_aparelho)
	q(0.1, func(): confere("voltar fecha os ajustes e não a tela", not j.ajustes and j.tela == "menu" and j.sair_t < 0.0))
	q(0.0, volta_do_aparelho)
	q(0.2, func(): confere("no lobby, o primeiro voltar só avisa", j.tela == "menu" and j.tv - j.sair_t < 1.0))
	q(2.2, func(): confere("e o aviso vence em 2 segundos", j.tv - j.sair_t > 2.0))
	q(0.0, func(): j.recuo_px = Vector2.ZERO; j.mede_recorte(); confere("sem recorte tudo volta ao lugar", j.TOPO == 64.0 and j.ABAS == 104.0 and j.BARRA == 88.0))

func _process(_dt: float) -> bool:
	n += 1
	if n < 3: return false
	if n == 3: t0 = j.tv
	if fila.is_empty():
		print("celular: %d certos, %d errados" % [certos, errados])
		return true
	if j.tv - t0 >= fila[0][0]:
		t0 = j.tv
		fila.pop_front()[1].call()
	return n >= 200000
