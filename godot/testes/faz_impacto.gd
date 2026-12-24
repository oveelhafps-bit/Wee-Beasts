## Faz arte/efeitos/impacto.png: todas as peças dos golpes, tiros, quedas e feitiços numa imagem só (o Godot junta num desenho só
## tudo que sai da mesma imagem). Cada peça é uma conta de distância até a borda: contorno escuro, cor chapada, sombra e luz, como as feras.
## O lugar de cada peça está em IMP (jogo/principal.gd): mudou lá, rode de novo e importe.
## Uso: Godot --headless --path godot -s res://testes/faz_impacto.gd [-- outra_saida.png]
extends SceneTree
const IMP: Dictionary = preload("res://jogo/principal.gd").IMP
const NADA := Color(0, 0, 0, 0)
const TINTA := Color("#17120f")      # contorno, o mesmo quase preto das feras
var im: Image
var sorte := RandomNumberGenerator.new()

func _init() -> void:
	var alt := 0.0
	for r: Rect2 in IMP.values(): alt = maxf(alt, r.end.y)
	im = Image.create(2048, ceili(alt / 32.0) * 32, false, Image.FORMAT_RGBA8)
	for nome: String in IMP:
		sorte.seed = hash(nome)
		var r: Rect2 = IMP[nome]
		pinta(Rect2i(r), call("p_" + nome))
	var u := OS.get_cmdline_user_args()
	var saida := u[0] if u.size() > 0 and u[0].ends_with(".png") else "res://arte/efeitos/impacto.png"
	im.save_png(saida)
	print("LINHA|", saida, " ", IMP.size(), " peças")
	quit()

func pinta(r: Rect2i, f: Callable) -> void:
	for y in r.size.y:
		for x in r.size.x:
			im.set_pixel(r.position.x + x, r.position.y + y, f.call(Vector2((x + 0.5 - r.size.x / 2.0) / 2.0, (y + 0.5 - r.size.y / 2.0) / 2.0)))      # as contas das peças estão na medida antiga, metade desta

# ---------- contas de distância (em pixels; negativo é dentro) ----------
static func circ(p: Vector2, c: Vector2, r: float) -> float:
	return p.distance_to(c) - r

## Cápsula que afina de ra até rb.
static func caps(p: Vector2, a: Vector2, b: Vector2, ra: float, rb: float) -> float:
	var ba := b - a
	var h := clampf((p - a).dot(ba) / ba.length_squared(), 0.0, 1.0)
	return (p - a - ba * h).length() - lerpf(ra, rb, h)

static func poli(p: Vector2, v: PackedVector2Array) -> float:
	var d := (p - v[0]).length_squared()
	var s := 1.0
	var j := v.size() - 1
	for i in v.size():
		var e := v[j] - v[i]
		var w := p - v[i]
		d = minf(d, (w - e * clampf(w.dot(e) / e.length_squared(), 0.0, 1.0)).length_squared())
		var c1 := p.y >= v[i].y
		var c2 := p.y < v[j].y
		var c3 := e.x * w.y > e.y * w.x
		if (c1 and c2 and c3) or (not c1 and not c2 and not c3): s = -s
		j = i
	return s * sqrt(d)

## União com a emenda arredondada.
static func une(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25

static func elip(p: Vector2, c: Vector2, rx: float, ry: float) -> float:
	var q := (p - c) / Vector2(rx, ry)
	return (q.length() - 1.0) * minf(rx, ry)

## Põe a cor por cima do que já está na peça, com 1 pixel de borda lisa.
static func sobre(b: Color, cor: Color, d: float, macio := 1.0) -> Color:
	var a := cor.a * clampf(0.5 - d / macio, 0.0, 1.0)
	if a <= 0.0: return b
	var na := a + b.a * (1.0 - a)
	return Color((cor.r * a + b.r * b.a * (1.0 - a)) / na, (cor.g * a + b.g * b.a * (1.0 - a)) / na, (cor.b * a + b.b * b.a * (1.0 - a)) / na, na)

## Contorno, corpo, sombra embaixo à direita e luz em cima à esquerda: o molde das peças sólidas. d: a conta de distância da peça.
static func solida(p: Vector2, d: Callable, corpo: Color, sombra: Color, luz: Color, traco := 4.5, tinta := TINTA) -> Color:
	var d0: float = d.call(p)
	var c := sobre(NADA, tinta, d0 - traco)
	c = sobre(c, corpo, d0)
	c = sobre(c, sombra, maxf(d0, -(d.call(p + Vector2(5, 6)) as float)))
	return sobre(c, luz, maxf(d0 + 2.0, -(d.call(p - Vector2(4, 5)) as float) - 1.0))

# ---------- pedaços de cada elemento ----------
func p_chama() -> Callable:
	var f := func(p: Vector2) -> float:
		var d := une(circ(p, Vector2(0, 9), 15), caps(p, Vector2(1, 4), Vector2(6, -11), 12, 7), 8)
		d = une(d, caps(p, Vector2(6, -11), Vector2(-3, -27), 7, 0.6), 6)
		return une(d, caps(p, Vector2(-8, 4), Vector2(-13, -11), 7, 0.6), 5)
	return func(p: Vector2) -> Color:
		var d: float = f.call(p)
		var c := sobre(NADA, Color("#5a1408"), d - 4.0)
		c = sobre(c, Color("#ff5a22"), d)
		c = sobre(c, Color("#ffa32b"), f.call((p - Vector2(0, 5)) * 1.45))
		return sobre(c, Color("#fff0a0"), f.call((p - Vector2(0, 9)) * 2.3) / 2.3)

func p_brasa() -> Callable:
	return func(p: Vector2) -> Color:
		var r := p.length()
		var c := Color("#ff8a2e", 0.75 * pow(clampf(1.0 - r / 14.0, 0, 1), 1.6))
		c = sobre(c, Color("#ffb23a"), r - 6.0)
		return sobre(c, Color("#fff6c8"), r - 3.4)

func p_gota() -> Callable:
	var f := func(p: Vector2) -> float: return une(circ(p, Vector2(0, 8), 15), caps(p, Vector2(0, 2), Vector2(0, -26), 11, 0.4), 8)
	return func(p: Vector2) -> Color:
		var c := solida(p, f, Color("#45b9ff"), Color("#2787dc"), Color("#8fdcff"), 4.2, Color("#0e2f5c"))
		return sobre(c, Color(1, 1, 1, 0.95), elip(p, Vector2(-5.5, 7), 3.4, 5.4))

func p_folha() -> Callable:
	return func(p: Vector2) -> Color:
		var d := maxf(circ(p, Vector2(2, 24), 35.0), circ(p, Vector2(2, -24), 35.0))
		var talo := caps(p, Vector2(-20, 0), Vector2(-28, 4), 2.0, 1.2)
		var c := sobre(NADA, Color("#1c4a1e"), minf(d, talo) - 3.8)
		c = sobre(c, Color("#3f8a34"), talo)
		c = sobre(c, Color("#5fbb3e"), d)
		c = sobre(c, Color("#9de66a"), maxf(d, p.y + 0.5))
		return sobre(c, Color("#2f7a2c"), maxf(d + 1.5, absf(p.y) - 1.2))

func p_raio() -> Callable:
	var v := PackedVector2Array([Vector2(8, -27), Vector2(-13, 4), Vector2(-2, 4), Vector2(-9, 27), Vector2(14, -6), Vector2(3, -6), Vector2(16, -27)])
	return func(p: Vector2) -> Color:
		var d := poli(p, v)
		var c := sobre(NADA, Color("#4a3203"), d - 4.2)
		c = sobre(c, Color("#ffcf1c"), d)
		return sobre(c, Color("#fffce0"), d + 3.0)

## Pedra em facetas, branca: a cor vem na hora de desenhar (pedra da arena, casca do elemento ou cristal do lado).
func lasca(v: PackedVector2Array, meio: Vector2) -> Callable:
	return func(p: Vector2) -> Color:
		var d := poli(p, v)
		var c := sobre(NADA, Color("#2a2622"), d - 4.0)
		for i in v.size():
			var a := v[i]
			var b := v[(i + 1) % v.size()]
			var n := ((a + b) / 2.0 - meio).normalized()
			var luz := clampf(0.83 - 0.2 * n.dot(Vector2(0.5, 0.86)), 0.0, 1.0)
			c = sobre(c, Color(luz, luz, luz), poli(p, PackedVector2Array([meio, a, b])) - 0.3)
		return sobre(c, Color(1, 1, 1, 0.55), maxf(d + 1.5, absf(caps(p, v[0], v[1], 0.1, 0.1)) - 1.6))

func p_lasca1() -> Callable: return lasca(PackedVector2Array([Vector2(-22, -4), Vector2(-7, -22), Vector2(14, -19), Vector2(23, 2), Vector2(9, 21), Vector2(-15, 17)]), Vector2(-1, -3))
func p_lasca2() -> Callable: return lasca(PackedVector2Array([Vector2(-20, 6), Vector2(-3, -24), Vector2(20, -8), Vector2(16, 16), Vector2(-9, 21)]), Vector2(3, -1))
func p_lasca3() -> Callable: return lasca(PackedVector2Array([Vector2(-24, 3), Vector2(-8, -12), Vector2(17, -15), Vector2(24, 5), Vector2(3, 15)]), Vector2(-2, -2))

func p_mais() -> Callable:
	return func(p: Vector2) -> Color:
		var d := minf(maxf(absf(p.x) - 5.0, absf(p.y) - 14.0), maxf(absf(p.x) - 14.0, absf(p.y) - 5.0)) - 1.5
		var c := sobre(NADA, Color("#0d3a1c"), d - 4.0)
		c = sobre(c, Color("#5fe07a"), d)
		return sobre(c, Color("#c9ffd2"), maxf(d + 1.0, p.y - 1.0))

# ---------- fumaça, poeira e luz ----------
## Tufo de fumaça de desenho: bolas juntas, com luz em cima à esquerda, sombra embaixo e um contorno suave. Branco: a cor vem na hora.
func nuvem(bolas: Array, traco := 3.0) -> Callable:
	var f := func(p: Vector2, dentro: float) -> float:
		var d := 1e9
		for b: Vector3 in bolas:
			var c := circ(p, Vector2(b.x, b.y), b.z - dentro)
			d = c if d > 1e8 else une(d, c, 3.0)
		return d
	return func(p: Vector2) -> Color:
		var d: float = f.call(p, 0.0)
		var c := sobre(NADA, Color(0.36, 0.35, 0.4, 0.7), d - traco, 1.8)
		c = sobre(c, Color(0.7, 0.7, 0.77), d, 1.4)
		c = sobre(c, Color(0.88, 0.88, 0.93), maxf(d, f.call(p + Vector2(4, 5), 1.0)), 1.8)
		return sobre(c, Color.WHITE, maxf(d + 1.5, f.call(p + Vector2(8, 10), 3.5)), 2.0)

func p_fumaca1() -> Callable: return nuvem([Vector3(-15, 10, 17), Vector3(14, 12, 16), Vector3(-1, 14, 18), Vector3(-7, -10, 19), Vector3(13, -11, 17), Vector3(26, 1, 12), Vector3(-26, -3, 13), Vector3(2, -23, 13)])
func p_fumaca2() -> Callable: return nuvem([Vector3(-11, 13, 16), Vector3(8, 14, 18), Vector3(23, 8, 13), Vector3(-24, 3, 14), Vector3(-10, -12, 17), Vector3(9, -9, 19), Vector3(21, -14, 12), Vector3(-2, -24, 12)])

func p_brilho() -> Callable:
	return func(p: Vector2) -> Color: return Color(1, 1, 1, pow(clampf(1.0 - p.length() / 31.0, 0, 1), 1.7))

## Estrela do instante do golpe: oito pontas, quatro compridas.
func p_estrela() -> Callable:
	var v := PackedVector2Array()
	for i in 16: v.append(Vector2.from_angle(TAU * i / 16.0 + 0.3) * [61.0, 17.0, 37.0, 17.0, 54.0, 17.0, 33.0, 17.0][i % 8])
	return func(p: Vector2) -> Color:
		var c := Color(1, 1, 1, 0.45 * pow(clampf(1.0 - p.length() / 58.0, 0, 1), 1.5))
		return sobre(c, Color.WHITE, poli(p, v), 1.8)

## Onda de choque: beirada de fora viva, que some para dentro.
func p_onda() -> Callable:
	return func(p: Vector2) -> Color:
		var r := p.length() / 92.0
		return Color(1, 1, 1, clampf((1.0 - r) * 92.0 / 1.6, 0, 1) * pow(clampf((r - 0.62) / 0.38, 0, 1), 2.2))

## Aro claro com contorno escuro dos dois lados: o tamanho verdadeiro de um golpe em área.
func p_aro() -> Callable:
	return func(p: Vector2) -> Color:
		var d := absf(p.length() - 87.0)
		return sobre(sobre(NADA, Color(0.05, 0.05, 0.08, 0.75), d - 5.6, 1.6), Color.WHITE, d - 2.7, 1.4)

## Anel fino e nítido do golpe comum.
func p_fino() -> Callable:
	return func(p: Vector2) -> Color:
		var d := absf(p.length() - 40.0)
		return sobre(Color(1, 1, 1, 0.3 * pow(clampf(1.0 - d / 7.0, 0, 1), 2.0)), Color.WHITE, d - 2.2, 1.6)

## Meia-lua do golpe: grossa no meio, fina nas pontas. O centro do giro fica 34 à esquerda do meio da peça.
func p_corte() -> Callable:
	return func(p: Vector2) -> Color:
		var q := p + Vector2(34, 0)
		var d := maxf(circ(q, Vector2.ZERO, 60.0), -circ(q, Vector2(-29, 0), 66.0))
		var k := clampf((q.length() - 38.0) / 20.0, 0, 1)
		return sobre(NADA, Color(1, 1, 1, 0.35 + 0.65 * k * k), d, 1.6)

## Risco que nasce fino à esquerda e engrossa: rastro dos tiros e faísca do golpe pesado.
func p_risca() -> Callable:
	return func(p: Vector2) -> Color:
		var k := clampf((p.x + 60.0) / 112.0, 0, 1)
		return sobre(NADA, Color(1, 1, 1, pow(k, 1.3)), caps(p, Vector2(-60, 0), Vector2(52, 0), 0.4, 8.0), 2.0)

## Clarão da boca de quem atira, apontado para a direita.
func p_boca() -> Callable:
	return func(p: Vector2) -> Color:
		var o := Vector2(-15, 0)
		var d := caps(p, o, Vector2(28, 0), 10, 0.5)
		for s: float in [-1.0, 1.0]:
			d = minf(d, caps(p, o, Vector2(12, 20 * s), 8, 0.5))
			d = minf(d, caps(p, o, Vector2(-14, 23 * s), 6, 0.5))
		return sobre(NADA, Color.WHITE, d, 1.6)

## Redemoinho de ar: três riscos em espiral, visto de cima (quem desenha gira e deita no chão).
func p_vento() -> Callable:
	return func(p: Vector2) -> Color:
		var r := p.length()
		var a := fposmod(p.angle(), TAU)
		var c := NADA
		for i in 3:
			var t := fposmod(a - i * TAU / 3.0, TAU) / (TAU * 0.62)
			if t > 1.0: continue
			var alvo := 43.0 - 22.0 * t
			var larg := 5.5 * sin(PI * pow(t, 0.7))
			c = sobre(c, Color(1, 1, 1, 0.95), (absf(r - alvo) - larg * 0.5) * 0.7, 1.8)
		return c

# ---------- marcas no chão ----------
func rachadura(ramos: int, tam: float) -> Callable:
	var l := []      # [de, até, largura no começo, largura no fim]
	for i in ramos:
		var ang := TAU * (i + sorte.randf_range(-0.2, 0.2)) / ramos
		var dos_lados := pow(absf(cos(ang)), 2.0)      # os ramos dos lados são os mais compridos e grossos: são os que aparecem em volta do corpo
		var de := Vector2.from_angle(ang) * 5.0
		var larg := sorte.randf_range(4.0, 5.0) + 2.2 * dos_lados
		var passos := 4 if dos_lados > 0.5 else 3
		for k in passos:
			ang += sorte.randf_range(-0.5, 0.5) * (1.0 - 0.45 * dos_lados)
			var ate := de + Vector2.from_angle(ang) * tam * sorte.randf_range(0.85, 1.15) * (0.82 + 0.4 * dos_lados)
			ate.x = clampf(ate.x, -90.0, 90.0); ate.y = clampf(ate.y, -92.0, 92.0)
			var fim := larg * 0.76 if k < passos - 1 else 0.5
			l.append([de, ate, larg, fim])
			if k >= 1 and k < passos - 1:
				var g := ang + sorte.randf_range(0.6, 1.0) * (1.0 if sorte.randf() < 0.5 else -1.0)
				var ponta := ate + Vector2.from_angle(g) * tam * 0.8
				ponta.x = clampf(ponta.x, -90.0, 90.0); ponta.y = clampf(ponta.y, -92.0, 92.0)
				l.append([ate, ponta, fim * 0.8, 0.5])
			de = ate; larg = fim
	var f := func(p: Vector2) -> float:
		var q := Vector2(p.x, p.y / 0.62)
		var d := elip(q, Vector2.ZERO, 11, 9)
		for s in l: d = minf(d, caps(q, s[0], s[1], s[2], s[3]))
		return d * 0.8
	return func(p: Vector2) -> Color:
		var c := sobre(NADA, Color(1, 1, 1, 0.3), (f.call(p - Vector2(0, 2.4)) as float) - 0.6, 1.8)      # o beiço de baixo pega luz
		return sobre(c, Color(0.1, 0.075, 0.07, 0.86), f.call(p), 1.6)

func p_rachadura1() -> Callable: return rachadura(7, 21.0)
func p_rachadura2() -> Callable: return rachadura(9, 19.0)

func p_queimado() -> Callable:
	return func(p: Vector2) -> Color:
		var q := Vector2(p.x / 60.0, p.y / 38.0)
		var a := q.angle()
		var raio := 0.8 + 0.08 * sin(a * 3.0 + 1.0) + 0.06 * sin(a * 7.0 + 2.3) + 0.045 * sin(a * 13.0 + 0.4) + 0.03 * sin(a * 23.0)
		var k := q.length() / raio
		var c := Color(0.085, 0.055, 0.05, 0.78 * (1.0 - smoothstep(0.45, 1.0, k)))
		return sobre(c, Color(0.05, 0.03, 0.03, 0.35), k - 0.55, 0.5)

func p_poca() -> Callable:
	var f := func(p: Vector2) -> float:
		var d := une(elip(p, Vector2(-4, 1), 44, 25), elip(p, Vector2(30, 8), 24, 15), 10)
		d = une(d, elip(p, Vector2(-34, -8), 22, 14), 9)
		return minf(d, elip(p, Vector2(48, -13), 7, 4.5))
	return func(p: Vector2) -> Color:
		var d: float = f.call(p)
		var c := sobre(NADA, Color(0.06, 0.2, 0.4, 0.7), d - 2.8, 1.6)
		c = sobre(c, Color(0.24, 0.62, 0.93, 0.85), d, 1.4)
		c = sobre(c, Color(0.55, 0.85, 1.0, 0.85), maxf(d + 4.0, -(f.call(p - Vector2(0, 5)) as float) - 6.0), 2.0)
		return sobre(c, Color(1, 1, 1, 0.9), minf(elip(p, Vector2(-20, -8), 9, 2.6), elip(p, Vector2(-4, -11), 3, 1.8)))

# ---------- água e eletricidade ----------
## Respingo: a água estoura para todos os lados, com braços de ponta redonda, como um balão de água no corpo de quem apanhou.
func p_respingo() -> Callable:
	var bracos := []      # [ponta, grossura do pescoço, raio da ponta]
	for i in 11:
		var a := TAU * (i + sorte.randf_range(-0.22, 0.22)) / 11.0
		var longe := sorte.randf_range(0.78, 1.0) if i % 2 == 0 else sorte.randf_range(0.52, 0.68)
		bracos.append([Vector2(cos(a) * 53.0, sin(a) * 38.0) * longe, 3.2 if i % 2 == 0 else 4.4, sorte.randf_range(4.6, 6.6) if i % 2 == 0 else sorte.randf_range(3.6, 5.0)])
	var f := func(p: Vector2) -> float:
		var d := elip(p, Vector2.ZERO, 27, 21)
		for b: Array in bracos:
			d = une(d, caps(p, b[0] * 0.25, b[0], 9.0, b[1] * 0.55), 7)
			d = une(d, circ(p, b[0], b[2]), 3)
		return d
	return func(p: Vector2) -> Color:
		var d: float = f.call(p)
		var c := sobre(NADA, Color("#0e2f5c"), d - 3.2)
		c = sobre(c, Color("#4fc0ff"), d)
		c = sobre(c, Color("#2b8fe2"), maxf(d, -(f.call(p + Vector2(4, 5)) as float)))
		c = sobre(c, Color("#b5e8ff"), elip(p, Vector2(-5, -5), 15, 10))
		return sobre(c, Color.WHITE, minf(elip(p, Vector2(-9, -8), 6, 3.4), circ(p, Vector2(2, -10), 1.8)))

func arco(v: Array) -> Callable:
	return func(p: Vector2) -> Color:
		var d := 1e9
		for i in v.size() - 1: d = minf(d, caps(p, v[i], v[i + 1], 2.4, 2.4))
		var c := Color(1.0, 0.86, 0.25, 0.4 * pow(clampf(1.0 - d / 8.0, 0, 1), 1.6))
		c = sobre(c, Color(0.33, 0.2, 0.02, 0.8), d - 3.6, 1.6)
		c = sobre(c, Color("#ffd42a"), d - 1.6)
		return sobre(c, Color("#fffde8"), d + 0.4)

func p_arco1() -> Callable: return arco([Vector2(-66, 0), Vector2(-45, -10), Vector2(-30, 7), Vector2(-9, -9), Vector2(8, 10), Vector2(28, -7), Vector2(45, 8), Vector2(66, 0)])
func p_arco2() -> Callable: return arco([Vector2(-66, 0), Vector2(-50, 8), Vector2(-27, -8), Vector2(-14, 9), Vector2(11, -11), Vector2(25, 6), Vector2(48, -8), Vector2(66, 0)])

# ---------- tiros, apontados para a direita ----------
func p_t_agua() -> Callable:
	var f := func(p: Vector2) -> float: return une(circ(p, Vector2(9, 0), 15), caps(p, Vector2(4, 0), Vector2(-25, 0), 11, 0.6), 8)
	return func(p: Vector2) -> Color:
		var c := solida(p, f, Color("#45b9ff"), Color("#2787dc"), Color("#8fdcff"), 4.5, Color("#0b2a55"))
		return sobre(c, Color(1, 1, 1, 0.95), elip(p, Vector2(10, -6), 6.0, 3.6))

func p_t_fogo() -> Callable:
	var f := func(p: Vector2) -> float:
		var d := une(circ(p, Vector2(9, 0), 15), caps(p, Vector2(4, -4), Vector2(-26, -8), 10, 0.6), 7)
		d = une(d, caps(p, Vector2(4, 5), Vector2(-21, 11), 9, 0.6), 6)
		return une(d, caps(p, Vector2(2, 0), Vector2(-15, 1), 10, 1.0), 5)
	return func(p: Vector2) -> Color:
		var d: float = f.call(p)
		var c := sobre(NADA, Color("#5a1408"), d - 4.5)
		c = sobre(c, Color("#ff5a22"), d)
		c = sobre(c, Color("#ffa32b"), f.call((p - Vector2(3, 0)) * 1.42) / 1.42)
		return sobre(c, Color("#fff3b0"), circ(p, Vector2(12, 0), 6.5))

func p_t_esporo() -> Callable:
	return func(p: Vector2) -> Color:
		var c := NADA
		for g: Vector3 in [Vector3(-10, 8, 11), Vector3(11, 7, 10), Vector3(0, -11, 12)]:
			c = sobre(c, Color("#1f3d16"), circ(p, Vector2(g.x, g.y), g.z + 4.2))
		for g: Vector3 in [Vector3(-10, 8, 11), Vector3(11, 7, 10), Vector3(0, -11, 12)]:
			var o := Vector2(g.x, g.y)
			c = sobre(c, Color("#6cbf3f"), circ(p, o, g.z))
			c = sobre(c, Color("#b4f07a"), circ(p, o - Vector2(g.z, g.z) * 0.22, g.z * 0.58))
			c = sobre(c, Color("#f4ffd8"), circ(p, o - Vector2(g.z, g.z) * 0.36, g.z * 0.24))
		return c

func p_t_espinho() -> Callable:
	return func(p: Vector2) -> Color:
		var d := poli(p, PackedVector2Array([Vector2(26, 0), Vector2(-14, -11), Vector2(-20, 0), Vector2(-14, 11)]))
		var c := sobre(NADA, Color("#1c3512"), d - 4.5)
		c = sobre(c, Color("#4f8f2f"), d)
		c = sobre(c, Color("#a8e46a"), maxf(d, p.y))
		return sobre(c, Color("#f2ffd0"), maxf(d + 1.0, 12.0 - p.x))

func p_t_raio() -> Callable:
	var v := PackedVector2Array([Vector2(26, -3), Vector2(3, 13), Vector2(3, 3), Vector2(-26, 9), Vector2(-4, -13), Vector2(-3, -3)])
	return func(p: Vector2) -> Color:
		var d := poli(p, v)
		var c := sobre(Color(1, 0.86, 0.25, 0.0) if d > 0 else NADA, Color("#4a3203"), d - 4.2)
		c = sobre(c, Color("#ffcf1c"), d)
		return sobre(c, Color("#fffce0"), d + 2.6)

## Cristal dos totens, branco: a cor do lado vem na hora.
func p_t_cristal() -> Callable:
	return func(p: Vector2) -> Color:
		var v := [Vector2(26, 0), Vector2(0, 11), Vector2(-24, 0), Vector2(0, -11)]
		var d := poli(p, PackedVector2Array(v))
		var c := sobre(NADA, Color("#1a1420"), d - 4.2)
		for i in 4: c = sobre(c, [Color(0.72, 0.72, 0.76), Color(0.58, 0.58, 0.64), Color(0.86, 0.86, 0.9), Color.WHITE][i], poli(p, PackedVector2Array([Vector2.ZERO, v[i], v[(i + 1) % 4]])) - 0.3)
		return c
