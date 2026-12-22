## Resistência: minutos de toques, arrastos, teclas, voltas, pausas, trocas de janela e quadros lentos sorteados em todas as telas e contra os
## quatro rivais, com saves velhos e estragados no começo. Falha se aparecer um erro de script, se uma tela travar (sem botão, partida ou
## fenda parada, painel do fim que não abre) ou se no fim não der para voltar ao lobby e jogar uma carta com toques de verdade.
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
	casos["missão sem alvo"] = JSON.stringify(_com(bom, "missoes", {"dia": Perfil.hoje(), "lista": [{"k": "el", "el": null, "prog": "x", "ok": 0}, {"k": "rival"}, {"k": "vitoria"}]}))
	casos["missão com números trocados"] = JSON.stringify(_com(bom, "missoes", {"dia": Perfil.hoje(), "lista": [{"k": "vitoria", "el": null, "prog": null, "ok": null}, {"k": "totens", "prog": "2"}, {"k": "cartas"}]}))
	# o celular apagou no meio da gravação: volta a cópia do fim da última partida, com as moedas dela
	_grava(ARQUIVO + ".copia", JSON.stringify(_com(bom, "moedas", 777))); _grava(ARQUIVO, casos.cortado)
	Principal.confere_save(ARQUIVO)
	var salvo = Perfil.new()
	salvo.ARQUIVO = ARQUIVO; salvo.carrega()
	confere("save cortado no meio volta pela cópia (moedas %d de 777)" % salvo.moedas, salvo.moedas == 777)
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
		veste(0); fase = "solta"; inicio = agora; antes = agora
		print("telas: %s" % root.size)
	if agora - antes > mais_lento: mais_lento = agora - antes
	antes = agora
	telas[j.tela] = telas.get(j.tela, 0) + 1
	if n % 50 == 0: tex_max = maxf(tex_max, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0)
	vigia(dt)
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
