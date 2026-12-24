## Wee Beasts · dados: medidas do vale, elementos, cartas, dificuldades e rivais.
## Começou como cópia do protótipo do navegador (prototipo/js/dados.js). Desde 21/12 o Godot é a referência e os
## números daqui valem; o protótipo ficou congelado. A ordem das cartas ainda importa: os sorteios dependem dela.
extends RefCounted

const W := 18.0
const H := 32.0
const FY0 := 15.0
const FY1 := 17.0
const DEFESA := 9.0      # do próprio lado da fenda, a fera vê um invasor de mais longe: de um totem até o Coração
const DEFESA_PERTO := 6.5      # e quem só ataca totens, em casa, defende se o invasor está perto
const VISAO := 5.2
const PASSO := 1.0 / 30.0
const T_PARTIDA := 180.0
const T_ALTA := 60.0
const T_FOLEGO := 60.0
const T_MARE := 25.0
const ESS_MAX := 10.0
const ESS_INICIO := 5.0
const ESS_TEMPO := 2.5       # segundos por ponto de essência (era 2,8: com menos espera entre uma troca e outra a partida não para)
const FILA_FALTA := 2.0      # quanta essência pode faltar para uma carta esperar na fila em vez de ser recusada
const T_NASCE := 0.7
const T_FEITICO := 0.55
const T_MIRA := 0.2          # quem atira leva este tempo para apontar para um alvo novo (é quando arma o tiro na tela)
const PONTES := [{"x": 3.5, "w": 2.0, "central": false}, {"x": 14.5, "w": 2.0, "central": false}, {"x": 9.0, "w": 2.0, "central": true}]

const COR := {"fogo": Color("#ff7043"), "agua": Color("#45b9ff"), "planta": Color("#86d65a"), "eletrico": Color("#ffe04d"),
	"pedra": Color("#c2a377"), "luar": Color("#f6e9bd"), "ocaso": Color("#b77cff"), "nevoa": Color("#e4efe6")}
const EL := {"fogo": "Fogo", "planta": "Planta", "pedra": "Pedra", "eletrico": "Elétrico", "agua": "Água"}
const CICLO := ["fogo", "planta", "pedra", "eletrico", "agua"]      # cada um vence o seguinte
const FORTE := {"fogo": "planta", "planta": "pedra", "pedra": "eletrico", "eletrico": "agua", "agua": "fogo"}

## Cartas. vida, dano por golpe, cad = segundos entre golpes, alc = alcance em casas, vel = casas por segundo, r = raio.
## A ordem importa: é a mesma do protótipo, e os sorteios de baralho dependem dela.
const _CARTAS := {
	"fagulhas": {"nome": "Fagulhas", "el": "fogo", "custo": 2, "qtd": 3, "hp": 122, "dano": 42, "cad": 0.9, "alc": 0.25, "vel": 1.7, "r": 0.34,
		"papel": "Enxame veloz", "desc": "Três faíscas que correm e mordem. Caem com pouco."},
	"javabrasa": {"nome": "Javabrasa", "el": "fogo", "custo": 4, "qtd": 1, "hp": 820, "dano": 150, "cad": 1.5, "alc": 0.3, "vel": 1.9, "r": 0.55, "soEstr": true,
		"papel": "Investida", "desc": "Corre direto nos totens. Em casa, ataca quem chegar perto."},
	"coralina": {"nome": "Coralina", "el": "agua", "custo": 3, "qtd": 1, "hp": 295, "dano": 80, "cad": 1.1, "alc": 5, "vel": 1.0, "r": 0.42, "ar": true, "proj": true,
		"papel": "Atiradora", "desc": "Cospe orbes de água de longe. Acerta quem voa."},
	"geiser": {"nome": "Gêiser", "el": "agua", "custo": 3, "feitico": true, "qtd": 1, "raio": 2.4, "dano": 300,
		"papel": "Feitiço em área", "desc": "Jorro que fere tudo no círculo. Fraco contra totens."},
	"orvalha": {"nome": "Orvalha", "el": "agua", "custo": 3, "qtd": 1, "hp": 300, "dano": 34, "cad": 1.0, "alc": 4, "vel": 1.0, "r": 0.4, "ar": true, "proj": true, "cura": 34, "raioCura": 3.8,
		"papel": "Curandeira", "desc": "Cura as feras amigas em volta a cada segundo. Bate fraco."},
	"cogumago": {"nome": "Cogumago", "el": "planta", "custo": 4, "qtd": 1, "hp": 390, "dano": 84, "cad": 1.8, "alc": 4.5, "vel": 0.95, "r": 0.45, "proj": true, "area": 1.4,
		"papel": "Dano em área", "desc": "Lança esporos que estouram em grupo. Só atinge o chão."},
	"enraizar": {"nome": "Enraizar", "el": "planta", "custo": 2, "feitico": true, "qtd": 1, "raio": 2.7, "dano": 145, "raiz": 3.0,
		"papel": "Feitiço de prisão", "desc": "Raízes seguram no lugar quem anda pelo chão."},
	"espinheiro": {"nome": "Espinheiro", "el": "planta", "custo": 4, "qtd": 1, "hp": 780, "dano": 62, "cad": 0.9, "alc": 5.5, "vel": 0, "r": 0.7, "ar": true, "proj": true, "predio": true, "vida": 32,
		"papel": "Construção", "desc": "Fica plantado e atira espinhos por 32 segundos. Atrai quem só ataca totens."},
	"zunivolt": {"nome": "Zunivolt", "el": "eletrico", "custo": 3, "qtd": 1, "hp": 262, "dano": 52, "cad": 0.65, "alc": 2.2, "vel": 1.6, "r": 0.4, "voa": true, "ar": true, "proj": true,
		"papel": "Voador", "desc": "Voa por cima da fenda e dá choques rápidos."},
	"trovoada": {"nome": "Trovoada", "el": "eletrico", "custo": 2, "feitico": true, "qtd": 1, "raio": 2.0, "dano": 138, "atordoa": 1.4,
		"papel": "Feitiço de choque", "desc": "Raio que fere e atordoa por um instante, no chão e no ar."},
	"pedregao": {"nome": "Pedregão", "el": "pedra", "custo": 6, "qtd": 1, "hp": 2500, "dano": 170, "cad": 2.2, "alc": 0.3, "vel": 0.7, "r": 0.8, "soEstr": true,
		"papel": "Tanque", "desc": "Lento e duro de cair. Vai direto nos totens; em casa, defende de perto."},
	"cascudo": {"nome": "Cascudo", "el": "pedra", "custo": 3, "qtd": 1, "hp": 700, "dano": 78, "cad": 1.2, "alc": 0.3, "vel": 1.05, "r": 0.5, "casco": 0.35,
		"papel": "Escudeiro", "desc": "Casco grosso: sofre 35% menos dano de tiros. Bom para segurar a frente."},
	"cinzalada": {"nome": "Cinzalada", "el": "fogo", "custo": 5, "qtd": 1, "hp": 600, "dano": 86, "cad": 1.55, "alc": 2.6, "vel": 1.05, "r": 0.6, "voa": true, "ar": true, "proj": true, "area": 1.0,
		"papel": "Voador pesado", "desc": "Morcego de brasa que voa devagar e cospe fogo em área."},
	"bolhuda": {"nome": "Bolhuda", "el": "agua", "custo": 4, "qtd": 1, "hp": 640, "dano": 64, "cad": 1.3, "alc": 0.3, "vel": 1.0, "r": 0.55, "divide": "bolhinha",
		"papel": "Divide ao cair", "desc": "Quando cai, vira duas Bolhinhas que continuam a briga."},
	"seiva": {"nome": "Seiva", "el": "planta", "custo": 3, "feitico": true, "qtd": 1, "raio": 2.6, "dano": 0, "curaArea": 360,
		"papel": "Feitiço de cura", "desc": "Cura na hora todas as suas feras dentro do círculo."},
	"colmeia": {"nome": "Colmeia", "el": "eletrico", "custo": 5, "qtd": 1, "hp": 700, "dano": 0, "cad": 1, "alc": 0, "vel": 0, "r": 0.7, "predio": true, "vida": 26, "gera": "zangao", "tGera": 3,
		"papel": "Construção que cria feras", "desc": "Fica plantada e solta um Zangão a cada 3 segundos, por 26 segundos."},
	"rolapedra": {"nome": "Rolapedra", "el": "pedra", "custo": 4, "qtd": 1, "hp": 560, "dano": 105, "cad": 1.4, "alc": 0.3, "vel": 1.9, "r": 0.5, "areaCorpo": 1.2,
		"papel": "Rolo veloz", "desc": "Rola rápido e o golpe acerta todos em volta do alvo, no chão."},
	"faiscol": {"nome": "Faiscol", "el": "eletrico", "custo": 4, "qtd": 1, "liga": 1, "hp": 400, "dano": 62, "cad": 1.35, "alc": 3.4, "vel": 1.15, "r": 0.45, "ar": true, "proj": true, "encadeia": 2,
		"papel": "Choque em cadeia", "desc": "Bichinho de antenas: o choque pula para até 2 inimigos perto do alvo."},
	"fornalha": {"nome": "Fornalha", "el": "fogo", "custo": 4, "qtd": 1, "liga": 2, "hp": 880, "dano": 78, "cad": 1.15, "alc": 5.4, "vel": 0, "r": 0.65, "predio": true, "vida": 34, "proj": true, "area": 1.0,
		"papel": "Construção que atira", "desc": "Forno de pedra que cospe brasas em área nas feras de chão, por 34 segundos."},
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
## Jeito de jogar do computador. O neutro não pende para lado nenhum (é o dos testes e o do seu lado na demonstração); cada rival
## troca só o que tem de diferente.
const JEITO := {
	"espera": 2.2,       # segundos até a primeira carta
	"inicio": 6.0,       # essência para o primeiro ataque
	"limiar": 5.0,       # essência para os ataques seguintes: sorteia de limiar até limiar + folga
	"folga": 3.0,
	"abre": 0.0,         # antes deste segundo não ataca: só constrói ou põe uma guarda no fundo
	"apoio": 0.0,        # essência para reforçar um ataque que já está andando (0 = a mesma do ataque)
	"guarda": 0.0,       # essência que deixa sobrar ao atacar quando tem feitiço de dano na mão
	"investe": 0.0,      # segundos sem mandar fera ao ataque até largar a defesa para juntar essência e atacar (0 = a defesa vem sempre antes)
	"investeTeto": 15.0, # ...e quantos segundos isso dura no máximo: sem ataque até lá, volta a defender e a contagem recomeça
	"alterna": 0.0,      # chance de abrir o outro flanco em vez de reforçar o que já está atacando
	"tanque": false,     # monta o ataque atrás do tanque, que sai do fundo
	"fundo": false,      # as feras saem de trás dos totens
	"obra": 0.0,         # vontade de ter sempre uma construção de pé
	"barato": 0.0,       # quanto pesa o custo na escolha da carta de ataque
	"veloz": 0.0,        # quanto gosta de fera rápida
	"gosto": {},         # pontos a mais por carta no ataque
	"enxerga": 19.5,     # até que altura do vale ele repara nas feras do outro lado (17 é a sua beira da fenda, 15 a dele)
	"olha": 18.5,        # a partir de que altura uma fera inimiga vira ameaça e ele se defende
	"reacao": 0.0,       # segundos entre ver a ameaça e responder
	"defende": 0.9,      # quanto de defesa quer contra cada ameaça (1 = o mesmo custo)
	"defesa": {},        # pontos a mais por carta na defesa
	"vale": 0.95,        # quanto o feitiço precisa render, em relação ao custo
	"grupo": 1,          # quantas feras quer pegar com um feitiço...
	"sozinha": 0.0,      # ...a não ser que renda tantas vezes o custo
	"raizSo": 0.0,       # quanto o Enraizar numa fera só precisa render, em vezes o custo (0 = prende qualquer uma)
	"mira": 0.0,         # 1 = mira onde a fera vai estar, 0 = onde está, abaixo de 0 = onde estava
	"dupla": false,      # prende o grupo com o Enraizar e solta outro feitiço em cima
	"fura": 0.0,         # quanto gosta de feitiço em quem segura o ataque dele
	"exagera": 0.0,      # tropeço: chance de se assustar e gastar demais numa defesa
	"distrai": 0.0,      # tropeço: chance de não reparar que a fera voa nem no elemento dela
	"pune": 0.0,         # conta a sua essência: com ela neste valor ou menos, ataca na hora pelo flanco menos guardado (0 = não conta)
	"esquiva": false,    # não põe fera embaixo de um feitiço seu que já vem caindo
}
## nivel: nível mínimo das feras do rival (a tela sobe junto com o seu baralho, veja nivel_rival em jogo/principal.gd);
## regen, passo e erro, quando existem: valem no lugar dos que vêm da dificuldade. abertura: cartas da primeira mão dele.
## jeito: o que ele tem de diferente do neutro. falas: o que ele diz no lugar de cada reação.
const RIVAIS := [
	{"id": "mossa", "nome": "Mossa", "titulo": "a Guardiã", "nivel": 1, "regen": 0.9, "dif": "facil", "passo": 0.6, "erro": 0.0, "tema": "vale", "fala": "Defende com calma e espera você errar.",
		"falas": {"Boa jogada!": "Bem pensado.", "Uau!": "Que força!", "Haha!": "Paciência vence.", "Grrr!": "Eu aguento."},
		"baralho": ["cascudo", "espinheiro", "coralina", "orvalha", "pedregao", "enraizar", "fagulhas", "seiva"], "abertura": ["espinheiro", "cascudo"],
		"jeito": {"espera": 3.5, "abre": 22.0, "investe": 30.0, "inicio": 7.0, "limiar": 5.5, "folga": 1.0, "apoio": 6.5, "fundo": true, "obra": 5.0, "olha": 20.0, "reacao": 1.7, "defende": 0.9,
			"defesa": {"espinheiro": 3.0, "cascudo": 1.5}, "vale": 1.0, "mira": -1.0, "exagera": 0.35, "distrai": 0.3}},
	{"id": "fagul", "nome": "Fagul", "titulo": "o Afobado", "nivel": 1, "regen": 0.96, "dif": "normal", "passo": 0.5, "erro": 0.0, "tema": "vulcao", "fala": "Ataca sem parar com feras baratas e rápidas.",
		"falas": {"Boa jogada!": "Boa! De novo!", "Uau!": "Caramba!", "Haha!": "Rápido demais!", "Grrr!": "Não vale!"},
		"baralho": ["fagulhas", "cogulinhos", "zunivolt", "dentuco", "javabrasa", "rolapedra", "trovoada", "enraizar"], "abertura": ["fagulhas", "cogulinhos"],
		"jeito": {"espera": 0.8, "inicio": 2.0, "limiar": 3.8, "folga": 0.8, "alterna": 0.5, "barato": 0.5, "veloz": 1.0, "enxerga": 24.0, "olha": 15.0, "reacao": 0.5, "defende": 0.5, "vale": 1.0, "raizSo": 2.0, "fura": 0.35}},
	{"id": "bruma", "nome": "Dona Bruma", "titulo": "a Feiticeira", "nivel": 1, "regen": 1.0, "dif": "normal", "erro": 0.0, "tema": "pantano", "fala": "Guarda essência para os feitiços e pune feras juntas.",
		"falas": {"Boa jogada!": "Eu já previa...", "Uau!": "Curioso...", "Haha!": "Hihihi, caíram!", "Grrr!": "Isso terá volta..."},
		"baralho": ["geiser", "trovoada", "enraizar", "seiva", "cogumago", "bolhuda", "javabrasa", "coralina"], "abertura": ["enraizar", "geiser", "bolhuda"],
		"jeito": {"espera": 3.0, "abre": 8.0, "inicio": 7.0, "limiar": 6.0, "folga": 2.0, "guarda": 3.0, "fundo": true, "enxerga": 25.0, "reacao": 0.5, "vale": 0.9, "grupo": 2, "sozinha": 1.9, "mira": 1.0, "dupla": true, "pune": 2.5, "esquiva": true}},
	{"id": "cascalho", "nome": "Rei Cascalho", "titulo": "o Pesado", "nivel": 1, "regen": 1.01, "dif": "dificil", "tema": "neve", "fala": "Monta ataques grandes com tanque, cura e construções.",
		"falas": {"Boa jogada!": "Nada mau.", "Uau!": "Hmpf!", "Haha!": "Esmaguei!", "Grrr!": "Minha muralha!"},
		"baralho": ["pedregao", "orvalha", "colmeia", "cinzalada", "cascudo", "geiser", "zunivolt", "espinheiro"], "abertura": ["pedregao", "orvalha"],
		"jeito": {"espera": 2.5, "inicio": 6.0, "limiar": 6.5, "folga": 1.0, "apoio": 3.0, "tanque": true, "obra": 3.0, "enxerga": 24.0, "reacao": 0.3,
			"gosto": {"pedregao": 3.0}, "defesa": {"orvalha": -6.0, "cinzalada": -2.0}, "grupo": 2, "sozinha": 2.0, "mira": 1.0, "esquiva": true}},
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
