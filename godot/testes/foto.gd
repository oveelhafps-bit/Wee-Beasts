## Abre o jogo com janela, tira fotos do menu e de uma partida andando (o computador joga pelos dois lados) e fecha.
## Uso: Godot --path . -s res://testes/foto.gd -- pasta_de_saida [rival]
extends SceneTree

const D := preload("res://regras/dados.gd")
var n := 0
var j
var saida := "user://"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: saida = args[0]
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)
	if args.size() > 1: j.rival_i = int(args[1])

func foto(nome: String) -> void:
	root.get_texture().get_image().save_png(saida.path_join(nome + ".png"))

func _process(_dt: float) -> bool:
	n += 1
	if n == 20: foto("menu")
	if n == 21:
		j.comeca(); j.contagem = 0.0
		j.p.demo = true                   # o computador joga pelo seu lado também
		for i in 30 * 52:
			j.p.passo(D.PASSO)
			j.le_eventos()
		j.aviso = {}
		j.textos.clear(); j.parts.clear(); j.fx.clear()   # o adiantamento não deixa rastro na foto
	if n == 60:
		j.sel = 0
		j.mouse = j.w2s(9, 24)
		foto("partida")
	if n == 61: j.sel = -1
	if n == 120: foto("partida2")
	return n >= 121
