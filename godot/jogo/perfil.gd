## Wee Beasts · progresso do jogador, salvo neste aparelho (user://perfil.json): moedas, níveis das cartas, troféus e ligas, missões do
## dia, rivais vencidos e as cartas novas que o lobby ainda vai apresentar. As contas nasceram no protótipo; desde 22/12 valem as daqui.
extends RefCounted

const D := preload("res://regras/dados.gd")
const Rng := preload("res://regras/rng.gd")
## Os testes rodam com "teste" depois de -- e gravam noutro arquivo, sem mexer no progresso de quem joga.
var ARQUIVO := "user://perfil_teste.json" if OS.get_cmdline_user_args().has("teste") else "user://perfil.json"

## Economia (conferida com testes/economia.gd): tudo em múltiplos de 10. Jogando de leve (6 a 10 partidas por dia), a primeira
## melhoria sai na segunda ou terceira partida, o baralho todo chega ao nível 3 em perto de uma semana e ao 5 em perto de um mês.
const NIVEL_CUSTO := [0, 0, 100, 500, 1000, 1500]              # moedas para chegar aos níveis 2, 3, 4 e 5
const LIGAS := [[0, "Bronze", "#c98a52", 0], [300, "Prata", "#cfd8dc", 200], [700, "Ouro", "#ffd54f", 300], [1200, "Cristal", "#8fdcff", 400], [2000, "Lenda", "#c9a0ff", 500]]      # troféus, nome, cor e moedas ao chegar nela
const PAGA := {"vitoria": 50, "empate": 30, "derrota": 20}     # moedas da partida, fora os totens e o baú
const PAGA_TOTEM := 10                                         # por totem ou Coração derrubado, ganhando ou perdendo
const BAU := [20, 30, 40, 50, 60]                              # o que pode vir no baú da vitória
const BAU_CHEIO := 150                                         # uma vitória em cada 12 traz o baú cheio
const MISSAO_PREMIO := 100
const BAU_DIARIO := 50          # moedas do baú que o lobby dá uma vez por dia
var bau_dia := ""               # o dia em que o baú diário foi aberto pela última vez
## Missões do dia, com a meta de cada tipo. Cada dia sai uma de três famílias diferentes, para nunca vir duas parecidas.
const MISSOES := {"vitoria": 2, "seguidas": 2, "intacto": 2, "time": 1, "rival": 1, "totens": 3, "dano": 4000, "coracao": 1, "avalanche": 2500,
	"cartas": 60, "todas": 2, "caras": 6, "partidas": 4, "el": 8, "forte": 8, "feiticos": 12, "voa": 8}
const FAMILIAS := [["vitoria", "intacto", "time", "rival", "seguidas"], ["totens", "dano", "coracao", "avalanche"], ["cartas", "todas", "caras", "partidas"], ["el", "forte", "feiticos", "voa"]]

var rival := "mossa"
var venceu := {}
var audio := 2
var leve := false               # efeitos leves sempre (Ajustes): para aparelho que engasga; save de antes de 23/12 não tem: fica no automático
var vibrar := true              # vibração do celular (Ajustes e pausa); save de antes de 22/12 não tem: fica ligada
var v := 0
var d := 0
var e := 0
var seq := 0
var baralho: Array = D.BARALHO_PADRAO.duplicate()
var moedas := 0
var niveis := {}
var missoes = null              # {dia, lista: [{k, el, prog, ok}]}
var trofeus := 0
var liga_max := 0

var tutor := false             # já viu as dicas da primeira partida
var novas: Array = []          # cartas liberadas que o lobby ainda não apresentou

func carrega() -> void:
	if not FileAccess.file_exists(ARQUIVO):
		return
	var f := FileAccess.open(ARQUIVO, FileAccess.READ)
	var s = JSON.parse_string(f.get_as_text())
	if not (s is Dictionary):
		return
	rival = str(s.get("rival", rival))
	venceu = s.get("venceu", {}) if s.get("venceu") is Dictionary else {}
	audio = clampi(int(s.get("audio", 2)), 0, 2)
	vibrar = bool(s.get("vibrar", true))
	leve = bool(s.get("leve", false))
	bau_dia = str(s.get("bau_dia", "")) if typeof(s.get("bau_dia", "")) == TYPE_STRING else ""
	v = int(s.get("v", 0)); d = int(s.get("d", 0)); e = int(s.get("e", 0)); seq = int(s.get("seq", 0))
	moedas = maxi(0, int(s.get("moedas", 0)))
	tutor = bool(s.get("tutor", false))
	niveis = s.get("niveis", {}) if s.get("niveis") is Dictionary else {}
	trofeus = maxi(0, int(s.get("trofeus", 0)))
	liga_max = clampi(int(s.get("ligaMax", 0)), 0, LIGAS.size() - 1)
	var m = s.get("missoes")
	missoes = m if m is Dictionary and m.get("lista") is Array and m.lista.all(_missao_ok) else null
	baralho = []
	for k in s.get("baralho", D.BARALHO_PADRAO):
		if D.existe(k) and not D.carta(k).ficha and liberada(k) and not baralho.has(k) and baralho.size() < 8:
			baralho.append(k)
	novas = []
	if s.get("novas") is Array:
		for k in s.novas:
			if D.existe(k) and liberada(k) and not novas.has(k): novas.append(k)
	else:      # save de antes de 22/12: as cartas de liga que você já tinha também ganham o nível com que elas chegam agora
		for k in D.todas():
			if D.carta(k).liga > 0 and liberada(k): niveis[k] = maxi(nivel(k), nivel_de_chegada(k))
	var ir := indice_rival(rival)
	if ir < 0 or not rival_liberado(ir):
		rival = D.RIVAIS[0].id

func salva() -> void:
	var f := FileAccess.open(ARQUIVO, FileAccess.WRITE)
	f.store_string(JSON.stringify({"rival": rival, "venceu": venceu, "audio": audio, "vibrar": vibrar, "leve": leve, "bau_dia": bau_dia, "v": v, "d": d, "e": e, "seq": seq,
		"baralho": baralho, "moedas": moedas, "niveis": niveis, "missoes": missoes, "trofeus": trofeus, "ligaMax": liga_max, "tutor": tutor, "novas": novas}))

# ---------- rivais, cartas e níveis ----------
func indice_rival(id: String) -> int:
	for i in D.RIVAIS.size():
		if D.RIVAIS[i].id == id: return i
	return -1

func rival_liberado(i: int) -> bool:
	return i == 0 or venceu.get(D.RIVAIS[i - 1].id, false)

func liberada(k: String) -> bool:
	return D.carta(k).liga <= liga_max

func nivel(k: String) -> int:
	return clampi(int(niveis.get(k, 1)), 1, D.NIVEL_MAX)

## A carta que uma liga libera já chega num nível que dá para usar ao lado do resto do baralho (Prata 2, Ouro 3, Cristal e Lenda 4): no
## nível 1, uma fera nova no dia 25 seria um prêmio que ninguém põe na mesa.
func nivel_de_chegada(k: String) -> int:
	return clampi(int(D.carta(k).liga) + 1, 1, D.NIVEL_MAX - 1)

## Moedas para subir a carta ao próximo nível, ou -1 se já está no máximo.
func custo_nivel(k: String) -> int:
	var n := nivel(k)
	return -1 if n >= D.NIVEL_MAX else NIVEL_CUSTO[n + 1]

func melhora(k: String) -> bool:
	if not liberada(k):            # carta trancada não sobe de nível nem cobra moedas
		return false
	var c := custo_nivel(k)
	if c < 0 or moedas < c:
		return false
	moedas -= c
	niveis[k] = nivel(k) + 1
	salva()
	return true

## Põe ou tira a carta do baralho. Devolve um aviso, ou "" se deu certo.
func troca(k: String) -> String:
	if not liberada(k):
		var l: Array = LIGAS[int(D.carta(k).liga)]
		return D.carta(k).nome + " se libera na Liga " + l[1] + " (" + str(l[0]) + " troféus)."
	if baralho.has(k):
		baralho.erase(k)
	elif baralho.size() >= 8:
		return "O baralho já tem 8 cartas. Tire uma para trocar."
	else:
		baralho.append(k)
	salva()
	return ""

func liga_de(t: int) -> int:
	var i := 0
	for j in LIGAS.size():
		if t >= LIGAS[j][0]: i = j
	return i

func todos_niveis() -> Dictionary:
	var n := {}
	for k in D.todas(): n[k] = nivel(k)
	return n

## Número com ponto de milhar, como se escreve aqui: 12345 -> "12.345".
static func milhar(n: int) -> String:
	var t := str(absi(n))
	var q := t.length() - 3
	while q > 0:
		t = t.insert(q, "."); q -= 3
	return ("-" if n < 0 else "") + t

# ---------- missões do dia ----------
## Baú diário: uma vez por dia, de graça. Devolve quantas moedas deu (0 se o de hoje já foi aberto).
func abre_bau_diario() -> int:
	if bau_dia == hoje(): return 0
	bau_dia = hoje()
	moedas += BAU_DIARIO
	salva()
	return BAU_DIARIO

static func hoje() -> String:
	var t := Time.get_date_dict_from_system()
	return "%d-%d-%d" % [t.year, t.month, t.day]

func missoes_do_dia() -> Array:
	var dia := hoje()
	if missoes != null and missoes.get("dia") == dia:
		return missoes.lista
	missoes = {"dia": dia, "lista": sorteia_missoes(dia)}
	return missoes.lista

## As três do dia, sorteadas pela data (as mesmas em qualquer aparelho): uma família descansa e cada uma das outras dá uma missão.
func sorteia_missoes(dia: String) -> Array:
	var q := dia.split("-")
	var n := int(Time.get_unix_time_from_datetime_dict({"year": int(q[0]), "month": int(q[1]), "day": int(q[2])}) / 86400)
	var r = Rng.new(n)
	var descansa: int = _da_vez(range(FAMILIAS.size()), n, 90)
	var el = null
	var lista := []
	for f in FAMILIAS.size():
		if f == descansa: continue
		var m := {"k": _da_vez(FAMILIAS[f], n, f), "el": null, "prog": 0, "ok": false}
		if m.k in ["el", "forte", "time"]:
			el = D.sorteia_el(el, r)      # duas missões de elemento no mesmo dia pedem elementos diferentes
			m.el = el
		elif m.k == "rival":              # um dos rivais que você já pode enfrentar
			var abertos := range(D.RIVAIS.size()).filter(rival_liberado)
			m["rv"] = D.RIVAIS[abertos[int(floor(r.next() * abertos.size()))]].id
		lista.append(m)
	return lista

## Missão lida do arquivo: o tipo tem de existir e trazer o elemento ou o rival de que ele precisa (senão o dia é sorteado de novo).
static func _missao_ok(m) -> bool:
	if not (m is Dictionary and MISSOES.has(m.get("k"))): return false
	if m.k in ["el", "forte", "time"]: return D.EL.has(m.get("el"))
	return m.k != "rival" or D.RIVAIS.any(func(r): return r.id == m.get("rv"))

## O item do dia n numa lista que gira embaralhada: todos saem antes de algum repetir, e nunca o mesmo dois dias seguidos.
static func _da_vez(lista: Array, n: int, sal: int):
	var t := lista.size()
	var l: Array = D.embaralha(lista.duplicate(), Rng.new(sal * 7919 + n / t))
	var antes: Array = D.embaralha(lista.duplicate(), Rng.new(sal * 7919 + n / t - 1))
	if l[0] == antes[t - 1]:
		l[0] = l[1]; l[1] = antes[t - 1]
	return l[n % t]

const DO_EL := {"fogo": "do Fogo", "planta": "da Planta", "pedra": "da Pedra", "eletrico": "do Elétrico", "agua": "da Água"}
static func nome_missao(m: Dictionary) -> String:
	match m.k:
		"vitoria": return "Dobradinha"
		"seguidas": return "No embalo"
		"intacto": return "Muralha"
		"time": return "Time " + DO_EL[m.el]
		"rival": return "Duelo marcado"
		"totens": return "Quebra-tudo"
		"dano": return "Pancadaria"
		"coracao": return "Direto no alvo"
		"avalanche": return "Avalanche"
		"cartas": return "Mão cheia"
		"todas": return "Time completo"
		"caras": return "Pesos-pesados"
		"partidas": return "Aquecimento"
		"forte": return "Ponto fraco"
		"feiticos": return "Chuva de feitiços"
		"voa": return "Céu aberto"
		_: return "Hora " + DO_EL[m.el]

static func texto_missao(m: Dictionary) -> String:
	var meta: int = MISSOES[m.k]
	match m.k:
		"vitoria": return "Vença %d partidas" % meta
		"seguidas": return "Vença %d partidas seguidas" % meta
		"intacto": return "Vença %d vezes sem perder totem" % meta
		"time": return "Vença com 2 cartas de %s no baralho" % D.EL[m.el]
		"rival": return "Vença um duelo com " + D.rival_de(m.rv).nome
		"totens": return "Derrube %d totens ou Corações" % meta
		"dano": return "Cause %s de dano em totens" % milhar(meta)
		"coracao": return "Derrube o Coração do rival"
		"avalanche": return "Cause %s de dano em totens numa partida" % milhar(meta)
		"cartas": return "Jogue %d cartas" % meta
		"todas": return "Use as 8 cartas em %d partidas" % meta
		"caras": return "Jogue %d cartas de custo 5 ou mais" % meta
		"partidas": return "Jogue %d partidas" % meta
		"forte": return "Jogue %d cartas fortes contra %s" % [meta, D.EL[m.el]]
		"feiticos": return "Use %d feitiços" % meta
		"voa": return "Chame %d feras que voam" % meta
		_: return "Jogue %d cartas de %s" % [meta, D.EL[m.el]]

## Quanto esta partida andou na missão.
static func conta_missao(m: Dictionary, p) -> int:
	var venceu_esta: bool = p.fim.vencedor == 0
	match m.k:
		"vitoria", "seguidas": return int(venceu_esta)
		"intacto": return int(venceu_esta and p.pontos()[1] == 0)
		"time": return int(venceu_esta and p.baralhos[0].filter(func(k): return D.carta(k).el == m.el).size() >= 2)
		"rival": return int(venceu_esta and p.rival != null and p.rival.id == m.rv)
		"totens": return p.pontos()[0]
		"dano", "avalanche": return roundi(p.stats.dano_estr[0])
		"coracao": return int(venceu_esta and p.fim.motivo == "coracao")
		"cartas": return p.stats.cartas[0]
		"todas": return int(p.baralhos[0].all(func(k): return p.stats.uso[0].has(k)))
		"partidas": return int(p.fim.motivo != "desistiu")
		"caras": return _jogadas(p, func(c): return c.custo >= 5)
		"feiticos": return _jogadas(p, func(c): return c.feitico)
		"voa": return _jogadas(p, func(c): return c.voa)
		"forte": return _jogadas(p, func(c): return D.FORTE[c.el] == m.el and c.curaArea <= 0)
		_: return _jogadas(p, func(c): return c.el == m.el)

## Quantas das cartas que você jogou nesta partida passam no teste.
static func _jogadas(p, vale: Callable) -> int:
	var n := 0
	for k in p.stats.uso[0]:
		if vale.call(D.carta(k)): n += p.stats.uso[0][k]
	return n

# ---------- fim de partida ----------
## Paga a partida e devolve o resumo para a tela de fim.
func encerra(p) -> Dictionary:
	var venc: int = p.fim.vencedor
	var r := {"moedas": 0, "trofeus": 0, "trofeus_antes": trofeus, "subiu": "", "novas": [], "cumpridas": [], "liberou": "", "liberou_i": -1, "bau": 0, "liga_bonus": 0}
	if venc == 0:
		v += 1; seq = maxi(0, seq) + 1
		if p.rival != null and not venceu.get(p.rival.id, false):
			venceu[p.rival.id] = true
			var i := indice_rival(p.rival.id)
			if i + 1 < D.RIVAIS.size():
				r.liberou = D.RIVAIS[i + 1].nome; r.liberou_i = i + 1
		r.bau = BAU_CHEIO if randi() % 12 == 0 else BAU[randi() % BAU.size()]
		moedas += r.bau          # o baú já vem pago: abrir só mostra quanto era, e sair sem abrir não perde nada
	elif venc == 1:
		d += 1; seq = 0
	else:
		e += 1
	var base: int = PAGA.vitoria if venc == 0 else (PAGA.empate if venc < 0 else PAGA.derrota)
	if venc == 1 and p.fim.motivo == "desistiu": base = 0      # desistir não paga o consolo, senão dava para juntar moedas desistindo
	r.moedas = base + PAGA_TOTEM * p.pontos()[0]
	var antes := trofeus
	trofeus = maxi(0, trofeus + (30 if venc == 0 else (5 if venc < 0 else -20)))
	r.trofeus = trofeus - antes      # o que mudou de verdade: com 0 troféus, perder não tira nada
	var liga := liga_de(trofeus)
	if liga > liga_max:
		r.subiu = LIGAS[liga][1]
		for k in D.todas():
			var lg := int(D.carta(k).liga)
			if lg > liga_max and lg <= liga:
				r.novas.append(k)
				niveis[k] = maxi(nivel(k), nivel_de_chegada(k))
				if not novas.has(k): novas.append(k)      # o lobby apresenta cada uma na volta
		for i in range(liga_max + 1, liga + 1): r.liga_bonus += LIGAS[i][3]
		liga_max = liga
		r.moedas += r.liga_bonus
	moedas += r.moedas
	for m in missoes_do_dia():
		if m.ok: continue
		var meta: int = MISSOES[m.k]
		var andou := maxi(0, conta_missao(m, p))
		if m.k == "seguidas" and venc != 0: m.prog = 0                 # perdeu ou empatou: a sequência recomeça
		elif m.k == "avalanche": m.prog = mini(meta, maxi(int(m.prog), andou))      # vale a melhor partida, não a soma
		else: m.prog = mini(meta, int(m.prog) + andou)
		if m.prog >= meta:
			m.ok = true; moedas += MISSAO_PREMIO; r.cumpridas.append(nome_missao(m))
	salva()
	return r

## O baú da vitória já entra nas moedas em encerra(); abrir o baú na tela só mostra o valor.
func abre_bau(_valor: int) -> void:
	pass
