## Confere o arrastar: aperta na carta, leva até o vale e solta; uma vez com mouse e outra com dedo (fera nasce acima do dedo).
extends SceneTree
var n := 0
var j
func _initialize() -> void:
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
func manda(tipo: String, pos: Vector2, dedo: bool, apertado := false) -> void:
	var ev: InputEventMouse = InputEventMouseMotion.new() if tipo == "move" else InputEventMouseButton.new()
	if ev is InputEventMouseButton:
		ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = apertado
	ev.position = pos; ev.global_position = pos
	ev.device = InputEvent.DEVICE_ID_EMULATION if dedo else 0
	root.push_input(ev, true)
func carta1() -> Vector2:
	return j.botoes.filter(func(b): return b.r.position.y > 900)[0].r.get_center()
func _process(_dt: float) -> bool:
	n += 1
	if n == 3:
		j.comeca(); j.contagem = 0.0; j.p.ess[0] = 10.0
	if n == 6:
		manda("aperta", carta1(), false, true)
		manda("move", j.w2s(6, 24), false)
		manda("solta", j.w2s(6, 24), false)
	if n == 8:
		var u = j.p.unid.filter(func(x): return x.lado == 0)
		print("mouse: jogadas ", j.p.stats.cartas[0], " | fera em y ", snappedf(u[0].y, 0.01) if u.size() else -1.0, " (soltou em y 24)")
		j.p.ess[0] = 10.0
	if n == 10:
		manda("aperta", carta1(), true, true)
		manda("move", j.w2s(12, 26), true)
	if n == 11:
		print("arrastando com dedo: mira em y ", snappedf(j.s2w(j.mira()).y, 0.01), " (dedo em y 26)")
		manda("solta", j.w2s(12, 26), true)
	if n == 13:
		print("uso: ", j.p.stats.uso[0], " feiticos: ", j.p.feit.size(), " minhas: ", j.p.unid.filter(func(x): return x.lado == 0).map(func(x): return [x.chave, snappedf(x.x, 0.1), snappedf(x.y, 0.1)]))
		var u = j.p.unid.filter(func(x): return x.lado == 0 and x.x > 9)
		print("dedo: jogadas ", j.p.stats.cartas[0], " | fera em y ", snappedf(u[0].y, 0.01) if u.size() else -1.0)
		return true
	return false
