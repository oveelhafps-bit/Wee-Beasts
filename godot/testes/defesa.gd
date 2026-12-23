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
	print("defesa: %d certos, %d errados" % [certos, errados]); quit()
