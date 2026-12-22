## Wee Beasts · dados: medidas do vale, elementos, cartas, dificuldades e rivais.
## Começou como cópia do protótipo do navegador (prototipo/js/dados.js). Desde 21/12 o Godot é a referência e os
## números daqui valem; o protótipo ficou congelado. A ordem das cartas ainda importa: os sorteios dependem dela.
extends RefCounted

const W := 18.0
const H := 32.0
const FY0 := 15.0
const FY1 := 17.0
const VISAO := 5.2
const PASSO := 1.0 / 30.0
const T_PARTIDA := 180.0
const T_ALTA := 60.0
const T_FOLEGO := 60.0
const T_MARE := 25.0
const ESS_MAX := 10.0
const ESS_INICIO := 5.0
const ESS_TEMPO := 2.8
const T_NASCE := 0.7
const T_FEITICO := 0.55
const PONTES := [{"x": 3.5, "w": 2.0, "central": false}, {"x": 14.5, "w": 2.0, "central": false}, {"x": 9.0, "w": 2.0, "central": true}]

const COR := {"fogo": Color("#ff7043"), "agua": Color("#45b9ff"), "planta": Color("#86d65a"), "eletrico": Color("#ffe04d"),
	"pedra": Color("#c2a377"), "luar": Color("#f6e9bd"), "ocaso": Color("#b77cff"), "nevoa": Color("#e4efe6")}
const EL := {"fogo": "Fogo", "planta": "Planta", "pedra": "Pedra", "eletrico": "Elétrico", "agua": "Água"}
const CICLO := ["fogo", "planta", "pedra", "eletrico", "agua"]      # cada um vence o seguinte
const FORTE := {"fogo": "planta", "planta": "pedra", "pedra": "eletrico", "eletrico": "agua", "agua": "fogo"}

## Cartas. vida, dano por golpe, cad = segundos entre golpes, alc = alcance em casas, vel = casas por segundo, r = raio.
## A ordem importa: é a mesma do protótipo, e os sorteios de baralho dependem dela.
const _CARTAS := {
	"fagulhas": {"nome": "Fagulhas", "el": "fogo", "custo": 2, "qtd": 3, "hp": 110, "dano": 42, "cad": 0.9, "alc": 0.25, "vel": 1.7, "r": 0.34,
		"papel": "Enxame veloz", "desc": "Três faíscas que correm e mordem. Caem com pouco."},
	"javabrasa": {"nome": "Javabrasa", "el": "fogo", "custo": 4, "qtd": 1, "hp": 820, "dano": 150, "cad": 1.5, "alc": 0.3, "vel": 1.9, "r": 0.55, "soEstr": true,
		"papel": "Investida", "desc": "Ignora as feras e corre direto para os totens."},
	"coralina": {"nome": "Coralina", "el": "agua", "custo": 3, "qtd": 1, "hp": 310, "dano": 80, "cad": 1.1, "alc": 5, "vel": 1.0, "r": 0.42, "ar": true, "proj": true,
		"papel": "Atiradora", "desc": "Cospe orbes de água de longe. Acerta quem voa."},
	"geiser": {"nome": "Gêiser", "el": "agua", "custo": 3, "feitico": true, "qtd": 1, "raio": 2.4, "dano": 300,
		"papel": "Feitiço em área", "desc": "Jorro que fere tudo no círculo. Fraco contra totens."},
	"orvalha": {"nome": "Orvalha", "el": "agua", "custo": 3, "qtd": 1, "hp": 300, "dano": 34, "cad": 1.0, "alc": 4, "vel": 1.0, "r": 0.4, "ar": true, "proj": true, "cura": 34, "raioCura": 3.8,
		"papel": "Curandeira", "desc": "Cura as feras amigas em volta a cada segundo. Bate fraco."},
	"cogumago": {"nome": "Cogumago", "el": "planta", "custo": 4, "qtd": 1, "hp": 390, "dano": 90, "cad": 1.8, "alc": 4.5, "vel": 0.95, "r": 0.45, "proj": true, "area": 1.4,
		"papel": "Dano em área", "desc": "Lança esporos que estouram em grupo. Só atinge o chão."},
	"enraizar": {"nome": "Enraizar", "el": "planta", "custo": 2, "feitico": true, "qtd": 1, "raio": 2.7, "dano": 130, "raiz": 2.6,
		"papel": "Feitiço de prisão", "desc": "Raízes seguram no lugar quem anda pelo chão."},
	"espinheiro": {"nome": "Espinheiro", "el": "planta", "custo": 4, "qtd": 1, "hp": 820, "dano": 66, "cad": 0.9, "alc": 5.5, "vel": 0, "r": 0.7, "ar": true, "proj": true, "predio": true, "vida": 32,
		"papel": "Construção", "desc": "Fica plantado e atira espinhos por 32 segundos. Atrai quem só ataca totens."},
	"zunivolt": {"nome": "Zunivolt", "el": "eletrico", "custo": 3, "qtd": 1, "hp": 275, "dano": 52, "cad": 0.65, "alc": 2.2, "vel": 1.6, "r": 0.4, "voa": true, "ar": true, "proj": true,
		"papel": "Voador", "desc": "Voa por cima da fenda e dá choques rápidos."},
	"trovoada": {"nome": "Trovoada", "el": "eletrico", "custo": 2, "feitico": true, "qtd": 1, "raio": 2.0, "dano": 125, "atordoa": 1.3,
		"papel": "Feitiço de choque", "desc": "Raio que fere e atordoa por um instante, no chão e no ar."},
	"pedregao": {"nome": "Pedregão", "el": "pedra", "custo": 6, "qtd": 1, "hp": 2500, "dano": 170, "cad": 2.2, "alc": 0.3, "vel": 0.7, "r": 0.8, "soEstr": true,
		"papel": "Tanque", "desc": "Anda devagar, aguenta muito e só quer derrubar totens."},
	"cascudo": {"nome": "Cascudo", "el": "pedra", "custo": 3, "qtd": 1, "hp": 740, "dano": 78, "cad": 1.2, "alc": 0.3, "vel": 1.05, "r": 0.5, "casco": 0.35,
		"papel": "Escudeiro", "desc": "Casco grosso: sofre 35% menos dano de tiros. Bom para segurar a frente."},
	"cinzalada": {"nome": "Cinzalada", "el": "fogo", "custo": 5, "qtd": 1, "hp": 600, "dano": 86, "cad": 1.55, "alc": 2.6, "vel": 1.05, "r": 0.6, "voa": true, "ar": true, "proj": true, "area": 1.0,
		"papel": "Voador pesado", "desc": "Ave de brasa que voa devagar e cospe fogo em área."},
	"bolhuda": {"nome": "Bolhuda", "el": "agua", "custo": 4, "qtd": 1, "hp": 640, "dano": 64, "cad": 1.3, "alc": 0.3, "vel": 1.0, "r": 0.55, "divide": "bolhinha",
		"papel": "Divide ao cair", "desc": "Quando cai, vira duas Bolhinhas que continuam a briga."},
	"seiva": {"nome": "Seiva", "el": "planta", "custo": 3, "feitico": true, "qtd": 1, "raio": 2.6, "dano": 0, "curaArea": 300,
		"papel": "Feitiço de cura", "desc": "Cura na hora todas as suas feras dentro do círculo."},
	"colmeia": {"nome": "Colmeia", "el": "eletrico", "custo": 5, "qtd": 1, "hp": 700, "dano": 0, "cad": 1, "alc": 0, "vel": 0, "r": 0.7, "predio": true, "vida": 26, "gera": "zangao", "tGera": 3,
		"papel": "Construção que cria feras", "desc": "Fica plantada e solta um Zangão a cada 3 segundos, por 26 segundos."},
	"rolapedra": {"nome": "Rolapedra", "el": "pedra", "custo": 4, "qtd": 1, "hp": 560, "dano": 105, "cad": 1.4, "alc": 0.3, "vel": 1.9, "r": 0.5, "areaCorpo": 1.2,
		"papel": "Rolo veloz", "desc": "Rola rápido e o golpe acerta todos em volta do alvo, no chão."},
	"faiscol": {"nome": "Faiscol", "el": "eletrico", "custo": 4, "qtd": 1, "liga": 1, "hp": 400, "dano": 62, "cad": 1.35, "alc": 3.4, "vel": 1.15, "r": 0.45, "ar": true, "proj": true, "encadeia": 2,
		"papel": "Choque em cadeia", "desc": "Bichinho de antenas: o choque pula para até 2 inimigos perto do alvo."},
	"fornalha": {"nome": "Fornalha", "el": "fogo", "custo": 4, "qtd": 1, "liga": 2, "hp": 820, "dano": 70, "cad": 1.4, "alc": 5.2, "vel": 0, "r": 0.65, "predio": true, "vida": 30, "proj": true, "area": 0.8,
		"papel": "Construção que atira", "desc": "Forno de pedra que cospe brasas em área nas feras de chão, por 30 segundos."},
	"maremoto": {"nome": "Maremoto", "el": "agua", "custo": 4, "feitico": true, "qtd": 1, "liga": 3, "raio": 2.8, "dano": 310, "empurra": 2.4,
		"papel": "Feitiço que empurra", "desc": "Onda que fere e empurra as feras de chão para trás."},
	"cogulinhos": {"nome": "Cogulinhos", "el": "planta", "custo": 2, "qtd": 2, "liga": 1, "hp": 210, "dano": 52, "cad": 1.1, "alc": 0.3, "vel": 1.3, "r": 0.34,
		"papel": "Dupla barata", "desc": "Dois cogumelinhos que correm juntos e mordem rápido."},
	"dentuco": {"nome": "Dentuço", "el": "pedra", "custo": 3, "qtd": 1, "liga": 2, "hp": 520, "dano": 118, "cad": 1.2, "alc": 0.3, "vel": 1.5, "r": 0.45,
		"papel": "Espadachim veloz", "desc": "Corre de espada na mão e bate forte no que estiver na frente."},
	"nevasco": {"nome": "Nevasco", "el": "agua", "custo": 5, "qtd": 1, "liga": 4, "hp": 1500, "dano": 92, "cad": 1.6, "alc": 0.3, "vel": 0.85, "r": 0.72, "areaCorpo": 1.0,
		"papel": "Gigante de gelo", "desc": "Bola de pelo gelada e lenta: aguenta muito e bate em todos em volta."},
	# feras que só nascem de outras cartas; não entram no baralho
	"bolhinha": {"nome": "Bolhinha", "el": "agua", "custo": 1, "qtd": 1, "hp": 200, "dano": 38, "cad": 1.0, "alc": 0.25, "vel": 1.3, "r": 0.32, "ficha": true},
	"zangao": {"nome": "Zangão", "el": "eletrico", "custo": 1, "qtd": 1, "hp": 100, "dano": 32, "cad": 0.8, "alc": 0.4, "vel": 1.9, "r": 0.26, "voa": true, "ar": true, "ficha": true},
}
const _BOOLS := ["voa", "ar", "proj", "soEstr", "predio", "feitico", "ficha"]
const _NUMS := ["custo", "qtd", "hp", "dano", "cad", "alc", "vel", "r", "area", "vida", "casco", "cura", "raioCura", "tGera", "areaCorpo",
	"encadeia", "raio", "raiz", "atordoa", "curaArea", "empurra", "liga"]
const _TEXTOS := ["divide", "gera"]

const BARALHO_PADRAO := ["fagulhas", "javabrasa", "coralina", "geiser", "cogumago", "enraizar", "zunivolt", "pedregao"]
const DIFS := {
	"facil": {"nome": "Fácil", "regen": 0.75, "passo": 1.5, "erro": 0.35},
	"normal": {"nome": "Normal", "regen": 1.0, "passo": 0.85, "erro": 0.1},
	"dificil": {"nome": "Difícil", "regen": 1.15, "passo": 0.45, "erro": 0.0},
}
## nivel: nível mínimo das feras do rival (a tela sobe junto com o seu baralho, veja nivel_rival em jogo/principal.gd);
## regen, quando existe: essência do rival no lugar da que vem da dificuldade.
const RIVAIS := [
	{"id": "mossa", "nome": "Mossa", "titulo": "a Guardiã", "nivel": 1, "dif": "facil", "tema": "vale", "pressa": 1.5, "fala": "Defende com calma e espera você errar.",
		"baralho": ["cascudo", "espinheiro", "coralina", "orvalha", "pedregao", "enraizar", "fagulhas", "seiva"]},
	{"id": "fagul", "nome": "Fagul", "titulo": "o Afobado", "nivel": 1, "dif": "normal", "tema": "vulcao", "pressa": -1.0, "fala": "Ataca sem parar com feras baratas e rápidas.",
		"baralho": ["fagulhas", "javabrasa", "zunivolt", "rolapedra", "bolhuda", "trovoada", "enraizar", "cogumago"]},
	{"id": "bruma", "nome": "Dona Bruma", "titulo": "a Feiticeira", "nivel": 1, "regen": 1.05, "dif": "normal", "tema": "pantano", "pressa": 0.5, "fala": "Guarda essência para os feitiços e pune feras juntas.",
		"baralho": ["geiser", "trovoada", "enraizar", "seiva", "cogumago", "bolhuda", "javabrasa", "coralina"]},
	{"id": "cascalho", "nome": "Rei Cascalho", "titulo": "o Pesado", "nivel": 1, "regen": 1.05, "dif": "dificil", "tema": "neve", "pressa": 0.0, "fala": "Monta ataques grandes com tanque, cura e construções.",
		"baralho": ["pedregao", "orvalha", "colmeia", "cinzalada", "cascudo", "geiser", "zunivolt", "espinheiro"]},
]
const NIVEL_MAX := 5
const NIVEL_GANHO := 0.08
const FILHA_DE := {"bolhinha": "bolhuda", "zangao": "colmeia"}

static var _cache := {}
static var _todas: Array = []

## Ficha completa de uma carta: os campos que faltam vêm como falso, zero ou texto vazio, e todo número é float.
static func carta(k: String) -> Dictionary:
	if _cache.has(k):
		return _cache[k]
	var c: Dictionary = _CARTAS[k].duplicate()
	for b in _BOOLS:
		c[b] = bool(c.get(b, false))
	for n in _NUMS:
		c[n] = float(c.get(n, 0.0))
	for s in _TEXTOS:
		c[s] = String(c.get(s, ""))
	_cache[k] = c
	return c

static func existe(k) -> bool:
	return k is String and _CARTAS.has(k)

## Todas as cartas que podem entrar num baralho, na ordem do protótipo.
static func todas() -> Array:
	if _todas.is_empty():
		for k in _CARTAS:
			if not _CARTAS[k].get("ficha", false):
				_todas.append(k)
	return _todas

static func rival_de(id: String) -> Dictionary:
	for r in RIVAIS:
		if r.id == id:
			return r
	return RIVAIS[0]

## Embaralha no lugar, com o sorteio da partida (Fisher-Yates, igual ao protótipo).
static func embaralha(a: Array, rng) -> Array:
	var i := a.size() - 1
	while i > 0:
		var j := int(floor(rng.next() * (i + 1)))
		var t = a[i]; a[i] = a[j]; a[j] = t
		i -= 1
	return a

static func sorteia_el(exceto, rng) -> String:
	var e: String = ""
	while true:
		e = CICLO[int(floor(rng.next() * CICLO.size()))]
		if e != exceto:
			break
	return e

## Baralho do rival: 8 cartas com pelo menos uma que derruba totens, uma que acerta o ar, um feitiço e três baratas.
static func baralho_rival(rng, lista = null) -> Array:
	var base: Array = lista if lista != null else todas()
	for t in 60:
		var b: Array = embaralha(base.duplicate(), rng).slice(0, 8)
		var so_estr := false
		var ar := false
		var feit := false
		var baratas := 0
		for k in b:
			var c := carta(k)
			if c.soEstr: so_estr = true
			if c.ar and not c.feitico and not c.predio: ar = true
			if c.feitico: feit = true
			if c.custo <= 3 and not c.feitico: baratas += 1
		if so_estr and ar and feit and baratas >= 3:
			return b
	return BARALHO_PADRAO.duplicate()

static func baralho_valido(b) -> bool:
	if not (b is Array) or b.size() != 8:
		return false
	var visto := {}
	for k in b:
		if not existe(k) or carta(k).ficha or visto.has(k):
			return false
		visto[k] = true
	return true
