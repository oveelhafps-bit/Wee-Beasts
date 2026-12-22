## Wee Beasts · regras e simulação de uma partida, e o rival do computador.
## Passado linha a linha do protótipo (prototipo/js/jogo.js e ia.js). A partida anda em passos fixos e só usa o
## sorteio com semente, então a mesma semente repete a mesma partida, aqui e no navegador.
## Nada daqui desenha nem toca som: os acontecimentos que a tela mostra saem em `eventos`, que quem desenha esvazia.
extends RefCounted

const D := preload("res://regras/dados.gd")
const Rng := preload("res://regras/rng.gd")

var demo := false
var quieto := false        # sem eventos de imagem e som (testes e partidas de fundo)
var rede := false
var semente := 0
var rng
var t := 0.0
var resta := D.T_PARTIDA
var fase := "partida"      # partida, alta (último minuto) ou folego (empate na prorrogação)
var fim = null             # {vencedor, motivo} quando acaba
var id := 1
var estr: Array = []
var unid: Array = []
var projs: Array = []
var feit: Array = []
var ess := [D.ESS_INICIO, D.ESS_INICIO]
var maos: Array = []
var baralhos: Array = []
var mare := {"atual": "", "prox": "", "t": D.T_MARE}
var ponte := 0.0
var nv: Array = [1, 1]     # nível das cartas por lado: um número para todas, ou {carta: nível}
var ias: Array = []
var rival = null
var stats := {"cartas": [0, 0], "dano_estr": [0.0, 0.0], "uso": [{}, {}]}
var eventos: Array = []    # o que aconteceu de visível desde a última vez que a tela olhou

## o: {demo, quieto, rede, semente, baralhos: [seu, rival], difs: [d0, d1], rival: dicionário de RIVAIS, niveis: {carta: nível}}
func _init(o: Dictionary = {}) -> void:
	demo = o.get("demo", false)
	quieto = o.get("quieto", false)
	rede = o.get("rede", false)
	semente = o.semente if o.has("semente") else randi()
	rng = Rng.new(semente)
	rival = o.get("rival", null)
	if rival != null:
		var meus := {}
		for k in D.todas():
			meus[k] = int(o.get("niveis", {}).get(k, 1))
		nv = [meus, rival.get("nivel", 1)]
	var b0: Array
	var b1: Array
	if o.has("baralhos"):
		b0 = o.baralhos[0].duplicate(); b1 = o.baralhos[1].duplicate()
	else:
		b0 = D.baralho_rival(rng) if demo else D.BARALHO_PADRAO.duplicate()
		b1 = rival.baralho.duplicate() if rival != null else D.baralho_rival(rng)
	baralhos = [b0, b1]
	maos = [_nova_mao(b0), _nova_mao(b1)]
	var d: Array = o.get("difs", [D.DIFS.normal, D.DIFS[rival.dif] if rival != null else D.DIFS.normal])
	if rival != null and rival.has("regen") and not o.has("difs"):   # rival com essência própria (as DIFS são constantes: copia antes)
		d = [d[0], d[1].duplicate()]
		d[1].regen = float(rival.regen)
	var pressa: float = rival.pressa if rival != null else 0.0
	ias = [{"t": 1.5, "limiar": 6.0, "pressa": 0.0, "dif": d[0]}, {"t": 2.2, "limiar": 6.0 + pressa, "pressa": pressa, "dif": d[1]}]
	mare.atual = D.sorteia_el(null, rng)
	mare.prox = D.sorteia_el(mare.atual, rng)
	for lado in [0, 1]:
		var y_t := 25.5 if lado == 0 else 6.5
		var y_c := 29.0 if lado == 0 else 3.0
		estr.append(_cria_estr(lado, "totem", 3.5, y_t))
		estr.append(_cria_estr(lado, "totem", 14.5, y_t))
		estr.append(_cria_estr(lado, "coracao", 9.0, y_c))

# ---------- utilidades ----------
static func dist(ax: float, ay: float, bx: float, by: float) -> float:
	var dx := ax - bx
	var dy := ay - by
	return sqrt(dx * dx + dy * dy)

static func hyp(a: float, b: float) -> float:
	return sqrt(a * a + b * b)

func _ev(tipo: String, dados: Dictionary = {}) -> void:
	if quieto:
		return
	dados["tipo"] = tipo
	eventos.append(dados)

func _nova_mao(b: Array) -> Dictionary:
	var e := D.embaralha(b.duplicate(), rng)
	return {"mao": e.slice(0, 4), "prox": e[4], "fila": e.slice(5)}

func _cria_estr(lado: int, tipo: String, x: float, y: float) -> Dictionary:
	var tt := tipo == "totem"
	var e := {"id": id, "estr": true, "lado": lado, "tipo": tipo, "x": x, "y": y, "r": 0.95 if tt else 1.25,
		"hp": 1150.0 if tt else 2100.0, "hpMax": 1150.0 if tt else 2100.0, "dano": 40.0 if tt else 50.0,
		"cad": 0.8 if tt else 1.0, "alc": 6.5, "cd": 0.0, "alvo": null, "vivo": true, "flash": 0.0, "treme": 0.0,
		"atord": 0.0, "tTxt": 0.0, "acum": 0.0, "el": "", "voa": false, "predio": false, "casco": 0.0}
	id += 1
	return e

func nv_mult(lado: int, chave: String) -> float:
	var n = nv[lado]
	var nivel: float = float(n) if (n is int or n is float) else float(n.get(D.FILHA_DE.get(chave, chave), 1))
	return 1.0 + D.NIVEL_GANHO * (nivel - 1.0)

func cria_unid(chave: String, lado: int, x: float, y: float) -> Dictionary:
	var c := D.carta(chave)
	var m_n := nv_mult(lado, chave)
	var vida: float = floorf(c.hp * m_n + 0.5)           # Math.round do protótipo
	var u := {"id": id, "chave": chave, "lado": lado, "x": x, "y": y, "py": y, "r": c.r, "hp": vida, "hpMax": vida, "el": c.el,
		"voa": c.voa, "ar": c.ar, "soEstr": c.soEstr, "predio": c.predio, "vida": c.vida, "casco": c.casco,
		"cura": c.cura * m_n, "raioCura": c.raioCura, "tCura": 1.0,
		"dano": c.dano * m_n, "cad": c.cad, "alc": c.alc, "vel": c.vel, "proj": c.proj, "area": c.area,
		"cd": 0.25, "nasce": D.T_NASCE, "pousou": false, "raiz": 0.0, "atord": 0.0, "alvo": null, "tAlvo": 0.0,
		"anda": 0.0, "golpe": 0.0, "flash": 0.0, "tForte": 0.0, "dx": 0.0, "dy": 1.0 if lado else -1.0, "vivo": true,
		"tG": null, "tMov": -1.0, "estr": false}
	id += 1
	return u

func pontos() -> Array:
	var p := [0, 0]
	for s in estr:
		if not s.vivo:
			p[1 - s.lado] += 1
	return p

func vida_total() -> Array:
	var v := [0.0, 0.0]
	for s in estr:
		if s.vivo:
			v[s.lado] += s.hp / s.hpMax
	return v

func pontes_ativas() -> Array:
	var r := []
	for p in D.PONTES:
		if not p.central or ponte >= 1.0:
			r.append(p)
	return r

static func regiao(y: float) -> int:
	return 0 if y < D.FY0 else (2 if y > D.FY1 else 1)

func todos() -> Array:
	return unid + estr

# ---------- colocar cartas ----------
func pode_colocar(lado: int, chave: String, x: float, y: float) -> bool:
	if x < 0.4 or x > D.W - 0.4 or y < 0.4 or y > D.H - 0.4:
		return false
	var c := D.carta(chave)
	if c.feitico:
		return true
	for s in estr:
		if s.vivo and dist(s.x, s.y, x, y) < s.r + c.r * 0.6 + 0.2:
			return false
	if c.predio:
		for u in unid:
			if u.predio and u.vivo and dist(u.x, u.y, x, y) < u.r + c.r:
				return false
	var yy := y if lado == 0 else D.H - y            # na visão de quem joga, o próprio lado fica embaixo
	if yy >= D.FY1 + 0.4:
		return true
	for s in estr:
		if s.lado != lado and s.tipo == "totem" and (s.x < D.W / 2) == (x < D.W / 2):
			return not s.vivo and yy <= D.FY0 - 0.4 and yy >= 9.0   # totem caído abre aquele flanco
	return false

## Cada carta fica sempre num lugar só: mão, próxima ou fila.
func _gira(lado: int, i: int) -> void:
	var m: Dictionary = maos[lado]
	var usada = m.mao[i]
	m.mao[i] = m.prox
	m.prox = m.fila.pop_front()
	m.fila.append(usada)

func joga_carta(lado: int, i: int, x: float, y: float) -> void:
	var chave: String = maos[lado].mao[i]
	var c := D.carta(chave)
	ess[lado] -= c.custo
	stats.cartas[lado] += 1
	stats.uso[lado][chave] = stats.uso[lado].get(chave, 0) + 1
	if c.feitico:
		feit.append({"chave": chave, "lado": lado, "x": x, "y": y, "t": 0.2 if c.curaArea else D.T_FEITICO})
		_ev("som", {"nome": "feitico"})
	else:
		var pos := [[0.0, -0.5], [-0.55, 0.4], [0.55, 0.4]] if c.qtd == 3 else ([[-0.42, 0.0], [0.42, 0.0]] if c.qtd == 2 else [[0.0, 0.0]])
		for p in pos:
			unid.append(cria_unid(chave, lado, clampf(x + p[0], 0.5, D.W - 0.5), clampf(y + p[1], 0.5, D.H - 0.5)))
		_ev("som", {"nome": "chama", "el": c.el})
		_ev("invoca", {"x": x, "y": y, "el": c.el})
	_ev("anel", {"x": x, "y": y, "r0": 0.2, "r1": 1.3, "el": c.el, "dur": 0.35})
	_gira(lado, i)
	_ev("jogou", {"lado": lado, "chave": chave, "x": x, "y": y})

# ---------- dano e quedas ----------
## o: {proj: veio de tiro, ox e oy: de onde veio o golpe}
func causa_dano(e: Dictionary, dano: float, el: String, lado_atk: int, o: Dictionary = {}) -> void:
	if not e.vivo:
		return
	var m := 1.0
	var forte := false
	if el != "" and e.el != "":
		if D.FORTE[el] == e.el:
			m = 1.5; forte = true
		elif D.FORTE[e.el] == el:
			m = 0.75
	if el != "" and el == mare.atual:
		m *= 1.2
	if o.get("proj", false) and e.casco:
		m *= 1.0 - e.casco
	if fase == "folego":                         # último fôlego: os totens racham mais fácil e atiram com metade da força
		if e.estr:
			m *= 1.5
		if el == "" and o.get("proj", false):    # tiro de totem ou de Coração (só eles atiram sem elemento)
			m *= 0.5
	var d := dano * m
	if e.estr:
		stats.dano_estr[lado_atk] += minf(d, e.hp)
		e.treme = 0.18
	e.hp -= d
	e.flash = 0.12
	_ev("dano", {"alvo": e, "valor": d, "forte": forte, "el": el, "lado_atk": lado_atk, "ox": o.get("ox"), "oy": o.get("oy")})
	if e.hp <= 0:
		mata(e, lado_atk)

func mata(e: Dictionary, lado_atk: int) -> void:
	e.vivo = false
	e.hp = 0.0
	if not e.estr:
		_ev("morte", {"alvo": e})
		var filha: String = D.carta(e.chave).divide
		if filha != "":
			for k in [-1.0, 1.0]:
				var n := cria_unid(filha, e.lado, clampf(e.x + k * 0.45, 0.5, D.W - 0.5), e.y)
				n.nasce = 0.3; n.pousou = true
				unid.append(n)
		return
	_ev("queda", {"alvo": e})
	if e.tipo == "coracao":
		encerra(1 - e.lado, "coracao"); return
	if fase == "folego":
		encerra(1 - e.lado, "folego"); return

func encerra(vencedor: int, motivo: String) -> void:
	if fim != null:
		return
	fim = {"vencedor": vencedor, "motivo": motivo}
	_ev("fim", fim)

# ---------- alvo e caminho ----------
func _escolhe_alvo(u: Dictionary):
	var m = null
	var md := 1e9
	if not u.soEstr:
		var visao := maxf(D.VISAO, u.alc + 0.4)
		for e in unid:
			if e.lado == u.lado or not e.vivo or (e.voa and not u.ar):
				continue
			var d := dist(e.x, e.y, u.x, u.y)
			if d < visao and d < md:
				md = d; m = e
		if m != null:
			return m
	else:
		for e in unid:                                # construções contam como alvo para quem só ataca totens
			if e.lado == u.lado or not e.vivo or not e.predio:
				continue
			var d := dist(e.x, e.y, u.x, u.y)
			if d < md:
				md = d; m = e
	for e in estr:
		if e.lado == u.lado or not e.vivo:
			continue
		var d := dist(e.x, e.y, u.x, u.y)
		if d < md:
			md = d; m = e
	return m

## Devolve {x, y}. Nada de Vector2 nas regras: no Godot ele guarda 32 bits e a partida sairia diferente da do navegador.
func _destino(u: Dictionary, a: Dictionary) -> Dictionary:
	if u.voa:
		return {"x": a.x, "y": a.y}
	var ru := regiao(u.y)
	var ra := regiao(a.y)
	if ru == ra:
		return {"x": a.x, "y": a.y}
	var ps := pontes_ativas()
	if ru == 1:                                       # já está numa ponte: segue reto até o outro lado
		var p: Dictionary = ps[0]
		for q in ps:
			if absf(q.x - u.x) < absf(p.x - u.x):
				p = q
		var mm := maxf(0.05, p.w / 2 - u.r * 0.6)
		return {"x": clampf(u.x, p.x - mm, p.x + mm), "y": D.FY0 - 0.3 if ra == 0 else D.FY1 + 0.3}
	var y_perto := D.FY1 + 0.3 if ru == 2 else D.FY0 - 0.3
	var y_longe := D.FY0 - 0.3 if ru == 2 else D.FY1 + 0.3
	var melhor: Dictionary = ps[0]
	var custo := 1e9
	for p in ps:
		var c := hyp(p.x - u.x, y_perto - u.y) + hyp(a.x - p.x, a.y - y_longe)
		if c < custo:
			custo = c; melhor = p
	# já na boca da ponte (em qualquer ponto da largura dela, não só no meio): atravessa reto. Pelo ponto do meio, duas feras
	# lado a lado ficavam se empurrando para sempre, nenhuma a menos de 0,4 dele
	var mm := maxf(0.05, melhor.w / 2 - u.r * 0.6)
	if absf(melhor.x - u.x) <= mm and absf(y_perto - u.y) < 0.4:
		return {"x": u.x, "y": y_longe}
	return {"x": melhor.x, "y": y_perto}

func _prende(u: Dictionary) -> void:
	u.x = clampf(u.x, u.r, D.W - u.r)
	u.y = clampf(u.y, u.r, D.H - u.r)
	if not u.voa and u.y > D.FY0 and u.y < D.FY1:
		var p = null
		for q in pontes_ativas():
			if absf(u.x - q.x) <= q.w / 2 + 0.15:
				p = q; break
		if p != null:
			var mm := maxf(0.05, p.w / 2 - u.r * 0.6)
			u.x = clampf(u.x, p.x - mm, p.x + mm)
		else:
			u.y = D.FY0 if u.py <= D.FY0 else (D.FY1 if u.py >= D.FY1 else (D.FY0 if u.y < (D.FY0 + D.FY1) / 2 else D.FY1))
	u.py = u.y

# ---------- simulação ----------
func _atacar(u: Dictionary, a: Dictionary) -> void:
	u.golpe = 0.18
	if u.proj:
		projs.append({"x": u.x, "y": u.y, "x0": u.x, "y0": u.y, "e0": 0.7 if u.voa else 0.0, "alvo": a, "ax": a.x, "ay": a.y, "vel": 9.0,
			"dano": u.dano, "el": u.el, "lado": u.lado, "area": u.area, "soChao": not u.ar, "enc": int(D.carta(u.chave).encadeia), "morto": false})
		_ev("tiro", {"de": u})
	else:
		_ev("corte", {"de": u, "alvo": a})
		var raio: float = D.carta(u.chave).areaCorpo
		if raio > 0:
			for e in todos():
				if e.id != a.id and e.lado != u.lado and e.vivo and not e.voa and dist(e.x, e.y, a.x, a.y) <= raio + e.r * 0.5:
					causa_dano(e, u.dano, u.el, u.lado, {"ox": u.x, "oy": u.y})
		causa_dano(a, u.dano, u.el, u.lado, {"ox": u.x, "oy": u.y})

func _cura_em_volta(u: Dictionary) -> void:
	for e in unid:
		if e.lado != u.lado or not e.vivo or e.predio or e.hp >= e.hpMax:
			continue
		if dist(e.x, e.y, u.x, u.y) > u.raioCura:
			continue
		e.hp = minf(e.hpMax, e.hp + u.cura)
		_ev("cura", {"alvo": e})

func _atualiza_unid(u: Dictionary, dt: float) -> void:
	if u.flash > 0: u.flash -= dt
	if u.golpe > 0: u.golpe -= dt
	if u.tForte > 0: u.tForte -= dt
	if u.nasce > 0:
		u.nasce -= dt
		if not u.voa and not u.predio and not u.pousou and 1.0 - u.nasce / D.T_NASCE >= 0.55:
			u.pousou = true
			_ev("pouso", {"de": u})
		return
	if u.predio:
		u.hp -= u.hpMax / u.vida * dt
		if u.hp <= 0:
			mata(u, 1 - u.lado); return
	if u.atord > 0:
		u.atord -= dt; return
	var cu := D.carta(u.chave)
	if cu.gera != "":
		u.tG = (cu.tGera * 0.5 if u.tG == null else u.tG) - dt
		if u.tG <= 0:
			u.tG = cu.tGera
			var n := cria_unid(cu.gera, u.lado, u.x, u.y + (0.9 if u.lado else -0.9))
			n.nasce = 0.3
			unid.append(n)
			_ev("anel", {"x": u.x, "y": u.y, "r0": 0.2, "r1": 1.0, "el": u.el, "dur": 0.3})
	if u.dano <= 0:
		return
	if u.raiz > 0: u.raiz -= dt
	if u.cd > 0: u.cd -= dt
	if u.cura:
		u.tCura -= dt
		if u.tCura <= 0:
			u.tCura = 1.0
			_cura_em_volta(u)
	u.tAlvo -= dt
	if u.tAlvo <= 0 or u.alvo == null or not u.alvo.vivo:
		u.alvo = _escolhe_alvo(u)
		u.tAlvo = 0.3
	var a = u.alvo
	if a == null:
		return
	var d: float = dist(a.x, a.y, u.x, u.y) - a.r - u.r
	if d <= u.alc:
		if u.cd <= 0:
			_atacar(u, a)
			u.cd = u.cad
		return
	if u.raiz > 0 or u.predio:
		return
	var w := _destino(u, a)
	var dx: float = w.x - u.x
	var dy: float = w.y - u.y
	var L := hyp(dx, dy)
	if L > 1e-3:
		var v: float = u.vel * (1.25 if u.el == mare.atual else 1.0) * dt
		var p := minf(1.0, v / L)
		u.x += dx * p; u.y += dy * p
		u.dx = dx / L; u.dy = dy / L
		u.anda += v
		u.tMov = t

func _atualiza_estr(s: Dictionary, dt: float) -> void:
	if s.flash > 0: s.flash -= dt
	if s.treme > 0: s.treme -= dt
	if not s.vivo:
		return
	if s.atord > 0:
		s.atord -= dt; return
	if s.cd > 0: s.cd -= dt
	var a = s.alvo
	if a == null or not a.vivo or dist(a.x, a.y, s.x, s.y) - a.r > s.alc:
		a = null
		var md := 1e9
		for e in unid:
			if e.lado == s.lado or not e.vivo:
				continue
			var d: float = dist(e.x, e.y, s.x, s.y) - e.r
			if d <= s.alc and d < md:
				md = d; a = e
		s.alvo = a
	if a != null and s.cd <= 0:
		projs.append({"x": s.x, "y": s.y - 1.2, "x0": s.x, "y0": s.y - 1.2, "e0": 0.0, "alvo": a, "ax": a.x, "ay": a.y, "vel": 11.0,
			"dano": s.dano, "el": "", "lado": s.lado, "area": 0.0, "soChao": false, "enc": 0, "morto": false})
		s.cd = s.cad
		_ev("tiro_estr", {"de": s})

func _atualiza_projs(dt: float) -> void:
	for p in projs:
		var a = p.alvo
		if a != null and a.vivo:
			p.ax = a.x; p.ay = a.y
		var dx: float = p.ax - p.x
		var dy: float = p.ay - p.y
		var L := hyp(dx, dy)
		var v: float = p.vel * dt
		if L > v:
			p.x += dx / L * v; p.y += dy / L * v
			continue
		p.morto = true
		var o := {"proj": true, "ox": p.x0, "oy": p.y0}
		if p.area > 0:
			for e in todos():
				if e.lado == p.lado or not e.vivo or (e.voa and p.soChao):
					continue
				if dist(e.x, e.y, p.ax, p.ay) <= p.area + e.r * 0.5:
					causa_dano(e, p.dano, p.el, p.lado, o)
			_ev("estouro", {"x": p.ax, "y": p.ay, "r": p.area, "el": p.el, "lado": p.lado})
		else:
			if a != null and a.vivo:
				causa_dano(a, p.dano, p.el, p.lado, o)
			_ev("acerto", {"x": p.ax, "y": p.ay, "el": p.el, "lado": p.lado, "voa": a != null and a.voa})
			if p.enc and a != null:                     # choque em cadeia: pula para os mais perto do alvo
				var de: Dictionary = a
				var ja := [a.id]
				for n in p.enc:
					var pr = null
					var md := 2.2
					for e in todos():
						if e.lado == p.lado or not e.vivo or ja.has(e.id):
							continue
						var d := dist(e.x, e.y, de.x, de.y)
						if d < md:
							md = d; pr = e
					if pr == null:
						break
					causa_dano(pr, p.dano * 0.5, p.el, p.lado, o)
					ja.append(pr.id)
					_ev("elo", {"x": de.x, "y": de.y, "x2": pr.x, "y2": pr.y})
					de = pr
	projs = projs.filter(func(q): return not q.morto)

func _aplica_feitico(f: Dictionary) -> void:
	var c := D.carta(f.chave)
	var o := {"ox": f.x, "oy": f.y}
	var m_n := nv_mult(f.lado, f.chave)
	if not quieto:
		id += 1                                   # o protótipo gasta um número aqui quando desenha; mantido igual
	_ev("feitico", {"chave": f.chave, "lado": f.lado, "x": f.x, "y": f.y, "raio": c.raio, "el": c.el})
	if c.curaArea:
		for e in unid:
			if e.lado == f.lado and e.vivo and not e.predio and dist(e.x, e.y, f.x, f.y) <= c.raio + e.r * 0.5:
				e.hp = minf(e.hpMax, e.hp + c.curaArea * m_n)
				_ev("cura", {"alvo": e})
		return
	for e in todos():
		if e.lado == f.lado or not e.vivo:
			continue
		if dist(e.x, e.y, f.x, f.y) > c.raio + e.r * 0.5:
			continue
		if c.raiz:
			if e.estr:
				causa_dano(e, m_n * c.dano * 0.3, c.el, f.lado)
			elif not e.voa:
				e.raiz = c.raiz
				causa_dano(e, m_n * c.dano, c.el, f.lado)
		elif c.empurra:
			causa_dano(e, m_n * c.dano * 0.35 if e.estr else m_n * c.dano, c.el, f.lado, o)
			if not e.estr and not e.voa and not e.predio:
				e.py = e.y
				e.y += (1.0 if e.lado == 0 else -1.0) * c.empurra
				_prende(e)
				e.alvo = null; e.tAlvo = 0.0
		elif c.atordoa:
			e.atord = c.atordoa * 0.5 if e.estr else c.atordoa
			causa_dano(e, m_n * c.dano * 0.35 if e.estr else m_n * c.dano, c.el, f.lado, o)
		else:
			causa_dano(e, m_n * c.dano * 0.35 if e.estr else m_n * c.dano, c.el, f.lado, o)

func _separa() -> void:
	var us := unid
	for i in us.size():
		var a: Dictionary = us[i]
		for j in range(i + 1, us.size()):
			var b: Dictionary = us[j]
			if a.voa != b.voa or (a.predio and b.predio) or (a.soEstr and b.soEstr and a.lado != b.lado):
				continue
			var dx: float = b.x - a.x
			var dy: float = b.y - a.y
			var d := hyp(dx, dy)
			var mn: float = a.r + b.r
			if d >= mn:
				continue
			var nx := dx / d if d > 1e-4 else 1.0
			var ny := dy / d if d > 1e-4 else 0.0
			var ma: float = 1e6 if a.predio else a.r * a.r
			var mb: float = 1e6 if b.predio else b.r * b.r
			var emp := (mn - d) * 0.6
			a.x -= nx * emp * mb / (ma + mb); a.y -= ny * emp * mb / (ma + mb)
			b.x += nx * emp * ma / (ma + mb); b.y += ny * emp * ma / (ma + mb)
		if a.voa or a.predio:
			continue
		for s in estr:
			if not s.vivo:
				continue
			var dx: float = a.x - s.x
			var dy: float = a.y - s.y
			var d := hyp(dx, dy)
			var mn: float = a.r + s.r * 0.9
			if d < mn and d > 1e-4:
				a.x = s.x + dx / d * mn; a.y = s.y + dy / d * mn

## Um passo fixo da partida (D.PASSO). O computador joga pelo lado 1, e pelo 0 também quando é demonstração.
func passo(dt: float) -> void:
	t += dt
	resta -= dt
	if fase == "partida" and resta <= D.T_ALTA:
		fase = "alta"
		_ev("fase", {"fase": fase})
	if fase != "partida":
		ponte = minf(1.0, ponte + dt / 3)
	if resta <= 0:
		if fase != "folego":
			var p := pontos()
			if p[0] != p[1]:
				encerra(0 if p[0] > p[1] else 1, "tempo"); return
			fase = "folego"; resta = D.T_FOLEGO
			_ev("fase", {"fase": fase})
		else:
			var v := vida_total()
			encerra(-1 if absf(v[0] - v[1]) < 0.01 else (0 if v[0] > v[1] else 1), "vida"); return
	var ganho := dt / D.ESS_TEMPO * (1.0 if fase == "partida" else 2.0)
	ess[0] = minf(D.ESS_MAX, ess[0] + ganho * (ias[0].dif.regen if demo else 1.0))
	ess[1] = minf(D.ESS_MAX, ess[1] + ganho * ias[1].dif.regen)
	mare.t -= dt
	if mare.t <= 0:
		mare.atual = mare.prox
		mare.prox = D.sorteia_el(mare.atual, rng)
		mare.t = D.T_MARE
		_ev("mare", {"el": mare.atual})
	if not rede:
		ia_pensa(1, dt)
	if demo:
		ia_pensa(0, dt)
	for f in feit:
		f.t -= dt
		if f.t <= 0:
			_aplica_feitico(f)
			f.feito = true
	feit = feit.filter(func(f): return not f.get("feito", false))
	# por índice e com o tamanho lido a cada volta: quem nasce neste passo (Bolhinha, Zangão) também anda nele, como no protótipo
	var i := 0
	while i < unid.size():
		if unid[i].vivo:
			_atualiza_unid(unid[i], dt)
		i += 1
	for s in estr:
		_atualiza_estr(s, dt)
	_atualiza_projs(dt)
	_separa()
	for u in unid:
		if not u.predio:
			_prende(u)
	unid = unid.filter(func(u): return u.vivo)

# ---------- rival do computador ----------
## Pensa sempre como se o próprio lado fosse o de cima (fy vira o vale quando ele joga embaixo).
## Só usa o sorteio da partida, para a mesma semente repetir as mesmas jogadas.
func ia_pensa(lado: int, dt: float) -> void:
	var ia: Dictionary = ias[lado]
	ia.t -= dt
	if ia.t > 0:
		return
	ia.t = ia.dif.passo * (0.8 + rng.next() * 0.4)
	if rng.next() < ia.dif.erro:
		return
	var fy := func(y: float) -> float: return y if lado == 1 else D.H - y
	var es: float = ess[lado]
	var pode := []
	for i in 4:
		var k: String = maos[lado].mao[i]
		var c := D.carta(k)
		if c.custo <= es:
			pode.append({"k": k, "i": i, "c": c})
	if pode.is_empty():
		return
	var meus := []
	var deles := []
	for u in unid:
		if u.vivo:
			if u.lado == lado: meus.append(u)
			else: deles.append(u)
	var valor := func(u: Dictionary) -> float:
		var c := D.carta(u.chave)
		return c.custo / c.qtd
	var joga := func(o: Dictionary, x: float, yy: float) -> bool:
		x = clampf(x, 0.8, D.W - 0.8)
		var y: float = fy.call(clampf(yy, 0.8, D.H - 0.8))
		if not pode_colocar(lado, o.k, x, y):
			x = clampf(x + (1.8 if x < D.W / 2 else -1.8), 0.8, D.W - 0.8)
			if not pode_colocar(lado, o.k, x, y):
				return false
		joga_carta(lado, o.i, x, y)
		return true

	# 1) feitiço quando compensa
	for o in pode:
		var c: Dictionary = o.c
		if not c.feitico:
			continue
		if c.curaArea:                                   # cura: só quando há bastante vida para devolver
			var melhor_c = null
			var mc := 0.0
			for m in meus:
				if m.predio:
					continue
				var fal := 0.0
				var sx := 0.0
				var sy := 0.0
				var n := 0
				for e in meus:
					if e.predio or dist(e.x, e.y, m.x, m.y) > c.raio * 0.9:
						continue
					fal += minf(c.curaArea, e.hpMax - e.hp); sx += e.x; sy += e.y; n += 1
				if fal > mc:
					mc = fal; melhor_c = {"x": sx / n, "y": sy / n}
			if melhor_c != null and mc >= c.curaArea * 1.3:
				joga_carta(lado, o.i, melhor_c.x, melhor_c.y); return
			continue
		var na_estr: float = c.dano * (0.3 if c.raiz else 0.35) * (1.2 if c.el == mare.atual else 1.0) * (1.5 if fase == "folego" else 1.0)
		for s in estr:
			if s.lado != lado and s.vivo and s.hp <= na_estr:
				joga_carta(lado, o.i, s.x, s.y); return    # totem por um fio
		var melhor = null
		var mv := 0.0
		for centro in deles:
			var v := 0.0
			var cx := 0.0
			var cy := 0.0
			var n := 0
			for e in deles:
				if c.raiz and (e.voa or e.predio):
					continue
				if dist(e.x, e.y, centro.x, centro.y) > c.raio * 0.9:
					continue
				var peso: float
				if c.raiz:                               # a raiz só segura quem anda: quem já parou para brigar vale um quarto
					peso = (1.0 if fy.call(e.y) < D.FY1 else 0.3) * (0.25 if e.tMov < t - 0.2 else 1.0)
				elif c.atordoa:
					peso = minf(1.0, c.dano / e.hp) * 0.8 + (0.45 if fy.call(e.y) < D.FY1 + 2 else 0.15)
				else:
					peso = minf(1.0, c.dano / e.hp) + 0.2
				v += valor.call(e) * (1.4 if D.FORTE[c.el] == e.el else 1.0) * peso
				cx += e.x; cy += e.y; n += 1
			if n and v > mv:
				mv = v; melhor = {"x": cx / n, "y": cy / n}
		if melhor != null and mv >= c.custo * 0.95:
			joga_carta(lado, o.i, melhor.x, melhor.y); return

	# 2) defesa: alguém entrou no meu lado
	var amea := []
	for u in deles:
		if not u.predio and fy.call(u.y) < D.FY1 + 1.5:
			amea.append(u)
	if not amea.is_empty():
		var p = null
		var pv := -1e9
		for u in amea:
			var dmin := 1e9
			for s in estr:
				if s.vivo and s.lado == lado:
					dmin = minf(dmin, dist(s.x, s.y, u.x, u.y))
			var v: float = valor.call(u) * 1.5 - dmin * 0.6 + u.hp / u.hpMax
			if v > pv:
				pv = v; p = u
		var defesa := 0.0
		var forca := 0.0
		for m in meus:
			if not m.soEstr and (not p.voa or m.ar) and dist(m.x, m.y, p.x, p.y) < 5:
				defesa += valor.call(m)
		for u in amea:
			if dist(u.x, u.y, p.x, p.y) < 4:
				forca += valor.call(u)
		if defesa < forca * 0.9:
			var perto := 0
			for u in amea:
				if not u.voa and dist(u.x, u.y, p.x, p.y) < 2.2:
					perto += 1
			var tem_predio := false
			for m in meus:
				if m.predio: tem_predio = true
			var b = null
			var bs := -1e9
			for o in pode:
				var c: Dictionary = o.c
				if c.feitico:
					continue
				var s: float = rng.next() - c.custo * 0.15
				if c.soEstr: s -= 6
				if p.voa and not c.ar: s -= 20
				if D.FORTE[c.el] == p.el: s += 3
				if D.FORTE[p.el] == c.el: s -= 2
				if c.area and perto >= 2: s += 3
				if p.hpMax > 1500 and o.k == "fagulhas": s += 2.5
				if c.predio: s += -8.0 if tem_predio else (3.5 if p.soEstr else 1.0)   # construção atrai quem só ataca totens
				if c.cura: s -= 3
				if c.casco: s += 2.0 if D.carta(p.chave).proj else 0.8
				if s > bs:
					bs = s; b = o
			if b != null and bs > -4:
				var x: float
				var yy: float
				if b.c.predio:
					x = p.x + (9 - p.x) * 0.45
					yy = clampf(fy.call(p.y) - 3.5, 4.5, D.FY0 - 2)
				else:
					x = p.x + (rng.next() - 0.5) * 1.5
					yy = clampf(fy.call(p.y) - (4.5 if b.c.alc > 2 else 2.2), 1.2, D.FY0 - 0.6)
				if joga.call(b, x, yy):
					return

	# 3) ataque: juntou essência, empurra um flanco
	var pressa := fase == "folego"
	if es >= (minf(ia.limiar, 5.0) if pressa or (lado == 1 and unid.is_empty()) else ia.limiar) or es >= 9.6:
		var frente = null
		var f_melhor := -1e9
		for m in meus:                                   # a fera mais avançada (a primeira, se empatar)
			if not m.predio and fy.call(m.y) > 9 and fy.call(m.y) > f_melhor:
				f_melhor = fy.call(m.y); frente = m
		var he = null
		var hd = null
		for s in estr:
			if s.lado != lado and s.tipo == "totem":
				if he == null and s.x < D.W / 2: he = s
				if hd == null and s.x > D.W / 2: hd = s
		var esquerda: bool
		if frente != null:
			esquerda = frente.x < D.W / 2
		else:
			var ve: float = he.hp if he.vivo else 0.0
			var vd: float = hd.hp if hd.vivo else 0.0
			esquerda = rng.next() < 0.5 if ve == vd else ve < vd
			if rng.next() < 0.25:
				esquerda = not esquerda
		var px := 3.5 if esquerda else 14.5
		var aberto: bool = not (he if esquerda else hd).vivo   # totem caído: dá para chamar do outro lado da fenda
		var b = null
		var bs := -1e9
		for o in pode:
			var c: Dictionary = o.c
			if c.feitico:
				continue
			var s: float = rng.next() * 1.5
			if frente != null:
				if c.alc > 2 and not c.predio: s += 3
				if o.k == "fagulhas": s += 1
				if c.cura: s += 3.5 if frente.hpMax >= 800 else 1.5
				if c.casco: s += 2.5 if frente.hpMax < 800 else 0.5
				if c.soEstr: s += 1
				if c.predio: s -= 3
			else:
				if o.k == "pedregao": s += 4
				elif c.soEstr: s += 3
				if c.casco: s += 2
				if c.voa: s += 1
				if c.cura: s -= 3
				if c.predio:
					if c.gera != "":
						var tem_gera := false
						for m in meus:
							if D.carta(m.chave).gera != "": tem_gera = true
						s += -4.0 if tem_gera else 2.5
					else:
						var tem_pr := false
						for m in meus:
							if m.predio: tem_pr = true
						s += 0.5 if (es >= 9.5 and not tem_pr) else -4.0
			if s > bs:
				bs = s; b = o
		if b != null and bs > -2:
			var c: Dictionary = b.c
			var x: float
			var yy: float
			if c.predio:
				x = 9 + (rng.next() - 0.5) * 3; yy = 10.5 + rng.next()
			elif frente != null:
				x = frente.x + (rng.next() - 0.5) * 2
				yy = fy.call(frente.y) - (-1.5 if (c.casco and frente.hpMax < 800) else (3.0 if c.alc > 2 else 1.5))
				if yy > D.FY0 - 0.6:
					yy = minf(yy, 22.5) if (aberto and yy > 17.8) else D.FY0 - 0.6
				yy = maxf(1.5, yy)
			elif aberto and b.k != "pedregao":
				x = px + (rng.next() - 0.5); yy = 18.2 + rng.next() * 2
			elif b.k == "pedregao":
				x = px + rng.next() - 0.5; yy = 9 + rng.next() * 2
			elif c.soEstr or c.voa:
				x = px; yy = D.FY0 - 1.2
			else:
				x = px + (rng.next() - 0.5) * 2; yy = 9 + rng.next() * 3
			if joga.call(b, x, yy):
				ia.limiar = 4 + rng.next() * 2 if pressa else 5 + rng.next() * 3 + ia.pressa
