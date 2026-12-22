## Resistência: minutos de toques, arrastos, teclas, voltas, pausas, trocas de janela e quadros lentos sorteados em todas as telas e contra os
## quatro rivais, com saves velhos e estragados no começo. Falha se aparecer um erro de script, se uma tela travar (sem botão, partida ou
## fenda parada, painel do fim que não abre) ou se no fim não der para voltar ao lobby e jogar uma carta com toques de verdade.
## Antes da bagunça, uma partida dirigida confere com toques de verdade o que entrou por último: carta solta no campo do rival e em cima
## de um totem, defesa de casa, totem ferido, os degraus da qualidade, pausa com troca de janela, os fogos da vitória. Na bagunça, as
## mesmas coisas saem sorteadas, e cada partida tem de começar com as listas da anterior vazias.
## Uso: Godot --path . -s res://testes/resistencia.gd -- pasta teste [segundos=80] [semente=1]     (sai com 1 se algo falhou)
extends SceneTree
const D := preload("res://regras/dados.gd")
const Perfil := preload("res://jogo/perfil.gd")
const Principal := preload("res://jogo/principal.gd")
const ARQUIVO := "user://perfil_resistencia.json"

## Escuta os erros do motor e dos scripts, com o lugar de cada um.
class Escuta extends Logger:
	var erros := {}
	var trava := Mutex.new()
	func _log_error(funcao: String, arq: String, linha: int, codigo: String, razao: String, _editor: bool, tipo: int, pilha: Array[ScriptBacktrace]) -> void:
		if tipo == ERROR_TYPE_WARNING: return
		var onde := "%s:%d %s" % [arq, linha, funcao]
		for q in pilha:
			if q.get_frame_count() > 0: onde = "%s:%d %s" % [q.get_frame_file(0), q.get_frame_line(0), q.get_frame_function(0)]
		trava.lock()
		var k := onde + " | " + (razao if razao != "" else codigo)
		erros[k] = erros.get(k, 0) + 1
		trava.unlock()

var j
var escuta := Escuta.new()
var a := {"segundos": "80", "semente": "1"}
var rng := RandomNumberGenerator.new()
var certos := 0
var errados := 0
var n := 0
var inicio := 0
var fase := "saves"              # saves, solta (tudo sorteado), saida (só o caminho de volta)
var conta := {}                  # quantas vezes cada ação saiu
var telas := {}                  # por quais telas passou, e em quantos quadros
var partidas := 0
var acabadas := 0
var dedo := false                # o dedo sorteado está apertado
var parado := {}                 # o que não anda -> há quantos segundos do jogo
var pt_antes := -1.0
var ritmo := 0.0
var saida_t := 0.0
var mais_lento := 0
var tex_max := 0.0
var antes := 0
var niveis_vistos := {}          # em que degraus da qualidade as partidas rodaram
var listas_max := {}             # o maior tamanho de cada lista de efeitos
var listas_ruins := {}           # o que uma partida nova herdou da anterior
var listas_det := ""             # a primeira vez que isso aconteceu, com o que havia nas listas
var p_listas = null              # a partida que já teve as listas conferidas

func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		if "=" in s: a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	rng.seed = int(a.semente); seed(int(a.semente))
	OS.add_logger(escuta)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	saves()

func confere(nome: String, ok: bool) -> void:
	if ok: certos += 1
	else: errados += 1
	print("%s: %s" % ["ok " if ok else "ERRO", nome])

# ---------- saves ----------
## Cada save estragado ou velho tem de abrir sem erro, com valores que o jogo aguenta.
func saves() -> void:
	var bom := {"rival": "fagul", "venceu": {"mossa": true}, "audio": 1, "v": 3, "d": 2, "e": 1, "seq": 1, "baralho": D.BARALHO_PADRAO, "moedas": 250, "niveis": {"fagulhas": 3}, "missoes": null, "trofeus": 340, "ligaMax": 1, "tutor": true, "novas": []}
	var casos := {"vazio": "", "cortado": JSON.stringify(bom).left(90), "não é JSON": "\u0001lixo{{{", "lista": "[1,2,3]", "número": "42", "de antes das novas": _sem(bom, ["novas", "tutor", "missoes"])}
	for k: String in bom:      # cada campo com o tipo errado, um por vez
		for v in [null, "texto", -5, 1e18, [], {}, [null, 3, "nada"], {"mossa": "sim", "fagulhas": "dez"}, true]:
			var b := bom.duplicate(true); b[k] = v
			casos["%s = %s" % [k, JSON.stringify(v)]] = JSON.stringify(b)
	casos["só o que a primeira versão gravava"] = JSON.stringify({"rival": "mossa", "venceu": {}, "audio": 2, "v": 1, "d": 0, "e": 0})
	casos["campos que esta versão não conhece"] = JSON.stringify(_com(_com(bom, "passe", {"nivel": 3}), "amigos", ["a", "b"]))
	casos["baralho com carta que não existe mais"] = JSON.stringify(_com(_com(bom, "baralho", ["fagulhas", "sumiu", "coralina", 7, null]), "novas", ["sumiu"]))
	casos["missão sem alvo"] = JSON.stringify(_com(bom, "missoes", {"dia": Perfil.hoje(), "lista": [{"k": "el", "el": null, "prog": "x", "ok": 0}, {"k": "rival"}, {"k": "vitoria"}]}))
	casos["missão com números trocados"] = JSON.stringify(_com(bom, "missoes", {"dia": Perfil.hoje(), "lista": [{"k": "vitoria", "el": null, "prog": null, "ok": null}, {"k": "totens", "prog": "2"}, {"k": "cartas"}]}))
	# o celular apagou no meio da gravação: volta a cópia do fim da última partida, com as moedas dela
	_grava(ARQUIVO + ".copia", JSON.stringify(_com(bom, "moedas", 777))); _grava(ARQUIVO, casos.cortado)
	Principal.confere_save(ARQUIVO)
	var salvo = Perfil.new()
	salvo.ARQUIVO = ARQUIVO; salvo.carrega()
	confere("save cortado no meio volta pela cópia (moedas %d de 777)" % salvo.moedas, salvo.moedas == 777)
	limpa()
	# o save e a cópia estragaram: o que sobrou fica guardado com outro nome e o jogo começa do zero, sem erro
	_grava(ARQUIVO + ".copia", "{{{"); _grava(ARQUIVO, casos.cortado)
	var ja0 := _erros()
	Principal.confere_save(ARQUIVO)
	salvo = Perfil.new()
	salvo.ARQUIVO = ARQUIVO; salvo.carrega()
	confere("save e cópia estragados: guarda o que sobrou e começa do zero", FileAccess.file_exists(ARQUIVO + ".estragado") and not FileAccess.file_exists(ARQUIVO) and salvo.trofeus == 0 and salvo.baralho.size() == 8 and _erros() == ja0)
	limpa()
	var ruins := []
	for nome: String in casos:
		_grava(ARQUIVO, casos[nome])
		var ja := _erros()
		var p = Perfil.new()
		p.ARQUIVO = ARQUIVO
		Principal.confere_save(ARQUIVO)
		p.carrega()
		var ms: Array = p.missoes_do_dia()
		for m in ms: Perfil.nome_missao(m); Perfil.texto_missao(m)
		p.todos_niveis()
		var ok: bool = p.moedas >= 0 and p.trofeus >= 0 and p.liga_max >= 0 and p.liga_max < Perfil.LIGAS.size() and p.audio in [0, 1, 2] and p.indice_rival(p.rival) >= 0 and p.baralho.size() <= 8 and p.baralho.all(func(k): return D.existe(k)) and p.novas.all(func(k): return D.existe(k)) and p.v is int and p.niveis is Dictionary
		if not ok or _erros() > ja: ruins.append(nome)
	confere("%d saves velhos e estragados abrem sem erro%s" % [casos.size(), "" if ruins.is_empty() else ": falharam " + ", ".join(ruins)], ruins.is_empty())

func _grava(arq: String, txt: String) -> void:
	var f := FileAccess.open(arq, FileAccess.WRITE)
	f.store_string(txt)

func limpa() -> void:
	for fim_nome in ["", ".copia", ".estragado"]:
		if FileAccess.file_exists(ARQUIVO + fim_nome): DirAccess.remove_absolute(ProjectSettings.globalize_path(ARQUIVO + fim_nome))

func _sem(d: Dictionary, ks: Array) -> String:
	var b := d.duplicate(true)
	for k in ks: b.erase(k)
	return JSON.stringify(b)

func _com(d: Dictionary, k: String, v) -> Dictionary:
	var b := d.duplicate(true); b[k] = v
	return b

func _erros() -> int:
	var s := 0
	for k in escuta.erros: s += escuta.erros[k]
	return s

# ---------- a tela ----------
func abre() -> void:
	limpa()
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)

## O perfil de cada volta: novato com as dicas ligadas, no meio do caminho com cartas por apresentar (e abrindo as imagens como o
## navegador, sem outra linha de execução), e no topo de tudo.
func veste(q: int) -> void:
	var p = j.perfil
	j.com_linhas = q % 3 != 1 and OS.has_feature("threads")
	p.ARQUIVO = ARQUIVO
	p.baralho = D.BARALHO_PADRAO.duplicate(); p.audio = [2, 1, 0][q % 3]; j.som.audio = p.audio
	match q % 3:
		0: p.tutor = false; p.trofeus = 0; p.liga_max = 0; p.moedas = 0; p.niveis = {}; p.novas = []; p.venceu = {}
		1: p.tutor = true; p.trofeus = 690; p.liga_max = 1; p.moedas = 5000; p.novas = ["faiscol"]; p.venceu = {"mossa": true}
		2: p.tutor = true; p.trofeus = 2100; p.liga_max = 4; p.moedas = 90000; p.novas = []; p.venceu = {"mossa": true, "fagul": true, "bruma": true, "cascalho": true}

func _process(dt: float) -> bool:
	n += 1
	var agora := Time.get_ticks_msec()
	if n == 2: abre()
	if n < 8: return false
	if n == 8:
		veste(2); fase = "dirigida"; antes = agora
		Engine.time_scale = 3.0
		print("telas: %s" % root.size)
	if agora - antes > mais_lento: mais_lento = agora - antes
	antes = agora
	telas[j.tela] = telas.get(j.tela, 0) + 1
	if n % 50 == 0: tex_max = maxf(tex_max, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0)
	vigia(dt)
	mede_listas()
	if fase == "dirigida":
		if dirigida(dt):
			veste(0); j.vai_menu(); j.leveza.desiste = false; fase = "solta"; inicio = agora; Engine.time_scale = 1.0
		return false
	var seg := (agora - inicio) / 1000.0
	if fase == "solta":
		if seg > float(a.segundos):
			fase = "saida"; saida_t = seg; solta_dedo(Vector2(-9, -9))
			Engine.time_scale = 3.0; root.size = Vector2i(432, 960)
		else: sorteia(seg)
	elif volta() or seg - saida_t > 25.0: return fim()
	return false

var veste_em := 0
var voltou := -9.0
var fim_visto = null
func sorteia(seg: float) -> void:
	# de tempos em tempos: outro ritmo de quadros (até 10 por segundo do relógio do jogo), outra janela, outro perfil
	if seg > ritmo:
		ritmo = seg + rng.randf_range(2.0, 5.0)
		Engine.time_scale = [1.0, 3.0, 5.0, 8.0, 30.0][rng.randi() % 5]
		if rng.randf() < 0.3: root.size = [Vector2i(432, 960), Vector2i(540, 960), Vector2i(360, 800), Vector2i(960, 540), Vector2i(700, 700), Vector2i(300, 900)][rng.randi() % 6]; soma("janela")
	if seg > (veste_em + 1) * float(a.segundos) / 3.0:
		veste_em += 1; veste(veste_em); j.vai_menu()
	if j.p != null and j.p != fim_visto:      # partida nova: cada uma contra um rival; a metade já começa perto do fim
		fim_visto = j.p; partidas += 1
		if partidas % 2 == 0: j.p.resta = rng.randf_range(4.0, 40.0)
	if j.tela == "menu" and rng.randf() < 0.002: j.rival_i = partidas % 4; j.rival_ver = j.rival_i
	if j.tela == "partida" and j.p != null and j.p.fim == null and j.contagem <= 0.0 and rng.randf() < 0.012: novidade()
	if rng.randf() > 0.12: return
	var vs: Vector2 = root.get_visible_rect().size
	var x := rng.randf()
	if x < 0.42 and not j.botoes.is_empty():
		var b: Dictionary = j.botoes[rng.randi() % j.botoes.size()]
		# desistir é um toque raro, senão nenhuma partida chega ao fim sozinha
		if b.f.get_method() in ["pede_desistir", "desiste"] and rng.randf() < 0.9: return
		toque(b.r.get_center() + Vector2(rng.randf_range(-0.4, 0.4) * b.r.size.x, rng.randf_range(-0.4, 0.4) * b.r.size.y)); soma("botão")
	elif x < 0.72 and j.tela == "partida":      # uma jogada: carta e lugar, por toque ou arrastando
		var de: Vector2 = j.mao_r[rng.randi() % 4].get_center()
		var ate: Vector2 = j.w2s(rng.randf_range(0, 18), rng.randf_range(2, 31))
		if rng.randf() < 0.5: toque(de); toque(ate); soma("carta por toque")
		else:
			dedo_em(0, de, true)
			for k in 3: arrasta(0, de.lerp(ate, (k + 1) / 3.0))
			if rng.randf() < 0.85: dedo_em(0, ate, false)
			else: dedo = true      # fica apertado: outra ação vem por cima
			soma("carta arrastada")
	elif x < 0.8: toque(Vector2(rng.randf() * vs.x, rng.randf() * vs.y)); soma("toque solto")
	elif x < 0.86: solta_dedo(Vector2(rng.randf() * vs.x, rng.randf() * vs.y)); dedo_em(1, Vector2(rng.randf() * vs.x, rng.randf() * vs.y), true); dedo_em(1, Vector2.ZERO, false); soma("segundo dedo")
	elif x < 0.93:
		var ev := InputEventKey.new()
		ev.keycode = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_8, KEY_ESCAPE, KEY_P, KEY_M, KEY_ENTER, KEY_LEFT, KEY_RIGHT, KEY_SPACE][rng.randi() % 13]
		ev.pressed = true
		root.push_input(ev, true); soma("tecla")
	elif x < 0.955:
		if j.tela == "menu":      # no lobby, dois seguidos podem fechar o aplicativo de propósito
			if j.tv - voltou < 4.0: return
			voltou = j.tv
		j.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST); soma("voltar do Android")
	elif x < 0.98:      # saiu do aplicativo e voltou (nos testes a pausa sozinha fica desligada: liga à mão)
		for q in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED]: j.propagate_notification(q)
		if j.tela == "partida" and j.p != null and j.p.fim == null: j.pausa = true
		for q in [Node.NOTIFICATION_APPLICATION_RESUMED, Node.NOTIFICATION_APPLICATION_FOCUS_IN]: j.propagate_notification(q)
		soma("saiu e voltou")
	elif j.p != null and j.p.fim == null and rng.randf() < 0.25: j.p.encerra(rng.randi() % 3 - 1, ["coracao", "tempo", "folego", "vida"][rng.randi() % 4]); soma("fim de repente")

func soma(q: String) -> void: conta[q] = conta.get(q, 0) + 1

## O que entrou por último no jogo, sorteado no meio da partida: totem em chamas, invasor em casa, carta solta onde não pode,
## a qualidade mudando de degrau, a aba do navegador escondida.
func novidade() -> void:
	var p = j.p
	match rng.randi() % 6:
		0:
			for s in p.estr:
				if s.vivo and rng.randf() < 0.6: s.hp = maxf(1.0, s.hpMax * rng.randf_range(0.08, 0.55))
			soma("totem ferido")
		1:
			for lado in 2:      # um invasor perto de cada Coração: quem está em casa defende
				for s in p.estr:
					if s.lado == lado and s.tipo == "coracao" and s.vivo and p.unid.size() < 40:
						var u: Dictionary = p.cria_unid(["cascudo", "fagulhas", "zunivolt", "pedregao"][rng.randi() % 4], 1 - lado, s.x + rng.randf_range(-4.0, 4.0), s.y + (-2.4 if lado == 0 else 2.4))
						u.nasce = 0.0; p.unid.append(u)
			soma("invasor em casa")
		2:      # em cima de um totem ou do Coração, de qualquer lado; no meio da fenda; nos cantos; fora do vale
			var s: Dictionary = p.estr[rng.randi() % p.estr.size()]
			var onde: Vector2 = [Vector2(s.x, s.y), Vector2(9.0, 16.0), Vector2(0.0, 0.0), Vector2(18.0, 32.0), Vector2(-6.0, 40.0), Vector2(9.0, 3.0)][rng.randi() % 6]
			p.ess[0] = 10.0
			toque(j.mao_r[rng.randi() % 4].get_center()); toque(j.w2s(onde.x, onde.y)); soma("carta onde não pode")
		3: j.leveza.nivel = rng.randi() % 3; soma("qualidade de degrau trocado")
		4:      # quadros lentos de verdade: a qualidade corta sozinha (e a partida seguinte devolve um degrau)
			for i in 260: j.leveza.mede(0.045)
			soma("quadros lentos")
		5:      # a aba do navegador escondida e de volta, com um quadro comprido no retorno
			j.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			j.leveza.mede(0.133); j._process(0.133)
			j.propagate_notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
			soma("aba escondida")

## Os tamanhos das listas de efeitos: o maior de cada uma, e o que uma partida nova herdou da anterior (tem de começar vazia).
func mede_listas() -> void:
	var l := {"partículas": j.parts.size(), "efeitos": j.fx.size(), "textos": j.textos.size(), "cartas voando": j.voos.size(), "recuos": j.recuo.size(), "fortes": j.forte_cd.size(),
		"danos": j.dano_acum.size() + j.dano_cd.size(), "golpes": j.golpes.size() + j.congela.size(), "avisos de totem": j.alerta_totem.size() + j.ult_apanhou.size(), "poses": j.poses.size(),
		"ondas": j.choque.ondas.size()}
	for k: String in l: listas_max[k] = maxi(listas_max.get(k, 0), l[k])
	if j.tela == "partida" and j.p != null and j.p.fim == null: niveis_vistos[j.leveza.nivel] = true
	# cada texto leva a marca da partida em que foi visto pela primeira vez: um toque na contagem já escreve «Espere o Vai!», e esse
	# é da partida nova, não herdado
	var de: int = j.p.get_instance_id() if j.p != null else 0
	var velhos := 0
	for q: Dictionary in j.textos:
		if not q.has("_de"): q["_de"] = de
		elif q["_de"] != de: velhos += 1
	# com a contagem recém-aberta ainda não nasceu mais nada: o que houver nas outras listas veio da partida passada
	if j.p == null or j.p == p_listas or j.tela != "partida" or j.contagem <= 0.0 or j.contagem > 2.9: return
	p_listas = j.p
	l["textos"] = velhos
	for k: String in l:
		if l[k] > (2 if k in ["efeitos", "partículas"] else 0):
			listas_ruins[k] = maxi(listas_ruins.get(k, 0), l[k])
			if listas_det == "": listas_det = " (contagem %.2f, pausa %s, quadro %d; textos %s; efeitos %s)" % [j.contagem, j.pausa, n, j.textos.map(func(q): return q.get("s", "?")), j.fx.map(func(q): return q.get("tipo", "?"))]

# ---------- a partida dirigida ----------
## Um passo por vez, cada um com o tempo do jogo que precisar. O que entrou por último, conferido com toques de verdade.
const DIRIGIDA := ["d_entra", "d_campo_rival", "d_confere_campo_rival", "d_totem", "d_confere_totem", "d_defesa", "d_confere_defesa", "d_fere", "d_confere_fere",
	"d_qualidade", "d_pausa", "d_confere_pausa", "d_confere_volta", "d_fogos", "d_confere_fogos", "d_revanche", "d_confere_degrau"]
var dir_i := 0
var dir_t := 0.0                 # tempo do jogo neste passo
var dir := {}                    # o que um passo deixa para o seguinte
func dirigida(dt: float) -> bool:
	if dir_i >= DIRIGIDA.size(): return true
	dir_t += minf(dt, 0.1)
	if call(DIRIGIDA[dir_i]):
		dir_i += 1; dir_t = 0.0
	elif dir_t > 15.0:
		confere("a partida dirigida parou em %s (tela %s, pausa %s)" % [DIRIGIDA[dir_i], j.tela, j.pausa], false)
		dir_i = DIRIGIDA.size()
	return dir_i >= DIRIGIDA.size()

## Uma fera da mão (nem feitiço nem construção), de preferência das que brigam com qualquer um. -1 se a mão não tem nenhuma.
func _fera_da_mao() -> int:
	var melhor := -1
	for i in 4:
		var k: String = j.p.maos[0].mao[i]
		var c := D.carta(k)
		if c.feitico or c.predio: continue
		if not k in ["javabrasa", "pedregao"]: return i
		melhor = i
	return melhor

func _joga(i: int, x: float, y: float) -> void:
	j.p.ess[0] = 10.0
	dir.cartas = j.p.stats.cartas[0]; dir.ids = {}
	for u in j.p.unid: dir.ids[u.id] = true
	toque(j.mao_r[i].get_center()); toque(j.w2s(x, y))

func _novas() -> Array:
	return j.p.unid.filter(func(u): return u.lado == 0 and not dir.ids.has(u.id))

func d_entra() -> bool:
	if not dir.has("entrou"):
		dir.entrou = true; dir.janela = root.size
		j.rival_i = 0; j.rival_ver = 0
		j.batalha()
	if j.tela != "partida" or j.p == null or j.contagem > 0.0 or j.fenda_q > 0.0: return false
	for ia in j.p.ias:
		if ia != null: ia.t = 1e9      # o rival fica quieto: a cena é só nossa
	return true

func d_campo_rival() -> bool:
	var i := _fera_da_mao()
	if i < 0: dir.sem_fera = true
	else: _joga(i, 9.0, 6.0)
	return true

func d_confere_campo_rival() -> bool:
	if dir_t < 0.3: return false
	var novas := _novas()
	confere("carta solta no campo do rival nasce no ponto permitido mais perto (y %s)" % [novas.map(func(u): return snappedf(u.y, 0.1))],
		dir.has("sem_fera") or (j.p.stats.cartas[0] == dir.cartas + 1 and not novas.is_empty() and novas.all(func(u): return u.y > D.FY1 - 0.2 and u.y < D.FY1 + 3.5)))
	return true

func d_totem() -> bool:
	var i := _fera_da_mao()
	for s in j.p.estr:
		if s.lado == 0 and s.tipo == "totem" and s.vivo: dir.totem = s
	if i < 0 or not dir.has("totem"): dir.sem_fera = true
	else: _joga(i, dir.totem.x, dir.totem.y)
	return true

func d_confere_totem() -> bool:
	if dir_t < 0.3: return false
	var novas := _novas()
	var meio := Vector2.ZERO
	for u in novas: meio += Vector2(u.x, u.y) / novas.size()
	confere("carta solta em cima do totem nasce no espaço livre ao lado",
		dir.has("sem_fera") or (j.p.stats.cartas[0] == dir.cartas + 1 and not novas.is_empty() and meio.distance_to(Vector2(dir.totem.x, dir.totem.y)) > dir.totem.r * 0.8))
	return true

func d_defesa() -> bool:
	var i := _fera_da_mao()
	if i < 0:
		dir.sem_fera = true; return true
	var p = j.p
	for s in p.estr:
		if s.lado == 0 and s.tipo == "coracao":
			var ini: Dictionary = p.cria_unid("cascudo", 1, s.x, s.y - 2.2)
			ini.hp = 1e6; ini.nasce = 0.0; p.unid.append(ini); dir.invasor = ini.id
	_joga(i, 4.5, 28.0)
	return true

func d_confere_defesa() -> bool:
	var viu: bool = _novas().any(func(u): return u.alvo != null and u.alvo.get("id", -1) == dir.get("invasor", -2))
	if not viu and dir_t < 5.0 and not dir.has("sem_fera"): return false
	confere("fera solta em casa vai no invasor que bate no Coração", viu or dir.has("sem_fera"))
	for u in j.p.unid:
		if u.id == dir.get("invasor", -2): u.hp = 1.0      # e o invasor sai de cena
	return true

func d_fere() -> bool:
	for s in j.p.estr:
		if s.vivo: s.hp = s.hpMax * 0.25
	return true

func d_confere_fere() -> bool:
	var fumaca: bool = j.fx.any(func(q): return q.tipo == "peca" and q.get("folha", "") in ["fumaca", "fogo"])
	var chama: bool = j.parts.any(func(q): return q.f in ["chama", "brasa"])
	if not (fumaca and chama) and dir_t < 4.0: return false
	confere("totem ferido solta fumaça e pega fogo", fumaca and chama)
	return true

func d_qualidade() -> bool:
	var l = j.leveza
	l.desiste = true      # travada no degrau que a cena escolhe: fogo, fumaça e feras desenhados em cada um
	l.nivel = 1 if dir_t < 0.5 else 2
	if dir_t < 1.0: return false
	# solta de novo: o vale calmo a 60 e depois quadros lentos de verdade. Corta os dois degraus sozinha.
	l.desiste = false; l.nivel = 0; l.nova_partida(); l.piso = 0.0; l.inutil = 0.0
	for i in 120: l.mede(1.0 / 60.0)
	for i in 200: l.mede(0.04)
	confere("dentro do jogo, quadros lentos de verdade cortam os dois degraus", l.nivel == 2)
	l.desiste = true      # e a cena segue no degrau mais leve
	return true

func d_pausa() -> bool:
	for q in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED]: j.propagate_notification(q)
	j.pausa = true      # nos testes a pausa sozinha fica desligada: liga à mão
	root.size = Vector2i(700, 700) if dir.janela != Vector2i(700, 700) else Vector2i(432, 960)
	dir.t_partida = j.p.t
	return true

func d_confere_pausa() -> bool:
	if dir_t < 0.8: return false
	dir.parou = j.pausa and j.p.t == dir.t_partida
	for q in [Node.NOTIFICATION_APPLICATION_RESUMED, Node.NOTIFICATION_APPLICATION_FOCUS_IN]: j.propagate_notification(q)
	root.size = dir.janela
	return true

func d_confere_volta() -> bool:
	if dir_t < 0.3: return false      # a janela de volta já foi desenhada: os botões estão no lugar
	if j.pausa and dir_t - dir.get("toque_t", -9.0) > 0.7:
		dir.toque_t = dir_t; aperta("alterna_pausa", j.alterna_pausa)
	if (j.pausa or j.p.t <= dir.t_partida) and dir_t < 4.0: return false
	confere("pausa ao sair do aplicativo, janela de outro tamanho, volta e continua de onde parou", dir.parou and not j.pausa and j.p.t > dir.t_partida and root.size == dir.janela)
	dir.erase("toque_t")
	return true

func d_fogos() -> bool:
	if not dir.has("golpe"):      # o Coração do rival por um fio e uma fera nossa ao lado: a partida acaba pelo caminho de verdade
		dir.golpe = true
		for s in j.p.estr:
			if s.lado == 1 and s.tipo == "coracao":
				s.hp = 1.0
				var u: Dictionary = j.p.cria_unid("fagulhas", 0, s.x, s.y + 1.8)
				u.nasce = 0.0; j.p.unid.append(u)
	return j.p.fim != null

func d_confere_fogos() -> bool:
	var nomes := {}
	for q in j.fx:
		if q.tipo == "peca" and q.get("folha", "") != "": nomes[q.folha] = true
	var viu: bool = ["fogo", "agua", "eletrico", "planta"].all(func(k): return nomes.has(k))
	if not viu and dir_t < 1.0: return false
	confere("a vitória solta os fogos (vencedor %s)" % [j.p.fim.vencedor], viu and j.p.fim.vencedor == 0)
	return true

func d_revanche() -> bool:
	if dir.has("acabada") and j.p != dir.acabada: return true
	if j.tela != "fim": return false
	if not dir.has("acabada"):      # a qualidade sai cortada desta partida: a seguinte tem de devolver um degrau
		dir.acabada = j.p
		var l = j.leveza
		l.desiste = false; l.nivel = 2; l.faltam = 0; l.tentou = false
	if dir_t - dir.get("toque_t", -9.0) > 0.7:
		dir.toque_t = dir_t; aperta("proxima_partida", j.proxima_partida)
	return false

func d_confere_degrau() -> bool:
	if j.tela != "partida" or j.p == dir.acabada or j.contagem <= 0.0 or j.contagem > 2.9: return false
	confere("a partida seguinte devolve um degrau da qualidade cortada", j.leveza.nivel == 1 and j.leveza.tentou)
	j.leveza.nivel = 0; j.leveza.tentou = false; j.leveza.falhas = 0; j.leveza.faltam = 0
	return true

# ---------- travou? ----------
## Cada coisa que tem de andar, há quanto tempo do jogo está parada.
func vigia(dt: float) -> void:
	dt = minf(dt, 0.1)
	var p = j.p
	var na_partida: bool = j.tela == "partida" and not j.pausa
	parou("a partida não anda", na_partida and j.contagem <= 0.0 and p != null and p.fim == null and p.t == pt_antes, dt, 3.0)
	parou("o painel do fim não abre", na_partida and p != null and p.fim != null, dt, 5.0)
	parou("a contagem não anda", na_partida and j.contagem > 0.0, dt, 6.0)
	parou("a fenda não abre", j.fenda_q > 0.0 or j.fenda_fecha, dt, 4.0)
	parou("tela sem nenhum botão", j.botoes.is_empty(), dt, 3.0)
	parou("carta nova que não passa", not j.revela.is_empty() and j.revela.s0 > 0.0 and j.tv - j.revela.s0 > 2.0 and j.tela == "menu", dt, 3.0)
	if p != null:
		pt_antes = p.t
		if p.fim != null and not p.has_meta("contada"): p.set_meta("contada", true); acabadas += 1

func parou(nome: String, sim: bool, dt: float, limite: float) -> void:
	if not sim: parado[nome] = 0.0; return
	parado[nome] = parado.get(nome, 0.0) + dt
	if parado[nome] > limite:
		parado[nome] = -1e9      # conta uma vez só
		confere("%s (tela %s, pausa %s)" % [nome, j.tela, j.pausa], false)

# ---------- dedos ----------
func dedo_em(i: int, pos: Vector2, aperta: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = i; ev.position = root.get_final_transform() * pos; ev.pressed = aperta
	Input.parse_input_event(ev); Input.flush_buffered_events()

func arrasta(i: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = i; ev.position = root.get_final_transform() * pos
	Input.parse_input_event(ev); Input.flush_buffered_events()

func solta_dedo(pos: Vector2) -> void:
	if dedo: dedo_em(0, pos, false)
	dedo = false

func toque(pos: Vector2) -> void:
	solta_dedo(pos)
	dedo_em(0, pos, true); dedo_em(0, pos, false)

# ---------- a saída ----------
## Depois da bagunça, só com toques nos botões da tela: volta ao lobby, entra numa partida e joga uma carta.
var passo := 0
var passou := 0.0
func volta() -> bool:
	passou += minf(get_root().get_process_delta_time(), 0.1)
	if passou < 0.35: return false
	passou = 0.0
	if passo == 1 and j.tela == "partida" and j.p.stats.cartas[0] > 0:
		confere("da bagunça até uma carta jogada na partida seguinte, só com toques", true)
		return true
	if j.tela == "partida":
		if passo == 1 and not j.pausa:
			if j.contagem <= 0.0: j.p.ess[0] = 10.0; toque(j.mao_r[0].get_center()); toque(j.w2s(6, 25))
			return false
		if j.p.fim == null:
			if j.sair_conf: aperta("desiste", j.desiste)
			elif j.pausa: aperta("pede_desistir", j.pede_desistir)
			else: aperta("alterna_pausa", j.alterna_pausa)
	elif j.tela == "fim": aperta("sai_do_fim", j.sai_do_fim)
	elif not j.revela.is_empty() or not j.festa_nv.is_empty(): toque(root.get_visible_rect().get_center())
	elif j.tela == "menu":
		if passo == 0: passo = 1; confere("voltou ao lobby só com toques", true)
		j.perfil.baralho = D.BARALHO_PADRAO.duplicate()
		if j.perfil.rival_liberado(j.rival_ver): aperta("batalha", j.batalha)
		else: j.ve_rival(0)
	elif j.tela == "baralho" and j.perfil.baralho.size() != 8: j.baralho_padrao()
	else:      # baralho, ligas e guia: a aba do lobby, ou o Pronto
		for b in j.botoes:
			if b.f.get_method() == "vai_menu" or (b.f.get_method() == "vai_aba" and b.f.get_bound_arguments() == ["menu"]): toque(b.r.get_center()); break
	return false

func aperta(_nome: String, f: Callable) -> void:
	for k in range(j.botoes.size() - 1, -1, -1):
		if j.botoes[k].f == f: toque(j.botoes[k].r.get_center()); return

var acabou := false
func _finalize() -> void:
	if not acabou:
		print("ERRO: o jogo se fechou sozinho no meio do teste (tela %s)\nresistencia: %d certos, %d errados" % [j.tela if is_instance_valid(j) else "?", certos, errados + 1])
		quit(1)

func fim() -> bool:
	acabou = true
	if passo == 0 or j.tela != "partida" or j.p.stats.cartas[0] == 0:
		confere("sair da bagunça (parou em: tela %s, pausa %s, fenda %.1f, contagem %.1f)" % [j.tela, j.pausa, j.fenda_q, j.contagem], false)
	confere("nenhuma tela travou", not parado.values().any(func(v): return v < -1e8))
	confere("cada partida começa com as listas da anterior vazias%s" % ("" if listas_ruins.is_empty() else ": sobrou %s%s" % [listas_ruins, listas_det]), listas_ruins.is_empty())
	confere("as listas de efeitos têm teto: %s" % [listas_max], listas_max.get("partículas", 0) <= 700 and listas_max.get("efeitos", 0) <= 400 and listas_max.get("textos", 0) <= 120 and listas_max.get("poses", 0) <= 90)
	confere("partidas nos três degraus da qualidade: %s" % [niveis_vistos.keys()], niveis_vistos.size() == 3)
	confere("passou por todas as telas: %s" % [telas], ["menu", "partida", "fim", "baralho", "ligas", "guia"].all(func(t): return telas.has(t)))
	confere("%d partidas, %d até o fim" % [partidas, acabadas], partidas >= mini(3, int(float(a.segundos) / 25.0)) and acabadas >= 1)
	var ks: Array = escuta.erros.keys()
	confere("nenhum erro de script" if ks.is_empty() else "%d erros de script" % _erros(), ks.is_empty())
	for k in ks.slice(0, 12): print("   %d x %s" % [escuta.erros[k], k])
	print("ações: %s" % [conta])
	print("quadros: %d | mais lento: %d ms | imagens na placa: máximo %.0f MB" % [n, mais_lento, tex_max])
	print("resistencia: %d certos, %d errados" % [certos, errados])
	OS.remove_logger(escuta)
	limpa()
	quit(1 if errados > 0 else 0)
	return true
