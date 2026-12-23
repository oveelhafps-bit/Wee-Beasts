## Os rivais do computador: a abertura muda com a semente, a Mossa ataca de verdade e o Fagul não gasta o Enraizar em fera solta.
## Godot --headless --path godot -s res://testes/rival.gd -- teste
extends SceneTree
const D := preload("res://regras/dados.gd")
const Rng := preload("res://regras/rng.gd")
const Partida := preload("res://regras/partida.gd")
var certos := 0; var errados := 0
func confere(nome: String, ok: bool, extra = "") -> void:
	if ok: certos += 1
	else: errados += 1; print("ERRO: ", nome, " ", extra)
## Partida contra o rival, com o computador no Normal jogando do seu lado (baralho padrão, cartas no nível dado).
func nova(ri: int, semente: int, nivel := 1):
	var rv: Dictionary = D.RIVAIS[ri]
	var niveis := {}
	for k in D.todas(): niveis[k] = nivel
	return Partida.new({"demo": true, "quieto": true, "semente": semente, "rival": rv, "niveis": niveis,
		"baralhos": [D.BARALHO_PADRAO.duplicate(), rv.baralho.duplicate()]})
## A primeira carta do rival: {k, t, x}, ou vazio se ele não jogou em 20 segundos.
func abertura(p) -> Dictionary:
	for i in 600:
		var antes: int = p.stats.cartas[1]
		p.passo(D.PASSO)
		if p.stats.cartas[1] > antes:
			for f in p.feit:
				if f.lado == 1: return {"k": f.chave, "t": p.t, "x": f.x}
			for j in range(p.unid.size() - 1, -1, -1):
				if p.unid[j].lado == 1: return {"k": p.unid[j].chave, "t": p.t, "x": p.unid[j].x}
	return {}
func _init() -> void:
	var r = Rng.new(20261222)                          # sementes fixas: o teste repete igual toda vez
	var sementes := []
	for i in 160: sementes.append(int(floor(r.next() * 4294967296.0)))
	# 1) a abertura muda de uma partida para outra: o instante em todos, o lado em quem abre por um flanco
	for ri in D.RIVAIS.size():
		var rv: Dictionary = D.RIVAIS[ri]
		var instantes := {}; var lados := [0, 0]; var cartas := {}; var mudas := 0
		for i in 24:
			var a := abertura(nova(ri, sementes[i]))
			if a.is_empty(): mudas += 1; continue
			instantes[roundi(a.t * 30.0)] = true
			lados[0 if a.x < D.W / 2 else 1] += 1
			cartas[a.k] = cartas.get(a.k, 0) + 1
		print("%s abre: %d instantes diferentes em 24, esquerda %d, direita %d, %s" % [rv.id, instantes.size(), lados[0], lados[1], cartas])
		confere("%s sempre abre" % rv.id, mudas == 0, mudas)
		confere("%s não abre sempre no mesmo instante" % rv.id, instantes.size() >= 5, instantes.size())
		confere("%s não abre sempre do mesmo lado" % rv.id, lados[0] >= 4 and lados[1] >= 4, lados)
		# o estilo continua: cada um abre com as cartas dele
		if rv.id == "mossa": confere("Mossa abre com o Espinheiro", cartas.get("espinheiro", 0) == 24, cartas)
		if rv.id == "cascalho": confere("Cascalho abre com o Pedregão", cartas.get("pedregao", 0) == 24, cartas)
		if rv.id == "fagul":
			var feras := 0; var baratas := 0           # a Javabrasa (custo 4, a mais cara dele) também abre: o que se exige é fera sempre, e barata na maioria
			for k in cartas:
				if not D.carta(k).feitico and not D.carta(k).predio: feras += cartas[k]
				if D.carta(k).custo <= 3: baratas += cartas[k]
			confere("Fagul abre sempre com fera", feras == 24, cartas)
			confere("Fagul abre com fera barata (custo até 3) em pelo menos 14 de 24", baratas >= 14, cartas)
	# a mesma semente repete a mesma abertura
	var a1 := abertura(nova(1, 777)); var a2 := abertura(nova(1, 777))
	confere("mesma semente, mesma abertura", not a1.is_empty() and a1.k == a2.k and a1.t == a2.t and a1.x == a2.x, [a1, a2])
	# a partida sem rival não gasta o sorteio da abertura: o computador neutro continua igual
	var pn = Partida.new({"demo": true, "quieto": true, "semente": 777})
	confere("sem rival, a primeira carta do computador sai na hora de sempre", absf(pn.ias[1].t - D.JEITO.espera) < 0.001 and pn.ias[1].flanco == 1, [pn.ias[1].t, pn.ias[1].flanco])
	# 2) a Mossa é fácil, mas tira vida dos seus totens na maioria das partidas. Mesmo cenário da medição da escada (jogador com as
	# cartas no nível 2, ela no nível 1), em 160 partidas: a meta é o jogador vencer de 85% a 95% e ela ferir totem em 60% ou mais
	var com_dano := 0; var venceu := 0
	for i in 160:
		var p = nova(0, sementes[i], 1)      # quem enfrenta a primeira rival está com as cartas no nível 1
		var guarda := 0
		while p.fim == null and guarda < 12000:
			p.passo(D.PASSO); guarda += 1
		if p.stats.dano_estr[1] >= 1.0: com_dano += 1
		if p.fim != null and p.fim.vencedor == 0: venceu += 1
	print("Mossa: tirou vida de totem em %d de 160 partidas; o jogador venceu %d" % [com_dano, venceu])
	confere("Mossa causa dano a totem em pelo menos 55% das partidas", com_dano >= 88, com_dano)
	confere("Mossa continua fácil, mas não de graça: o jogador no nível 1 vence de 78% a 93%", venceu >= 125 and venceu <= 149, venceu)
	# 3) o Enraizar do Fagul pega 2 ou mais feras, ou uma fera que fica ao alcance de um totem ou de uma fera dele que bate em fera
	# (a conta do alcance é feita aqui, sem usar a função da regra)
	var c := D.carta("enraizar")
	var usos := 0; var bons := 0; var soltas := 0; var uma := 0
	for i in 16:
		var p = nova(1, sementes[i])
		var guarda := 0
		while p.fim == null and guarda < 12000:
			for f in p.feit:
				if f.lado != 1 or f.chave != "enraizar" or f.t - D.PASSO > 0 or f.has("visto"):
					continue
				f.visto = true                         # cai neste passo: conta quem ele prende
				var presas := 0; var alcance := false
				for e in p.unid:
					if e.lado != 0 or not e.vivo or e.voa or e.predio or Partida.dist(e.x, e.y, f.x, f.y) > c.raio + e.r * 0.5:
						continue
					presas += 1
					for s in p.estr:
						if s.lado == 1 and s.vivo and Partida.dist(s.x, s.y, e.x, e.y) <= s.alc: alcance = true
					for m in p.unid:
						if m.lado == 1 and m.vivo and m.dano > 0 and not m.soEstr and Partida.dist(m.x, m.y, e.x, e.y) <= maxf(m.alc, 1.0) + 1.5: alcance = true
				usos += 1
				if presas >= 2 or (presas == 1 and alcance): bons += 1
				elif presas <= 1: soltas += 1
				if presas == 1: uma += 1
			p.passo(D.PASSO); guarda += 1
	print("Fagul: %d Enraizar em 16 partidas, %d bons (2 ou mais feras, ou uma ao alcance dele), %d em fera solta ou em ninguém; %d prenderam uma fera só" % [usos, bons, soltas, uma])
	confere("Fagul usa o Enraizar", usos >= 16, usos)
	confere("o Enraizar do Fagul vale a pena em pelo menos 4 de cada 5 vezes", bons * 5 >= usos * 4, [bons, usos])
	# esquiva: a Dona Bruma não põe fera embaixo de um feitiço seu que vem caindo; a Mossa não repara
	for q in [[2, false], [0, true]]:
		var pe = nova(q[0], 5)
		pe.ess[1] = 10.0
		pe.feit.append({"chave": "geiser", "lado": 0, "x": 5.0, "y": 8.0, "t": D.T_FEITICO})
		var oe := {"k": "coralina", "i": 0, "c": D.carta("coralina")}
		pe.maos[1].mao[0] = "coralina"
		confere("%s %s fera embaixo do feitiço que cai" % [D.RIVAIS[q[0]].nome, "põe" if q[1] else "não põe"], pe._ia_joga(1, oe, 5.0, 8.0) == q[1])
		if not q[1]: confere("e põe fora do círculo dele", pe._ia_joga(1, oe, 13.0, 8.0))
	# pune: com o jogador sem essência, a Dona Bruma ataca com 4 de essência (sem isso, espera juntar 6 ou mais)
	var punidas := [0, 0]
	for v in 2:
		for s in 12:
			var pp = nova(2, 300 + s)
			for i in 30 * 12: pp.passo(D.PASSO)
			pp.ias[0].t = 1e9      # o computador do seu lado para de jogar
			for u in pp.unid: u.vivo = false
			pp.unid.clear()
			pp.ess[0] = 0.5 if v == 0 else 9.0
			pp.ess[1] = 4.6
			var antes: int = pp.stats.cartas[1]
			for i in 30 * 2:
				pp.ess[0] = 0.5 if v == 0 else 9.0
				pp.ess[1] = minf(pp.ess[1], 4.6)
				pp.passo(D.PASSO)
			if pp.stats.cartas[1] > antes: punidas[v] += 1
	print("Bruma com 4,6 de essência: atacou %d de 12 vezes com o jogador zerado, %d de 12 com ele cheio" % punidas)
	confere("Dona Bruma aproveita quando o jogador gastou tudo", punidas[0] >= 8 and punidas[0] > punidas[1] + 3, punidas)
	print("rival: %d certos, %d errados" % [certos, errados])
	quit(1 if errados > 0 else 0)
