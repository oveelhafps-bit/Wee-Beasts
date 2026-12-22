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
	var p = Partida.new({})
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
	print("defesa: %d certos, %d errados" % [certos, errados]); quit()
