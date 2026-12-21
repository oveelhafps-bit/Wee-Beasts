## Roda partidas do computador contra ele mesmo e imprime um resumo por partida,
## para comparar com o protótipo do navegador (testes/compara.js). Uso:
##   Godot_console --headless --path . -s res://testes/compara.gd -- 20
extends SceneTree

const D := preload("res://regras/dados.gd")
const Rng := preload("res://regras/rng.gd")
const Partida := preload("res://regras/partida.gd")

func _init() -> void:
	var n := 20
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		n = int(args[0])
	var r = Rng.new(1)
	var t0 := Time.get_ticks_msec()
	for i in n:
		var s := int(floor(r.next() * 4294967296.0))
		var p = Partida.new({"demo": true, "quieto": true, "semente": s})
		var guarda := 0
		while p.fim == null and guarda < 30 * 400:
			p.passo(D.PASSO)
			guarda += 1
		var f = p.fim if p.fim != null else {"vencedor": -1, "motivo": "travou"}
		var hp := 0.0
		for e in p.estr:
			hp += e.hp
		var pt: Array = p.pontos()
		print("%d %d %s passos=%d id=%d pontos=%d-%d hp=%.4f cartas=%d-%d" % [s, f.vencedor, f.motivo, guarda, p.id, pt[0], pt[1], hp, p.stats.cartas[0], p.stats.cartas[1]])
	print("tempo_ms=%d" % (Time.get_ticks_msec() - t0))
	quit()
