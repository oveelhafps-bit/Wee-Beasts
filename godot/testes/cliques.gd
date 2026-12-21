## Confere a jogada pelo mouse: clica na primeira carta e depois no seu lado do vale, e vê se a carta saiu.
extends SceneTree
var n := 0
var j
func _initialize() -> void:
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
func clica(pos: Vector2) -> void:
	for apertado in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = apertado; ev.position = pos; ev.global_position = pos
		root.push_input(ev, true)
func _process(_dt: float) -> bool:
	n += 1
	if n == 5:
		j.comeca(); j.contagem = 0.0
		j.p.ess[0] = 10.0
	if n == 10:
		var antes: String = j.p.maos[0].mao[0]
		var carta: Rect2 = j.botoes.filter(func(b): return b.r.position.y > 700)[0].r
		print("carta 1 = ", antes, " em ", carta)
		clica(carta.get_center())
		print("escolhida: ", j.sel)
	if n == 12:
		var alvo: Vector2 = j.w2s(9, 24)
		clica(alvo)
	if n == 14:
		print("cartas jogadas: ", j.p.stats.cartas[0], " essencia: ", snappedf(j.p.ess[0], 0.01), " feras minhas: ", j.p.unid.filter(func(u): return u.lado == 0).size())
		return true
	return false
