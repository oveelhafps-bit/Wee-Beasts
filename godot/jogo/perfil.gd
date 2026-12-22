## Wee Beasts · progresso do jogador, salvo neste computador (user://perfil.json).
## As contas são as do protótipo: moedas, níveis das cartas, troféus e ligas, missões do dia e rivais vencidos.
extends RefCounted

const D := preload("res://regras/dados.gd")
const Rng := preload("res://regras/rng.gd")
## Os testes rodam com "teste" depois de -- e gravam noutro arquivo, sem mexer no progresso de quem joga.
var ARQUIVO := "user://perfil_teste.json" if OS.get_cmdline_user_args().has("teste") else "user://perfil.json"

const NIVEL_CUSTO := [0, 0, 60, 120, 240, 480]
const LIGAS := [[0, "Bronze", "#c98a52"], [300, "Prata", "#cfd8dc"], [700, "Ouro", "#ffd54f"], [1200, "Cristal", "#8fdcff"], [2000, "Lenda", "#c9a0ff"]]
const MISSAO_PREMIO := 50
const MISSOES := {"cartas": 20, "totens": 3, "vitoria": 2, "dano": 4000, "el": 8}    # meta de cada tipo, na ordem do protótipo

var rival := "mossa"
var venceu := {}
var audio := 2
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
	v = int(s.get("v", 0)); d = int(s.get("d", 0)); e = int(s.get("e", 0)); seq = int(s.get("seq", 0))
	moedas = maxi(0, int(s.get("moedas", 0)))
	tutor = bool(s.get("tutor", false))
	niveis = s.get("niveis", {}) if s.get("niveis") is Dictionary else {}
	trofeus = maxi(0, int(s.get("trofeus", 0)))
	liga_max = clampi(int(s.get("ligaMax", 0)), 0, LIGAS.size() - 1)
	var m = s.get("missoes")
	missoes = m if m is Dictionary and m.get("lista") is Array else null
	baralho = []
	for k in s.get("baralho", D.BARALHO_PADRAO):
		if D.existe(k) and not D.carta(k).ficha and liberada(k) and not baralho.has(k) and baralho.size() < 8:
			baralho.append(k)
	var ir := indice_rival(rival)
	if ir < 0 or not rival_liberado(ir):
		rival = D.RIVAIS[0].id

func salva() -> void:
	var f := FileAccess.open(ARQUIVO, FileAccess.WRITE)
	f.store_string(JSON.stringify({"rival": rival, "venceu": venceu, "audio": audio, "v": v, "d": d, "e": e, "seq": seq,
		"baralho": baralho, "moedas": moedas, "niveis": niveis, "missoes": missoes, "trofeus": trofeus, "ligaMax": liga_max, "tutor": tutor}))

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

# ---------- missões do dia (mesmo sorteio do protótipo, então saem as mesmas nos dois) ----------
static func hoje() -> String:
	var t := Time.get_date_dict_from_system()
	return "%d-%d-%d" % [t.year, t.month, t.day]

func missoes_do_dia() -> Array:
	var dia := hoje()
	if missoes != null and missoes.get("dia") == dia:
		return missoes.lista
	var h := 7
	for ch in dia:
		h = (h * 31 + ch.unicode_at(0)) & 0xFFFFFFFF
	var r = Rng.new(h)
	var tipos: Array = D.embaralha(MISSOES.keys(), r).slice(0, 3)
	var lista := []
	for k in tipos:
		lista.append({"k": k, "el": D.CICLO[int(floor(r.next() * D.CICLO.size()))] if k == "el" else null, "prog": 0, "ok": false})
	missoes = {"dia": dia, "lista": lista}
	return lista

static func texto_missao(m: Dictionary) -> String:
	match m.k:
		"cartas": return "Jogue 20 cartas"
		"totens": return "Derrube 3 totens ou Corações"
		"vitoria": return "Vença 2 partidas"
		"dano": return "Cause 4000 de dano em totens"
		_: return "Jogue 8 cartas de " + D.EL[m.el]

static func conta_missao(m: Dictionary, p) -> int:
	match m.k:
		"cartas": return p.stats.cartas[0]
		"totens": return p.pontos()[0]
		"vitoria": return 1 if p.fim.vencedor == 0 else 0
		"dano": return roundi(p.stats.dano_estr[0])
		_:
			var n := 0
			for k in p.stats.uso[0]:
				if D.carta(k).el == m.el: n += p.stats.uso[0][k]
			return n

# ---------- fim de partida ----------
## Paga a partida e devolve o resumo para a tela de fim.
func encerra(p) -> Dictionary:
	var venc: int = p.fim.vencedor
	var r := {"moedas": 0, "trofeus": 0, "trofeus_antes": trofeus, "subiu": "", "novas": [], "cumpridas": [], "liberou": "", "liberou_i": -1, "bau": 0}
	if venc == 0:
		v += 1; seq = maxi(0, seq) + 1
		if p.rival != null and not venceu.get(p.rival.id, false):
			venceu[p.rival.id] = true
			var i := indice_rival(p.rival.id)
			if i + 1 < D.RIVAIS.size():
				r.liberou = D.RIVAIS[i + 1].nome; r.liberou_i = i + 1
		r.bau = 20 + randi() % 41
		moedas += r.bau          # o baú já vem pago: abrir só mostra quanto era, e sair sem abrir não perde nada
	elif venc == 1:
		d += 1; seq = 0
	else:
		e += 1
	var base := 40 if venc == 0 else (20 if venc < 0 else 15)
	if venc == 1 and p.fim.motivo == "desistiu": base = 0      # desistir não paga o consolo, senão dava para juntar moedas desistindo
	r.moedas = base + 10 * p.pontos()[0]
	var antes := trofeus
	trofeus = maxi(0, trofeus + (30 if venc == 0 else (5 if venc < 0 else -20)))
	r.trofeus = trofeus - antes      # o que mudou de verdade: com 0 troféus, perder não tira nada
	var liga := liga_de(trofeus)
	if liga > liga_max:
		r.subiu = LIGAS[liga][1]
		for k in D.todas():
			var lg := int(D.carta(k).liga)
			if lg > liga_max and lg <= liga: r.novas.append(k)
		liga_max = liga
		r.moedas += 100
	moedas += r.moedas
	for m in missoes_do_dia():
		if m.ok: continue
		var meta: int = MISSOES[m.k]
		m.prog = mini(meta, int(m.prog) + maxi(0, conta_missao(m, p)))
		if m.prog >= meta:
			m.ok = true; moedas += MISSAO_PREMIO; r.cumpridas.append(texto_missao(m))
	salva()
	return r

## O baú da vitória já entra nas moedas em encerra(); abrir o baú na tela só mostra o valor.
func abre_bau(_valor: int) -> void:
	pass
