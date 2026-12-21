## Foto da carta sendo arrastada pela mão (fora do vale) e da mão com o mouse por cima.
extends SceneTree
var n := 0
var j
func _initialize() -> void:
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
func manda(tipo: String, pos: Vector2, apertado := false) -> void:
	var ev: InputEventMouse = InputEventMouseMotion.new() if tipo == "move" else InputEventMouseButton.new()
	if ev is InputEventMouseButton:
		ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = apertado
	ev.position = pos; ev.global_position = pos
	root.push_input(ev, true)
func _process(_dt: float) -> bool:
	n += 1
	if n == 3:
		j.comeca(); j.contagem = 0.0; j.p.ess[0] = 10.0
	if n == 8:
		var cs: Array = j.botoes.filter(func(b): return b.r.position.y > 800)
		manda("move", cs[2].r.get_center())
	if n == 12:
		var cs: Array = j.botoes.filter(func(b): return b.r.position.y > 800)
		manda("aperta", cs[0].r.get_center(), true)
		manda("move", cs[0].r.get_center() + Vector2(60, -60))
	if n == 16:
		var a := OS.get_cmdline_user_args()
		root.get_texture().get_image().save_png(a[0] + "/f_arrasto.png")
		return true
	return false
