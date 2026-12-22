## Camada de luz do vale. O jogo pinta tudo numa camada só, e tinta não ilumina: aqui a luz é SOMADA por cima (feitiços, tiros,
## fogo, raios, mortes, chegadas, cristais). Só na partida, dentro do vale; some na pausa e no painel do fim.
extends Control
const D := preload("res://regras/dados.gd")
const FORCA_TIRO := {"fogo": 0.55, "eletrico": 0.6, "agua": 0.3, "planta": 0.22, "pedra": 0.0, "": 0.42}
const QUENTE := Color(1.0, 0.93, 0.62)
var j                              # o jogo (principal.gd)
var halo: GradientTexture2D        # bola de luz macia
var anel: GradientTexture2D        # aro de luz, para as ondas

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	halo = _tx([[0.0, 1.0], [0.18, 0.62], [0.45, 0.22], [0.75, 0.05], [1.0, 0.0]])
	anel = _tx([[0.0, 0.0], [0.55, 0.0], [0.78, 0.55], [0.86, 0.75], [0.94, 0.18], [1.0, 0.0]])

func _tx(pontos: Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(pontos.map(func(q): return q[0]))
	g.colors = PackedColorArray(pontos.map(func(q): return Color(1, 1, 1, q[1])))
	var t := GradientTexture2D.new()
	t.gradient = g; t.width = 128; t.height = 128; t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	return t

func _process(_dt: float) -> void:
	visible = j != null and j.p != null and j.tela == "partida" and not j.pausa
	if not visible: return
	var vs: Vector2 = j.get_viewport_rect().size
	position = Vector2(0, j.TOPO)
	size = Vector2(vs.x, vs.y - j.TOPO - j.MAO)
	queue_redraw()

func _onde(x: float, y: float) -> Vector2:
	return j.w2s(x, y) - position

var fator := 1.0                   # na neve, que já é clara, a luz somada estourava no branco: sai mais fraca

func _luz(c: Vector2, raio: float, cor: Color, forca: float) -> void:
	forca *= fator
	if forca > 0.01: draw_texture_rect(halo, Rect2(c - Vector2(raio, raio), Vector2(raio, raio) * 2.0), false, Color(cor, minf(forca, 1.0)))

func _aro(c: Vector2, raio: float, cor: Color, forca: float) -> void:
	forca *= fator
	if forca > 0.01: draw_texture_rect(anel, Rect2(c - Vector2(raio, raio), Vector2(raio, raio) * 2.0), false, Color(cor, minf(forca, 1.0)))

## Coluna de luz em pé no ponto c: o halo esticado, macio dos lados e nas pontas.
func _coluna(c: Vector2, larg: float, alt: float, cor: Color, forca: float) -> void:
	forca *= fator
	if forca > 0.01: draw_texture_rect(halo, Rect2(c.x - larg, c.y - alt, larg * 2.0, alt * 1.12), false, Color(cor, minf(forca, 1.0)))

## Pontinhos de luz que sobem de um círculo e somem (k de 0 a 1).
func _faiscas(c: Vector2, raio: float, cor: Color, k: float, n: int, sem: float) -> void:
	for i in n:
		var a := i * 2.4 + sem
		var ki := clampf(k * 1.35 - 0.05 * i, 0.0, 1.0)
		var pt := c + Vector2(cos(a) * raio * (0.35 + 0.6 * fposmod(sin(a * 7.1), 1.0)), sin(a) * raio * 0.45 - raio * 1.5 * ki)
		_luz(pt, j.esc * 0.32, cor.lightened(0.4), 0.9 * sin(ki * PI))

func _draw() -> void:
	var p = j.p
	if p == null: return
	var e: float = j.esc
	var tv: float = j.tv
	fator = 0.65 if p.rival != null and p.rival.tema == "neve" else 1.0
	var calmo := 0.0 if j.contagem > 0 else 1.0
	# corações, totens e o cristal da maré respiram luz
	for s in p.estr:
		if not s.vivo: continue
		var cor_s: Color = D.COR.luar if s.lado == 0 else D.COR.ocaso
		var h := 1.9 if s.tipo == "coracao" else 1.7
		_luz(_onde(s.x, s.y - h), (2.3 if s.tipo == "coracao" else 1.0) * e, cor_s, calmo * (0.16 + 0.05 * sin(tv * 2.0 + s.id)))
	_luz(_onde(j.cristal.x, j.cristal.y), 1.7 * e, D.COR[p.mare.atual], calmo * (0.24 + 0.07 * sin(tv * 2.4)))
	for s in p.estr:      # totem em chamas
		if s.vivo and s.hp < s.hpMax * 0.3: _luz(_onde(s.x, s.y - 0.9), 2.3 * e, Color(1.0, 0.45, 0.12), 0.5 * (0.75 + 0.25 * sin(tv * 9.0 + s.id)))
	# as feras especiais têm luz no corpo (jogo/aura.gd)
	for u in p.unid:
		if j.leveza.nivel == 2: break
		if not j.AURA.LUZ.has(u.chave) or not u.vivo or u.nasce > 0: continue
		var l: Array = j.AURA.LUZ[u.chave]
		var o: Vector2 = j.vis(u)
		_luz(_onde(o.x, o.y - j.imp_meio(u) * l[3]), l[1] * 1.35 * e, l[0], l[2] * 1.7 * (0.8 + 0.2 * sin(tv * l[4] + u.id)))
	# feitiço a caminho: a luz junta no lugar onde ele vai cair
	for f in p.feit:
		var cf := D.carta(f.chave)
		var junta := clampf(1.0 - f.t / D.T_FEITICO, 0.0, 1.0)
		var cc := _onde(f.x, f.y)
		var cor_f: Color = D.COR[cf.el]
		_luz(cc, cf.raio * e * (1.3 - 0.5 * junta), cor_f, 0.1 + 0.45 * junta * junta)
		for i in 7:
			var a := i * TAU / 7.0 + junta * 3.0
			_luz(cc + Vector2(cos(a), sin(a)) * cf.raio * e * (1.15 * (1.0 - junta) + 0.1), 0.35 * e, cor_f.lightened(0.45), 0.75 * junta)
	# tiros: brilho na ponta e rastro
	for q in p.projs:
		var forca: float = FORCA_TIRO.get(q.el, 0.3)
		if forca <= 0.0: continue
		var o: Vector2 = j.vis(q)
		var tot := Vector2(q.ax - q.x0, q.ay - q.y0).length()
		var falta := Vector2(q.ax - o.x, q.ay - o.y).length()
		var fr := clampf(1.0 - falta / tot, 0.0, 1.0) if tot > 0.01 else 1.0
		var he: float = 0.7 if q.alvo != null and q.alvo.voa else 0.3
		var arco: float = minf(tot * 0.3, 1.5) if q.area > 0 else 0.0
		var cor_q: Color = j.cor_el(q.el, q.lado)
		for i in 3:      # a ponta e dois pontos do rastro
			var fi := maxf(0.0, fr - i * 0.3 / maxf(tot, 0.01))
			var pt := Vector2(q.x0, q.y0).lerp(Vector2(q.ax, q.ay), fi)
			_luz(_onde(pt.x, pt.y - j._altura_tiro(q, he, arco, fi)), (0.95 - 0.22 * i) * e, cor_q, forca * (1.0 - 0.32 * i))
	for q in j.fx: _efeito(q, e)
	# brasas e faíscas pequenas (as 60 mais novas: numa briga cheia, as outras não fazem falta)
	var n := 0
	var teto: int = [60, 24, 0][j.leveza.nivel]
	for i in range(j.parts.size() - 1, -1, -1):
		if n >= teto: break
		var q: Dictionary = j.parts[i]
		var f: float = 0.42 if q.f in ["chama", "raio"] else q.get("luz", 0.0)
		if f <= 0.0: continue
		_luz(_onde(q.x, q.y), maxf(q.r * 3.4, 0.22) * e, q.cor, f * clampf(q.t / q.max * 1.8, 0.0, 1.0))
		n += 1

func _efeito(q: Dictionary, e: float) -> void:
	var k: float = 1.0 - q.t / q.max
	if k < 0.0: return      # ainda não chegou a vez dele
	var some := (1.0 - k) * (1.0 - k)
	match q.tipo:
		"feitico":
			var c := _onde(q.x, q.y)
			var r: float = q.raio * e
			match q.chave:
				"trovoada":
					var acende := 1.0 if k < 0.12 or (k > 0.2 and k < 0.34) else 0.45      # pisca junto com o raio
					_coluna(c, 2.6 * e, 8.5 * e, Color(1.0, 0.92, 0.55), 0.8 * acende * clampf(1.0 - k / 0.5, 0.0, 1.0))
					_luz(c, r * 2.6, QUENTE, 0.95 * acende * clampf(1.0 - k / 0.45, 0.0, 1.0))
					_aro(c, r * (0.6 + 1.0 * k), QUENTE, 0.8 * some)
				"geiser":
					_luz(c + Vector2(0, -r * 0.7), r * 1.7, Color(0.45, 0.8, 1.0), 0.6 * (1.0 - k))
					_aro(c, r * (0.5 + 0.8 * minf(1.0, k * 2.0)), Color(0.7, 0.93, 1.0), 0.7 * some)
					_faiscas(c, r, Color(0.7, 0.93, 1.0), k, 9, q.x)
				"maremoto":
					_luz(c, r * 1.6, Color(0.35, 0.7, 1.0), 0.5 * (1.0 - k))
					_faiscas(c, r, Color(0.75, 0.95, 1.0), k, 8, q.x)
				"enraizar":
					_luz(c, r * 1.5, Color(0.45, 1.0, 0.45), 0.42 * (1.0 - k) * (0.75 + 0.25 * sin(j.tv * 9.0)))
					_aro(c, r * (0.4 + 0.7 * minf(1.0, k * 3.0)), Color(0.6, 1.0, 0.5), 0.6 * some)
					_faiscas(c, r, Color(0.65, 1.0, 0.5), k, 8, q.x)
				"seiva":
					_luz(c, r * 1.6, Color(0.7, 1.0, 0.6), 0.55 * (1.0 - k))
					_aro(c, r * (0.3 + 0.8 * minf(1.0, k * 2.0)), Color(0.85, 1.0, 0.7), 0.7 * some)
					_faiscas(c, r, Color(0.8, 1.0, 0.6), k, 10, q.x)
		"peca":      # dos efeitos quadro a quadro, a explosão e o choque são luz
			var fo: String = q.get("folha", "")
			if fo == "fogo" or fo == "eletrico": _luz(_onde(q.x, q.y), q.w0 * 0.8 * e, QUENTE if fo == "eletrico" else Color(1.0, 0.6, 0.2), 0.7 * some)
		"morte":      # um lampejo na cor do elemento de quem caiu
			_luz(_onde(q.x, q.y - 0.5 - (0.7 if q.voa else 0.0)), (1.2 + q.r * 1.6) * e, D.COR[q.el], 0.6 * some)
		"invoca":      # a chegada: coluna de luz que desce e um aro que abre no chão
			var ci := _onde(q.x, q.y + 0.35)
			_coluna(ci, 1.7 * e, 3.6 * e * (1.0 - 0.35 * k), q.cor, 0.5 * some)
			_luz(ci, 1.5 * e, q.cor, 0.5 * some)
			_aro(ci, (0.5 + 1.5 * k) * e, q.cor, 0.6 * (1.0 - k))
		"clarao":      # o Coração se parte
			for s in j.p.estr:
				if s.tipo == "coracao" and not s.vivo:
					_luz(_onde(s.x, s.y - 1.2), 9.0 * e * (0.7 + 0.6 * k), Color(1.0, 0.96, 0.85), 1.0 - k)
		"estalo":
			_luz(_onde(q.x, q.y), q.r * 1.7 * e, D.COR.eletrico, 0.6 * (1.0 - k))
		"elo":
			_luz(_onde(q.x, q.y), 1.1 * e, D.COR.eletrico, 0.6 * (1.0 - k))
		"luz":      # a fera que o feitiço ou a cura pegou acende
			var o: Vector2 = j.vis(q.u)
			_luz(_onde(o.x, o.y - q.u.r * 0.8 - (0.7 if q.u.voa else 0.0)), (q.u.r * 2.6 + 0.5) * e, q.cor, 0.45 * (1.0 - k))
		"desaba":
			if q.y > -50.0:      # a peça que cai solta a luz do cristal (as outras entradas são marcas no chão)
				_luz(_onde(q.x, q.y - 1.2), 2.8 * e, D.COR.ocaso if q.nome.contains("1") else D.COR.luar, 0.85 * some)
