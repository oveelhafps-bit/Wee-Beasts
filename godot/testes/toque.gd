## Confere os toques do celular com eventos de verdade (o Godot transforma o primeiro dedo em mouse): tocar em qualquer
## altura da carta só escolhe, arrastar joga, segurar no vale mira antes de jogar, o segundo polegar também joga e
## nada cai no vale quando a partida é pausada no meio do arrasto. Uso: Godot --path . -s res://testes/toque.gd -- pasta teste
extends SceneTree
var j
var fila: Array = []      # [quadros de espera, função]
var espera := 0
var certos := 0
var errados := 0

func _initialize() -> void:
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
	fila = [
		[5, func(): j.perfil.baralho = j.D.BARALHO_PADRAO.duplicate(); j.comeca()],      # o perfil_teste.json é de todos: não confia nele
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
	return j.p.stats.cartas[0]

## Zera a conta de cartas e enche a essência, para cada caso começar igual.
func limpa() -> void:
	j.p.stats.cartas[0] = 0
	j.p.ess[0] = 10.0
	j.sel = -1

func confere(nome: String, ok: bool) -> void:
	if ok: certos += 1
	else: errados += 1
	print("%s: %s (sel=%d jogadas=%d)" % ["ok " if ok else "ERRO", nome, j.sel, jogadas()])

func _process(_dt: float) -> bool:
	if j.tela == "partida": j.p.ess[0] = maxf(j.p.ess[0], 10.0)
	if fila.is_empty():
		print("toque: %d certos, %d errados" % [certos, errados])
		return true
	espera += 1
	if espera >= fila[0][0]:
		espera = 0
		fila.pop_front()[1].call()
	return false
