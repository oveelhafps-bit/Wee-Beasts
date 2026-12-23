## Wee Beasts · regras e simulação de uma partida, e o rival do computador.
## Nasceu do protótipo (prototipo/js/jogo.js e ia.js); desde 22/12 o andar das feras e o jeito dos rivais são só daqui. A partida
## anda em passos fixos e só usa o sorteio com semente, então a mesma semente repete a mesma partida em qualquer aparelho.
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
var na_fila: Array = [null, null]         # por lado: carta pedida um pouco antes da essência, {chave, x, y}; entra sozinha quando der para pagar
var saiu_da_fila: Array = [null, null]    # o que houve com ela, {chave, x, y, i, jogou}, para a tela mostrar (quem mostra esvazia)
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
	maos = [_nova_mao(b0), _nova_mao(b1, rival.get("abertura", []) if rival != null else [])]
	var d: Array = o.get("difs", [D.DIFS.normal, D.DIFS[rival.dif] if rival != null else D.DIFS.normal])
	if rival != null and not o.has("difs"):          # rival com essência, pressa de pensar ou distração próprias (as DIFS são constantes: copia antes)
		d = [d[0], d[1].duplicate()]
		for q in ["regen", "passo", "erro"]:
			if rival.has(q): d[1][q] = float(rival[q])
	var j: Dictionary = D.JEITO.duplicate()
	if rival != null: j.merge(rival.get("jeito", {}), true)
	var t1: float = j.espera
	var fl := 1
	if rival != null:                                # a abertura do rival muda com a semente: o instante e o flanco (o neutro não gasta sorteio)
		t1 = j.espera * (0.7 + rng.next() * 0.6)
		fl = 1 if rng.next() < 0.5 else 0
	ias = [{"t": 1.5, "limiar": 6.0, "dif": d[0], "j": D.JEITO, "viu": {}, "combo": null, "flanco": 0},
		{"t": t1, "limiar": j.inicio, "dif": d[1], "j": j, "viu": {}, "combo": null, "flanco": fl}]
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

## abre: cartas que vêm na primeira mão (as que mostram o jeito do rival logo no começo).
func _nova_mao(b: Array, abre: Array = []) -> Dictionary:
	var e := D.embaralha(b.duplicate(), rng)
	for i in abre.size():
		var k := e.find(abre[i])
		if k > i: e[k] = e[i]; e[i] = abre[i]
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
	var u := {"id": id, "chave": chave, "lado": lado, "veioX": x, "x": x, "y": y, "py": y, "r": c.r, "hp": vida, "hpMax": vida, "el": c.el,
		"voa": c.voa, "ar": c.ar, "soEstr": c.soEstr, "predio": c.predio, "vida": c.vida, "casco": c.casco,
		"cura": c.cura * m_n, "raioCura": c.raioCura, "tCura": 1.0,
		"dano": c.dano * m_n, "cad": c.cad, "alc": c.alc, "vel": c.vel, "proj": c.proj, "area": c.area,
		"cd": 0.25, "nasce": D.T_NASCE, "pousou": false, "raiz": 0.0, "atord": 0.0, "alvo": null, "tAlvo": 0.0,
		"anda": 0.0, "golpe": 0.0, "flash": 0.0, "tForte": 0.0, "dx": 0.0, "dy": 1.0 if lado else -1.0, "vivo": true,
		"tG": null, "tMov": -1.0, "estr": false, "tAlto": 0.0,
		# briga e caminho: está batendo; lugar em volta do alvo (de quem, direção e distância); rumo, quando contornou e quando olhou em
		# volta; espera (negativa: pedindo passagem); passo para o lado que dá a uma aliada; faixa da ponte; e a última posição marcada,
		# para notar que não sai do lugar
		"luta": false, "vagaDe": -1, "vagaX": 0.0, "vagaY": 0.0, "vagaR": 0.0, "mx": 0.0, "my": 0.0, "tVira": -9.0, "rumo": LIVRE, "tRumo": 0.0,
		"espera": 0.0, "abreX": 0.0, "abreY": 0.0, "tAbre": 0.0, "faixa": x, "tFaixa": -9.0, "marcaX": x, "marcaY": y, "tMarca": -9.0}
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

## O lugar permitido mais perto de (x, y). Quem solta a carta no campo do rival quer a fera ali: ela nasce na mesma linha, no ponto mais
## perto em que pode (perto do meio, com só um flanco aberto, é nele). Em cima de um totem ou de uma construção, no espaço livre ao
## lado; se o totem ou o Coração é seu e há um invasor perto dele, do lado do invasor. Devolve {x, y}.
const EM_VOLTA := [6, 5, 7, 4, 8, 3, 9, 2, 10, 1, 11, 0, 12]      # as direções de VOLTA, da mais reta (mesma linha) à mais de lado
func lugar_perto(lado: int, chave: String, x: float, y: float) -> Dictionary:
	x = clampf(x, 0.41, D.W - 0.41); y = clampf(y, 0.41, D.H - 0.41)
	if pode_colocar(lado, chave, x, y): return {"x": x, "y": y}
	# em cima de um totem ou do Coração de quem joga, com um invasor ali: nasce encostada na pedra do lado do invasor, pronta para
	# defender (atrás dela, levava uns 4 segundos dando a volta)
	var c := D.carta(chave)
	for s in estr:
		if not s.vivo or s.lado != lado or dist(s.x, s.y, x, y) >= s.r + c.r * 0.6 + 0.2: continue
		var perto = null
		var dp := 5.0
		for e in unid:
			if e.lado == lado or not e.vivo or e.predio or (e.voa and not c.ar): continue      # só o invasor em quem a carta consegue bater
			var de := dist(e.x, e.y, s.x, s.y)
			if de < dp: dp = de; perto = e
		# só quando o dedo está na pedra ou na metade do lado do invasor: quem solta atrás dela quer a fera atrás
		if perto != null and dp > 0.01 and (dist(s.x, s.y, x, y) < s.r or (x - s.x) * (perto.x - s.x) + (y - s.y) * (perto.y - s.y) >= 0.0):
			var q: float = (s.r + c.r * 0.6 + 0.22) / dp
			var px: float = s.x + (perto.x - s.x) * q
			var py: float = s.y + (perto.y - s.y) * q
			if pode_colocar(lado, chave, px, py): return {"x": px, "y": py}
	var yy := y if lado == 0 else D.H - y
	if yy < D.FY1 + 0.41:
		var aberto := false; var outro := false      # o flanco desta coluna e o do outro lado do meio
		for s in estr:
			if s.lado != lado and s.tipo == "totem":
				if (s.x < D.W / 2) == (x < D.W / 2): aberto = not s.vivo
				else: outro = not s.vivo
		var beira: float = D.FY1 + 0.41
		var bolso := clampf(yy, 9.01, D.FY0 - 0.41)
		var vx: float = D.W / 2 - 0.01 if x >= D.W / 2 else D.W / 2 + 0.01      # a coluna mais perto do flanco vizinho
		if aberto and yy < (D.FY0 + D.FY1) / 2: yy = bolso
		elif not aberto and outro and yy < D.FY0 and absf(x - vx) <= 2.5 and hyp(x - vx, yy - bolso) < beira - yy:
			x = vx; yy = bolso      # perto do meio (quem solta no Coração do rival) o flanco aberto ao lado fica mais perto que a beira da fenda
		else: yy = beira
		y = yy if lado == 0 else D.H - yy
	var frente := 1.0 if lado == 0 else -1.0
	var r := 0.0
	while r < 7.0:
		for i in EM_VOLTA:
			for s: float in [1.0, -1.0]:
				var px: float = x + VOLTA[i][0] * r
				var py: float = y + VOLTA[i][1] * r * s * frente
				if pode_colocar(lado, chave, px, py): return {"x": px, "y": py}
		r += 0.15
	return {"x": x, "y": y}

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
			var uy := clampf(y + p[1], 0.5, D.H - 0.5)
			if not c.voa and uy > D.FY0 and uy < D.FY1: uy = D.FY1 + 0.01 if y >= D.FY1 else D.FY0 - 0.01      # carta de três na beira da fenda: nenhuma nasce com o pé na água
			unid.append(cria_unid(chave, lado, clampf(x + p[0], 0.5, D.W - 0.5), uy))
		_ev("som", {"nome": "chama", "el": c.el})
		_ev("invoca", {"x": x, "y": y, "el": c.el})
	_ev("anel", {"x": x, "y": y, "r0": 0.2, "r1": 1.3, "el": c.el, "dur": 0.35})
	_gira(lado, i)
	_ev("jogou", {"lado": lado, "chave": chave, "x": x, "y": y})

## Pede uma carta que ainda não dá para pagar: fica esperando no lugar escolhido e entra sozinha no passo em que a essência chega.
## Só uma por vez, só se faltar pouco (D.FILA_FALTA) e só onde ela já poderia cair.
func poe_na_fila(lado: int, chave: String, x: float, y: float) -> bool:
	if ess[lado] < D.carta(chave).custo - D.FILA_FALTA or not maos[lado].mao.has(chave) or not pode_colocar(lado, chave, x, y):
		return false
	na_fila[lado] = {"chave": chave, "x": x, "y": y}
	return true

func _anda_fila(lado: int) -> void:
	var q: Dictionary = na_fila[lado]
	var i: int = maos[lado].mao.find(q.chave)
	if i >= 0 and ess[lado] < D.carta(q.chave).custo:
		return
	na_fila[lado] = null
	var l: Dictionary = lugar_perto(lado, q.chave, q.x, q.y)      # o lugar pode ter sido ocupado enquanto ela esperava: entra ao lado
	var ok: bool = i >= 0 and pode_colocar(lado, q.chave, l.x, l.y)
	if ok: joga_carta(lado, i, l.x, l.y)
	saiu_da_fila[lado] = {"chave": q.chave, "x": l.x, "y": l.y, "i": i, "jogou": ok}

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
	_ev("dano", {"alvo": e, "valor": d, "forte": forte, "el": el, "lado_atk": lado_atk, "ox": o.get("ox"), "oy": o.get("oy"), "casco": o.get("proj", false) and e.casco > 0})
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
## O alvo de agora conta como se estivesse APEGO casas mais perto, na distância e nas linhas (a da visão, a da defesa e a beira da fenda):
## entre dois inimigos à mesma distância, ou com um na beira do que ela enxerga, a fera ficava trocando de alvo a cada olhada.
const APEGO := 0.8
const PUXA := 6.0             # até onde uma construção chama a fera que só ataca totens
const FLANCO := 4.0           # quanto o totem do outro flanco fica "mais longe" para a fera mandada por este
func _escolhe_alvo(u: Dictionary):
	var m = null
	var md := 1e9
	var fica: int = u.alvo.id if u.alvo != null and u.alvo.vivo and not u.alvo.estr else -1
	# em casa, defende antes de sair: quem nascia atrás do totem não via o inimigo batendo no Coração e passava reto
	var em_casa: bool = not u.predio and (u.y if u.lado == 0 else D.H - u.y) >= D.FY1 - (APEGO if fica >= 0 and not u.alvo.predio else 0.0)
	if not u.soEstr:
		var visao := maxf(D.VISAO, u.alc + 0.4)
		var outra_ponte: bool = not u.voa and u.alc <= 1.0 and regiao(u.y) == 1      # de perto e em cima de uma ponte
		var alto = null      # quem voa mais perto e ela não alcança
		var dalto := 1e9
		for e in unid:
			if e.lado == u.lado or not e.vivo:
				continue
			var d := dist(e.x, e.y, u.x, u.y)
			var folga := APEGO if e.id == fica else 0.0
			var ate := D.DEFESA if em_casa and (e.y if u.lado == 0 else D.H - e.y) >= D.FY1 - folga else visao
			if outra_ponte and not e.voa and regiao(e.y) == 1 and _ponte_perto(e.x) != _ponte_perto(u.x):
				continue                                  # cada uma numa ponte: não dá para chegar nela por cima da água
			if e.voa and not u.ar:
				if d < 3.0 and d < dalto: dalto = d; alto = e      # só avisa com quem voa de fato por perto
				continue
			if d - folga < maxf(ate, visao) and d - folga < md:
				md = d - folga; m = e
		# passa por baixo de quem voa sem poder bater: a tela avisa (uma vez a cada tanto por fera)
		if alto != null and dalto < md and t >= u.tAlto and not u.predio:
			u.tAlto = t + 8.0
			_ev("alto", {"de": u, "alvo": alto})
		if m != null:
			return m
	else:
		if em_casa:
			for e in unid:
				var folga := APEGO if e.id == fica else 0.0
				if e.lado == u.lado or not e.vivo or e.predio or (e.voa and not u.ar) or (e.y if u.lado == 0 else D.H - e.y) < D.FY1 - folga: continue
				var d := dist(e.x, e.y, u.x, u.y) - folga
				if d < D.DEFESA_PERTO and d < md:
					md = d; m = e
			if m != null: return m
		for e in unid:                                # construções contam como alvo para quem só ataca totens, mas só de perto:
			if e.lado == u.lado or not e.vivo or not e.predio:      # de qualquer distância, uma construção no meio arrastava para o outro flanco a fera mandada por este
				continue
			var d := dist(e.x, e.y, u.x, u.y)
			if d < PUXA + (APEGO if e.id == fica else 0.0) and d < md:
				md = d; m = e
		if m != null: return m
	# entre os totens, o do flanco por onde a fera foi mandada vale como se estivesse mais perto: quem você põe na esquerda ataca pela esquerda
	var meu_flanco := 0 if absf(u.veioX - D.W / 2) < 1.0 else signi(int(signf(u.veioX - D.W / 2)))
	for e in estr:
		if e.lado == u.lado or not e.vivo:
			continue
		var d := dist(e.x, e.y, u.x, u.y)
		if e.tipo == "totem" and meu_flanco != 0 and signf(e.x - D.W / 2) != meu_flanco: d += FLANCO
		if d < md:
			md = d; m = e
	return m

## O x da ponte ativa mais perto de x.
func _ponte_perto(x: float) -> float:
	var m: float = D.PONTES[0].x
	for q in pontes_ativas():
		if absf(x - q.x) < absf(x - m): m = q.x
	return m

## Lugar em volta do alvo. Quem ataca o mesmo alvo se espalha num círculo em volta dele (os de perto encostados, os de longe no
## alcance): cada fera fica com o ponto livre mais perto de onde já está. Todas indo para o centro do alvo faziam fila atrás da
## primeira ou se amontoavam. Só raiz quadrada e contas simples: seno e cosseno mudam na última casa de um aparelho para outro.
const VOLTA := [[1.0, 0.0], [0.9659258262890683, 0.25881904510252074], [0.8660254037844387, 0.5], [0.7071067811865476, 0.7071067811865476],
	[0.5, 0.8660254037844387], [0.25881904510252074, 0.9659258262890683], [0.0, 1.0], [-0.25881904510252074, 0.9659258262890683], [-0.5, 0.8660254037844387],
	[-0.7071067811865476, 0.7071067811865476], [-0.8660254037844387, 0.5], [-0.9659258262890683, 0.25881904510252074], [-1.0, 0.0]]      # cosseno e seno de 0 a 180 graus, de 15 em 15
const AFASTA := 0.35          # fera de perto para a esta distância a mais do corpo de outra fera: sem isso a grande cobria a pequena e não se via a briga
const CORPO := 1.2            # o corpo desenhado é mais largo que o raio: espaço que cada fera pede em volta do alvo, em raios
func _acha_vaga(u: Dictionary, a: Dictionary) -> void:
	var raio: float = a.r + u.r + u.alc * (0.5 if u.alc < 1.0 else 0.94) + (AFASTA if u.alc < 1.0 and not a.estr else 0.0)
	var bx: float = u.x - a.x
	var by: float = u.y - a.y
	var L := hyp(bx, by)
	if L < 1e-3:
		bx = 0.0; by = 1.0 if u.lado == 0 else -1.0; L = 1.0
	bx /= L; by /= L
	var os := []                                      # quem já tem lugar em volta dele: [x, y, raio]; quem está batendo vale onde está
	var pende := 0.0                                  # de que lado (esquerda ou direita do caminho) há mais gente
	for e in unid:
		if e.vagaDe != a.id or e.id == u.id or e.lado != u.lado or e.voa != u.voa or not e.vivo:
			continue
		if not e.luta and dist(e.x, e.y, a.x, a.y) - e.r > L - u.r + 0.1:
			continue                                      # quem está mais longe do alvo não segura o lugar de quem chega antes
		var ex: float = e.x if e.luta else a.x + e.vagaX * e.vagaR
		var ey: float = e.y if e.luta else a.y + e.vagaY * e.vagaR
		os.append([ex, ey, e.r])
		pende += bx * (ey - a.y) - by * (ex - a.x)
	var margem: bool = not u.voa and regiao(a.y) != 1      # alvo na margem: o lugar em volta dele nunca fica em cima da ponte (ela ia e voltava na boca)
	var foge: bool = a.get("tMov", -9.0) > t - 0.2      # alvo andando: pega o lugar mais perto, sem dar volta
	if u.vagaDe == a.id and u.vagaX * bx + u.vagaY * by > (0.9 if foge else 0.0):
		var vx: float = a.x + u.vagaX * raio
		var vy: float = a.y + u.vagaY * raio
		if _cabe(u, vx, vy) and not (margem and regiao(vy) == 1) and _vaga_livre(u, vx, vy, os, 1.1):
			u.vagaR = raio
			return                                        # a dela continua boa
	var meia: bool = not u.voa and regiao(a.y) == 1    # alvo em cima da ponte: só dá para chegar por este lado
	var s0 := -1.0 if pende > 0.0 else 1.0
	for folga: float in ([1.02] if foge else [CORPO, 1.02]):
		var chao := [false, false]                    # de cada lado: já passou por chão bom; se depois dele vem água, totem ou beirada, fecha
		var fecha := [false, false]
		for k in (6 if meia else 13):
			for s: float in [s0, -s0]:
				var il := 0 if s > 0.0 else 1
				if fecha[il]:
					continue
				var cx: float = bx * VOLTA[k][0] - by * VOLTA[k][1] * s
				var cy: float = by * VOLTA[k][0] + bx * VOLTA[k][1] * s
				if not _cabe(u, a.x + cx * raio, a.y + cy * raio) or (margem and regiao(a.y + cy * raio) == 1):
					fecha[il] = chao[il]
					continue
				chao[il] = true
				if k == 0: chao[1 - il] = true
				if _vaga_livre(u, a.x + cx * raio, a.y + cy * raio, os, folga):
					u.vagaDe = a.id; u.vagaX = cx; u.vagaY = cy; u.vagaR = raio
					return
				if k == 0 or k == 12:
					break
	u.vagaDe = -1                                     # roda cheia: vai chegando por trás de quem está batendo

func _vaga_livre(u: Dictionary, x: float, y: float, os: Array, folga: float) -> bool:
	for o in os:
		var mn: float = (u.r + o[2]) * folga
		if (x - o[0]) * (x - o[0]) + (y - o[1]) * (y - o[1]) < mn * mn:
			return false
	return true

## A fera cabe neste ponto do chão: dentro do vale, fora da água (só em cima de uma ponte) e fora de totens e Corações.
func _cabe(u: Dictionary, x: float, y: float) -> bool:
	if x < u.r or x > D.W - u.r or y < u.r or y > D.H - u.r:
		return false
	if u.voa:
		return true
	if y > D.FY0 and y < D.FY1:
		for q in D.PONTES:
			if (not q.central or ponte >= 1.0) and absf(x - q.x) <= maxf(0.05, q.w / 2 - u.r * 0.6) + 0.02:
				return true
		return false
	for s in estr:
		if s.vivo and dist(s.x, s.y, x, y) < (s.r + u.r) * 0.9:
			return false
	return true

## Rumo livre mais perto do desejado: contorna quem está parado no caminho (aliadas, construções, totens e o próprio alvo) em vez
## de empurrar. Guarda a direção em u.mx e u.my e devolve o que achou.
enum {LIVRE, CONTORNA, SEM_PASSAGEM}
var _ob: Array = []             # o que está perto de quem anda: [x e y em relação a ela, raios somados, distância]
func _rumo(u: Dictionary, gx: float, gy: float, a: Dictionary) -> int:
	var dx: float = gx - u.x
	var dy: float = gy - u.y
	var L := hyp(dx, dy)
	if L < 0.02:
		return SEM_PASSAGEM
	var px: float = u.mx                              # o rumo de antes
	var py: float = u.my
	dx /= L; dy /= L
	u.mx = dx; u.my = dy
	_ob.clear()
	var tapado := false
	for e in unid:
		var ox: float = e.x - u.x
		if ox > 2.7 or ox < -2.7:
			continue
		var oy: float = e.y - u.y
		if oy > 2.7 or oy < -2.7 or e.voa != u.voa or e.id == u.id or not e.vivo:
			continue
		if e.lado != u.lado:                          # inimiga que não é o alvo: força a passagem, como sempre
			if e.id != a.id:
				continue
		elif u.soEstr and e.r < u.r * 0.8:            # o tanque e a investida abrem caminho entre as aliadas menores
			continue
		elif e.tMov > t - 0.07 and e.dx * dx + e.dy * dy > 0.5 and e.vel >= u.vel * 0.9:
			continue                                      # vai para o mesmo lado e não é mais lenta: andam juntas
		var ro: float = e.r + u.r
		var d := hyp(ox, oy)
		if d > ro + 1.1:
			continue
		_ob.append([ox, oy, ro, d])
		if _no_caminho(ox, oy, ro, dx, dy, L):
			tapado = true
	if not u.voa:
		for s in estr:
			if not s.vivo:
				continue
			var ox: float = s.x - u.x
			var oy: float = s.y - u.y
			var ro: float = s.r * 0.9 + u.r
			var d := hyp(ox, oy)
			if d > ro + 1.1:
				continue
			_ob.append([ox, oy, ro, d])
			if _no_caminho(ox, oy, ro, dx, dy, L):
				tapado = true
	if not tapado:
		return LIVRE
	var melhor := -9.0
	var achou := false
	var firme: bool = t - u.tVira < 0.5                # já está contornando: prefere seguir por onde ia, sem ziguezague
	for o in _ob:                                     # rente a cada um dos que estão perto, pela esquerda e pela direita
		var d: float = maxf(o[3], 1e-3)
		var sb: float = minf(1.0, o[2] * 1.03 / d)
		var cb := sqrt(1.0 - sb * sb)
		var ux: float = o[0] / d
		var uy: float = o[1] / d
		for s: int in [1, -1]:
			var cx := ux * cb - uy * sb * s
			var cy := uy * cb + ux * sb * s
			var nota: float = cx * dx + cy * dy
			if nota < -0.5:
				continue
			if firme:
				var segue := cx * px + cy * py
				if segue < -0.3:                          # voltar por onde veio é sinal de que não há passagem: melhor esperar
					continue
				nota += 0.6 * segue
			if nota <= melhor or not _cabe(u, u.x + cx * 0.35, u.y + cy * 0.35):
				continue
			var bom := true
			for q in _ob:
				if not is_same(q, o) and _no_caminho(q[0], q[1], q[2] * 0.98, cx, cy, 1.4):
					bom = false; break
			if bom:
				melhor = nota; achou = true; u.mx = cx; u.my = cy
	if achou:
		u.tVira = t
		return CONTORNA
	return SEM_PASSAGEM

## O caminho reto na direção (cx, cy), por L casas, encosta em quem está em (ox, oy) com raios somados ro?
static func _no_caminho(ox: float, oy: float, ro: float, cx: float, cy: float, L: float) -> bool:
	var ao := ox * cx + oy * cy
	if ao <= 0.0:
		return false
	if ao > L:                                        # fica depois do fim: só atrapalha se o fim cair em cima dele
		return (ox - cx * L) * (ox - cx * L) + (oy - cy * L) * (oy - cy * L) < ro * ro * 0.9
	return absf(ox * cy - oy * cx) < ro * 0.96

## Um passo do andar: vai para o seu lugar em volta do alvo (ou para a sua faixa da ponte, se ele está do outro lado da fenda),
## contornando quem está parado. Sem passagem, espera um instante e depois pede licença: as aliadas chegam para o lado.
func _anda(u: Dictionary, a: Dictionary, dt: float) -> void:
	var gx: float = a.x
	var gy: float = a.y
	var ru := regiao(u.y)
	var ra := regiao(a.y)
	# alvo em cima da ponte e ela já na boca dessa mesma ponte: vai direto nele, como se já estivesse em cima também
	if not u.voa and ru != ra and not (ra == 1 and absf(u.y - (D.FY0 + D.FY1) / 2) < 1.6 and _cabe(u, u.x, (D.FY0 + D.FY1) / 2) and _ponte_perto(a.x) == _ponte_perto(u.x)):
		var w := _destino(u, a)
		gx = w.x; gy = w.y
	elif u.vagaDe == a.id:
		gx += u.vagaX * u.vagaR; gy += u.vagaY * u.vagaR
	var v := _vel(u) * dt
	if t - u.tMarca > 0.7:                            # quase não saiu do lugar em 0,7 s: também pede licença
		if t - u.tMarca < 0.8 and dist(u.x, u.y, u.marcaX, u.marcaY) < u.vel * 0.17:
			u.espera = -0.6
		u.marcaX = u.x; u.marcaY = u.y; u.tMarca = t
	var falta := hyp(gx - u.x, gy - u.y)
	if u.espera >= 0.0:
		if t >= u.tRumo:                              # olha em volta umas 12 vezes por segundo, não a cada passo
			u.rumo = _rumo(u, gx, gy, a); u.tRumo = t + 0.075
		elif u.rumo == LIVRE and falta > 1e-3:
			u.mx = (gx - u.x) / falta; u.my = (gy - u.y) / falta
		if u.rumo == SEM_PASSAGEM:
			u.espera += dt
			if u.espera > 0.4: u.espera = -0.6
			return
		u.espera = maxf(0.0, u.espera - dt)
	else:
		u.espera = minf(0.0, u.espera + dt); u.tRumo = 0.0
		if falta > 1e-3: u.mx = (gx - u.x) / falta; u.my = (gy - u.y) / falta
		_pede_passagem(u)
	# vira aos poucos: a direção nova entra em uns três passos, para o caminho não quebrar em quinas
	var dx: float = u.dx * 0.55 + u.mx * 0.45
	var dy: float = u.dy * 0.55 + u.my * 0.45
	var L := hyp(dx, dy)
	if L < 0.3:                                       # quase meia-volta: vira de uma vez
		dx = u.mx; dy = u.my; L = 1.0
	u.dx = dx / L; u.dy = dy / L
	v = minf(v, falta)
	u.x += u.dx * v; u.y += u.dy * v
	u.anda += v
	u.tMov = t

## As aliadas encostadas na frente dela dão um passo para o lado em que já estão (veja tAbre em _atualiza_unid).
func _pede_passagem(u: Dictionary) -> void:
	for e in unid:
		if e.lado != u.lado or e.id == u.id or e.voa != u.voa or e.predio or not e.vivo:
			continue
		var ox: float = e.x - u.x
		var oy: float = e.y - u.y
		if ox * u.mx + oy * u.my <= 0.0 or hyp(ox, oy) > e.r + u.r + 0.4:
			continue
		var s := 1.0 if u.mx * oy - u.my * ox >= 0.0 else -1.0
		e.abreX = -u.my * s; e.abreY = u.mx * s; e.tAbre = 0.35

## Atiradoras e voadoras paradas uma atrás da outra abrem em linha: quem está tapada por outra vai aos poucos para o lado.
func _abre_fila(u: Dictionary) -> void:
	for e in unid:
		if e.lado != u.lado or e.id == u.id or e.voa != u.voa or not e.luta or not e.vivo:
			continue
		var mn: float = u.r + e.r
		var ox: float = u.x - e.x
		if absf(ox) > mn * 1.15 or absf(u.y - e.y) > mn * 1.7:
			continue
		u.abreX = 0.5 if ox > 0.0 or (ox == 0.0 and u.id > e.id) else -0.5
		u.abreY = 0.0; u.tAbre = 0.32
		return

## Para onde ir quando o alvo está do outro lado da fenda: a boca da ponte, na faixa escolhida, e depois reto até a outra margem.
## Devolve {x, y}. Nada de Vector2 nas regras: no Godot ele guarda 32 bits e a partida sairia diferente da do navegador.
func _destino(u: Dictionary, a: Dictionary) -> Dictionary:
	var ru := regiao(u.y)
	var ra := regiao(a.y)
	if t - u.tFaixa > 0.3:
		_escolhe_faixa(u, a, ru, ra)
	if ru == 1:                                       # já está numa ponte: segue reto até o outro lado
		return {"x": u.faixa, "y": D.FY0 - 0.3 if ra == 0 else D.FY1 + 0.3}
	var y_perto := D.FY1 + 0.3 if ru == 2 else D.FY0 - 0.3
	if absf(y_perto - u.y) < 0.6 and _cabe(u, u.x, (D.FY0 + D.FY1) / 2) and (ra != 1 or _ponte_perto(a.x) == _ponte_perto(u.x)):      # na boca da ponte: atravessa (se o alvo está em cima de outra ponte, não)
		return {"x": u.faixa, "y": D.FY0 - 0.3 if ru == 2 else D.FY1 + 0.3}
	return {"x": u.faixa, "y": y_perto}

## A ponte de menor caminho e, nela, a faixa (o x) por onde atravessar: perto do caminho reto e sem aliada parada na frente.
func _escolhe_faixa(u: Dictionary, a: Dictionary, ru: int, ra: int) -> void:
	u.tFaixa = t
	var ps := pontes_ativas()
	var p: Dictionary = ps[0]
	var vai := -1.0 if ru == 2 or (ru == 1 and ra == 0) else 1.0      # para que lado do vale ela atravessa
	var y_perto := D.FY1 + 0.3 if vai < 0.0 else D.FY0 - 0.3
	var y_longe := D.FY0 - 0.3 if vai < 0.0 else D.FY1 + 0.3
	var reto: float = u.x
	if ru == 1:
		for q in ps:
			if absf(q.x - u.x) < absf(p.x - u.x):
				p = q
	else:
		var custo := 1e9
		for q in ps:
			var c := hyp(q.x - u.x, y_perto - u.y) + hyp(a.x - q.x, a.y - y_longe)
			if ra == 1 and q.x != _ponte_perto(a.x): continue      # alvo em cima de uma ponte: só se chega nele pela boca dela
			if c < custo:
				custo = c; p = q
		var f := clampf(absf(y_perto - u.y) / maxf(0.1, absf(a.y - u.y)), 0.0, 1.0)
		reto = u.x + (a.x - u.x) * f
	var mm := maxf(0.05, p.w / 2 - u.r * 0.6)
	reto = clampf(reto, p.x - mm, p.x + mm)
	if u.r >= 0.7:                                    # as grandes vão pelo meio: não sobra faixa ao lado delas
		u.faixa = p.x
		return
	var outras := []                                  # aliadas na ponte ou chegando nela, dali para a frente
	for e in unid:
		if e.lado == u.lado and e.id != u.id and not e.voa and e.vivo and e.y > D.FY0 - 1.5 and e.y < D.FY1 + 1.5 and absf(e.x - p.x) < 1.6 and (e.y - u.y) * vai > -0.3:
			outras.append(e)
	# duas faixas, uma de cada lado do meio: quem vai na frente deixa lugar para outra lutar do lado dela
	var melhor := 1e9
	for k: float in [-1.0, -0.75, 0.75, 1.0]:
		var x: float = p.x + mm * k
		var c := absf(x - reto) * 0.6
		for e in outras:
			var falta: float = e.r + u.r - absf(e.x - x)
			if falta > 0.03: c += (1.0 if e.luta or e.espera != 0.0 else 0.35) + falta
		if c < melhor - 1e-6:
			melhor = c; u.faixa = x

func _prende(u: Dictionary) -> void:
	u.x = clampf(u.x, u.r, D.W - u.r)
	u.y = clampf(u.y, u.r, D.H - u.r)
	if not u.voa and u.y > D.FY0 and u.y < D.FY1:
		var p: Dictionary = D.PONTES[0]
		for q in D.PONTES:
			if (not q.central or ponte >= 1.0) and absf(u.x - q.x) < absf(u.x - p.x):
				p = q
		var mm := maxf(0.05, p.w / 2 - u.r * 0.6)
		if (u.py > D.FY0 and u.py < D.FY1) or absf(u.x - p.x) <= mm + 0.06:      # já vinha pela ponte: um empurrão não joga na água
			u.x = clampf(u.x, p.x - mm, p.x + mm)
		else:                                             # na beira da fenda: escorrega por ela até a boca da ponte
			u.y = D.FY0 - 0.01 if u.py <= D.FY0 else D.FY1 + 0.01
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
	if u.raiz > 0: u.raiz -= dt      # antes da saída de quem não bate: na Colmeia a raiz também passa
	if u.dano <= 0:
		return
	if u.cd > 0: u.cd -= dt
	if u.tAbre > 0: u.tAbre -= dt
	if u.cura:
		u.tCura -= dt
		if u.tCura <= 0:
			u.tCura = 1.0
			_cura_em_volta(u)
	u.tAlvo -= dt
	if u.tAlvo <= 0 or u.alvo == null or not u.alvo.vivo:
		var antes: int = u.alvo.id if u.alvo != null else -1
		u.alvo = _escolhe_alvo(u)
		if u.alc > 1.0 and u.cd < D.T_MIRA and u.alvo != null and u.alvo.id != antes: u.cd = D.T_MIRA      # alvo novo: aponta antes de atirar
		u.tAlvo = 0.3
		if u.alvo == null:
			u.vagaDe = -1
		elif not u.predio:
			if not (u.luta and u.vagaDe == u.alvo.id):
				_acha_vaga(u, u.alvo)
			elif u.alc > 1.0:
				_abre_fila(u)
	var a = u.alvo
	if a == null:
		u.luta = false
		return
	var da := dist(a.x, a.y, u.x, u.y)
	u.luta = da - a.r - u.r <= u.alc + (AFASTA if u.alc < 1.0 and not a.estr else 0.0)
	if u.luta:
		u.vagaDe = a.id; u.espera = 0.0
		if not u.predio and da > 1e-3:
			u.dx = (a.x - u.x) / da; u.dy = (a.y - u.y) / da      # de frente para quem ela bate
		if u.cd <= 0:
			_atacar(u, a)
			u.cd = u.cad
		if u.raiz > 0:
			return
		if u.tAbre > 0.0:                               # uma aliada quer passar: um passo para o lado, sem parar de bater
			_passinho(u, u.abreX, u.abreY, u.vel * 0.8 * dt)
		elif u.alc <= 1.0 and not a.estr and a.tMov > t - 0.1 and u.cd < u.cad * 0.7 and (a.x - u.x) * a.dx + (a.y - u.y) * a.dy > -0.2:
			_passinho(u, a.dx, a.dy, minf(_vel(u), _vel(a)) * dt)      # o alvo vai embora andando: vai junto, em vez de ficar e correr atrás a cada golpe
		return
	if u.raiz > 0 or u.predio:
		return
	_anda(u, a, dt)

## Velocidade de agora: as feras do elemento da maré andam 25% mais.
func _vel(u: Dictionary) -> float:
	return u.vel * (1.25 if u.el == mare.atual else 1.0)

## Anda um pouco na direção dada sem deixar de bater, se couber ali.
func _passinho(u: Dictionary, dx: float, dy: float, q: float) -> void:
	if _cabe(u, u.x + dx * q, u.y + dy * q):
		u.x += dx * q; u.y += dy * q; u.anda += q; u.tMov = t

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
			if e.y - s.y > 7.5 or s.y - e.y > 7.5 or e.lado == s.lado or not e.vivo:      # o alcance mais o maior raio não passam de 7,5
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
			var chegou: bool = a != null and a.vivo      # lido antes do dano: a cadeia sai quando é o próprio tiro que derruba o alvo
			if chegou:
				causa_dano(a, p.dano, p.el, p.lado, o)
			_ev("acerto", {"x": p.ax, "y": p.ay, "el": p.el, "lado": p.lado, "voa": a != null and a.voa})
			if p.enc and chegou:                     # choque em cadeia: pula para os mais perto do alvo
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
				var na_ponte := false                 # fora da faixa de uma ponte o empurrão não atravessa a fenda: para na margem de onde veio
				for q in pontes_ativas():
					if absf(e.x - q.x) <= maxf(0.05, q.w / 2 - e.r * 0.6) + 0.06: na_ponte = true
				if not na_ponte:
					if e.py <= D.FY0 and e.y > D.FY0: e.y = D.FY0 - 0.01
					elif e.py >= D.FY1 and e.y < D.FY1: e.y = D.FY1 + 0.01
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
		var x: float = a.x
		var y: float = a.y
		for j in range(i + 1, us.size()):
			var b: Dictionary = us[j]
			var dx: float = b.x - x
			if dx > 1.7 or dx < -1.7:                     # os dois maiores raios somam 1,6: quase todos os pares param aqui
				continue
			var dy: float = b.y - y
			if dy > 1.7 or dy < -1.7 or a.voa != b.voa or (a.predio and b.predio) or (a.soEstr and b.soEstr and a.lado != b.lado):
				continue
			var d := hyp(dx, dy)
			var mn: float = a.r + b.r
			if d >= mn:
				continue
			var nx := dx / d if d > 1e-4 else 1.0
			var ny := dy / d if d > 1e-4 else 0.0
			var ma: float = 1e6 if a.predio else a.r * a.r
			var mb: float = 1e6 if b.predio else b.r * b.r
			if a.lado == b.lado and a.luta != b.luta:      # quem está batendo segura o lugar; a aliada que chega é que cede
				if a.luta: ma *= 6.0 if b.espera >= 0.0 and not b.soEstr else 1.0
				else: mb *= 6.0 if a.espera >= 0.0 and not a.soEstr else 1.0
			var emp := (mn - d) * 0.6
			x -= nx * emp * mb / (ma + mb); y -= ny * emp * mb / (ma + mb)
			b.x += nx * emp * ma / (ma + mb); b.y += ny * emp * ma / (ma + mb)
		a.x = x; a.y = y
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
	for lado in 2:
		if na_fila[lado] != null: _anda_fila(lado)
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
## Cada rival joga do seu jeito: os números de `jeito` (JEITO e RIVAIS em dados.gd) mudam quando ataca, como se defende, para que
## guarda essência e em que se atrapalha. Com o jeito neutro (testes e demonstração) nenhum deles pesa.
func ia_pensa(lado: int, dt: float) -> void:
	var ia: Dictionary = ias[lado]
	var j: Dictionary = ia.j
	ia.t -= dt
	if ia.t > 0:
		return
	ia.t = ia.dif.passo * (0.8 + rng.next() * 0.4)
	if rng.next() < ia.dif.erro:
		return
	var es: float = ess[lado]
	var meus := []
	var deles := []
	for u in unid:
		if u.vivo:
			if u.lado == lado: meus.append(u)
			elif _ia_viu(ia, j, u, _fy(lado, u.y)): deles.append(u)
	var pode := []
	for i in 4:
		var k: String = maos[lado].mao[i]
		var c := D.carta(k)
		if c.custo <= es:
			pode.append({"k": k, "i": i, "c": c})
	if pode.is_empty():
		return
	if _ia_feitico(lado, ia, j, pode, meus, deles):
		return
	var investe: bool = j.investe > 0.0 and fase != "folego" and t - ia.get("atq", 0.0) > j.investe      # faz tempo que só se defende: junta essência e ataca
	if investe and not ia.get("inv", false): ia.tInv = t
	if investe and t - ia.tInv > j.investeTeto:      # o modo tem prazo: passou sem sair ataque, volta a defender e o relógio recomeça
		investe = false; ia.atq = t
	ia.inv = investe
	if investe and _ia_perigo(lado, deles): investe = false      # fera inimiga chegando ou batendo num totem ou no Coração dele: a defesa volta
	ia.solta = investe
	if not investe and _ia_defesa(lado, ia, j, pode, meus, deles):
		return
	var n0: int = stats.cartas[lado]
	_ia_ataque(lado, ia, j, pode, meus, es)
	if stats.cartas[lado] > n0 and not unid[-1].predio:
		ia.atq = t; ia.inv = false; ia.solta = false

func _fy(lado: int, y: float) -> float:
	return y if lado == 1 else D.H - y

func _valor(u: Dictionary) -> float:
	var c := D.carta(u.chave)
	return c.custo / c.qtd

func _ia_joga(lado: int, o: Dictionary, x: float, yy: float) -> bool:
	x = clampf(x, 0.8, D.W - 0.8)
	var y := _fy(lado, clampf(yy, 0.8, D.H - 0.8))
	if ias[lado].j.esquiva and not o.c.feitico:      # não põe fera embaixo de um feitiço que já vem caindo: espera ele cair
		for f in feit:
			var cf := D.carta(f.chave)
			if f.lado != lado and cf.dano > 0 and dist(f.x, f.y, x, y) <= cf.raio + o.c.r + 0.4: return false
	if not pode_colocar(lado, o.k, x, y):
		x = clampf(x + (1.8 if x < D.W / 2 else -1.8), 0.8, D.W - 0.8)
		if not pode_colocar(lado, o.k, x, y):
			return false
	joga_carta(lado, o.i, x, y)
	return true

## Tempo de reação: a fera do outro lado só entra na conta um instante depois de chegar perto (jeito.enxerga). No mesmo sorteio sai
## se ele vai se atrapalhar com ela, para o tropeço ser um só do começo ao fim, como o de uma pessoa.
func _ia_viu(ia: Dictionary, j: Dictionary, u: Dictionary, y: float) -> bool:
	if j.reacao <= 0.0:
		return true
	if not ia.viu.has(u.id):
		if y > j.enxerga:
			return false
		ia.viu[u.id] = {"t": t + j.reacao * (0.7 + rng.next() * 0.6), "sorte": rng.next()}
	return t >= ia.viu[u.id].t

## 1) feitiço quando compensa
func _ia_feitico(lado: int, ia: Dictionary, j: Dictionary, pode: Array, meus: Array, deles: Array) -> bool:
	if ia.combo != null:                              # já soltou o Enraizar: agora o feitiço de dano em cima de quem ficou preso
		for o in pode:
			var c: Dictionary = o.c
			if not c.feitico or c.dano <= 0 or c.raiz or t < ia.combo.t:
				continue
			var sx := 0.0
			var sy := 0.0
			var n := 0
			for e in deles:
				if e.raiz > 0 and dist(e.x, e.y, ia.combo.x, ia.combo.y) <= c.raio + 0.6:
					sx += e.x; sy += e.y; n += 1
			if n > 0:
				joga_carta(lado, o.i, sx / n, sy / n)
				ia.combo = null
				return true
		if t > ia.combo.t + 1.0: ia.combo = null
		else:
			ia.t = 0.15
			return true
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
				joga_carta(lado, o.i, melhor_c.x, melhor_c.y); return true
			continue
		var na_estr: float = c.dano * (0.3 if c.raiz else 0.35) * (1.2 if c.el == mare.atual else 1.0) * (1.5 if fase == "folego" else 1.0)
		for s in estr:
			if s.lado != lado and s.vivo and s.hp <= na_estr:
				joga_carta(lado, o.i, s.x, s.y); return true    # totem por um fio
		var dupla := _ia_dupla(lado, j, pode, c)          # dá para prender o grupo e acertar o outro feitiço em cima
		var melhor = null
		var mv := 0.0
		for centro in deles:
			var v := 0.0
			var cx := 0.0
			var cy := 0.0
			var n := 0
			var presa: Dictionary = centro                # a última que entrou na conta (com n == 1, a única que fica presa)
			for e in deles:
				if c.raiz and (e.voa or e.predio):
					continue
				if dist(e.x, e.y, centro.x, centro.y) > c.raio * 0.9:
					continue
				presa = e
				var peso: float
				if c.raiz:                               # a raiz só segura quem anda: quem já parou para brigar vale um quarto
					peso = (1.0 if _fy(lado, e.y) < D.FY1 else 0.3) * (0.25 if e.tMov < t - 0.2 else 1.0)
				elif c.atordoa:
					peso = minf(1.0, c.dano / e.hp) * 0.8 + (0.45 if _fy(lado, e.y) < D.FY1 + 2 else 0.15)
				else:
					peso = minf(1.0, c.dano / e.hp) + 0.2
				if j.fura > 0.0 and _ia_brigando(meus, e): peso += j.fura      # abre caminho para as feras dele que já estão lá
				v += _valor(e) * (1.4 if D.FORTE[c.el] == e.el else 1.0) * peso
				# mira: 1 = onde ela vai estar quando o feitiço cair, 0 = onde está agora, abaixo de 0 = onde estava
				var adi: float = j.mira * D.T_FEITICO * e.vel if j.mira != 0.0 and e.tMov > t - 0.15 else 0.0
				cx += e.x + e.dx * adi; cy += e.y + e.dy * adi; n += 1
			if dupla and n >= 2: v = maxf(v, c.custo * j.vale + n)
			elif n < j.grupo and v < c.custo * j.sozinha: continue
			if c.raiz and n < 2 and j.raizSo > 0.0 and (v < c.custo * j.raizSo or not _ia_ao_alcance(lado, meus, presa)): continue      # Enraizar numa fera só: só se ela vale a pena e fica presa onde alguém dele bate
			if n and v > mv:
				mv = v; melhor = {"x": cx / n, "y": cy / n}
		if melhor != null and mv >= c.custo * j.vale:
			joga_carta(lado, o.i, melhor.x, melhor.y)
			if dupla:
				ia.combo = {"x": melhor.x, "y": melhor.y, "t": t + D.T_FEITICO + 0.1}
				ia.t = 0.3
			return true
	return false

## Dupla de feitiços: tem na mão o Enraizar (a carta c) e um feitiço de dano, com essência para os dois.
func _ia_dupla(lado: int, j: Dictionary, pode: Array, c: Dictionary) -> bool:
	if not j.dupla or not c.raiz:
		return false
	for o in pode:
		if o.c.feitico and o.c.dano > 0 and not o.c.raiz and ess[lado] >= c.custo + o.c.custo - 0.3:
			return true
	return false

func _ia_brigando(meus: Array, e: Dictionary) -> bool:
	for m in meus:
		if not m.predio and dist(m.x, m.y, e.x, e.y) < 3.0:
			return true
	return false

## A fera inimiga está onde um totem ou uma fera deste lado (das que batem em fera) alcança?
func _ia_ao_alcance(lado: int, meus: Array, e: Dictionary) -> bool:
	for s in estr:
		if s.lado == lado and s.vivo and dist(s.x, s.y, e.x, e.y) <= s.alc:
			return true
	for m in meus:
		if m.dano > 0 and not m.soEstr and (not e.voa or m.ar) and dist(m.x, m.y, e.x, e.y) <= maxf(m.alc, 1.0) + 1.5:
			return true
	return false

## Há fera inimiga (das que ele já viu) batendo ou a um passo de bater num totem ou no Coração deste lado?
func _ia_perigo(lado: int, deles: Array) -> bool:
	for e in deles:
		if e.predio:
			continue
		for s in estr:
			if s.lado == lado and s.vivo and dist(s.x, s.y, e.x, e.y) <= s.r + e.r + maxf(e.alc, 1.0) + 1.0:
				return true
	return false

## 2) defesa: alguém entrou no meu lado
func _ia_defesa(lado: int, ia: Dictionary, j: Dictionary, pode: Array, meus: Array, deles: Array) -> bool:
	var amea := []
	for u in deles:
		if not u.predio and _fy(lado, u.y) < j.olha:
			amea.append(u)
	if amea.is_empty():
		return false
	var p = null
	var pv := -1e9
	for u in amea:
		var dmin := 1e9
		for s in estr:
			if s.vivo and s.lado == lado:
				dmin = minf(dmin, dist(s.x, s.y, u.x, u.y))
		var v: float = _valor(u) * 1.5 - dmin * 0.6 + u.hp / u.hpMax
		if v > pv:
			pv = v; p = u
	var defesa := 0.0
	var forca := 0.0
	for m in meus:
		if not m.soEstr and (not p.voa or m.ar) and dist(m.x, m.y, p.x, p.y) < 5:
			defesa += _valor(m)
	for u in amea:
		if dist(u.x, u.y, p.x, p.y) < 4:
			forca += _valor(u)
	var sorte: float = ia.viu[p.id].sorte if ia.viu.has(p.id) else 1.0
	var afoito: bool = sorte < j.exagera              # tropeço: se assusta e gasta mais do que precisa nesta ameaça
	var distraido: bool = sorte > 1.0 - j.distrai     # tropeço: não repara se ela voa nem no elemento dela
	if defesa >= forca * j.defende * (2.4 if afoito else 1.0):
		return false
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
		if not distraido:
			if p.voa and not c.ar: s -= 20
			if D.FORTE[c.el] == p.el: s += 3
			if D.FORTE[p.el] == c.el: s -= 2
		if c.area and perto >= 2: s += 3
		if p.hpMax > 1500 and o.k == "fagulhas": s += 2.5
		if c.predio: s += -8.0 if tem_predio else (3.5 if p.soEstr else 1.0)   # construção atrai quem só ataca totens
		if c.cura: s -= 3
		if c.casco: s += 2.0 if D.carta(p.chave).proj else 0.8
		s += j.defesa.get(o.k, 0.0)
		if s > bs:
			bs = s; b = o
	if b == null or bs <= -4:
		return false
	var x: float
	var yy: float
	if b.c.predio:
		x = p.x + (9 - p.x) * 0.45
		yy = clampf(_fy(lado, p.y) - 3.5, 4.5, D.FY0 - 2)
	else:
		x = p.x + (rng.next() - 0.5) * 1.5
		yy = clampf(_fy(lado, p.y) - (4.5 if b.c.alc > 2 else 2.2), 1.2, D.FY0 - 0.6)
	return _ia_joga(lado, b, x, yy)

## 3) ataque: juntou essência, empurra um flanco
func _ia_ataque(lado: int, ia: Dictionary, j: Dictionary, pode: Array, meus: Array, es: float) -> void:
	var pressa := fase == "folego"
	var frente = null
	var f_melhor := -1e9
	var tanque = null
	for m in meus:                                   # a fera mais avançada (a primeira, se empatar)
		if m.predio:
			continue
		if m.soEstr and m.hpMax > 1500: tanque = m
		if _fy(lado, m.y) > 9 and _fy(lado, m.y) > f_melhor:
			f_melhor = _fy(lado, m.y); frente = m
	var limiar: float = j.apoio if frente != null and j.apoio > 0.0 else ia.limiar
	var vazio: bool = lado == 1 and unid.is_empty()    # vale vazio: não fica parado esperando
	var tem_pr := false
	for m in meus:
		if m.predio: tem_pr = true
	if j.tanque:                                      # o ataque grande anda atrás do tanque
		if tanque != null:
			if _fy(lado, tanque.y) < 8.5 and es < 9.6:  # até ele chegar perto da ponte, junta essência
				return
			frente = tanque
		else:                                         # sem tanque: guarda para ele se está na mão; se não, constrói e gira as cartas
			frente = null
			var na_mao: bool = maos[lado].mao.any(func(k): return D.carta(k).soEstr and D.carta(k).hp > 1500)
			limiar = ia.limiar if tem_pr or na_mao else 5.0
			vazio = vazio and not na_mao
	# conta a essência do outro lado: ele acabou de gastar quase tudo e não tem como responder, então o ataque sai já, pelo flanco menos guardado
	var pune: bool = j.pune > 0.0 and ess[1 - lado] <= j.pune and es >= 4.0 and t >= j.abre
	if pune:
		limiar = minf(limiar, 4.0)
		if frente == null:
			var guarda := [0.0, 0.0]
			for e in unid:
				if e.vivo and e.lado != lado: guarda[1 if e.x > D.W / 2 else 0] += _valor(e)
			if guarda[0] != guarda[1]: ia.flanco = 1 if guarda[1] < guarda[0] else 0
	var cedo: bool = t < j.abre and not pressa         # ainda não é hora de atacar: só construção ou uma guarda vinda do fundo
	var constroi: bool = cedo and j.obra > 0.0 and not tem_pr and pode.any(func(o): return o.c.predio)
	if not constroi:
		if not (es >= (minf(limiar, 5.0) if pressa or vazio else limiar) or es >= 9.6):
			return
		if cedo and not vazio and es < 9.6:
			return
	if frente != null and j.alterna > 0.0 and rng.next() < j.alterna:
		ia.flanco = 1 if frente.x < D.W / 2 else 0      # ataque pelos dois lados: abre o outro flanco em vez de reforçar este
		frente = null
	elif frente == null and j.alterna > 0.0:
		ia.flanco = 1 - ia.flanco
	var he = null
	var hd = null
	for s in estr:
		if s.lado != lado and s.tipo == "totem":
			if he == null and s.x < D.W / 2: he = s
			if hd == null and s.x > D.W / 2: hd = s
	var esquerda: bool
	if frente != null:
		esquerda = frente.x < D.W / 2
	elif j.alterna > 0.0:
		esquerda = ia.flanco == 0
	else:
		var ve: float = he.hp if he.vivo else 0.0
		var vd: float = hd.hp if hd.vivo else 0.0
		esquerda = rng.next() < 0.5 if ve == vd else ve < vd
		if rng.next() < 0.25:
			esquerda = not esquerda
	var px := 3.5 if esquerda else 14.5
	var aberto: bool = not (he if esquerda else hd).vivo   # totem caído: dá para chamar do outro lado da fenda
	var reserva: float = j.guarda if _ia_tem_feitico(lado) and es < 9.6 and not pressa and not vazio else 0.0
	var b = null
	var bs := -1e9
	for o in pode:
		var c: Dictionary = o.c
		if c.feitico or es - c.custo < reserva or (constroi and not c.predio):
			continue
		if c.predio and ia.get("inv", false):         # largou a defesa para atacar: a essência juntada não vai para construção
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
					s += 0.5 if (es >= 9.5 and not tem_pr) else -4.0
				if j.obra > 0.0 and not tem_pr: s += j.obra
		s += j.gosto.get(o.k, 0.0) - c.custo * j.barato
		if c.vel >= 1.5: s += j.veloz
		if cedo and (c.soEstr or c.voa): s -= 6.0
		if s > bs:
			bs = s; b = o
	if b == null or bs <= -2:
		return
	var c: Dictionary = b.c
	var x: float
	var yy: float
	if c.predio:
		x = 9 + (rng.next() - 0.5) * 3 + ((ia.flanco * 4.0 - 2.0) if constroi else 0.0); yy = 10.5 + rng.next()      # a obra da abertura pende para um flanco
	elif frente != null:
		x = frente.x + (rng.next() - 0.5) * 2
		yy = _fy(lado, frente.y) - (-1.5 if (c.casco and frente.hpMax < 800) else (3.0 if c.alc > 2 else 1.5))
		if yy > D.FY0 - 0.6:
			yy = minf(yy, 22.5) if (aberto and yy > 17.8) else D.FY0 - 0.6
		yy = maxf(1.5, yy)
	elif aberto and b.k != "pedregao":
		x = px + (rng.next() - 0.5); yy = 18.2 + rng.next() * 2
	elif j.tanque and c.soEstr and c.hp > 1500:        # o tanque sai de trás do próprio Coração: a essência do resto enche enquanto ele anda
		x = px + (9 - px) * 0.3; yy = 2.2 + rng.next()
	elif cedo or j.fundo:
		x = px + (rng.next() - 0.5) * 2; yy = 2.6 + rng.next() * 1.4
	elif b.k == "pedregao":
		x = px + rng.next() - 0.5; yy = 9 + rng.next() * 2
	elif c.soEstr or c.voa or j.alterna > 0.0:
		x = px + ((rng.next() - 0.5) if j.alterna > 0.0 else 0.0); yy = D.FY0 - 1.2
	else:
		x = px + (rng.next() - 0.5) * 2; yy = 9 + rng.next() * 3
	if _ia_joga(lado, b, x, yy):
		ia.limiar = 4 + rng.next() * 2 if pressa else j.limiar + rng.next() * j.folga

## Há um feitiço de dano na mão (mesmo sem essência para ele ainda)?
func _ia_tem_feitico(lado: int) -> bool:
	for k in maos[lado].mao:
		var c := D.carta(k)
		if c.feitico and c.dano > 0:
			return true
	return false
