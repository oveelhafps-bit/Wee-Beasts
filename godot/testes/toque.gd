## Confere os toques do celular com eventos de verdade (o Godot transforma o primeiro dedo em mouse): tocar em qualquer
## altura da carta só escolhe, arrastar joga, segurar no vale mira antes de jogar, o segundo polegar também joga e
## nada cai no vale quando a partida é pausada no meio do arrasto. Depois, a fila: com pouca essência faltando a carta espera no
## lugar escolhido (por toque, arrasto ou teclado e mouse), entra sozinha, muda de lugar e se desfaz. Uso: Godot --path . -s res://testes/toque.gd -- pasta teste
extends SceneTree
var j
var fila: Array = []      # [quadros de espera, função]
var espera := 0
var certos := 0
var errados := 0
var ess_fixa := -1.0      # essência presa neste valor (nos casos da fila); -1 = sempre cheia

func _initialize() -> void:
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
	# no lobby: com o primeiro dedo arrastando o palco, o segundo não aperta Batalhar (a partida abriria contra o rival errado)
	var palco := func() -> Vector2: return Vector2(j.palco_r.get_center().x, j.palco_r.position.y + j.palco_r.size.y * 0.3)
	fila = [
		[5, func(): j.perfil.novas = []; j.revela = {}; j.perfil.venceu = {"mossa": true, "fagul": true}; j.perfil.baralho = j.D.BARALHO_PADRAO.duplicate(); j.rival_i = 1; j.rival_ver = 1],      # o perfil_teste.json é de todos: não confia nele
		[30, func(): toca(0, palco.call(), true)],
		[2, func(): move(0, palco.call() - Vector2(80, 0))],
		[2, func(): toca(1, onde_fica(j.batalha), true)],
		[2, func(): confere("arrastando o palco, o segundo dedo não aperta Batalhar", j.tela == "menu" and not j.fenda_fecha and j.rival_i == 1)],
		[1, func(): toca(1, onde_fica(j.batalha), false)],
		[2, func(): toca(0, palco.call() - Vector2(240, 0), false)],
		[3, func(): confere("e o arrasto do palco ainda troca de rival", j.tela == "menu" and j.rival_ver == 2)],
		[3, func(): j.rival_i = 0; j.rival_ver = 0; j.comeca()],
		[5, func(): j.contagem = 0.0; j.vai = 0.0],
	]
	# tocar na carta em várias alturas: sempre escolhe, nunca joga
	for f in [0.03, 0.1, 0.25, 0.6, 0.95]:
		fila.append([3, func(): limpa()])
		fila.append([4, func(): toca(0, carta(0, f), true)])      # a carta escolhida desce antes do toque
		fila.append([3, func(): toca(0, carta(0, f), false)])
		fila.append([3, func(): confere("toque a %d%% da altura da carta só escolhe" % roundi(f * 100), j.sel == 0 and jogadas() == 0)])
	# tocar de novo na carta escolhida desfaz a escolha
	fila.append([3, func(): toca(0, carta(0, 0.5), true)])
	fila.append([3, func(): toca(0, carta(0, 0.5), false)])
	fila.append([3, func(): confere("tocar de novo na escolhida desfaz", j.sel == -1 and jogadas() == 0)])
	# arrastar da mão até o vale joga
	fila.append([3, func(): limpa()])
	fila.append([4, func(): toca(0, carta(1, 0.5), true)])
	for k in 6: fila.append([1, func(): move(0, carta(1, 0.5).lerp(j.w2s(6, 27), (k + 1) / 6.0))])
	fila.append([3, func(): toca(0, j.w2s(6, 27), false)])
	fila.append([3, func(): confere("arrastar joga", jogadas() == 1)])
	# escolher e segurar no vale: mira primeiro, joga só ao soltar
	fila.append([3, func(): limpa()])
	fila.append([4, func(): toca(0, carta(2, 0.5), true)])
	fila.append([3, func(): toca(0, carta(2, 0.5), false)])
	fila.append([3, func(): toca(0, j.w2s(12, 26), true)])
	fila.append([20, func(): confere("segurar no vale mira sem jogar", jogadas() == 0 and j.sel == 2)])
	fila.append([1, func(): toca(0, j.w2s(12, 26), false)])
	fila.append([3, func(): confere("soltar no vale joga", jogadas() == 1)])
	# dois polegares: o segundo toca no vale enquanto o primeiro ainda está na carta
	fila.append([3, func(): limpa()])
	fila.append([4, func(): toca(0, carta(3, 0.5), true)])
	fila.append([2, func(): toca(1, j.w2s(6, 26), true)])
	fila.append([2, func(): toca(1, j.w2s(6, 26), false)])
	fila.append([2, func(): toca(0, carta(3, 0.5), false)])
	fila.append([3, func(): confere("segundo polegar joga", jogadas() == 1)])
	# pausar no meio do arrasto e continuar: a carta não cai no vale
	fila.append([3, func(): limpa()])
	fila.append([4, func(): toca(0, carta(0, 0.5), true)])
	fila.append([2, func(): move(0, j.w2s(9, 26))])
	fila.append([2, func(): j.pausa = true])
	fila.append([3, func(): toca(0, j.w2s(9, 26), false)])
	fila.append([3, func(): toca(0, onde_fica(j.continua), true)])
	fila.append([3, func(): toca(0, onde_fica(j.continua), false)])
	fila.append([4, func(): confere("pausar no meio do arrasto não joga", jogadas() == 0 and not j.pausa)])
	# um dedo apoiado no vale, sem carta: o outro polegar escolhe carta e aperta o botão de pausa
	fila.append([3, func(): limpa()])
	fila.append([4, func(): toca(0, j.w2s(1, 30.5), true)])
	fila.append([3, func(): toca(1, carta(1, 0.5), true)])
	fila.append([2, func(): toca(1, carta(1, 0.5), false)])
	fila.append([3, func(): confere("com um dedo apoiado, o outro escolhe carta", j.sel == 1 and jogadas() == 0)])
	fila.append([2, func(): toca(1, onde_fica(j.alterna_pausa), true)])
	fila.append([2, func(): toca(1, onde_fica(j.alterna_pausa), false)])
	fila.append([3, func(): confere("com um dedo apoiado, o outro pausa", j.pausa and jogadas() == 0)])
	fila.append([2, func(): j.pausa = false])
	fila.append([3, func(): toca(0, j.w2s(1, 30.5), false)])
	# o primeiro dedo já carrega uma carta: o outro dedo em outra carta não troca a que está sendo levada
	fila.append([3, func(): limpa()])
	fila.append([4, func(): toca(0, carta(0, 0.5), true)])
	fila.append([3, func(): toca(1, carta(2, 0.5), true)])
	fila.append([2, func(): toca(1, carta(2, 0.5), false)])
	fila.append([3, func(): confere("o outro dedo não troca a carta que o primeiro carrega", j.sel == 0 and j.arrasta and jogadas() == 0)])
	fila.append([2, func(): toca(0, carta(0, 0.5), false)])
	# o jogo perde o foco com um dedo na tela e a conta de qual dedo é o mouse sai de passo: um toque na pausa ainda responde uma vez só
	fila.append([3, func(): limpa()])
	fila.append([4, func(): toca(0, j.w2s(1, 30.5), true)])
	fila.append([3, func(): j.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT); j.pausa = false])
	fila.append([3, func(): toca(1, j.w2s(16, 30.5), true)])
	fila.append([3, func(): toca(0, j.w2s(1, 30.5), false)])
	fila.append([3, func(): toca(0, onde_fica(j.alterna_pausa), true)])
	fila.append([2, func(): confere("fora de passo, um toque na pausa responde uma vez só", j.pausa and jogadas() == 0)])
	fila.append([2, func(): toca(0, onde_fica(j.alterna_pausa), false); toca(1, j.w2s(16, 30.5), false)])
	fila.append([3, func(): confere("soltos os dedos, nenhum fica contado como mouse", j.dedo_mouse == -1); j.pausa = false])
	casos_da_fila()

## Mão conhecida: Coralina (3), Cogumago (4), Pedregão (6) e Fagulhas (2). Com 2,5 de essência faltam 0,5, 1,5 e 3,5.
func casos_da_fila() -> void:
	fila.append([3, func(): limpa(2.5)])
	toca_e_solta(func(): return carta(1, 0.5))
	toca_e_solta(func(): return j.w2s(6, 26))
	fila.append([3, func(): confere("faltando pouco, a carta espera na fila", jogadas() == 0 and esperando("cogumago") and j.sel == -1)])
	fila.append([2, func(): ess_fixa = 4.0; j.p.ess[0] = 4.0; j._process(0.05)])      # um passo da partida, por mais rápidos que sejam os quadros
	fila.append([4, func(): confere("a carta da fila entra sozinha", jogadas() == 1 and j.p.na_fila[0] == null)])
	fila.append([3, func(): limpa(2.5)])
	toca_e_solta(func(): return carta(2, 0.5))
	toca_e_solta(func(): return j.w2s(6, 26))
	fila.append([3, func(): confere("faltando muito, recusa e a carta continua escolhida", jogadas() == 0 and j.p.na_fila[0] == null and j.sel == 2)])
	fila.append([3, func(): limpa(2.5)])
	toca_e_solta(func(): return carta(1, 0.5))
	toca_e_solta(func(): return j.w2s(6, 26))
	toca_e_solta(func(): return j.w2s(12, 24))
	fila.append([3, func(): confere("tocar noutro ponto do vale muda a fila de lugar", jogadas() == 0 and esperando("cogumago") and j.p.na_fila[0].x > 9.0)])
	toca_e_solta(func(): return carta(1, 0.5))
	fila.append([3, func(): confere("tocar na carta da fila desfaz", j.p.na_fila[0] == null and j.sel == -1 and jogadas() == 0)])
	fila.append([3, func(): limpa(2.5)])
	toca_e_solta(func(): return carta(1, 0.5))
	toca_e_solta(func(): return j.w2s(6, 26))
	toca_e_solta(func(): return carta(3, 0.5))
	fila.append([3, func(): confere("escolher outra carta desfaz a fila", j.p.na_fila[0] == null and j.sel == 3 and jogadas() == 0)])
	fila.append([3, func(): limpa(2.5)])      # arrastando da mão até o vale
	fila.append([4, func(): toca(0, carta(0, 0.5), true)])
	for k in 6: fila.append([1, func(): move(0, carta(0, 0.5).lerp(j.w2s(12, 27), (k + 1) / 6.0))])
	fila.append([3, func(): toca(0, j.w2s(12, 27), false)])
	fila.append([3, func(): confere("arrastar com pouca essência põe na fila", jogadas() == 0 and esperando("coralina"))])
	fila.append([2, func(): j.pausa = true])
	fila.append([3, func(): j.pausa = false; ess_fixa = 10.0])
	fila.append([4, func(): confere("pausar desfaz a fila", jogadas() == 0 and j.p.na_fila[0] == null)])
	fila.append([3, func(): limpa(2.5)])      # teclado e mouse: tecla 2 escolhe, clique no vale põe na fila, Esc desfaz
	fila.append([3, func(): tecla(KEY_2)])
	fila.append([3, func(): clica(j.w2s(6, 24))])
	fila.append([3, func(): confere("teclado e mouse põem na fila", jogadas() == 0 and esperando("cogumago"))])
	fila.append([3, func(): tecla(KEY_ESCAPE)])
	fila.append([3, func(): confere("Esc desfaz a fila sem pausar", j.p.na_fila[0] == null and not j.pausa)])
	fila.append([3, func(): limpa(2.5); j.p.poe_na_fila(0, "cogumago", 6.0, 26.0)])
	fila.append([3, func(): j.p.encerra(0, "coracao")])
	fila.append([4, func(): confere("o fim da partida desfaz a fila", j.p.na_fila[0] == null and jogadas() == 0)])

func toca_e_solta(onde: Callable) -> void:
	fila.append([4, func(): toca(0, onde.call(), true)])
	fila.append([4, func(): toca(0, onde.call(), false)])

func esperando(chave: String) -> bool:
	return j.p.na_fila[0] != null and j.p.na_fila[0].chave == chave

func tecla(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k; ev.pressed = true
	root.push_input(ev, true)

func clica(pos: Vector2) -> void:
	for apertado in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = apertado; ev.position = pos; ev.global_position = pos
		root.push_input(ev, true)

func toca(dedo: int, pos: Vector2, aperta: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = dedo; ev.position = root.get_final_transform() * pos; ev.pressed = aperta
	Input.parse_input_event(ev)

func move(dedo: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = dedo; ev.position = root.get_final_transform() * pos
	Input.parse_input_event(ev)

## Centro do botão que chama esta função (o painel de pausa pode mudar de lugar).
func onde_fica(f: Callable) -> Vector2:
	for b in j.botoes:
		if b.f == f: return b.r.get_center()
	return Vector2(-1, -1)

func carta(i: int, f: float) -> Vector2:
	var r: Rect2 = j.mao_r[i]
	return Vector2(r.get_center().x, r.position.y + r.size.y * f)

func jogadas() -> int:
	return j.p.stats.cartas[0] if j.p != null else 0

## Zera a conta de cartas e enche a essência, para cada caso começar igual; com ess, prende a essência ali e põe a mão conhecida.
func limpa(ess := -1.0) -> void:
	ess_fixa = ess
	if ess >= 0.0: j.p.maos[0] = {"mao": ["coralina", "cogumago", "pedregao", "fagulhas"], "prox": "geiser", "fila": ["javabrasa", "enraizar", "zunivolt"]}
	j.p.stats.cartas[0] = 0
	j.p.ess[0] = 10.0 if ess < 0.0 else ess
	j.p.na_fila[0] = null
	j.sel = -1

func confere(nome: String, ok: bool) -> void:
	if ok: certos += 1
	else: errados += 1
	print("%s: %s (sel=%d jogadas=%d)" % ["ok " if ok else "ERRO", nome, j.sel, jogadas()])

func _process(_dt: float) -> bool:
	if j.tela == "partida": j.p.ess[0] = ess_fixa if ess_fixa >= 0.0 else maxf(j.p.ess[0], 10.0)
	if fila.is_empty():
		print("toque: %d certos, %d errados" % [certos, errados])
		return true
	espera += 1
	if espera >= fila[0][0]:
		espera = 0
		fila.pop_front()[1].call()
	return false
