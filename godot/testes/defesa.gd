## A fera defende o próprio lado e a carta solta onde não pode nasce no ponto permitido mais perto.
## Godot --headless --path godot -s res://testes/defesa.gd
extends SceneTree
const D := preload("res://regras/dados.gd")
const Partida := preload("res://regras/partida.gd")
const FERAS := ["fagulhas", "coralina", "orvalha", "cogumago", "zunivolt", "cascudo", "cinzalada", "bolhuda", "rolapedra", "faiscol", "cogulinhos", "dentuco", "nevasco"]
const TODAS := FERAS + ["javabrasa", "pedregao", "espinheiro", "colmeia", "fornalha", "geiser", "trovoada", "enraizar", "seiva", "maremoto"]
var certos := 0; var errados := 0
func confere(nome: String, ok: bool, extra = "") -> void:
	if ok: certos += 1
	else: errados += 1; print("ERRO: ", nome, " ", extra)
func nova():
	var p = Partida.new({"semente": 20261222})      # semente fixa: o teste repete igual toda vez
	for ia in p.ias:
		if ia != null: ia.t = 1e9
	return p
func poe(p, k: String, lado: int, x: float, y: float) -> Dictionary:
	var u: Dictionary = p.cria_unid(k, lado, x, y); u.nasce = 0.0; p.unid.append(u); return u
func _init() -> void:
	# o caso do Junior: o inimigo bate no Coração e a carta entra atrás de um totem, ao lado ou atrás do Coração
	var viu := 0; var total := 0; var cegas := {}
	for k in FERAS:
		for lado in 2:
			for q in [[3.5, 27.5], [14.5, 27.5], [9.0, 31.2], [2.0, 30.5], [16.0, 30.5], [5.0, 21.0]]:
				var p = nova(); var cy := 0.0
				for s in p.estr:
					if s.lado == lado and s.tipo == "coracao": cy = s.y
				var ini := poe(p, "cascudo", 1 - lado, 9.0, cy + (-2.2 if lado == 0 else 2.2)); ini.hp = 1e6
				var l: Dictionary = p.lugar_perto(lado, k, q[0], q[1] if lado == 0 else D.H - q[1])
				var u := poe(p, k, lado, l.x, l.y); u.hp = 1e6
				for i in 30: p.passo(D.PASSO)
				total += 1
				if u.alvo != null and u.alvo.id == ini.id: viu += 1
				else: cegas["%s em %s" % [k, q]] = true
	print("defendeu em %d de %d" % [viu, total])
	confere("quem nasce em casa vai em quem ataca o Coração", viu == total, cegas.keys().slice(0, 6))
	# quem só ataca totens também defende em casa, de perto; no campo do rival volta a ignorar as feras
	for k in ["javabrasa", "pedregao"]:
		for lado in 2:
			for q in [[3.5, 27.5], [14.5, 27.5], [9.0, 31.2]]:
				var p = nova(); var ini := poe(p, "cascudo", 1 - lado, 9.0, 25.5 if lado == 0 else D.H - 25.5); ini.hp = 1e6
				var l: Dictionary = p.lugar_perto(lado, k, q[0], q[1] if lado == 0 else D.H - q[1]); var u := poe(p, k, lado, l.x, l.y)
				for i in 6: p.passo(D.PASSO)
				confere("%s defende em casa" % k, u.alvo != null and u.alvo.id == ini.id, [lado, q])
			var p2 = nova(); poe(p2, "cascudo", 1 - lado, 4.5, 12.0 if lado == 0 else D.H - 12.0); var u2 := poe(p2, k, lado, 3.5, 13.5 if lado == 0 else D.H - 13.5)
			for i in 6: p2.passo(D.PASSO)
			confere("%s no campo do rival vai no totem" % k, u2.alvo != null and u2.alvo.has("tipo"), lado)
	# quem está na ponte, longe da briga, continua o ataque
	for lado in 2:
		var p = nova()
		poe(p, "cascudo", 1 - lado, 14.5, 22.0 if lado == 0 else 10.0).hp = 1e6
		var u := poe(p, "dentuco", lado, 3.5, 17.6 if lado == 0 else D.H - 17.6)
		for i in 6: p.passo(D.PASSO)
		confere("do outro lado do vale, segue o ataque", u.alvo != null and u.alvo.has("tipo"), lado)
	# onde quer que a carta seja solta, existe um lugar; no campo do rival é na mesma linha, na beira da fenda
	var p = nova(); var ruins := []; var tortas := []
	for k in TODAS:
		for lado in 2:
			for ix in 37:
				for iy in 65:
					var x := ix * 0.5; var y := iy * 0.5
					var l: Dictionary = p.lugar_perto(lado, k, x, y)
					if not p.pode_colocar(lado, k, l.x, l.y): ruins.append([k, lado, x, y])
					var yy: float = y if lado == 0 else D.H - y
					if not D.carta(k).feitico and yy < D.FY1 and (absf(l.x - clampf(x, 0.41, D.W - 0.41)) > 0.01 or absf((l.y if lado == 0 else D.H - l.y) - D.FY1 - 0.41) > 0.01): tortas.append([k, lado, x, y, l])
	confere("sempre há um lugar permitido", ruins.is_empty(), ruins.slice(0, 3))
	confere("no campo do rival cai na mesma linha, na beira da fenda", tortas.is_empty(), tortas.slice(0, 3))
	for s in p.estr:
		if s.lado == 1 and s.tipo == "totem" and s.x < 9.0: s.vivo = false
	var a: Dictionary = p.lugar_perto(0, "cascudo", 3.5, 12.0); var b: Dictionary = p.lugar_perto(0, "cascudo", 14.5, 12.0); var c: Dictionary = p.lugar_perto(0, "cascudo", 3.5, 3.0)
	confere("totem caído abre aquele flanco, e só ele", absf(a.y - 12.0) < 0.01 and b.y > D.FY1 and absf(c.y - 9.01) < 0.6, [a, b, c])
	# perto do meio (quem solta no Coração do rival), o flanco aberto ao lado fica mais perto que a beira da fenda; longe do meio, não
	var d1: Dictionary = p.lugar_perto(0, "cascudo", 9.4, 3.0); var d2: Dictionary = p.lugar_perto(0, "cascudo", 13.0, 3.0); var d3: Dictionary = p.lugar_perto(0, "cascudo", 10.5, 14.0)
	confere("no Coração do rival, cai no flanco aberto ao lado", d1.x < 9.0 and absf(d1.y - 9.01) < 0.01 and p.pode_colocar(0, "cascudo", d1.x, d1.y), d1)
	confere("longe do meio, segue na mesma linha", absf(d2.x - 13.0) < 0.01 and d2.y > D.FY1, d2)
	confere("na beira do rival e perto do meio, também", d3.x < 9.0 and absf(d3.y - 14.0) < 0.01, d3)
	var pm = nova()
	for s in pm.estr:
		if s.lado == 0 and s.tipo == "totem" and s.x > 9.0: s.vivo = false
	var d4: Dictionary = pm.lugar_perto(1, "cascudo", 8.6, D.H - 3.0)
	confere("vale igual para o rival, espelhado", d4.x >= 9.0 and absf(d4.y - (D.H - 9.01)) < 0.01 and pm.pode_colocar(1, "cascudo", d4.x, d4.y), d4)
	# com um totem caído, com os dois e com uma construção no caminho: sempre há lugar, e em casa a carta não vai parar longe de onde foi solta
	var longe := []; var ruins2 := []
	for estado in 3:
		var pe = nova()
		for s in pe.estr:
			if s.tipo == "totem" and (estado == 1 or (estado == 0 and s.x < 9.0)): s.vivo = false
		if estado == 2:
			for q in [[0, 3.5, 17.6], [0, 9.0, 22.0], [1, 14.5, 14.4], [1, 9.0, 10.0]]: poe(pe, "espinheiro", q[0], q[1], q[2])
		for k in ["cascudo", "zunivolt", "espinheiro", "fagulhas", "pedregao"]:
			for lado in 2:
				for ix in 37:
					for iy in 65:
						var x := ix * 0.5; var y := iy * 0.5
						var l: Dictionary = pe.lugar_perto(lado, k, x, y)
						if not pe.pode_colocar(lado, k, l.x, l.y): ruins2.append([estado, k, lado, x, y])
						var yy: float = y if lado == 0 else D.H - y
						if yy >= D.FY1 + 0.41 and Partida.dist(l.x, l.y, clampf(x, 0.41, D.W - 0.41), clampf(y, 0.41, D.H - 0.41)) > 2.6: longe.append([estado, k, lado, x, y, l])
	confere("com totens caídos e construções, sempre há um lugar permitido", ruins2.is_empty(), ruins2.slice(0, 3))
	confere("em casa, a carta nasce perto de onde foi solta", longe.is_empty(), longe.slice(0, 3))
	# solta em cima do próprio totem (ou do Coração) com um invasor batendo nele: nasce do lado do invasor; sem invasor, atrás, como antes
	for lado in 2:
		for tipo in ["totem", "coracao"]:
			var pt = nova(); var st: Dictionary = {}
			for s in pt.estr:
				if s.lado == lado and s.tipo == tipo and s.x <= 9.0: st = s
			var frente := -1.0 if lado == 0 else 1.0
			var l0: Dictionary = pt.lugar_perto(lado, "cascudo", st.x, st.y)
			var ini := poe(pt, "cascudo", 1 - lado, st.x + 0.4, st.y + frente * (st.r + 0.5)); ini.hp = 1e6
			var l1: Dictionary = pt.lugar_perto(lado, "cascudo", st.x, st.y)
			var u := poe(pt, "cascudo", lado, l1.x, l1.y); u.hp = 1e6
			var bateu := -1
			for i in 150:
				pt.passo(D.PASSO)
				for e in pt.eventos:
					if bateu < 0 and e.tipo == "corte" and e.de.id == u.id and e.alvo.id == ini.id: bateu = i
				pt.eventos.clear()
			confere("em cima do %s, sem invasor: atrás" % tipo, (l0.y - st.y) * frente < 0 and pt.pode_colocar(lado, "cascudo", l0.x, l0.y), [lado, l0])
			confere("em cima do %s, com invasor: do lado dele e bate logo" % tipo, (l1.y - st.y) * frente > 0 and bateu >= 0 and bateu < 45, [lado, l1, bateu])
	# carta de três solta no campo do rival: nenhuma das três nasce dentro da água da fenda
	for lado in 2:
		var pf = nova(); pf.maos[lado].mao[0] = "fagulhas"; pf.ess[lado] = 10.0
		var l: Dictionary = pf.lugar_perto(lado, "fagulhas", 10.2, 6.5 if lado == 0 else D.H - 6.5)
		pf.joga_carta(lado, 0, l.x, l.y)
		var molhadas := 0
		for u in pf.unid:
			if u.y > D.FY0 and u.y < D.FY1: molhadas += 1
		confere("três na beira da fenda, nenhuma na água", pf.unid.size() == 3 and molhadas == 0, [lado, molhadas])
	# o alvo de agora não é trocado por outro só um pouco mais perto, nem largado na beira do que a fera enxerga
	for lado in 2:
		var s := 1.0 if lado == 0 else -1.0
		var pa = nova(); var u := poe(pa, "cascudo", lado, 9.0, 16.0 + s * 6.0)
		var a1 := poe(pa, "dentuco", 1 - lado, 9.0, 16.0 + s * 3.0); var a2 := poe(pa, "dentuco", 1 - lado, 9.0 + 2.5, 16.0 + s * 6.0)
		u.alvo = a1
		confere("não troca por quem está só um pouco mais perto", pa._escolhe_alvo(u).id == a1.id, lado)
		a2.x = 9.0 + 2.0
		confere("troca por quem está bem mais perto", pa._escolhe_alvo(u).id == a2.id, lado)
		a2.vivo = false; u.y = 16.0 + s * 13.0; a1.y = u.y - s * (D.DEFESA + 0.5)       # o alvo passou meia casa da linha da defesa
		confere("na beira do que enxerga, segura o alvo que já tinha", pa._escolhe_alvo(u).id == a1.id, lado)
		u.alvo = null
		confere("mas não pega um alvo novo de tão longe", pa._escolhe_alvo(u).has("tipo"), lado)
	# quem bate de perto no chão avisa (uma vez) que não alcança quem voa; quem atira para o alto não avisa
	for k in ["cascudo", "coralina"]:
		var pv = nova(); var u := poe(pv, k, 0, 9.0, 23.0); var v := poe(pv, "zunivolt", 1, 9.5, 20.5); v.hp = 1e6; u.hp = 1e6
		var avisos := 0
		for i in 90:
			pv.passo(D.PASSO)
			for e in pv.eventos:
				if e.tipo == "alto" and e.de.id == u.id and e.alvo.id == v.id: avisos += 1
			pv.eventos.clear()
		confere("%s: aviso de quem voa" % k, avisos == (1 if k == "cascudo" else 0), avisos)
	# alvo parado na margem, ao lado da boca da ponte: a fera de perto chega e bate (não fica indo e voltando na boca da ponte)
	for lado in 2:
		var pb = nova(); var yb := func(y: float) -> float: return y if lado == 0 else D.H - y
		var u := poe(pb, "cascudo", lado, 3.01, yb.call(18.0)); var al := poe(pb, "coralina", 1 - lado, 4.74, yb.call(14.68)); u.hp = 1e6; al.hp = 1e6
		var bateu := -1
		for i in 450:
			pb.passo(D.PASSO)
			for e in pb.eventos:
				if bateu < 0 and e.tipo == "corte" and e.de.id == u.id: bateu = i
			pb.eventos.clear()
		confere("alvo na margem ao lado da ponte: chega e bate", bateu >= 0, [lado, u.x, u.y, u.vagaX, u.vagaY])
	# último minuto: duas feras de perto, uma na ponte lateral e outra na central, não ficam paradas se encarando
	for par in [["fagulhas", "cogulinhos"], ["cascudo", "bolhuda"]]:
		for lado in 2:
			var pc = nova(); pc.ponte = 1.0
			var u := poe(pc, par[0], lado, 4.0, 16.0); var al := poe(pc, par[1], 1 - lado, 8.5, 16.0); u.hp = 1e6; al.hp = 1e6
			var bateu := -1
			for i in 240:
				pc.passo(D.PASSO)
				for e in pc.eventos:
					if bateu < 0 and e.tipo == "corte" and ((e.de.id == u.id and e.alvo.id == al.id) or (e.de.id == al.id and e.alvo.id == u.id)): bateu = i
				pc.eventos.clear()
			confere("cada uma numa ponte: uma bate na outra em 8 s", bateu >= 0, [par, lado, u.x, u.y, al.x, al.y])
	# inimiga parada em cima da ponte central (presa, ou lutando com uma aliada): a fera de perto que está na boca da ponte lateral
	# vai pela margem até a boca da central e bate nela (não fica indo e voltando na boca da lateral)
	for k in ["cascudo", "fagulhas", "dentuco"]:
		for lado in 2:
			for q in [[3.42, 17.5, 8.3, 16.0, false], [3.94, 17.5, 8.3, 16.7, false], [3.42, 14.5, 8.3, 15.3, false], [4.0, 16.0, 8.5, 16.0, false], [3.42, 17.5, 8.3, 16.0, true]]:
				var pc = nova(); pc.ponte = 1.0; var yb := func(y: float) -> float: return y if lado == 0 else D.H - y
				var al := poe(pc, "cascudo", 1 - lado, q[2], yb.call(q[3])); al.hp = 1e6
				if q[4]: poe(pc, "cascudo", lado, q[2], yb.call(q[3] + 1.1)).hp = 1e6
				else: al.raiz = 1e9
				var u := poe(pc, k, lado, q[0], yb.call(q[1])); u.hp = 1e6
				var bateu := -1
				for i in 600:
					pc.passo(D.PASSO)
					for e in pc.eventos:
						if bateu < 0 and e.tipo == "corte" and e.de.id == u.id and e.alvo.id == al.id: bateu = i
					pc.eventos.clear()
				confere("inimiga parada na ponte central: chega nela e bate em 20 s", bateu >= 0, [k, lado, q, u.x, u.y])
	# atiradora continua mirando de uma ponte para a outra
	var pd = nova(); pd.ponte = 1.0
	var ud := poe(pd, "coralina", 0, 4.0, 16.0); var ad := poe(pd, "cascudo", 1, 8.5, 16.0)
	confere("atiradora mira de uma ponte para a outra", pd._escolhe_alvo(ud).id == ad.id)
	# Maremoto na beira da fenda, longe de ponte: a fera para na margem (não atravessa a água); na faixa da ponte, atravessa
	for lado in 2:
		var s := 1.0 if lado == 0 else -1.0
		for q in [[9.0, 0.2, false], [7.0, 0.35, false], [9.0, 1.0, false], [3.5, 0.2, true]]:
			var pm2 = nova(); var y0: float = 16.0 - s * (1.0 + q[1])
			var u := poe(pm2, "cascudo", lado, q[0], y0); u.hp = 1e6
			pm2._aplica_feitico({"chave": "maremoto", "lado": 1 - lado, "x": q[0], "y": y0})
			var passou: bool = (u.y - 16.0) * s > 1.0
			confere("Maremoto: só atravessa a fenda pela ponte", passou == q[2] and (u.y <= D.FY0 or u.y >= D.FY1 or q[2]), [lado, q, u.y])
	# Enraizar numa Colmeia (que não bate) também passa
	var pr = nova(); var col := poe(pr, "colmeia", 1, 9.0, 12.0); var esp := poe(pr, "espinheiro", 1, 11.0, 12.0)
	pr._aplica_feitico({"chave": "enraizar", "lado": 0, "x": 10.0, "y": 12.0})
	var prendeu: bool = col.raiz > 0.0 and esp.raiz > 0.0
	for i in 120: pr.passo(D.PASSO)
	confere("Enraizar passa na Colmeia", prendeu and col.raiz <= 0.0 and esp.raiz <= 0.0, [col.raiz, esp.raiz])
	# choque em cadeia: não pula a partir de um alvo que caiu antes de o tiro chegar; pula quando é o próprio tiro que derruba
	for caiu in [true, false]:
		var pe2 = nova(); var alvo := poe(pe2, "fagulhas", 1, 9.0, 12.0); var viz := poe(pe2, "cascudo", 1, 10.0, 12.0)
		alvo.hp = 1.0; alvo.vivo = not caiu
		pe2.projs.append({"x": 9.0, "y": 12.0, "x0": 9.0, "y0": 15.0, "e0": 0.0, "alvo": alvo, "ax": 9.0, "ay": 12.0, "vel": 9.0,
			"dano": 62.0, "el": "eletrico", "lado": 0, "area": 0.0, "soChao": false, "enc": 2, "morto": false})
		pe2._atualiza_projs(D.PASSO)
		var elos := 0
		for e in pe2.eventos:
			if e.tipo == "elo": elos += 1
		confere("choque em cadeia só sai de alvo que estava de pé", (viz.hp < viz.hpMax) == (not caiu) and (elos > 0) == (not caiu), [caiu, viz.hp, elos])
	# o caso do Junior (23/12): Javabrasa mandada pela esquerda, Espinheiro do rival no meio do campo dele: ela ia até ele e acabava no totem da direita
	for lado in 2:
		for esq_j in [true, false]:
			var pj_j = nova()
			var fy_j := func(y: float) -> float: return y if lado == 0 else D.H - y
			poe(pj_j, "espinheiro", 1 - lado, 10.2 if esq_j else 7.8, fy_j.call(10.0)).hp = 1e6
			var jb_j := poe(pj_j, "javabrasa", lado, 4.5 if esq_j else 13.5, fy_j.call(27.0))
			var saiu_j := false; var bateu_j = null
			for i in 30 * 45:
				pj_j.passo(D.PASSO)
				if (jb_j.x > 9.0) == esq_j and jb_j.vivo: saiu_j = true
				for e in pj_j.eventos:
					if e.tipo == "corte" and e.de.id == jb_j.id and bateu_j == null: bateu_j = e.alvo
				pj_j.eventos.clear()
				if bateu_j != null: break
			confere("Javabrasa mandada pela %s (lado %d) fica no flanco dela" % ["esquerda" if esq_j else "direita", lado], not saiu_j, jb_j.x)
			confere("...e bate no totem desse flanco", bateu_j != null and bateu_j.get("tipo", "") == "totem" and (bateu_j.x < 9.0) == esq_j, bateu_j.get("tipo", "?") if bateu_j != null else "nada")
	# construção perto do caminho ainda chama quem só ataca totens
	var pc_j = nova()
	var esp_c := poe(pc_j, "espinheiro", 1, 6.0, 11.0)
	var jc_j := poe(pc_j, "javabrasa", 0, 4.0, 14.5)
	for i in 20: pc_j.passo(D.PASSO)
	confere("construção perto ainda chama a Javabrasa", jc_j.alvo != null and jc_j.alvo.id == esp_c.id)
	# fera comum posta à esquerda do meio vai no totem da esquerda, mesmo com o da direita quase à mesma distância
	var pm_j = nova()
	var cm_j := poe(pm_j, "cascudo", 0, 8.0, 15.0)
	for i in 20: pm_j.passo(D.PASSO)
	confere("fera posta à esquerda do meio mira o totem da esquerda", cm_j.alvo != null and cm_j.alvo.x < 9.0, cm_j.alvo.x if cm_j.alvo != null else -1.0)
	print("defesa: %d certos, %d errados" % [certos, errados]); quit()
