## Simula jogadores casuais com as contas de verdade de jogo/perfil.gd e diz em que partida sai a primeira melhoria, em que dia o baralho
## todo chega a cada nível e a cada liga, e quantas missões saem sem ninguém se esforçar por elas. As partidas são do computador contra
## ele mesmo, com as regras atuais; quem ganha é sorteado pela taxa de vitória pedida. Rode de novo quando mexer nos números.
## Uso: Godot --headless --path . -s res://testes/economia.gd -- teste [min=6] [max=10] [vence0=0.55] [vence1=0.65] [jogadores=150] [partidas=16]
extends SceneTree
const D := preload("res://regras/dados.gd")
const Partida := preload("res://regras/partida.gd")

class Jogador extends "res://jogo/perfil.gd":
	func salva() -> void: pass

func _init() -> void:
	var a := {"min": "6", "max": "10", "vence0": "0.55", "vence1": "0.65", "jogadores": "150", "partidas": "16", "dias": "60"}
	for s in OS.get_cmdline_user_args():
		if "=" in s: a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	seed(20261222)
	var venci := {}           # rival -> partidas ganhas dele
	var perdi := []           # as derrotas são poucas: valem para qualquer rival
	for ir in D.RIVAIS.size():
		venci[ir] = []
		for i in int(a.partidas):
			var rv: Dictionary = D.RIVAIS[ir].duplicate()
			var p = Partida.new({"demo": true, "quieto": true, "semente": ir * 1000 + i, "rival": rv, "baralhos": [D.BARALHO_PADRAO.duplicate(), rv.baralho.duplicate()], "niveis": {}})
			while p.fim == null: p.passo(D.PASSO)
			if p.fim.vencedor == 0: venci[ir].append(p)
			else: perdi.append(p)
	var primeira := []; var nivel := {2: [], 3: [], 4: [], 5: []}; var liga := {1: [], 2: [], 3: [], 4: []}
	var saiu := 0; var feitas := 0; var ganho := 0; var dias := 0
	var hoje := int(Time.get_unix_time_from_system() / 86400)
	for q in int(a.jogadores):
		var j := Jogador.new()
		var chance := randf_range(float(a.vence0), float(a.vence1))
		var partida := 0
		for d in int(a.dias):
			var t := Time.get_datetime_dict_from_unix_time((hoje + q + d) * 86400)
			j.missoes = {"dia": Jogador.hoje(), "lista": j.sorteia_missoes("%d-%d-%d" % [t.year, t.month, t.day])}
			var completo := j.baralho.all(func(k): return j.nivel(k) >= D.NIVEL_MAX)
			for g in randi_range(int(a.min), int(a.max)):
				partida += 1
				var abertos := range(D.RIVAIS.size()).filter(j.rival_liberado)
				var ir: int = abertos[-1] if randf() < 0.6 else abertos.pick_random()
				var antes: int = j.moedas
				var p = venci[ir].pick_random() if randf() < chance and not venci[ir].is_empty() else perdi.pick_random()
				p.rival = D.RIVAIS[ir]
				j.encerra(p)
				if not completo: ganho += j.moedas - antes
				while true:       # compra sempre a melhoria mais barata do baralho
					var k: String = j.baralho.reduce(func(x, y): return y if j.nivel(y) < j.nivel(x) else x)
					if not j.melhora(k): break
					if primeira.size() == q: primeira.append(partida)
				var menor: int = j.baralho.map(func(k): return j.nivel(k)).min()
				for n in nivel:
					if menor >= n and nivel[n].size() == q: nivel[n].append(d + 1)
				for n in liga:
					if j.liga_max >= n and liga[n].size() == q: liga[n].append(d + 1)
			if not completo: dias += 1
			for m in j.missoes.lista:
				saiu += 1; feitas += int(m.ok)
	var meio := func(v: Array) -> String:
		if v.size() < int(a.jogadores): return "nem todos chegam em %s dias" % a.dias
		v.sort()
		return "%d (entre %d e %d para 8 de cada 10 jogadores)" % [v[v.size() / 2], v[v.size() / 10], v[v.size() * 9 / 10]]
	print("%s a %s partidas por dia, %d%% a %d%% de vitórias; níveis custam %s" % [a.min, a.max, float(a.vence0) * 100, float(a.vence1) * 100, Jogador.NIVEL_CUSTO.slice(2)])
	print("primeira melhoria: partida ", meio.call(primeira), "; até a terceira em ", roundi(100.0 * primeira.filter(func(x): return x <= 3).size() / primeira.size()), "%")
	for n in nivel: print("baralho todo no nível ", n, ": dia ", meio.call(nivel[n]))
	for n in liga: print("Liga ", Jogador.LIGAS[n][1], ": dia ", meio.call(liga[n]))
	print("moedas por dia: ", roundi(ganho / float(maxi(dias, 1))), " | missões cumpridas: ", roundi(100.0 * feitas / saiu), "%")
	quit()
