## Wee Beasts · tela do jogo no Godot: menu dos rivais, vale, mão de cartas, efeitos e fim de partida.
## As regras ficam em regras/partida.gd e nunca leem nada daqui; esta tela só desenha a partida e manda as jogadas.
## Tudo é desenhado num _draw só, em coordenadas do vale (18 × 32 casas) convertidas para a tela por `esc`.
extends Node2D

const D := preload("res://regras/dados.gd")
const Partida := preload("res://regras/partida.gd")
const Perfil := preload("res://jogo/perfil.gd")
const Som := preload("res://jogo/som.gd")
const Medidas := preload("res://jogo/medidas.gd")      # parte visível de cada fera, para não ler a imagem de volta da placa

const TOPO := 64.0           # faixa do placar
const MAO := 236.0           # faixa das cartas e da essência
const ARTE_FERA := 52.0      # pixels por raio nas imagens das feras (exportadas do protótipo)
const ARTE_ESTR := 48.0      # pixels por casa nas imagens dos totens e Corações

var fonte: Font                # Alegreya Sans negrito: rótulos e botões
var fonte_texto: Font          # Alegreya Sans normal: frases
var fonte_titulo: Font         # Grenze Gotisch pesada: títulos, relógio e placar (as mesmas do protótipo)
var tex := {}                # imagens carregadas, por caminho curto
var tela := "menu"           # menu, partida ou fim
var rival_i := 0
var rival_ver := 0           # rival mostrado no palco do lobby (pode estar trancado)
var p = null                 # partida atual
var acum := 0.0              # tempo real ainda não simulado
var tv := 0.0                # tempo real, para animações
var pausa := false
var esc := 30.0
var ori := Vector2.ZERO      # canto de cima do vale na tela
var sel := -1                # carta escolhida na mão
var arrasta := false
var mouse := Vector2.ZERO
var trauma := 0.0
var aviso := {}              # faixa grande no meio: {titulo, sub, t, max}
var textos: Array = []       # textos que sobem do vale
var parts: Array = []        # partículas
var fx: Array = []           # efeitos com tempo: anel, corte, elo, morte, feitiço
var recuo := {}              # id -> Vector2, recuo só na imagem
var forte_cd := {}           # id -> tempo até poder mostrar "Forte!" de novo
var dano_acum := {}          # id da estrutura -> dano somado para o número que sobe
var dano_cd := {}
var feed := {}               # última carta do rival
var botoes: Array = []       # áreas clicáveis desta tela: {r: Rect2, f: Callable}
var perfil                   # progresso salvo
var som                      # sons e música
var premio := {}             # o que a partida pagou, para a tela de fim
var fim_t0 := 0.0            # quando a tela de fim abriu (para animar)
var fim_alt := 600.0          # altura do painel do fim (medida no quadro anterior)
var bau := {}                # baú da vitória: {fase: fechado, treme ou aberto, valor, t0}
var info := ""               # linha de explicação da tela de baralho
var modo_melhora := false
var ultimo_tic := 99
var contagem := 0.0           # 3-2-1 antes da partida
var vai := 0.0                # "Vai!" depois da contagem
var baloes := [{}, {}]        # fala de cada lado: {txt, t}
var reacao_cd := 0.0
var menu_reacao := false
var foco_k := ""              # carta mostrada no guia da tela de baralho
const REACOES := ["Boa jogada!", "Uau!", "Haha!", "Grrr!"]
const FORMA := {"fogo": "chama", "agua": "gota", "planta": "folha", "eletrico": "raio", "pedra": "lasca"}
var dicas := {}               # dicas já mostradas nesta partida
var vibra_cd := 0.0
var pronta := [false, false, false, false]   # a carta já tinha essência no quadro anterior
var brilho := [0.0, 0.0, 0.0, 0.0]          # pulso quando a carta acaba de ficar pronta
var mao_r := [Rect2(), Rect2(), Rect2(), Rect2()]   # onde cada carta da mão foi desenhada
var voos: Array = []                         # cartas jogadas voando da mão até o vale
var toque := false            # último clique veio de dedo na tela (o Godot transforma toque em mouse)

var versao := "Versão de teste"   # o GitHub grava o número da construção em versao.txt

func _ready() -> void:
	if FileAccess.file_exists("res://versao.txt"):
		versao = FileAccess.get_file_as_string("res://versao.txt").strip_edges()
	fonte = _fonte("AlegreyaSans-Bold")
	fonte_texto = _fonte("AlegreyaSans-Regular")
	var g := FontVariation.new()
	g.base_font = _fonte("GrenzeGotisch")
	g.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 900}      # a Grenze mais pesada; engrossar por software fechava os vãos do B, do W e do 0
	fonte_titulo = g
	RenderingServer.set_default_clear_color(Color("#0e1714"))
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS      # feras e cartas são desenhadas bem menores que a imagem: sem isso as bordas serrilham
	perfil = Perfil.new()
	perfil.carrega()
	rival_i = maxi(0, perfil.indice_rival(perfil.rival))
	rival_ver = rival_i
	som = Som.new()
	add_child(som)
	som.audio = perfil.audio
	perfil.missoes_do_dia()

## Fonte da pasta fontes/, com a fonte do Godot por trás para os sinais que ela não tem (★ ✓ ▲ ◆).
func _fonte(nome: String) -> Font:
	var f: FontFile = load("res://fontes/" + nome + ".ttf")
	f.fallbacks = [ThemeDB.fallback_font]
	# letras em posição inteira: com a tela encolhida, a posição fracionada abria buracos no meio das palavras
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.oversampling = 2.0
	return f

func _t(caminho: String) -> Texture2D:
	if not tex.has(caminho):
		tex[caminho] = load("res://arte/" + caminho + ".png")
	return tex[caminho]

# ---------- partida ----------
## Nível das feras do rival i: o da tabela, ou um abaixo da média do seu baralho, para as melhorias não deixarem todo rival fácil.
func nivel_rival(i: int) -> int:
	var media := 0.0
	for k in perfil.baralho:
		media += perfil.nivel(k)
	if not perfil.baralho.is_empty():
		media /= perfil.baralho.size()
	return clampi(maxi(int(D.RIVAIS[i].nivel), int(floor(media)) - 1), 1, D.NIVEL_MAX)

func comeca() -> void:
	var r: Dictionary = D.RIVAIS[rival_i].duplicate()
	r.nivel = nivel_rival(rival_i)
	if perfil.baralho.size() != 8:
		abre_baralho(); info = "Seu baralho precisa de 8 cartas."; som.toca("nega"); return
	perfil.rival = r.id
	perfil.salva()
	p = Partida.new({"rival": r, "semente": randi(), "baralhos": [perfil.baralho.duplicate(), r.baralho.duplicate()], "niveis": perfil.todos_niveis()})
	tela = "partida"
	premio = {}; bau = {}; ultimo_tic = 99; voos.clear(); alerta_totem.clear(); ult_apanhou.clear(); golpes.clear(); congela.clear()
	dicas = {}
	contagem = 3.0; vai = 0.0; baloes = [{}, {}]; menu_reacao = false; reacao_cd = 0.0
	prepara_imagens()
	som.toca("tic")
	acum = 0.0; pausa = false; sel = -1; arrasta = false
	textos.clear(); parts.clear(); fx.clear(); recuo.clear(); forte_cd.clear(); dano_acum.clear(); dano_cd.clear(); feed = {}

const PECA_DE := {"geiser": "jato", "trovoada": "raio", "enraizar": "raiz", "maremoto": "onda"}      # imagem de cada feitiço
var aquecer: Array = []        # imagens que esta partida vai usar: entram uma por quadro durante a contagem, em vez de travar a briga
const Quadros := preload("res://jogo/quadros.gd")      # recortes da animação das feras, feitos por ferramentas/animacoes.py
var poses := {}                # id da fera -> Pose (veja desenha_unid)
func prepara_imagens() -> void:
	var tema: String = p.rival.tema
	for k: String in tex.keys():      # só a arena e o palco deste rival ficam na memória da placa
		if (k.begins_with("fundos/") or k.begins_with("palcos/")) and not k.ends_with("/" + tema): tex.erase(k)
		elif k.begins_with("estruturas/") and not k.begins_with("estruturas/" + tema + "_"): tex.erase(k)
	var l := ["arena/ponte_raizes"]
	for lado in 2:
		for k: String in p.baralhos[lado]:
			var c := D.carta(k)
			l.append("cartas/" + k)      # as do rival aparecem na miniatura da última jogada
			if PECA_DE.has(k): l.append("efeitos/" + PECA_DE[k])
			if c.feitico: continue
			for f: String in [k, c.divide, c.gera]:
				if f != "": l.append(Quadros.folha(f + ("_costas" if lado == 0 else "")))      # a folha de animação vista deste lado
			if lado == 0: l.append("feras/" + k + "_costas")      # a imagem parada é a da mira
	for q in ["totem0_rachado_costas", "totem1_rachado", "totem0_caido", "totem1_caido", "coracao0_rachado", "coracao1_rachado", "coracao0_caido", "coracao1_caido"]:
		l.append("estruturas/" + tema + "_" + q)
	poses.clear()
	for k: String in tex.keys():      # e só as folhas de animação das feras desta partida
		if k.begins_with("feras/anim/") and not k in l: tex.erase(k)
	aquecer = l.filter(func(q): return not tex.has(q))
	aquecer.reverse()

func avisa(titulo: String, sub: String, dur: float) -> void:
	aviso = {"titulo": titulo, "sub": sub, "t": dur, "max": dur}

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	tv += delta
	var vs := get_viewport_rect().size
	var alto := vs.y - TOPO - MAO
	esc = minf(vs.x / D.W, alto / D.H)
	ori = Vector2((vs.x - D.W * esc) / 2, TOPO + (alto - D.H * esc) / 2)
	if tela == "partida" and not pausa and p != null:
		if contagem > 0:
			if not aquecer.is_empty() and contagem < 2.75: _t(aquecer.pop_back())
			var antes := ceili(contagem)
			contagem -= delta
			if contagem <= 0:
				contagem = 0.0; vai = 0.7; som.toca("vai"); dica("inicio")
			elif ceili(contagem) != antes: som.toca("tic")
		else: acum += delta
		while acum >= D.PASSO and p.fim == null:
			for o in p.unid: o.ix = o.x; o.iy = o.y
			for o in p.projs: o.ix = o.x; o.iy = o.y
			p.passo(D.PASSO)
			acum -= D.PASSO
			le_eventos()
		quadro = clampf(acum / D.PASSO, 0.0, 1.0) if p.fim == null else 1.0
		if p.fim != null:
			if premio.is_empty():
				# acabou: paga já (fechar o jogo agora não apaga o resultado) e segura o vale um instante
				# para ver o Coração cair antes do painel; a música some para o estrondo e a fanfarra
				if not perfil.tutor: perfil.tutor = true
				premio = perfil.encerra(p)
				final_t = 1.0 if p.fim.motivo == "desistiu" else 1.6
				sel = -1; arrasta = false; menu_reacao = false
				var cab := cabeca_final()
				var dur := final_t - (0.325 if final_t > 1.1 else 0.0)    # a câmera lenta também segura o relógio da faixa
				aviso = {"titulo": cab[0], "sub": cab[1], "t": dur, "max": dur + 0.2}
				som.silencia(final_t + 2.8)
			final_t -= delta
			if final_t <= 0.0: abre_fim()
		else:
			var seg := ceili(p.resta)
			if seg > 10: ultimo_tic = 99
			elif seg > 0 and seg != ultimo_tic:
				ultimo_tic = seg; som.toca("tic")
	if pausa:      # por qualquer caminho (II, Esc, P, voltar, perder o foco): larga a carta arrastada e fecha as reações
		arrasta = false; menu_reacao = false
	else: sair_conf = false
	if pausa and tela == "partida" and p != null and p.fim != null: pausa = false    # o final da partida não pausa
	som.ajusta_musica(tela == "partida" and p != null and p.fase != "partida", delta)
	if not bau.is_empty() and bau.fase == "treme" and tv - bau.t0 > 0.7:
		bau.fase = "aberto"; bau.t0 = tv
		som.toca("moeda")      # as moedas do baú já entraram quando a partida acabou; abrir só mostra
	efeitos(delta * (0.35 if tela == "partida" and final_t > 1.1 else 1.0))    # câmera lenta no começo do final
	queue_redraw()

## Botão voltar do Android: pausa a partida ou volta ao menu, em vez de fechar o jogo.
func _notification(what: int) -> void:
	# saiu do app ou da aba no meio da partida: pausa sozinho
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		dedo_mouse = -1      # o aviso de que o dedo soltou pode não chegar
		if tela == "partida" and p != null and p.fim == null and not OS.has_feature("editor") and not "teste" in OS.get_cmdline_user_args(): pausa = true
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if tela == "partida":
			if sair_conf: sair_conf = false      # na pergunta de desistir, voltar só fecha a pergunta
			elif p == null or p.fim == null: pausa = not pausa     # no final da partida, espera o painel
		elif tela == "fim":
			if tv - fim_t0 > 0.6: vai_menu()     # a mesma folga dos botões do painel
		elif tela == "baralho" or tela == "guia" or tela == "ligas": vai_menu()

## A partida anda 30 passos por segundo; a tela, 60 ou mais. Cada fera e cada tiro é desenhado entre onde estava antes do
## último passo e onde está agora, para andar liso em vez de pular de passo em passo (só na tela: a partida não muda).
var quadro := 1.0             # quanto do próximo passo já passou (0 a 1)
## Ganchos entre a animação das feras (desenha_unid) e o impacto dos golpes (le_eventos e efeitos):
var golpes := {}              # id da fera -> tv do último golpe ou tiro dela (a pose de golpe começa aqui)
var congela := {}             # id da fera -> tv até quando a pose dela fica parada (o tranco de um golpe forte)
func vis(o: Dictionary) -> Vector2:
	return Vector2(lerpf(o.get("ix", o.x), o.x, quadro), lerpf(o.get("iy", o.y), o.y, quadro))

func w2s(x: float, y: float) -> Vector2:
	return ori + Vector2(x, y) * esc

func s2w(v: Vector2) -> Vector2:
	return (v - ori) / esc

# ---------- o que a partida conta, virando imagem ----------
var alarme_t := 0.0                  # o seu Coração acabou de apanhar: a borda do vale acende em vermelho
var cristal := Vector2(9, 16)        # onde está o cristal da maré no vale (desliza para o lado quando a ponte sobe)
func le_eventos() -> void:
	for e in p.eventos:
		som_do_evento(e)
		match e.tipo:
			"dano":
				var a: Dictionary = e.alvo
				if a.estr:
					if a.lado == 0 and a.tipo == "coracao": alarme_t = 0.7
					elif a.lado == 0:
						if tv - float(ult_apanhou.get(a.id, -99.0)) > 4.0:
							alerta_totem[a.id] = tv
							anel(a.x, a.y, 0.6, 2.8, Color("#ff6a5a"), 0.7)
							som.toca("aviso")
						ult_apanhou[a.id] = tv
					dano_acum[a.id] = dano_acum.get(a.id, 0.0) + e.valor
					if dano_cd.get(a.id, 0.0) <= 0:
						# logo depois da ponta direita da barra (ela vai de x − 0,9 a x + 0,9), longe do número de vida:
						# dourado quando o rival apanha, vermelho claro quando é o seu
						var topo := 2.35 if a.tipo == "totem" else 2.75
						var num := "-" + str(roundi(dano_acum[a.id]))
						var meia := fonte.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(int(0.6 * esc * 0.9) * 1.12)).x / esc / 2
						texto(a.x + (1.05 if a.lado == 0 else 1.5) + meia, maxf(a.y - topo, 1.05), num, Color("#ffd54f") if a.lado == 1 else Color("#ff8a80"), 0.6)
						dano_acum[a.id] = 0.0; dano_cd[a.id] = 0.5
				elif e.ox != null and not a.predio:
					var d := Vector2(a.x - e.ox, a.y - e.oy).normalized()
					recuo[a.id] = (recuo.get(a.id, Vector2.ZERO) + d * 0.13).clamp(Vector2(-0.25, -0.25), Vector2(0.25, 0.25))
				if e.forte and forte_cd.get(a.id, 0.0) <= 0:
					texto(a.x, a.y - a.r * 2.75 - (0.7 if a.voa else 0.0) - (0.2 if a.predio else 0.0) - 0.6, "Forte!", D.COR[e.el], 0.62)
					if a.lado == 1: dica("forte", e.el, a.el)
					forte_cd[a.id] = 1.0
			"morte":
				var a: Dictionary = e.alvo
				fx.append({"tipo": "morte", "chave": a.chave, "x": a.x, "y": a.y, "r": a.r, "voa": a.voa, "predio": a.predio, "lado": a.lado, "id": a.id, "t": 0.55, "max": 0.55})
				faisca(a.x, a.y, D.COR[a.el], 10 if a.hpMax >= 800 else 4, 2.4 if a.hpMax >= 800 else 1.2)
				fumo(a.x, a.y + a.r * 0.3, 7 if a.hpMax >= 800 else 4)
				if a.hpMax >= 800:
					anel(a.x, a.y, 0.2, 1.4, D.COR[a.el], 0.35); treme(0.3)
			"queda":
				var a: Dictionary = e.alvo
				var cor: Color = D.COR.luar if a.lado == 0 else D.COR.ocaso
				faisca(a.x, a.y, cor, 30, 4.2); faisca(a.x, a.y, Color("#93a195"), 18, 3); fumo(a.x, a.y, 16)
				anel(a.x, a.y, 0.5, 4.2, cor, 0.7); treme(0.9)
				fx.append({"tipo": "onda", "x": a.x, "y": a.y, "t": 0.8, "max": 0.8})
				# a peça rachada desaba no lugar (afunda, tomba e some sobre o entulho) em vez de sumir de um quadro para o outro;
				# o y um tico maior faz ela ser desenhada por cima do entulho
				var rachado: String = a.tipo + str(a.lado) + "_rachado" + ("_costas" if a.tipo == "totem" and a.lado == 0 else "")
				fx.append({"tipo": "desaba", "nome": rachado, "totem": a.tipo == "totem", "x": a.x, "y": a.y + 0.01, "id": a.id, "t": 0.5, "max": 0.5})
				faisca(a.x, a.y - 1.2, Color("#93a195"), 12, 3.5)
				if a.tipo == "coracao":
					# o Coração se parte: estilhaços de cristal, anel branco, tremor forte e um clarão no vale
					faisca(a.x, a.y - 1.2, cor, 40, 6.0, "lasca")
					anel(a.x, a.y, 0.5, 7.5, Color.WHITE, 1.0)
					treme(1.0)
					fx.append({"tipo": "clarao", "t": 0.35, "max": 0.35})
				if p.fim == null and a.tipo == "totem":
					if a.lado == 1: avisa("Totem do rival caiu", "Agora você pode chamar feras naquele flanco", 3.2)
					else: avisa("Você perdeu um totem", "O rival ganhou espaço no seu flanco", 3.2)
					var essa = p
					var fala: String = "Grrr!" if a.lado == 1 else "Haha!"
					get_tree().create_timer(1.1).timeout.connect(func(): if p == essa and p.fim == null and tela == "partida": balao(1, fala))
			"invoca":
				fx.append({"tipo": "invoca", "x": e.x, "y": e.y, "cor": D.COR[e.el], "t": 0.7, "max": 0.7})
			"anel":
				anel(e.x, e.y, e.r0, e.r1, D.COR[e.el], e.dur)
			"pouso":
				var u: Dictionary = e.de
				if u.r >= 0.7:
					faisca(u.x, u.y + u.r * 0.5, Color("#d9d2b0"), 10, 2.4); anel(u.x, u.y + u.r * 0.5, 0.2, 1.4, Color("#d9d2b0"), 0.35); treme(0.3)
				else:
					anel(u.x, u.y + u.r * 0.6, 0.1, u.r * 2, Color(0.85, 0.82, 0.69, 0.8), 0.25); faisca(u.x, u.y + u.r * 0.6, Color("#d9d2b0"), 3, 0.9)
			"corte":
				var u: Dictionary = e.de
				golpes[u.id] = tv
				var a: Dictionary = e.alvo
				var ay: float = a.y - (0.7 if a.voa else 0.0)       # quem voa é desenhado 0,7 casa acima do chão
				fx.append({"tipo": "corte", "x": a.x, "y": ay, "ux": u.dx, "uy": u.dy, "cor": D.COR[u.el], "gr": u.r >= 0.7, "t": 0.22, "max": 0.22})
				faisca(a.x, ay - a.r * 0.4, D.COR[u.el], 3, 1.2)
				if u.r >= 0.7:
					anel(a.x, a.y, 0.2, 1.3, Color("#d9d2b0"), 0.3); treme(0.14); fumo(a.x, a.y + 0.3, 3)
			"tiro":
				var u: Dictionary = e.de
				golpes[u.id] = tv
				anel(u.x, u.y - (0.7 if u.voa else 0.0), 0.1, 0.6, D.COR[u.el], 0.16)
			"tiro_estr":
				# totem ou Coração atirando: um brilho rápido no alto, de onde o cristal sai
				var s: Dictionary = e.de
				anel(s.x, s.y - 1.2, 0.1, 0.5, cor_el("", s.lado), 0.14)
			"estouro":
				var cor := cor_el(e.el, e.lado)
				anel(e.x, e.y, 0.2, e.r, cor, 0.3); faisca(e.x, e.y, cor, 6, 1.6)
			"acerto":
				faisca(e.x, e.y - (0.7 if e.get("voa", false) else 0.3), cor_el(e.el, e.lado), 2, 1.0)
			"elo":
				fx.append({"tipo": "elo", "x": e.x, "y": e.y, "x2": e.x2, "y2": e.y2, "t": 0.25, "max": 0.25, "sem": randi()})
			"cura":
				var a: Dictionary = e.alvo
				parts.append({"x": a.x, "y": a.y - a.r, "vx": randf_range(-0.2, 0.2), "vy": -1.5, "t": 0.8, "max": 0.8, "cor": Color("#9dffb0"), "r": 0.13, "leve": true, "f": "mais"})
			"feitico":
				var cor: Color = D.COR[e.el]
				var dur := 1.2 if e.chave == "enraizar" else 0.8
				fx.append({"tipo": "feitico", "chave": e.chave, "lado": e.lado, "x": e.x, "y": e.y, "raio": e.raio, "cor": cor, "t": dur, "max": dur})
				if e.chave == "seiva":
					anel(e.x, e.y, 0.3, e.raio, Color("#9dffb0"), 0.5)
				else:
					anel(e.x, e.y, 0.3, e.raio, cor, 0.45); faisca(e.x, e.y, cor, 14, 3.2); treme(0.3)
					if e.chave == "geiser": faisca(e.x, e.y, Color("#e8f7ff"), 12, 4.2)
					elif e.chave == "trovoada": faisca(e.x, e.y, Color.WHITE, 10, 4.5)
					elif e.chave == "maremoto": faisca(e.x, e.y, Color("#e8f7ff"), 16, 4.0)
			"mare":
				# no cristal, onde quer que ele esteja (na maré alta ele fica ao lado da ponte de raízes)
				anel(cristal.x, cristal.y, 0.3, 5, D.COR[e.el], 0.9)
				faisca(cristal.x, cristal.y, D.COR[e.el], 16, 3.5)
				if perfil.tutor or dicas.has("mare"): texto(cristal.x, cristal.y - 1.8, "Maré de " + D.EL[e.el], D.COR[e.el], 0.8)
				dica("mare", e.el)
			"fase":
				var pt: Array = p.pontos()
				var sit := "Você está na frente: segure!" if pt[0] > pt[1] else ("O rival está na frente: ataque!" if pt[1] > pt[0] else "Empate: derrube um totem!")
				if e.fase == "alta": avisa("Maré alta", "Essência em dobro, ponte nova · " + sit, 3.4)
				else: avisa("Último fôlego", "Derrube um totem primeiro: eles estão enfraquecidos", 3.4)
			"jogou":
				if e.lado == 1:
					feed = {"chave": e.chave, "t": 4.0}
					texto(e.x, e.y - 1.3, D.carta(e.chave).nome, D.COR.ocaso, 0.6)
			"fim":
				aviso = {}       # a faixa do final entra no lugar; o número do último golpe ainda sobe enquanto o Coração cai
	p.eventos.clear()

func som_do_evento(e: Dictionary) -> void:
	match e.tipo:
		"som": som.toca(e.nome, e.get("el", ""))
		"corte": som.toca("golpe_grande" if e.de.r >= 0.7 else "golpe")
		"tiro": som.toca("tiro")
		"tiro_estr": som.toca("tiro_totem")
		"elo": som.toca("tiro")
		"estouro": som.toca("estalo")
		"morte": som.toca("morte_grande" if e.alvo.hpMax >= 800 else "morte")
		"dano":
			# tilintar junto com o "Forte!" (le_eventos marca forte_cd logo depois, então toca no mesmo ritmo do texto)
			if e.forte and forte_cd.get(e.alvo.id, 0.0) <= 0: som.toca("forte")
		"pouso":
			if e.de.r >= 0.7: som.toca("pouso")
		"cura": som.toca("cura")
		"queda": som.toca("queda")
		"mare": som.toca("mare", e.el)
		"feitico":
			match e.chave:
				"seiva": som.toca("cura")
				"trovoada": som.toca("raio")
				_: som.toca("estouro")

func cor_el(el: String, lado: int) -> Color:
	if el != "":
		return D.COR[el]
	return D.COR.luar if lado == 0 else D.COR.ocaso

func treme(q: float) -> void:
	trauma = minf(1.0, trauma + q)
	# celular: um toque de vibração nos impactos grandes (totem caindo, golpe pesado)
	if q >= 0.3 and vibra_cd <= 0 and perfil.audio != 0:
		Input.vibrate_handheld(int(25 + q * 45))
		vibra_cd = 0.25

## Dicas da primeira partida, como no protótipo; cada uma aparece uma vez só.
func dica(chave: String, a := "", b := "") -> void:
	if chave == "inicio" and sel >= 0: chave = "escolheu"   # já escolheu a carta na contagem: pula para o lugar
	if perfil.tutor or dicas.has(chave): return
	dicas[chave] = true
	var v := "Toque" if toque or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") else "Clique"
	match chave:
		"inicio": avisa("Escolha uma carta", "Toque numa carta da sua mão" if v == "Toque" else "Clique nela ou aperte de 1 a 4", 7)
		"escolheu":
			var feit: bool = sel >= 0 and D.carta(p.maos[0].mao[sel]).feitico
			avisa("Agora o lugar", v + (" em cima das feras do rival" if feit else " no seu lado do vale, a parte de baixo"), 7)
		"jogou": avisa("A essência enche sozinha", "Guarde um pouco para se defender", 4)
		"mare": avisa("Maré de " + D.EL[a], "Feras de " + D.EL[a] + " ficam mais rápidas e fortes", 4)
		"forte": avisa(D.EL[a] + " bate forte em " + D.EL[b], "É a roda dos elementos: veja em Como jogar", 4)
	if not aviso.is_empty(): aviso["dica"] = chave   # a mão desenha a seta enquanto a dica "inicio" estiver na tela

## Conselho de uma linha na derrota, olhando o que aconteceu na partida.
func dica_fim() -> String:
	if p.fim.motivo == "desistiu":
		return "Quem fica até o fim ainda pode virar, e um empate vale 5 troféus."
	var st: Dictionary = p.stats
	if st.cartas[0] < st.cartas[1] * 0.75:
		return "O rival jogou %d cartas e você %d. Essência parada no 10 é essência perdida." % [st.cartas[1], st.cartas[0]]
	var dele_voa := false
	for k in p.baralhos[1]:
		if D.carta(k).voa or D.carta(k).gera != "": dele_voa = true
	var meu_ar := false
	for k in p.baralhos[0]:
		if D.carta(k).ar: meu_ar = true
	if dele_voa and not meu_ar:
		return "O rival tinha voadores e seu baralho não acerta o ar. Leve a Coralina, a Orvalha, o Zunivolt ou o Espinheiro."
	if st.dano_estr[0] < 400:
		return "Quase nenhum dano chegou aos totens. Ponha um tanque na frente e uma atiradora atrás."
	return "Olhe a maré no placar: a fera do elemento da vez anda e bate mais."

func anel(x: float, y: float, r0: float, r1: float, cor: Color, dur: float) -> void:
	fx.append({"tipo": "anel", "x": x, "y": y, "r0": r0, "r1": r1, "cor": cor, "t": dur, "max": dur})

## Texto que sobe; se já houver outro ali perto, nasce um degrau acima para não encavalar.
func texto(x: float, y: float, s: String, cor: Color, tam: float) -> void:
	y = maxf(y, 1.05)
	var degrau := 0.63 if y < 2.9 else -0.62      # perto do alto do vale, empilha para baixo: em cima ficaria atrás da barra
	for n in 5:
		var livre := true
		for o in textos:
			if absf(o.x - x) < (o.s.length() + s.length()) * 0.17 and absf(o.y - y) < 0.62:
				livre = false; break
		if livre: break
		y += degrau
	textos.append({"x": x, "y": y, "s": s, "cor": cor, "t": 0.9, "tam": tam})

## forma: força o desenho da partícula (ex.: "lasca" para estilhaços na cor do lado); vazio = pela cor do elemento
func faisca(x: float, y: float, cor: Color, n: int, forca: float, forma := "") -> void:
	var fm := forma
	for el in FORMA:
		if fm == "" and D.COR[el].is_equal_approx(cor): fm = FORMA[el]
	if fm == "" and cor.is_equal_approx(Color("#93a195")): fm = "lasca"
	for i in n:
		var a := randf() * TAU
		var v := (0.4 + randf()) * forca
		parts.append({"x": x, "y": y, "vx": cos(a) * v, "vy": sin(a) * v - forca * 0.4, "t": 0.4 + randf() * 0.4, "max": 0.8, "cor": cor, "r": 0.06 + randf() * 0.1, "leve": fm == "chama", "f": fm, "g": randf() * TAU})

func fumo(x: float, y: float, n: int) -> void:
	for i in n:
		parts.append({"x": x + randf_range(-0.45, 0.45), "y": y + randf_range(-0.15, 0.15), "vx": randf_range(-0.65, 0.65), "vy": -0.3 - randf() * 0.6,
			"t": 0.5 + randf() * 0.4, "max": 0.9, "cor": Color("#cfd6cc"), "r": 0.16 + randf() * 0.14, "leve": true, "f": "fumo"})

func efeitos(dt: float) -> void:
	for q in parts:
		q.t -= dt; q.x += q.vx * dt; q.y += q.vy * dt
		if not q.leve: q.vy += 4 * dt
	parts = parts.filter(func(q): return q.t > 0)
	for q in textos:
		q.t -= dt; q.y -= dt * 0.9
	textos = textos.filter(func(q): return q.t > 0)
	for q in fx:
		q.t -= dt
	fx = fx.filter(func(q): return q.t > 0)
	for k in recuo.keys():
		recuo[k] *= exp(-dt * 16)
		if recuo[k].length() < 0.004: recuo.erase(k)
	for dic in [forte_cd, dano_cd]:
		for k in dic.keys():
			dic[k] -= dt
	vai = maxf(0.0, vai - dt)
	vibra_cd -= dt
	for i in 4: brilho[i] = maxf(0.0, brilho[i] - dt)
	for v in voos: v.t += dt
	voos = voos.filter(func(v): return v.t < v.max)
	reacao_cd -= dt
	for b in baloes:
		if not b.is_empty(): b.t -= dt
	for k in 2:
		if not baloes[k].is_empty() and baloes[k].t <= 0: baloes[k] = {}
	if tela == "partida" and p != null and not pausa and contagem <= 0:
		for u in p.unid:
			if not u.voa and not u.predio and u.tMov >= 0 and p.t - u.tMov < 0.1 and randf() < dt * (5.0 if u.r >= 0.7 else 2.2):
				parts.append({"x": u.x - u.dx * 0.2, "y": u.y + u.r * 0.7, "vx": -u.dx * 0.4, "vy": -0.25, "t": 0.4, "max": 0.4, "cor": Color("#d9d2b0"), "r": 0.07 + u.r * 0.12, "leve": true, "f": "fumo"})
			# fera do elemento da maré (anda e bate mais): de vez em quando sobe do pé uma faísca com a forma do elemento,
			# pelos lados do corpo (por cima dele, na mesma cor, ela sumia)
			if u.vivo and u.nasce <= 0 and u.el == p.mare.atual and randf() < dt / 0.55:
				var bx: float = randf_range(0.6, 1.05) * u.r * (1.0 if randf() < 0.5 else -1.0)
				parts.append({"x": u.x + bx, "y": u.y + u.r * 0.5 - (0.7 if u.voa else 0.0), "vx": signf(bx) * 0.08, "vy": -1.0,
					"t": 0.75, "max": 0.75, "cor": D.COR[u.el], "r": 0.13, "leve": true, "f": FORMA[u.el], "g": randf() * TAU})
	if not aviso.is_empty() and contagem <= 0 and vai <= 0:
		aviso.t -= dt
		if aviso.t <= 0: aviso = {}
	if not feed.is_empty():
		feed.t -= dt
		if feed.t <= 0: feed = {}
	alarme_t = maxf(0.0, alarme_t - dt)
	trauma = maxf(0.0, trauma - dt * 1.6)

# ---------- entrada ----------
var dedo_mouse := -1          # o dedo que o Godot está transformando em mouse
func _unhandled_input(ev: InputEvent) -> void:
	if tela == "menu": arrasta_palco(ev)
	if ev is InputEventScreenTouch:      # o Godot só transforma em mouse o primeiro dedo: o outro polegar no vale também joga
		if ev.pressed and dedo_mouse < 0: dedo_mouse = ev.index
		elif ev.index == dedo_mouse:
			if not ev.pressed: dedo_mouse = -1
		elif ev.pressed and tela == "partida" and not pausa and sel >= 0 and dentro_do_vale(ev.position) and not botoes.any(func(b): return b.r.has_point(ev.position)):
			arrasta = false
			solta(ev.position)
		return
	if ev is InputEventMouse:
		toque = ev.device == InputEvent.DEVICE_ID_EMULATION
	if ev is InputEventMouseMotion:
		mouse = ev.position
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		mouse = ev.position
		if ev.pressed:
			for k in range(botoes.size() - 1, -1, -1):   # o que foi desenhado por último está por cima e ganha o toque
				if botoes[k].r.has_point(ev.position):
					botoes[k].f.call(); return
			if tela == "partida" and not pausa and sel >= 0 and dentro_do_vale(ev.position):
				if toque: arrasta = true; mirando = tv      # com o dedo: segura para mirar, solta para jogar
				else: solta(ev.position)
		elif arrasta:
			var alvo := mira()       # antes de largar, para valer a folga do dedo
			var so_tocou: bool = toque and mirando < 0.0 and mouse.distance_to(pegou_em) < 0.8 * esc      # o dedo não saiu da carta: foi só escolher
			arrasta = false
			var ja := ja_escolhida
			ja_escolhida = false
			if ja and sel >= 0 and mao_r[sel].has_point(ev.position): sel = -1      # tocou de novo na carta escolhida: desfaz a escolha
			elif tela == "partida" and not pausa and not ev.canceled and sel >= 0 and not so_tocou and dentro_do_vale(alvo):
				solta(alvo, not toque or mirando < 0.0)      # veio arrastada da mão: não voa de novo
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_M:
			troca_audio()
		elif tela == "menu" and ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			if perfil.rival_liberado(rival_ver): comeca()
			else: nega_rival()
		elif tela == "menu" and ev.keycode in [KEY_LEFT, KEY_RIGHT]:
			var alvo_r: int = rival_ver + (1 if ev.keycode == KEY_RIGHT else -1)
			if alvo_r >= 0 and alvo_r < D.RIVAIS.size(): ve_rival(alvo_r)
		elif tela == "fim" and ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			if tv - fim_t0 > 0.6: proxima_partida()     # a mesma folga dos botões do painel
		elif tela == "partida":
			if ev.keycode >= KEY_1 and ev.keycode <= KEY_4:
				escolhe(ev.keycode - KEY_1)
			elif ev.keycode >= KEY_5 and ev.keycode <= KEY_8:
				reage(ev.keycode - KEY_5)
			elif ev.keycode == KEY_ESCAPE:
				if sair_conf: sair_conf = false      # na pergunta de desistir, Esc só fecha a pergunta
				elif sel >= 0 and not pausa: sel = -1
				else: pausa = not pausa
			elif ev.keycode == KEY_P:
				pausa = not pausa

## Onde a carta cai: no ponteiro, ou 1,6 casa acima do dedo quando está arrastando com o dedo.
## Balão de fala do jogador; o rival às vezes responde.
func reage(i: int) -> void:
	menu_reacao = false
	if p == null or p.fim != null or pausa or contagem > 0 or reacao_cd > 0: return
	reacao_cd = 1.5
	balao(0, REACOES[i])
	if randf() < 0.5:
		var essa = p
		get_tree().create_timer(0.9).timeout.connect(func(): if p == essa and p.fim == null and tela == "partida": balao(1, REACOES[randi() % 4]))

func balao(lado: int, txt: String) -> void:
	baloes[lado] = {"txt": txt, "t": 2.4}
	som.toca("clique")

func desenha_baloes() -> void:
	for k in 2:
		var b: Dictionary = baloes[k]
		if b.is_empty(): continue
		var ent := clampf((2.4 - b.t) / 0.16, 0, 1)
		var sc := (0.5 + 0.5 * ent + 0.12 * sin(ent * PI)) * 1.45
		var c := w2s(13.6, 29.4 if k == 0 else 2.6)
		var a := clampf(b.t / 0.3, 0, 1)
		var w := maxf(3.0, b.txt.length() * 0.34 + 1.1) * esc * sc
		var h := 1.3 * esc * sc
		var fundo := Color("#fbf1cf", a) if k == 0 else Color("#e4d2ff", a)
		var r := Rect2(c - Vector2(w, h) / 2, Vector2(w, h))
		draw_colored_polygon(PackedVector2Array([r.position + Vector2(2, h * 0.28), r.position + Vector2(-0.6 * esc * sc, h * 0.62), r.position + Vector2(2, h * 0.78)]), fundo)
		caixa(r, fundo, Color(0, 0, 0, 0), 0, int(0.45 * esc * sc))
		draw_set_transform(c, 0.0, Vector2.ONE * sc / 1.45)      # um tamanho de letra só (veja a contagem)
		escreve(b.txt, Vector2(0, 1), int(0.62 * esc * 1.45), Color(0.11, 0.1, 0.05, a), false)
		draw_set_transform(Vector2.ZERO)

var pegou_em := Vector2.ZERO  # onde o dedo apertou na carta
var mirando := -9.0           # quando o dedo apertou no vale com a carta já escolhida
func mira() -> Vector2:
	if not (toque and arrasta): return mouse
	# toque rápido no vale: cai embaixo do dedo; segurando, a mira sobe para o dedo não tapar
	return mouse - Vector2(0, 1.6 * esc * (1.0 if mirando < 0.0 else smoothstep(0.1, 0.25, tv - mirando)))

## A arte passa do vale (mata dos dois lados): tocar ali vale como a beirada mais perto, em vez de não fazer nada.
func dentro_do_vale(v: Vector2) -> bool:
	var vs := get_viewport_rect().size
	return Rect2(0, TOPO, vs.x, vs.y - TOPO - MAO).has_point(v)

func casa_de(v: Vector2) -> Vector2:
	var w := s2w(v)
	return Vector2(clampf(w.x, 0.45, D.W - 0.45), clampf(w.y, 0.45, D.H - 0.45))

var sair_conf := false        # na pausa: tocou em Desistir e falta confirmar
func continua() -> void:
	pausa = false
	sair_conf = false

func alterna_pausa() -> void:
	if p != null and p.fim != null: return      # o final da partida está passando: não há o que pausar
	pausa = not pausa
	sair_conf = false
	menu_reacao = false

## Desistir pede confirmação, porque conta como derrota (e tira troféus).
func pede_desistir() -> void:
	sair_conf = true
	som.toca("nega")

## Desistência confirmada: a partida acaba como derrota pelo caminho normal do fim (troféus, missões, painel e dica).
func desiste() -> void:
	sair_conf = false
	pausa = false
	if p == null or p.fim != null: return
	contagem = 0.0; vai = 0.0       # desistiu ainda no 3-2-1: a faixa do final aparece na hora
	p.encerra(1, "desistiu")
	le_eventos()
	som.toca("clique")

## Botão principal do fim (e Enter): a revanche, ou já o rival que esta vitória liberou.
func proxima_partida() -> void:
	if not bau.is_empty() and bau.fase == "fechado": som.toca("moeda")    # saiu sem abrir: as moedas já entraram
	var novo: int = premio.get("liberou_i", -1)
	if novo >= 0:
		rival_i = novo; rival_ver = novo
	comeca()

var novo_rival_t := -9.0      # quando o lobby abriu no rival recém-liberado (selo "NOVO RIVAL!")
var novo_rival_i := -1        # qual rival ganha o selo
var final_t := 0.0            # o que falta do final (o vale parado mostrando o Coração cair) antes do painel
func vai_menu() -> void:
	if not bau.is_empty() and bau.fase == "fechado": som.toca("moeda")    # saiu sem abrir: as moedas já entraram
	bau = {}
	var novo: int = premio.get("liberou_i", -1)
	if novo >= 0:
		# a vitória liberou o próximo rival: o lobby já abre nele, com o selo e a fanfarra
		rival_i = novo; rival_ver = novo
		novo_rival_t = tv; novo_rival_i = novo
		premio.erase("liberou_i")
		get_tree().create_timer(0.25).timeout.connect(func(): if tela == "menu": som.toca("liga"))
	tela = "menu"
	p = null
	pausa = false
	sair_conf = false
	final_t = 0.0

var audio_t := -9.0             # quando o som foi trocado (o nome do modo aparece um instante na barra)
func troca_audio() -> void:
	perfil.audio = (perfil.audio + 2) % 3
	if perfil.audio == 0: som.toca("clique")      # o clique ainda sai antes de calar, para o Mudo não parecer travado
	som.audio = perfil.audio
	perfil.salva()
	if perfil.audio != 0: som.toca("clique")
	audio_t = tv

func nome_audio() -> String:
	return ["Mudo", "Só sons", "Som e música"][perfil.audio]

var toque_k := ""             # carta tocada uma vez com o dedo na tela de baralho: o segundo toque é que mexe nela
func abre_baralho() -> void:
	tela = "baralho"; modo_melhora = false; toque_k = ""
	if foco_k == "" and not perfil.baralho.is_empty(): foco_k = perfil.baralho[0]
	info = "Toque numa carta para ver a ficha dela e de novo para pôr ou tirar do baralho." if toque else "Clique numa carta para colocar ou tirar do baralho."
	som.toca("clique")

func ficha_baralho(k: String) -> void:
	var c := D.carta(k)
	# com o dedo não há "passar por cima": o primeiro toque mostra a ficha e diz o que o segundo vai fazer
	if toque and toque_k != k:
		toque_k = k; foco_k = k; som.toca("clique")
		var preco: int = perfil.custo_nivel(k)
		if not perfil.liberada(k): info = perfil.troca(k)          # trancada: só o aviso da liga, não muda nada
		elif modo_melhora and preco < 0: info = c.nome + " já está no nível máximo."
		elif modo_melhora and perfil.moedas < preco: info = "Faltam %d moedas para melhorar %s (◆ %d)." % [preco - perfil.moedas, c.nome, preco]
		elif modo_melhora: info = "Toque de novo para melhorar %s por ◆ %d." % [c.nome, preco]
		elif perfil.baralho.has(k): info = "Toque de novo para tirar %s do baralho." % c.nome
		elif perfil.baralho.size() >= 8: info = "O baralho já tem 8 cartas. Tire uma para trocar."
		else: info = "Toque de novo para pôr %s no baralho." % c.nome
		return
	toque_k = ""
	if modo_melhora:
		if not perfil.liberada(k):
			info = perfil.troca(k); som.toca("nega"); return
		var custo: int = perfil.custo_nivel(k)
		if custo < 0:
			info = c.nome + " já está no nível máximo."
		elif perfil.melhora(k):
			som.toca("moeda")
			info = c.nome + " subiu para o nível " + str(perfil.nivel(k)) + " (+" + str(roundi((perfil.nivel(k) - 1) * D.NIVEL_GANHO * 100)) + "% de vida e dano)."
		else:
			som.toca("nega")
			info = "Faltam " + str(custo - perfil.moedas) + " moedas para melhorar " + c.nome + "."
		return
	var aviso_troca: String = perfil.troca(k)
	if aviso_troca != "":
		info = aviso_troca; som.toca("nega"); return
	som.toca("clique")
	info = c.nome + " · " + D.EL[c.el] + " · " + c.papel + " · custa " + str(int(c.custo)) + ". " + c.desc

func alterna_melhora() -> void:
	modo_melhora = not modo_melhora
	toque_k = ""             # o toque pendente era de outro modo: não pode virar compra num toque só
	if toque:
		info = "Toque numa carta para ver o preço e de novo para subir o nível dela. Os níveis valem contra o computador." if modo_melhora else "Toque numa carta para ver a ficha dela e de novo para pôr ou tirar do baralho."
	else:
		info = "Clique numa carta para subir o nível dela. Os níveis valem contra o computador." if modo_melhora else "Clique numa carta para colocar ou tirar do baralho."
	som.toca("clique")

func baralho_padrao() -> void:
	toque_k = ""
	perfil.baralho = D.BARALHO_PADRAO.duplicate(); perfil.salva(); som.toca("clique")

func baralho_sorteado() -> void:
	toque_k = ""
	var livres := D.todas().filter(func(k): return perfil.liberada(k))
	var r = preload("res://regras/rng.gd").new(randi())
	perfil.baralho = D.baralho_rival(r, livres); perfil.salva(); som.toca("clique")

func abre_bau_clique() -> void:
	if tela == "fim" and not bau.is_empty() and bau.fase == "fechado":
		bau.fase = "treme"; bau.t0 = tv; som.toca("chacoalha")

var ja_escolhida := false     # apertou uma carta que já estava escolhida: só desfaz se soltar em cima dela mesma
func pega_carta(i: int) -> void:
	ja_escolhida = sel == i
	if not ja_escolhida: escolhe(i)
	arrasta = sel == i
	mirando = -9.0
	pegou_em = mouse

func escolhe(i: int) -> void:
	if pausa or p == null or p.fim != null:
		return
	sel = -1 if sel == i else i
	if sel >= 0 and contagem <= 0: dica("escolheu")

const Y_OBJETIVO := 21.8   # altura, no vale, do "Derrube o Coração do rival" que a contagem mostra
func solta(pos: Vector2, levada := false) -> void:
	if p.fim != null: return
	var w := casa_de(pos)
	var chave: String = p.maos[0].mao[sel]
	var c := D.carta(chave)
	# a recusa sobe de cima da fera fantasma, que a mira desenha por cima do vale
	var ty: float = w.y if c.feitico else w.y - c.r * 0.28 - c.r * (3.7 if c.predio else 4.4) * pow(c.r / 0.5, 0.3) * 0.8 - 0.35
	ty = maxf(ty, 0.8)
	if contagem > 0:
		# o objetivo é desenhado por cima do vale: o aviso sobe de cima dele para não ficar escondido
		if ty > Y_OBJETIVO - 2.2 and ty < Y_OBJETIVO + 1.8: ty = Y_OBJETIVO - 2.2
		texto(w.x, ty, "Espere o Vai!", Color("#ffd54f"), 0.75); som.toca("nega"); return
	if p.ess[0] < c.custo:
		var falta := ceili(c.custo - p.ess[0])
		texto(w.x, ty, "Falta 1 de essência" if falta == 1 else "Faltam %d de essência" % falta, Color("#ff8a80"), 0.75); som.toca("nega"); return
	if not p.pode_colocar(0, chave, w.x, w.y):
		texto(w.x, ty, motivo_recusa(chave, w.x, w.y), Color("#ff8a80"), 0.75); som.toca("nega"); return
	if not levada: voos.append({"chave": chave, "de": mao_r[sel].get_center(), "tam": mao_r[sel].size, "ate": w2s(w.x, w.y), "t": 0.0, "max": 0.26})
	p.joga_carta(0, sel, w.x, w.y)
	le_eventos()
	dica("jogou")
	if perfil.audio != 0: Input.vibrate_handheld(15)
	sel = -1

## Por que a carta não pode cair ali: as mesmas contas de Partida.pode_colocar, olhando primeiro o lado do vale.
func motivo_recusa(chave: String, x: float, y: float) -> String:
	var c := D.carta(chave)
	if x < 0.4 or x > D.W - 0.4 or y < 0.4 or y > D.H - 0.4:
		return "Muito na beirada"
	if c.feitico:
		return "Aqui não"
	if y < D.FY1 + 0.4:
		var aberto := false
		for s in p.estr:
			if s.lado == 1 and s.tipo == "totem" and (s.x < D.W / 2) == (x < D.W / 2):
				aberto = not s.vivo
		if y > D.FY0 - 0.4:
			return "Na fenda não"
		if not aberto:
			return "Só no seu lado"
		if y < 9.0:
			return "Longe demais"
	for s in p.estr:
		if s.vivo and Partida.dist(s.x, s.y, x, y) < s.r + c.r * 0.6 + 0.2:
			return "Perto demais do totem" if s.tipo == "totem" else "Perto demais do Coração"
	if c.predio:
		for u in p.unid:
			if u.predio and u.vivo and Partida.dist(u.x, u.y, x, y) < u.r + c.r:
				return "Já tem construção aqui"
	return "Aqui não"

## Mira da carta escolhida, por cima de feras e totens: a fera fantasma (ou o círculo do feitiço), o alcance de quem
## atira, um X onde ela não pode cair e setas nas feras do rival: verde para cima em quem ela vence, vermelha para baixo em quem resiste.
var abalo_px := Vector2.ZERO      # quanto o tremor deslocou o vale neste quadro (só durante o desenho dele)
func desenha_mira() -> void:
	if sel < 0 or tela != "partida":
		return
	var chave: String = p.maos[0].mao[sel]
	var cs := D.carta(chave)
	var alvo := mira() + abalo_px     # treme com o vale e julga o mesmo ponto em que a carta vai cair
	if dentro_do_vale(mira()) and (not toque or arrasta):      # com o dedo, a fera fantasma só aparece enquanto ele está na tela
		var w := casa_de(alvo)
		alvo = w2s(w.x, w.y)
		var ok: bool = p.pode_colocar(0, chave, w.x, w.y) and p.ess[0] >= cs.custo
		var cor := Color(D.COR[cs.el], 0.8) if ok else Color(1, 0.4, 0.4, 0.8)
		if cs.feitico:
			elipse(alvo, cs.raio * esc, cs.raio * esc, Color(cor.darkened(0.55), 0.2))
			elipse(alvo, cs.raio * esc, cs.raio * esc, Color(0.02, 0.05, 0.06, 0.45), 5.0)
			elipse(alvo, cs.raio * esc, cs.raio * esc, Color(cor.lightened(0.25), 0.95), 2.5)
		else:
			if cs.alc > 1:   # alcance de quem atira: círculo tracejado com sombra, para ler até na neve
				var ra: float = (cs.alc + cs.r) * esc
				for i in 44:
					var a0 := TAU * i / 44.0
					draw_arc(alvo, ra, a0, a0 + TAU / 44.0 * 0.55, 4, Color(0, 0, 0, 0.3), 4.0, true)
					draw_arc(alvo, ra, a0, a0 + TAU / 44.0 * 0.55, 4, Color(cor, 0.85), 2.0, true)
			var tx := _t("feras/" + chave + "_costas")      # de costas e na quantidade certa, como vão nascer
			var ef: float = escala_fera(chave, cs.r, cs.predio)
			for d: Vector2 in ([Vector2(0, -0.5), Vector2(-0.55, 0.4), Vector2(0.55, 0.4)] if cs.qtd == 3 else ([Vector2(-0.42, 0), Vector2(0.42, 0)] if cs.qtd == 2 else [Vector2.ZERO])):
				elipse(alvo + d * esc, cs.r * 1.4 * esc, cs.r * 0.65 * esc, cor, 2.0)
				draw_set_transform(alvo + (d + Vector2(0, -cs.r * 0.28)) * esc, 0, Vector2(ef, ef))
				draw_texture(tx, Vector2(-128, -160), Color(1, 1, 1, 0.8 if ok else 0.35))
			draw_set_transform(Vector2.ZERO)
			if not ok:
				var m := 0.45 * esc
				draw_line(alvo + Vector2(-m, -m), alvo + Vector2(m, m), Color("#ff5a5a"), 0.12 * esc, true)
				draw_line(alvo + Vector2(m, -m), alvo + Vector2(-m, m), Color("#ff5a5a"), 0.12 * esc, true)
	# setas do elemento, como no protótipo; ficam de fora as cartas que só vão nos totens e as que não batem
	if cs.soEstr or (cs.dano <= 0 and cs.gera == ""):
		return
	var el: String = D.carta(cs.gera).el if cs.gera != "" else cs.el
	var pega_ar: bool = D.carta(cs.gera).ar if cs.gera != "" else (cs.raiz <= 0 if cs.feitico else cs.ar)
	for u in p.unid:
		if u.lado != 1 or not u.vivo or (u.voa and not pega_ar):
			continue
		var bom: bool = D.FORTE[el] == u.el
		var ruim: bool = D.FORTE[u.el] == el
		if not bom and not ruim:
			continue
		var oc := vis(u)
		var c := w2s(oc.x, oc.y - u.r * 2.75 - (0.7 if u.voa else 0.0) - (0.2 if u.predio else 0.0) - 0.55 + sin(tv * 5) * 0.06)
		var ts := 0.34 * esc
		var d := -1.0 if bom else 1.0
		var tri := PackedVector2Array([c + Vector2(0, d * ts), c + Vector2(ts, -d * ts * 0.6), c + Vector2(-ts, -d * ts * 0.6)])
		draw_colored_polygon(tri, Color("#7dff9a") if bom else Color("#ff6b6b"))
		tri.append(tri[0])
		draw_polyline(tri, Color(0.02, 0.05, 0.06, 0.9), 2.0, true)

## Contagem do começo: o rival se apresenta (fera, nome, dificuldade e jeito de jogar) e o objetivo aparece no seu lado.
func desenha_apresentacao() -> void:
	var rv = p.rival
	if rv == null:
		return
	var a := clampf(minf((3.0 - contagem) / 0.25, contagem / 0.3), 0.0, 1.0)
	if a <= 0.0:
		return
	var cc := w2s(9, 10.2)     # no lado do rival, entre os totens dele e a fenda
	var r := Rect2(cc.x - 230, cc.y - 85, 460, 170)
	caixa(r, Color(0.03, 0.05, 0.06, 0.8 * a), Color(D.COR.ocaso, 0.7 * a), 2, 18, false)
	var rosto: String = rv.baralho.filter(func(k): return not D.carta(k).feitico)[0]
	var fc := Vector2(r.position.x + 80, r.end.y - 50)
	elipse(fc + Vector2(0, 32), 50, 12, Color(0, 0, 0, 0.35 * a))
	draw_set_transform(fc + Vector2(0, sin(tv * 2.2) * 3), 0, Vector2(0.5, 0.5))
	draw_texture(_t("feras/" + rosto), Vector2(-128, -160), Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)
	var tx := r.position.x + 156
	var lw := r.end.x - tx - 16
	var nome: String = rv.nome + ", " + rv.titulo
	var tam := 30
	while tam > 20 and fonte_titulo.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > lw:
		tam -= 1
	draw_string(fonte_titulo, Vector2(tx, r.position.y + 52), nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color("#e4d2ff", a))
	var nv: int = int(rv.get("nivel", 1))
	draw_string(fonte, Vector2(tx, r.position.y + 82), D.DIFS[rv.dif].nome + (" · nível %d" % nv if nv > 1 else ""), HORIZONTAL_ALIGNMENT_LEFT, lw, 17, Color("#ffd54f", a))
	draw_multiline_string(fonte_texto, Vector2(tx, r.position.y + 114), String(rv.get("fala", "")), HORIZONTAL_ALIGNMENT_LEFT, lw, 19, 2, Color(1, 1, 1, 0.85 * a))
	# o objetivo, no seu lado do vale, com uma seta apontando para o Coração do rival
	var oc := w2s(9, Y_OBJETIVO)
	var b := sin(tv * 6) * 4
	var seta := PackedVector2Array([oc + Vector2(0, -50 + b), oc + Vector2(13, -32 + b), oc + Vector2(-13, -32 + b)])
	draw_colored_polygon(seta, Color("#f6e9bd", a))
	seta.append(seta[0])
	draw_polyline(seta, Color(0.05, 0.07, 0.07, 0.85 * a), 2.0, true)
	escreve("Derrube o Coração do rival", oc, 28, Color("#f6e9bd", a), true, true)

## A carta jogada voa da mão até onde caiu, encolhe girando um pouco e some.
func desenha_voos() -> void:
	for v in voos:
		var e: float = v.t / v.max
		var q := 1.0 - pow(1.0 - e, 2)
		var meio: Vector2 = (v.de + v.ate) / 2 + Vector2(0, -60)
		var pos: Vector2 = v.de.lerp(meio, q).lerp(meio.lerp(v.ate, q), q)
		var sc := lerpf(0.85, 0.15, q * q)
		draw_set_transform(pos, -0.25 * q, Vector2(sc, sc))
		var t2: Vector2 = v.tam
		carta_mao(v.chave, Rect2(-t2 / 2, t2), true, true, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ---------- desenho ----------
func _draw() -> void:
	cursor_maozinha()
	botoes.clear()
	_novas = 0
	var vs := get_viewport_rect().size
	if tela == "menu":
		desenha_menu(vs); return
	if tela == "baralho":
		desenha_baralho(vs); return
	if tela == "guia":
		desenha_regras(vs); return
	if tela == "ligas":
		desenha_ligas(vs); return
	var tq := trauma * trauma
	var abalo := Vector2(sin(tv * 30 * 1.7) * 0.42, sin(tv * 30 * 2.3) * 0.32) * tq * esc
	# o tremor desloca a origem do vale: tudo ali (chão, totens, feras, tiros e efeitos) passa por w2s e treme junto.
	# (draw_set_transform não serviria: cada desenho com transformação própria troca a do tremor em vez de somar)
	var ori0 := ori
	abalo_px = Vector2(abalo.x, clampf(abalo.y, -0.25 * esc, 0.25 * esc))
	ori += abalo_px
	desenha_vale()
	ori = ori0
	abalo_px = Vector2.ZERO
	desenha_placar(vs)
	desenha_mao(vs)
	desenha_voos()
	if not aviso.is_empty() and tela == "partida" and contagem <= 0 and vai <= 0:
		var a := clampf(minf(aviso.t, aviso.max - aviso.t) * 4, 0, 1)
		var y := ori.y + D.H * esc * 0.42
		draw_rect(Rect2(0, y - 46, vs.x, 92), Color(0.03, 0.05, 0.06, 0.35 * a))
		escreve(aviso.titulo, Vector2(vs.x / 2, y - 4), 34, Color(1, 0.95, 0.8, a), true, true)
		escreve(aviso.sub, Vector2(vs.x / 2, y + 30), 18, Color(0.89, 0.94, 0.9, a * 0.9))
	if tela == "partida":
		desenha_baloes()
		if (contagem > 0 or vai > 0) and not pausa:      # na pausa, só o painel dela
			var n := str(ceili(contagem)) if contagem > 0 else "Vai!"
			var fr := contagem - floorf(contagem) if contagem > 0 else vai / 0.7
			var yc := w2s(0, 16).y
			draw_rect(Rect2(0, yc - 2.6 * esc, vs.x, 5.2 * esc), Color(0.02, 0.05, 0.06, 0.5))
			# um tamanho de letra só, encolhido pela transformação: cada tamanho novo faz o Godot guardar folhas de letras de 2 MB
			draw_set_transform(Vector2(vs.x / 2, yc), 0.0, Vector2.ONE * (3.2 + fr * 0.9) / 4.1)
			escreve(n, Vector2.ZERO, int(4.1 * esc), Color(D.COR.luar, clampf(fr * 2.5, 0, 1)), true, true)
			draw_set_transform(Vector2.ZERO)
			if contagem > 0: desenha_apresentacao()
		if p.fim == null and contagem <= 0 and p.resta > 0.0 and p.resta <= 5.0 and not pausa:
			var fs: float = p.resta - floorf(p.resta)
			draw_set_transform(w2s(9, 12.6), 0.0, Vector2.ONE * (0.72 + 0.28 * fs))
			escreve(str(ceili(p.resta)), Vector2.ZERO, int(4.1 * esc), Color(Color("#fff4d6"), 0.3 + 0.6 * fs), true, true)
			draw_set_transform(Vector2.ZERO)
		if menu_reacao and not pausa:
			var bw := (vs.x - 20 - 30 - 50) / 4.0   # a fileira termina antes do "!", que fica livre para fechar
			for i in 4:
				botao(Rect2(10 + i * (bw + 10), TOPO + 8, bw, 44), REACOES[i], reage.bind(i), Color("#3a3520"))
	if pausa and tela == "partida":
		draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.55))
		var bx := vs.x / 2 - 130
		var pn := Rect2(vs.x / 2 - 180, vs.y / 2 - 190, 360, 350)
		caixa(pn, Color(0.07, 0.06, 0.13, 0.97), Color("#b77cff", 0.9), 4, 22)
		if sair_conf:
			# confirmação: o "Sim" fica longe de onde estava o Desistir, para um toque duplo não sair sem querer
			escreve("Desistir?", Vector2(vs.x / 2, pn.position.y + 56), 48, Color("#fff1d0"), true, true)
			escreve("A partida conta como derrota", Vector2(vs.x / 2, pn.position.y + 104), 19, Color(0.89, 0.94, 0.9))
			var perde: int = mini(20, perfil.trofeus)
			if perde > 0: escreve("-%d troféus" % perde, Vector2(vs.x / 2, pn.position.y + 134), 19, Color("#ff8a80"))
			botao(Rect2(bx, pn.position.y + 176, 260, 60), "Sim, desistir", desiste, Color("#a83232"))
			botao(Rect2(bx, pn.position.y + 252, 260, 60), "Voltar", func(): sair_conf = false; som.toca("clique"))
		else:
			escreve("Pausa", Vector2(vs.x / 2, pn.position.y + 56), 48, Color("#fff1d0"), true, true)
			botao(Rect2(bx, pn.position.y + 102, 260, 64), "Continuar", continua, Color("#2f8a5a"))
			botao(Rect2(bx, pn.position.y + 182, 260, 58), nome_audio(), troca_audio, Color("#35506a"))
			botao(Rect2(bx, pn.position.y + 256, 260, 58), "Desistir", pede_desistir, Color("#a83232"))
	if tela == "fim":
		desenha_fim(vs)

func escreve(s: String, centro: Vector2, tam: int, cor: Color, contorno := true, tit := false) -> void:
	var fonte := fonte_titulo if tit else self.fonte
	if not tit: tam = roundi(tam * 1.12)      # a Alegreya é miúda; um pouco maior lê igual à anterior
	var w := fonte.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var pos := centro + Vector2(-w / 2, tam * 0.35)
	if contorno:
		tl.draw_string_outline(fonte, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, maxi(3, tam / 7), Color(0.05, 0.07, 0.07, cor.a * 0.85))
	tl.draw_string(fonte, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)

func elipse(c: Vector2, rx: float, ry: float, cor: Color, borda := -1.0, tracejada := false) -> void:
	if borda < 0:
		disco(c, rx, ry, cor); return
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	if tracejada:
		for i in range(0, 32, 2):
			draw_line(pts[i], pts[i + 1], cor, borda, true)
	else:
		draw_polyline(pts, cor, borda, true)

## Elipse cheia feita com a imagem do disco branco (arte/ui/disco.png). O Godot junta retângulos com imagem num desenho só;
## um polígono (draw_circle, draw_colored_polygon) cria e apaga buffers na placa a cada quadro e custa dezenas de vezes mais.
func disco(c: Vector2, rx: float, ry: float, cor: Color) -> void:
	var m := Vector2(rx, ry) * 1.0079      # a imagem tem 1 px vazio em volta
	tl.draw_texture_rect(_t("ui/disco"), Rect2(c - m, m * 2.0), false, cor)

func bola(c: Vector2, r: float, cor: Color) -> void:
	disco(c, r, r, cor)

## Painel de cantos redondos com sombra e um brilho em cima, usado em botões, cartas e listas.
## arte da carta preenchendo o retângulo todo (corta as laterais do quadrado)
func arte_cheia(chave: String, r: Rect2, mod := Color.WHITE) -> void:
	var tx := _t("cartas/" + chave)
	var t := tx.get_size()
	var lw := t.x * minf(1.0, r.size.x / r.size.y)
	var lh := t.y * minf(1.0, r.size.y / r.size.x)
	draw_texture_rect_region(tx, r.grow(-2), Rect2((t.x - lw) / 2, maxf(0, t.y - lh) * 0.35, lw, lh), mod)

## octógono de cantos chanfrados (formato da carta)
func oct(r: Rect2, k: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(k, 0), Vector2(r.end.x - k, r.position.y), Vector2(r.end.x, r.position.y + k),
		Vector2(r.end.x, r.end.y - k), Vector2(r.end.x - k, r.end.y), Vector2(r.position.x + k, r.end.y),
		Vector2(r.position.x, r.end.y - k), Vector2(r.position.x, r.position.y + k)])
## tipo da carta, escrito na placa: tirado das regras de cada uma
func tipo_carta(c: Dictionary) -> String:
	if c.get("feitico", false): return "Feitiço"
	if c.get("gera", "") != "": return "Invocação"
	if c.get("predio", false): return "Construção"
	if c.get("voa", false): return "Aéreo"
	if c.get("cura", 0) > 0: return "Suporte"
	if c.get("soEstr", false): return "Derruba totens"
	if int(c.get("qtd", 1)) > 1: return "Bando"
	if float(c.get("hp", 0)) >= 1400: return "Tanque"
	if c.get("proj", false): return "De longe"      # o acento do "À" encostava no nome da carta
	return "Corpo a corpo"

## quem a carta acerta e com que pressa anda (textos da ficha do protótipo)
func alvos_de(c: Dictionary) -> String:
	if c.curaArea > 0: return "suas feras no círculo"
	if c.gera != "": return "não ataca; as crias atacam"
	if c.feitico: return "quem anda no chão" if c.raiz > 0 else "tudo no círculo, chão e ar"
	if c.soEstr: return "só totens, Coração e construções"
	return "chão e ar" if c.ar else "só chão"

func vel_de(c: Dictionary) -> String:
	if c.predio: return "não anda"
	return "lenta" if c.vel <= 0.85 else ("média" if c.vel < 1.3 else ("rápida" if c.vel < 1.8 else "muito rápida"))

## número com até duas casas e vírgula: 2.4 -> "2,4", 0.65 -> "0,65", 5.0 -> "5"
func decimal_br(x: float) -> String:
	return str(roundi(x)) if is_equal_approx(x, roundf(x)) else String.num(x, 2).replace(".", ",")

## hexágono em pé (gema do custo)
func hexa(c: Vector2, r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 6:
		var a := PI / 6 + TAU * i / 6.0
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p

## carta ilustrada: moldura ornamentada na cor do elemento com friso dourado, gema hexagonal do custo
## no canto e placa embaixo com o nome e o tipo
## nv: nível no selo "Nv"; 0 = automático (o do seu perfil quando a carta tem nome; nada na partida a dois,
## onde todas jogam no nível 1). Friso de ouro claro do nível 3 em diante e borda que pulsa no 5.
func carta_mao(chave: String, r: Rect2, pode: bool, escolhida: bool, nome := true, nv := 0) -> void:
	# carta sempre em pé: numa faixa mais larga que alta (tela deitada) ela fica no meio, sem esticar a arte
	if r.size.x > r.size.y * 0.9:
		var nw := r.size.y * 0.9
		r = Rect2(r.position.x + (r.size.x - nw) / 2, r.position.y, nw, r.size.y)
	if nv == 0 and nome:
		nv = 1 if p != null and p.rede and (tela == "partida" or tela == "fim") else perfil.nivel(chave)
	var c := D.carta(chave)
	var el: Color = D.COR[c.el]
	var ouro := Color("#f2cf73") if escolhida or nv >= 3 else Color("#c9a24e")
	var cinza := not pode
	var banda := el.darkened(0.5)
	if cinza:
		el = el.lerp(Color("#666a70"), 0.7); banda = banda.lerp(Color("#2a2c30"), 0.7); ouro = ouro.lerp(Color("#7a7a7a"), 0.7)
	var w := r.size.x
	var k := w * 0.07
	var bw := maxf(4.0, w * 0.05)
	tl.draw_colored_polygon(oct(Rect2(r.position + Vector2(0, 3), r.size), k), Color(0, 0, 0, 0.45))
	tl.draw_colored_polygon(oct(r, k), Color("#08090c"))
	tl.draw_colored_polygon(oct(r.grow(-1.5), k - 0.5), banda)
	tl.draw_colored_polygon(oct(Rect2(r.position + Vector2(1.5, 1.5), Vector2(w - 3, r.size.y * 0.45)), k - 0.5), banda.lightened(0.12))
	# arte
	var a := r.grow(-bw)
	var tx := _t("cartas/" + chave)
	var t := tx.get_size()
	var lw := t.x * minf(1.0, a.size.x / a.size.y)
	var lh := t.y * minf(1.0, a.size.y / a.size.x)
	var src := Rect2((t.x - lw) / 2, 0, lw, lh)
	var pts := oct(a, k * 0.55)
	var uvs := PackedVector2Array()
	for q in pts:
		uvs.append(Vector2((src.position.x + (q.x - a.position.x) / a.size.x * src.size.x) / t.x, (src.position.y + (q.y - a.position.y) / a.size.y * src.size.y) / t.y))
	tl.draw_polygon(pts, PackedColorArray([Color.WHITE if pode else Color(0.86, 0.86, 0.92)]), uvs, tx)
	# frisos dourados: por fora da moldura e em volta da arte
	var f1 := oct(r.grow(-2.5), k - 1.0); f1.append(f1[0])
	tl.draw_polyline(f1, ouro, maxf(1.2, w * 0.012), true)
	var f2 := pts.duplicate(); f2.append(f2[0])
	tl.draw_polyline(f2, Color("#08090c"), 2.0, true)
	var f3 := oct(a.grow(1.8), k * 0.55 + 0.8); f3.append(f3[0])
	tl.draw_polyline(f3, ouro.darkened(0.15), maxf(1.0, w * 0.01), true)
	# placa do nome
	var ph := maxf(22.0, r.size.y * (0.2 if nome else 0.0))
	if nome:
		var pl := Rect2(r.position.x + w * 0.035, r.end.y - ph - w * 0.035, w * 0.93, ph)
		var pp := oct(pl, ph * 0.22)
		tl.draw_colored_polygon(pp, Color("#121318"))
		tl.draw_colored_polygon(oct(Rect2(pl.position, Vector2(pl.size.x, pl.size.y * 0.5)), ph * 0.22), Color(el.darkened(0.55), 0.9))
		pp.append(pp[0])
		tl.draw_polyline(pp, el.darkened(0.1), maxf(1.5, w * 0.018), true)
		var pi := oct(pl.grow(-2.5), ph * 0.18); pi.append(pi[0])
		tl.draw_polyline(pi, Color(ouro, 0.8), 1.0, true)
		# medalhão no alto da placa com o desenho do elemento (chama, gota, folha, raio, lasca), não só a cor;
		# um pouco acima da borda para não encostar no nome
		var ls := maxf(4.0, w * 0.045)
		var lz := Vector2(pl.get_center().x, pl.position.y - ls * 0.6)
		bola(lz, ls + 4.5, Color("#08090c"))
		bola(lz, ls + 3, el.darkened(0.45))
		tl.draw_arc(lz, ls + 3.5, 0, TAU, 24, ouro, 1.2, true)
		glifo(c.el, lz, (ls + 3) * 1.55, el.lightened(0.35))
		var nm: String = c.nome.to_upper()
		var tipo := tipo_carta(c)
		var cabe_tipo := ph >= 40      # só a carta grande da ficha: na mão e na grade o tipo saía com 8 px no celular
		var tam := clampi(int(minf(ph * (0.42 if cabe_tipo else 0.55), pl.size.x / maxf(5.0, nm.length()) * 1.45)), 9, 30)
		while tam > 9 and fonte.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(tam * 1.12)).x > pl.size.x - 8: tam -= 1
		var cy := pl.position.y + ph * (0.36 if cabe_tipo else 0.52)
		var cor_txt := Color("#fff1d0") if pode else Color(1, 1, 1, 0.6)
		escreve(nm, Vector2(pl.get_center().x, cy), tam, cor_txt)
		if cabe_tipo:
			var tt := clampi(int(ph * 0.3), 9, 14)
			var ts := roundi(tt * 1.12)
			var ty := pl.end.y - 3.0 - fonte.get_descent(ts) - ts * 0.35      # as pernas das letras ficam acima do filete dourado
			escreve(tipo, Vector2(pl.get_center().x, ty), tt, Color(ouro.lightened(0.3), 0.95), false)
			var tw := fonte.get_string_size(tipo, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(tt * 1.12)).x / 2 + 6
			var ll := minf(w * 0.12, pl.size.x / 2 - tw - 6)
			if ll > 3:
				tl.draw_line(Vector2(pl.get_center().x - tw - ll, ty), Vector2(pl.get_center().x - tw, ty), Color(ouro, 0.7), 1.0, true)
				tl.draw_line(Vector2(pl.get_center().x + tw, ty), Vector2(pl.get_center().x + tw + ll, ty), Color(ouro, 0.7), 1.0, true)
	# gema do custo: hexágono na cor do elemento, saindo do canto
	var gr := clampf(w * 0.15, 11.0, 26.0)
	var g := r.position + Vector2(gr * 0.95, gr * 0.98)
	var gc := el if pode else Color("#3a3c44")
	var hx := hexa(g, gr)
	tl.draw_colored_polygon(hexa(g + Vector2(0, 2), gr + 2), Color(0, 0, 0, 0.5))
	tl.draw_colored_polygon(hx, gc.darkened(0.25))
	tl.draw_colored_polygon(hexa(g, gr * 0.78), gc)
	tl.draw_colored_polygon(PackedVector2Array([hx[3], hx[4], hx[5], g]), Color(1, 1, 1, 0.22))
	hx.append(hx[0])
	tl.draw_polyline(hx, Color("#08090c"), 3.0, true)
	tl.draw_polyline(hx, Color(1, 1, 1, 0.75), 1.2, true)
	escreve(str(int(c.custo)), g + Vector2(0, 1), roundi(gr * 1.15), Color.WHITE)
	# selo do nível embaixo da gema e, no nível 5, borda dourada que pulsa
	if nv > 1 and nome:
		var sh := clampf(gr * 1.1, 15.0, 18.0)
		var sr := Rect2(r.position.x + 6, r.position.y + gr * 2.05, sh * 2.0, sh)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.05, 0.07, 0.9)
		sb.border_color = Color("#ffd54f") if pode else Color(0.62, 0.62, 0.62)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(roundi(sh / 2))
		sb.anti_aliasing = true
		tl.draw_style_box(sb, sr)
		escreve("Nv %d" % nv, sr.get_center(), roundi(sh * 0.78), Color("#ffe08a") if pode else Color(1, 1, 1, 0.6), false)
	if nv >= D.NIVEL_MAX and tl == self: pulso_carta(r, pode)

## Borda dourada que pulsa nas cartas do nível 5.
func pulso_carta(r: Rect2, pode: bool) -> void:
	var b5 := oct(r.grow(1), r.size.x * 0.07); b5.append(b5[0])
	draw_polyline(b5, Color(1, 0.88, 0.45, (0.6 + 0.3 * sin(tv * 4)) * (1.0 if pode else 0.45)), 2.5, true)

## Carta de um lugar fixo da tela (mão, Próxima, grade do baralho, ligas): moldura, arte e nome ficam prontos numa imagem, refeita
## só quando a carta daquele lugar muda. Desenhada de novo a cada quadro, cada carta custava uns 40 polígonos.
var tl: CanvasItem = self      # onde a carta é desenhada: a tela, ou a imagem de um lugar
var _lugares := {}             # lugar -> {vp: a imagem, d: o que está desenhado nela}
var _novas := 0                # imagens criadas neste quadro
func carta_pronta(lugar: String, chave: String, r: Rect2, pode: bool, escolhida: bool, nome := true, nv := 0, tam := Vector2.ZERO) -> void:
	if tam == Vector2.ZERO: tam = r.size          # tam: o tamanho normal da carta, quando r está crescendo numa animação
	if nv == 0 and nome: nv = 1 if p != null and p.rede and (tela == "partida" or tela == "fim") else perfil.nivel(chave)
	var s := get_viewport().get_final_transform().x.x      # pixels da tela por unidade do jogo
	var d := [chave, tam, pode, escolhida, nome, nv, s]
	var q: Dictionary = _lugares.get(lugar, {})
	if q.is_empty():
		if _novas >= 2 and (tela == "baralho" or contagem > 0):     # ao abrir o baralho ou a partida entram duas cartas por quadro, sem travar a tela enquanto as artes carregam
			draw_colored_polygon(oct(r, r.size.x * 0.07), Color("#121318")); return
		_novas += 1
		var vp := SubViewport.new()
		vp.disable_3d = true
		vp.transparent_bg = true
		var no := Node2D.new()
		no.texture_filter = texture_filter
		no.draw.connect(func():
			tl = no
			carta_mao(q.d[0], Rect2(Vector2(4, 4), q.d[1]), q.d[2], q.d[3], q.d[4], q.d[5])
			tl = self)
		vp.add_child(no)
		add_child(vp)
		q.vp = vp; q.d = []
		_lugares[lugar] = q
	if q.d != d:
		q.d = d
		q.vp.size = Vector2i(((tam + Vector2(8, 8)) * s).ceil())
		q.vp.get_child(0).scale = Vector2(s, s)
		q.vp.get_child(0).queue_redraw()
		q.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var z := r.size / tam
	draw_texture_rect(q.vp.get_texture(), Rect2(((r.position - Vector2(4, 4) * z) * s).round() / s, Vector2(q.vp.size) / s * z), false)
	if nv >= D.NIVEL_MAX: pulso_carta(r, pode)

func caixa(r: Rect2, fundo: Color, borda := Color(1, 1, 1, 0.18), larg := 2, raio := 10, sombra := true) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fundo
	sb.border_color = borda
	sb.set_border_width_all(larg)
	sb.set_corner_radius_all(raio)
	sb.anti_aliasing = true
	if sombra:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 3)
	draw_style_box(sb, r)
	var brilho := StyleBoxFlat.new()
	brilho.bg_color = Color(1, 1, 1, 0.06)
	brilho.set_corner_radius_all(raio)
	brilho.corner_radius_bottom_left = 0
	brilho.corner_radius_bottom_right = 0
	# luz de cima: faixa curta que some aos poucos (em painel grande, a faixa de 42% fazia uma emenda dura)
	var hb := minf(r.size.y * 0.42, 34.0)
	draw_style_box(brilho, Rect2(r.position + Vector2(larg, larg), Vector2(r.size.x - larg * 2, hb)))
	for q in 4:
		draw_rect(Rect2(r.position.x + larg, r.position.y + larg + hb + q * hb * 0.25, r.size.x - larg * 2, hb * 0.25), Color(1, 1, 1, 0.06 * (1.0 - (q + 1) / 5.0)))

func contorno(r: Rect2, cor: Color, larg := 2, raio := 10) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = cor
	sb.set_border_width_all(larg)
	sb.set_corner_radius_all(raio)
	draw_style_box(sb, r)

## botão com relevo (peça do Kenney UI Pack, CC0) pintado na cor pedida; afunda quando o ponteiro está em cima
var _sb_botao: StyleBoxTexture
var _sb_baixo: StyleBoxTexture      # a mesma peça pela metade, para botões de menos de 52 de altura (II, !, som e reações)
func botao(r: Rect2, txt: String, f: Callable, cor := Color("#2a5a4c")) -> void:
	if _sb_botao == null:
		_sb_botao = StyleBoxTexture.new()
		_sb_botao.texture = _t("ui/botao")
		_sb_botao.set_texture_margin_all(22)
		_sb_botao.texture_margin_bottom = 28
		var im := _t("ui/botao").get_image()
		im.resize(48, 48, Image.INTERPOLATE_LANCZOS)
		_sb_baixo = StyleBoxTexture.new()
		_sb_baixo.texture = ImageTexture.create_from_image(im)
		_sb_baixo.set_texture_margin_all(11)
		_sb_baixo.texture_margin_bottom = 14
	# com o dedo, o botão só acende enquanto está apertado (senão o último lugar tocado ficava aceso)
	var sobre := r.has_point(mouse) and (not toque or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	var desce := 3.0 if sobre and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0.0
	var sb := _sb_baixo if r.size.y < 52 else _sb_botao
	sb.modulate_color = cor.lightened(0.3 if sobre else 0.18)
	draw_style_box(sb, Rect2(r.position + Vector2(0, desce), r.size))
	if txt != "":
		escreve(txt, r.get_center() + Vector2(0, -3 + desce), 22, Color.WHITE)
	botoes.append({"r": r, "f": f})

## No PC, a seta do mouse vira mãozinha em cima do que dá para clicar (olha os botões do quadro anterior).
## Só troca quando muda: o Godot manda um movimento de mouse a cada troca de cursor.
var cursor_mao := false
func cursor_maozinha() -> void:
	if toque: return
	var mao := botoes.any(func(b): return b.r.has_point(mouse))
	if mao != cursor_mao:
		cursor_mao = mao
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if mao else Input.CURSOR_ARROW)

func desenha_vale() -> void:
	var tema: String = p.rival.tema if p.rival != null else "vale"
	var fundo := _t("fundos/" + tema)
	var area := Rect2(w2s(-5, -1), Vector2(28, 34) * esc)      # a imagem tem 5 casas de mata de cada lado e 1 em cima e embaixo
	draw_texture_rect(fundo, area, false)
	# tela mais alta que a arte (passando de uns 20,7:9): a beirada espelhada cobre o que sobra em cima e embaixo
	var fz := fundo.get_size()
	var cima := area.position.y - TOPO
	var baixo := get_viewport_rect().size.y - MAO - area.end.y
	if cima > 0: draw_texture_rect_region(fundo, Rect2(area.position.x, TOPO, area.size.x, cima), Rect2(0, 0, fz.x, -fz.y * cima / area.size.y))
	if baixo > 0: draw_texture_rect_region(fundo, Rect2(area.position.x, area.end.y, area.size.x, baixo), Rect2(0, fz.y * (1.0 - baixo / area.size.y), fz.x, -fz.y * baixo / area.size.y))
	var cor_mare: Color = D.COR[p.mare.atual]
	# luz dos Corações e totens no chão
	for s in p.estr:
		if s.vivo:
			var cor: Color = D.COR.luar if s.lado == 0 else D.COR.ocaso
			var pulso := 0.12 + 0.04 * sin(tv * 2 + s.id)
			for k in 4:
				elipse(w2s(s.x, s.y + 0.4), (2.6 - k * 0.55) * esc, (2.6 - k * 0.55) * esc * 0.6, Color(cor, pulso * 0.35))
	# ponte de raízes na maré alta
	if p.ponte > 0:
		var pt: Dictionary = D.PONTES[2]
		# as raízes crescem da sua margem para a do rival: a imagem aparece de baixo para cima
		var tp := _t("arena/ponte_raizes")
		var tz := tp.get_size()
		var pf := minf(p.ponte, 0.22)      # as pontas (o alto da imagem) vão na frente e o corpo vem da sua margem: nenhum corte reto
		var co: float = p.ponte - pf
		draw_texture_rect_region(tp, Rect2(w2s(pt.x - 1.4, D.FY1 + 0.62 - 3.23 * p.ponte), Vector2(2.8, 3.23 * pf) * esc), Rect2(0, 0, tz.x, tz.y * pf))
		if co > 0.0: draw_texture_rect_region(tp, Rect2(w2s(pt.x - 1.4, D.FY1 + 0.62 - 3.23 * co), Vector2(2.8, 3.23 * co) * esc), Rect2(0, tz.y * (1.0 - co), tz.x, tz.y * co))
	# cristal da maré: desliza para o lado enquanto a ponte de raízes sobe; o arco em volta enche na cor da próxima maré
	# e, nos últimos 3 segundos, o cristal pisca entre a maré de agora e a próxima
	var b := sin(tv * 2) * 0.12
	var cx := 9.0 + 2.2 * smoothstep(0.25, 0.75, p.ponte)
	cristal = Vector2(cx, 16)
	var c := w2s(cx, 16 + b)
	var cor_cr := cor_mare
	if p.mare.t < 3.0 and int(tv * 6) % 2 == 1: cor_cr = D.COR[p.mare.prox]
	for k in 3:
		elipse(c, (0.9 - k * 0.2) * esc, (0.9 - k * 0.2) * esc, Color(cor_cr, 0.12))
	draw_arc(c, 1.05 * esc, 0, TAU, 48, Color(0.02, 0.04, 0.05, 0.35), 0.12 * esc, true)
	var volta := TAU * clampf(1.0 - p.mare.t / D.T_MARE, 0, 1)
	if volta > 0.02:
		draw_arc(c, 1.05 * esc, -PI / 2, -PI / 2 + volta, maxi(4, int(48 * volta / TAU)), D.COR[p.mare.prox], 0.12 * esc, true)
	var lc2 := 2.3 * esc
	draw_texture_rect(_t("arena/cristal_mare"), Rect2(c - Vector2(lc2, lc2) / 2, Vector2(lc2, lc2)), false, cor_cr.lightened(0.15))
	# onde dá para colocar a carta escolhida
	if sel >= 0 and tela == "partida":
		var cs := D.carta(p.maos[0].mao[sel])
		if not cs.feitico:
			for lado_esq in [true, false]:
				var x0 := 0.0 if lado_esq else D.W / 2
				var caiu := false
				for s in p.estr:
					if s.lado == 1 and s.tipo == "totem" and (s.x < D.W / 2) == lado_esq:
						caiu = not s.vivo
				# a sombra vai até a beira da imagem (5 casas de mata de cada lado e 1 em cima), sem corte reto no meio da mata
				var xs := -5.0 if lado_esq else D.W / 2
				var ls := D.W / 2 + 5.0
				if caiu:
					draw_rect(Rect2(w2s(xs, -1), Vector2(ls, 10) * esc), Color(0.03, 0.02, 0.05, 0.42))
					draw_rect(Rect2(w2s(xs, D.FY0 - 0.4), Vector2(ls, D.FY1 - D.FY0 + 0.8) * esc), Color(0.03, 0.02, 0.05, 0.42))
				else:
					draw_rect(Rect2(w2s(xs, -1), Vector2(ls, D.FY1 + 1.4) * esc), Color(0.03, 0.02, 0.05, 0.42))
				# borda nítida de onde a carta pode cair: o fim do seu lado, ou a linha do flanco aberto
				var yb := 9.0 if caiu else D.FY1 + 0.4
				draw_line(w2s(xs, yb), w2s(xs + ls, yb), Color(0.03, 0.02, 0.05, 0.45), 4.0)
				draw_dashed_line(w2s(xs, yb), w2s(xs + ls, yb), Color(D.COR.luar, 0.95), 2.0, 0.4 * esc)
		# a fera fantasma e o círculo ficam em desenha_mira, depois de tudo, para não sumirem atrás de totens e feras
	# feitiços a caminho
	for f in p.feit:
		var cf := D.carta(f.chave)
		var cf_c := w2s(f.x, f.y)
		elipse(cf_c, cf.raio * esc, cf.raio * esc, Color(D.COR.luar if f.lado == 0 else Color("#a45bff"), 0.3))
		elipse(cf_c, cf.raio * esc, cf.raio * esc, Color(0.02, 0.05, 0.06, 0.6), 5.0)
		elipse(cf_c, cf.raio * esc, cf.raio * esc, D.COR[cf.el].lightened(0.3), 2.5)
	# tudo que fica de pé, de cima para baixo (quem está mais embaixo passa na frente)
	var coisas: Array = p.estr.duplicate()
	coisas.append_array(p.unid)
	for q in fx:
		if q.tipo == "morte" or q.tipo == "desaba": coisas.append(q)
	coisas.sort_custom(func(a, b2): return (a.y + (0.0 if not a.has("voa") or not a.voa else 2.0)) < (b2.y + (0.0 if not b2.has("voa") or not b2.voa else 2.0)))
	for o in coisas:
		if o.has("estr") and o.estr: desenha_estr(o)
		elif o.has("tipo") and o.tipo == "morte": desenha_morte(o)
		elif o.has("tipo") and o.tipo == "desaba": desenha_desaba(o)
		else: desenha_unid(o)
	# tiros
	desenha_tiros()
	desenha_fx()
	# a maré tinge as bordas do vale; embaixo das barras, dos números e da mira, para não mudar a cor deles
	var vs := get_viewport_rect().size
	luz_borda(Rect2(0, TOPO, vs.x, vs.y - TOPO - MAO), 2.6 * esc, Color(cor_mare, 0.24 + 0.05 * sin(tv * 1.6)))
	if alarme_t > 0.0 and p.fim == null:      # o seu Coração apanhou: as bordas acendem em vermelho
		luz_borda(Rect2(0, TOPO, vs.x, vs.y - TOPO - MAO), 2.2 * esc, Color(1, 0.16, 0.14, 0.5 * alarme_t / 0.7))
	# as barras de vida das feras por cima de todos os corpos: um totem ou uma fera grande não esconde a barra de quem está atrás
	for u in p.unid:
		if u.vivo and u.hp < u.hpMax:
			var ob := vis(u)
			barra(ob.x, ob.y - u.r * 2.75 - (0.7 if u.voa else 0.0) - (0.2 if u.predio else 0.0), maxf(0.7, u.r * 2), u.hp / u.hpMax, D.COR.luar if u.lado == 0 else D.COR.ocaso)
	for s in p.estr:
		if s.vivo: vida_estr(s)
	for q in parts:
		var al := clampf(q.t / q.max * 1.6, 0, 1)
		if q.f in ["chama", "gota", "folha", "raio", "lasca"]:
			desenha_parte(q, al)
		elif q.f == "fumo":
			bola(w2s(q.x, q.y), q.r * esc * (1.6 - q.t / q.max * 0.6), Color(q.cor, al * 0.35))
		elif q.f == "mais":
			var cc := w2s(q.x, q.y)
			var m: float = q.r * esc
			draw_line(cc - Vector2(m, 0), cc + Vector2(m, 0), Color(q.cor, al), m * 0.5)
			draw_line(cc - Vector2(0, m), cc + Vector2(0, m), Color(q.cor, al), m * 0.5)
		else:
			bola(w2s(q.x, q.y), q.r * esc, Color(q.cor, al))
	for q in textos:
		var al := clampf(q.t / 0.3, 0, 1)
		escreve(q.s, w2s(q.x, q.y), int(q.tam * esc * 0.9), Color(q.cor, al))
	desenha_mira()

## Luz que entra pelas bordas do retângulo e some em 'g' pixels para dentro, sem emenda.
func luz_borda(r: Rect2, g: float, cor: Color) -> void:
	var i := r.grow(-g)
	var some := Color(cor, 0.0)
	var e := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var d := [i.position, Vector2(i.end.x, i.position.y), i.end, Vector2(i.position.x, i.end.y)]
	for k in 4:
		var q := (k + 1) % 4
		draw_polygon(PackedVector2Array([e[k], e[q], d[q], d[k]]), PackedColorArray([cor, cor, some, some]))

## Partícula com a forma do elemento, como no protótipo: chama, gota, folha, raio ou lasca.
func desenha_parte(q: Dictionary, al: float) -> void:
	var k: float = 1.0 - q.t / q.max
	var r: float = q.r * esc
	var cor := Color(q.cor, al)
	var c := w2s(q.x, q.y)
	match q.f:
		"chama":
			var sz := r * (1.7 - k)
			draw_set_transform(c)
			_gota(sz, cor)
			bola(Vector2(0, sz * 0.15), sz * 0.42, Color("#ffe9a8", al))
		"gota":
			draw_set_transform(c, atan2(q.vy, q.vx) + PI / 2)
			_gota(r * 1.25, cor)
			bola(Vector2(-r * 0.25, 0), r * 0.3, Color(1, 1, 1, 0.8 * al))
		"folha":
			draw_set_transform(c, q.g + k * 8, Vector2(1.9, 0.75))
			bola(Vector2.ZERO, r, cor)
			draw_set_transform(c, q.g + k * 8)
			draw_line(Vector2(-r * 1.6, 0), Vector2(r * 1.6, 0), Color(0.12, 0.31, 0.12, 0.6 * al), maxf(1.0, r * 0.16))
		"raio":
			draw_set_transform(c, q.g)
			var cr := Color(1, 1, 1, al) if int(k * 12) % 2 == 1 else cor
			draw_polyline(PackedVector2Array([Vector2(-r * 2.4, 0), Vector2(-r * 0.8, r), Vector2(r * 0.4, -r), Vector2(r * 2.2, 0)]), cr, maxf(1.5, r * 0.7), true)
		"lasca":
			draw_set_transform(c, q.g + k * 10)
			draw_colored_polygon(PackedVector2Array([Vector2(-r * 1.4, r), Vector2(0, -r * 1.5), Vector2(r * 1.5, r * 0.7)]), cor)
			draw_colored_polygon(PackedVector2Array([Vector2(-r * 0.6, r * 0.2), Vector2(0, -r * 1.2), Vector2(r * 0.4, 0)]), Color(1, 1, 1, 0.25 * al))
	draw_set_transform(Vector2.ZERO)

var _formas := {}              # malhas da gota e dos glifos dos elementos, feitas uma vez
func _gota(sz: float, cor: Color) -> void:
	if not _formas.has("gota"):
		var pts := PackedVector2Array()
		for i in 16:
			var a := i / 16.0 * TAU
			# gota: ponta em cima, barriga embaixo
			var raio := 0.85 - 0.35 * cos(a)
			pts.append(Vector2(sin(a) * raio * 0.95, -cos(a) * raio * 1.35 + 0.2))
		_formas["gota"] = malha(pts, Geometry2D.triangulate_polygon(pts))
	draw_mesh(_formas["gota"], null, Transform2D(0.0, Vector2(sz, sz), 0.0, Vector2.ZERO), cor)

## Tiros com a cara de quem atirou: gota de água, brasa, esporos, espinho, choque em zigue-zague ou o cristal dos totens,
## com rastro e brilho. Vão da altura de quem atira até o corpo do alvo (0,7 casa acima do chão se ele voa); os tiros em
## área (esporos e brasas) sobem num arco e deixam sombra no chão. Medidas do protótipo, 20% maiores para ler no celular.
func desenha_tiros() -> void:
	var tam := 1.2 * esc
	for q in p.projs:
		var cor := cor_el(q.el, q.lado)
		var oq := vis(q)
		var tot := Vector2(q.ax - q.x0, q.ay - q.y0).length()
		var falta := Vector2(q.ax - oq.x, q.ay - oq.y).length()
		var fr := clampf(1.0 - falta / tot, 0, 1) if tot > 0.01 else 1.0
		var he: float = 0.7 if q.alvo != null and q.alvo.voa else 0.3
		var arco: float = minf(tot * 0.3, 1.5) if q.area > 0 else 0.0
		var d := Vector2(q.ax - oq.x, q.ay - oq.y) / falta if falta > 0.001 else Vector2(0, -1.0 if q.lado == 0 else 1.0)
		var andou := Vector2(oq.x - q.x0, oq.y - q.y0).length()
		var pos := w2s(oq.x, oq.y - _altura_tiro(q, he, arco, fr))
		# direção na tela: o andar no chão mais a subida (ou descida) do arco
		var sobe: float = he - q.e0 + arco * 4.0 * (1.0 - 2.0 * fr)
		var dir := (d * maxf(tot, 0.01) - Vector2(0, sobe)).normalized()
		var n := Vector2(-dir.y, dir.x)
		if arco > 0:
			elipse(w2s(oq.x, oq.y + 0.25), 0.2 * esc, 0.08 * esc, Color(0, 0, 0, 0.25))
		for i in range(1, 4):
			var atras := i * 0.22
			if atras > andou: break
			var fi := maxf(0.0, fr - atras / maxf(tot, 0.01))
			bola(w2s(oq.x - d.x * atras, oq.y - d.y * atras - _altura_tiro(q, he, arco, fi)), (0.15 - 0.03 * i) * tam, Color(cor, 0.42 - 0.1 * i))
		bola(pos, 0.34 * tam, Color(cor, 0.22))
		var aro := Color(0.03, 0.06, 0.05, 0.7)      # aro escuro: o tiro não some no meio da grama
		match q.el:
			"agua":
				# gota com a barriga na frente e a ponta para trás
				var sz := 0.2 * tam
				bola(pos, sz * 0.88 + 1.5, aro)
				draw_set_transform(pos - dir * sz * 0.9, dir.angle() - PI / 2)
				_gota(sz, cor)
				bola(Vector2(-sz * 0.3, sz * 1.05), sz * 0.28, Color(1, 1, 1, 0.85))
				draw_set_transform(Vector2.ZERO)
			"fogo":
				var rf := (0.2 + 0.04 * sin(tv * 40 + q.x0 * 7)) * tam
				bola(pos, rf + 1.5, aro)
				bola(pos, rf, cor)
				bola(pos, 0.11 * tam, Color("#ffe9a8"))
			"planta":
				if q.area > 0:      # esporos girando
					for i in 3:
						var a := tv * 6 + i * TAU / 3
						var e := pos + Vector2(cos(a), sin(a)) * 0.12 * tam
						bola(e, 0.1 * tam + 1.5, aro)
						bola(e, 0.1 * tam, cor.darkened(0.1))
						bola(e - Vector2(0.03, 0.03) * tam, 0.04 * tam, cor.lightened(0.6))
				else:               # espinho apontado para o alvo
					var ep := PackedVector2Array([pos + dir * 0.32 * tam, pos - dir * 0.2 * tam + n * 0.12 * tam, pos - dir * 0.2 * tam - n * 0.12 * tam])
					draw_colored_polygon(ep, cor.darkened(0.1))
					draw_line(pos + dir * 0.32 * tam, pos - dir * 0.2 * tam, cor.lightened(0.6), maxf(1.0, 0.03 * tam))
					ep.append(ep[0])
					draw_polyline(ep, aro, 1.5, true)
			"eletrico":
				var pts := PackedVector2Array()
				var vira := 1.0 if int(tv * 20) % 2 == 0 else -1.0     # o zigue-zague estala
				for i in 5:
					var lado := 0.0 if i == 0 or i == 4 else (0.08 if i % 2 == 1 else -0.08) * vira
					pts.append(pos + dir * (i / 4.0 - 0.5) * 0.5 * tam + n * lado * tam)
				draw_polyline(pts, aro, 0.1 * tam + 3.0, true)
				draw_polyline(pts, cor, 0.1 * tam, true)
				draw_polyline(pts, Color.WHITE, 0.04 * tam, true)
			"":
				# cristal do totem ou do Coração: losango comprido na cor do lado, com uma face clara
				var fr2 := dir * 0.27 * tam
				var la := n * 0.1 * tam
				var lo := PackedVector2Array([pos + fr2, pos + la, pos - fr2, pos - la])
				draw_colored_polygon(lo, cor)
				draw_colored_polygon(PackedVector2Array([pos + fr2, pos + la, pos]), Color(1, 1, 1, 0.65))
				lo.append(lo[0])
				draw_polyline(lo, aro, 1.5, true)
			_:
				bola(pos, 0.17 * tam + 1.5, aro)
				bola(pos, 0.17 * tam, cor)
				bola(pos, 0.08 * tam, Color(1, 1, 1, 0.85))

## altura do tiro (em casas acima do chão) no ponto f do caminho, de 0 a 1
func _altura_tiro(q: Dictionary, he: float, arco: float, f: float) -> float:
	return lerpf(q.e0, he, f) + 4.0 * f * (1.0 - f) * arco

## tamanho da fera na tela: proporcional ao porte (raio) e medido pela parte visível da imagem,
## para que cada bicho tenha o tamanho que faz sentido, seja qual for o enquadramento do desenho
func escala_fera(chave: String, r: float, predio := false) -> float:
	var u: Rect2 = Medidas.USADA[chave]
	var alvo := r * (3.7 if predio else 4.4) * pow(r / 0.5, 0.3)
	return alvo * esc / maxf(u.size.y, u.size.x * 0.8)

## Anel do time no pé da fera: aro branco com contorno escuro e miolo suave, tingido na hora com a cor do lado. É uma textura
## feita uma vez pelo motor (linha por linha, com 20 feras, dobrava os desenhos do quadro). porte: 0 pequena, 1 média, 2 grande.
var _aneis := {}
func anel_tx(porte: int, so_aro: bool) -> GradientTexture2D:
	var k := porte * 2 + int(so_aro)
	if not _aneis.has(k):
		var c: float = [0.1, 0.075, 0.045][porte]      # contorno escuro de cada lado do aro, em fração do raio
		var b: float = 0.97 - c                        # beira de fora do aro
		var d: float = b - [0.22, 0.15, 0.09][porte]   # beira de dentro do aro
		var miolo := Color(1, 1, 1, 0.0 if so_aro else 0.5)
		var escuro := Color(0.1, 0.08, 0.16, 0.85)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, d - c - 0.02, d - c, d, d + 0.02, b, b + 0.02, 0.97, 1.0])
		g.colors = PackedColorArray([miolo, miolo, escuro, escuro, Color.WHITE, Color.WHITE, escuro, escuro, Color(escuro, 0.0)])
		var tx := GradientTexture2D.new()
		tx.width = [64, 96, 192][porte]; tx.height = tx.width
		tx.fill = GradientTexture2D.FILL_RADIAL; tx.fill_from = Vector2(0.5, 0.5); tx.fill_to = Vector2(1.0, 0.5)
		tx.gradient = g
		_aneis[k] = tx
	return _aneis[k]

## Largura da fera na tela, em casas.
func larg_fera(chave: String, r: float, predio := false) -> float:
	return Medidas.USADA[chave].size.x * escala_fera(chave, r, predio) / esc

## Quantas casas abaixo do centro da fera ficam os pés do desenho dela.
func pe_fera(chave: String, r: float, predio := false) -> float:
	var uso: Rect2 = Medidas.USADA[chave]
	return (uso.end.y - 160) * escala_fera(chave, r, predio) / esc - r * ((1.15 if predio else 1.38) - 1) * 0.75

## Quem está na frente de uma fera (totem, Coração ou fera grande) fica meio transparente, para dar para ver quem está batendo.
var transp := {}              # id -> transparência de agora (vai e volta aos poucos)
func alfa_de(o: Dictionary, larg: float, alt: float) -> float:
	var tapa := false
	for u in p.unid:
		if u.id != o.id and u.vivo and not u.voa and u.r < 0.7 and (o.get("estr", false) or u.lado != o.lado) and absf(u.x - o.x) < larg and o.y - u.y > 0.05 and o.y - u.y < alt:
			tapa = true; break
	transp[o.id] = move_toward(transp.get(o.id, 1.0), (0.6 if o.get("estr", false) else 0.85) if tapa else 1.0, get_process_delta_time() * 4.0)
	return transp[o.id]

## Cada arena tem as suas pedras: vale_, vulcao_, pantano_ ou neve_ na frente do nome da peça.
func tema_estr() -> String:
	return (p.rival.tema if p.rival != null else "vale") + "_"

func desenha_estr(s: Dictionary) -> void:
	var tr := sin(s.treme * 80) * 0.07 if s.treme > 0 else 0.0
	var f: float = s.hp / s.hpMax
	var nome: String = s.tipo + str(s.lado) + ("_caido" if not s.vivo else ("_rachado" if f < 0.6 else "")) + ("_costas" if s.tipo == "totem" and s.lado == 0 and s.vivo else "")
	var sx := 1.0
	var sy := 1.0
	if s.vivo and s.alvo != null and s.cd > s.cad - 0.16:
		var rec: float = (s.cd - (s.cad - 0.16)) / 0.16
		sx = 1 + 0.08 * rec; sy = 1 - 0.07 * rec
	# apanhou: amassa um pouco e acende (com a partida parada no fim, o clarão não fica congelado)
	var fl := clampf(s.flash / 0.12, 0, 1) if s.vivo and p.fim == null else 0.0
	sx *= 1 + 0.04 * fl; sy *= 1 - 0.04 * fl
	var k := esc / ARTE_ESTR * (1.32 if s.tipo == "totem" else 1.4)
	var base := w2s(s.x + tr, s.y)
	draw_set_transform(base + Vector2(0, 0.9 * esc * (1 - sy)), 0, Vector2(k * sx, k * sy))
	draw_texture(_t("estruturas/" + tema_estr() + nome), Vector2(-128, -176), Color(1, 1, 1, alfa_de(s, 1.4, 2.6) if s.vivo else 1.0))
	if fl > 0:
		# a mesma imagem mais clara que o normal por cima (na cor normal, por cima de si mesma, não mudava nada)
		draw_texture(_t("estruturas/" + tema_estr() + nome), Vector2(-128, -176), Color(2.2, 2.2, 2.2, 0.55 * fl))
	draw_set_transform(Vector2.ZERO)
	if s.atord > 0 and s.vivo:
		for i in 3:
			var q := tv * 7 + i * 2.094
			bola(w2s(s.x + cos(q) * 0.6, s.y - 2.3 + sin(q) * 0.18), 0.1 * esc, D.COR.eletrico)

## Vida do totem ou Coração: barra grossa aos pés da peça, com o número dentro. Desenhada depois das feras, porque quem
## ataca fica bem na frente da peça e taparia a barra. Por um fio (menos de um quarto), ela pisca em vermelho.
var alerta_totem := {}        # id do totem -> hora em que começou a apanhar
var ult_apanhou := {}         # id do totem -> última vez que apanhou (o aviso só volta depois de 4 s quieto)
func vida_estr(s: Dictionary) -> void:
	var f: float = s.hp / s.hpMax
	# nas suas peças, aos pés (quem ataca chega por trás); nas do rival, em cima do cristal: as suas feras batem bem na frente dos pés
	var by: float = s.y + (1.32 if s.tipo == "totem" else 1.62) if s.lado == 0 else maxf(s.y - 2.95, 0.45)
	var onde := w2s(s.x, by)
	var cor_v: Color = Color("#e0b84a") if s.lado == 0 else D.COR.ocaso
	if f < 0.25: cor_v = cor_v.lerp(Color("#ff4f4f"), 0.5 + 0.5 * sin(tv * 9))
	var al: float = tv - float(alerta_totem.get(s.id, -99.0))      # acabou de começar a apanhar: a moldura pulsa por um instante
	if f < 0.25: caixa_lisa(Rect2(w2s(s.x - 1.35, by - 0.28), Vector2(2.7, 0.56) * esc).grow(6), Color(1, 0.3, 0.3, 0.45 + 0.45 * sin(tv * 9)), int(0.28 * esc) + 6)      # a moldura toda pisca: o pedaço cheio fica pequeno demais
	elif al < 1.4: caixa_lisa(Rect2(w2s(s.x - 1.35, by - 0.28), Vector2(2.7, 0.56) * esc).grow(6), Color(1, 0.35, 0.3, (1.0 - al / 1.4) * (0.55 + 0.45 * sin(al * 14))), int(0.28 * esc) + 6)
	barra(s.x, by, 2.7, f, cor_v, 0.56)
	escreve(str(ceili(s.hp)), onde, int(0.5 * esc), Color.WHITE)

func barra(x: float, y: float, larg: float, f: float, cor: Color, alt := 0.26) -> void:
	var r := Rect2(w2s(x - larg / 2, y - alt / 2), Vector2(larg, alt) * esc)
	var raio := int(r.size.y / 2)
	caixa_lisa(r.grow(2.5), cor.darkened(0.68), raio + 2, 3)      # a parte vazia tem a cor do lado: quase sem vida, a barra ainda diz de quem é
	var cheio := Rect2(r.position, Vector2(r.size.x * clampf(f, 0, 1), r.size.y))
	if cheio.size.x < 2: return
	caixa_lisa(cheio, cor.darkened(0.3), raio)                                                    # metade de baixo, mais escura
	caixa_lisa(Rect2(cheio.position, Vector2(cheio.size.x, cheio.size.y * 0.62)), cor, raio)     # luz de cima

## Retângulo arredondado de uma cor só, com uma imagem branca de cantos redondos por raio (9 fatias): o Godot junta todas as
## barras e gomos num desenho só. Um StyleBoxFlat vira um polígono por chamada e custa umas 50 vezes mais.
var _lisas := {}
func caixa_lisa(r: Rect2, cor: Color, raio: int, borda := 0) -> void:
	if borda > 0:      # a borda é a mesma peça escura por baixo, e o miolo entra por cima
		caixa_lisa(r, Color(0.04, 0.05, 0.08, 0.95), raio)
		r = r.grow(-borda); raio = maxi(raio - borda, 0)
	raio = clampi(raio, 0, int(minf(r.size.x, r.size.y) / 2))
	var sb: StyleBoxTexture = _lisas.get(raio)
	if sb == null:
		var n := raio * 2 + 4            # 1 px vazio, o canto, 2 px de meio, o canto, 1 px vazio
		var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(maxf(absf(x + 0.5 - n / 2.0) - 1.0, 0), maxf(absf(y + 0.5 - n / 2.0) - 1.0, 0)).length()
				im.set_pixel(x, y, Color(1, 1, 1, clampf(raio - d + 0.5, 0, 1)))
		sb = StyleBoxTexture.new()
		sb.texture = ImageTexture.create_from_image(im)
		sb.set_texture_margin_all(raio + 1)
		sb.set_expand_margin_all(1)
		_lisas[raio] = sb
	sb.modulate_color = cor
	draw_style_box(sb, r)

const T_ARMA := 0.22           # a fera arma o bote este tempo antes de bater (ou 40% do tempo entre golpes, se for menos)
const T_BATE := 0.10           # a pose do golpe fica isto depois de bater
const T_ACABA := 0.28          # e até aqui ela termina o movimento (as gigantes levam mais: PESO)
const PESO := 1.4              # quanto os três tempos crescem numa gigante
## Como uma fera está desenhada agora. Fica guardado por id para a pose poder parar no tranco, virar sem piscar e a morte partir dela.
class Pose:
	var tx: Texture2D            # a folha deste lado (frente ou costas)
	var qs: Array                # os quadros dela; daqui até "pisca" é a ficha da fera, explicada em jogo/quadros.gd
	var n := 1
	var passo := 0.0
	var laco := 0.0
	var salto := 0.0
	var boia := 0.0
	var mole := false
	var solta := false
	var pisca := false
	var pe := 0.0                # altura do pé na imagem: em volta dele o corpo gira e estica
	var q := 0                   # quadro de agora
	var q0 := 0                  # o de antes, que some aos poucos quando a pose muda
	var troca := -9.0            # quando mudou
	var dura := 0.0              # quanto demora para o de antes sumir
	var fase := 0.0              # voltas do ciclo (passos, batidas de asa)
	var anda := 0.0              # casas andadas até o último desenho
	var andava := false
	var golpe := -9.0            # hora do último golpe
	var fria := 0.0              # tempo parada no tranco desde esse golpe
	var tv := 0.0                # hora do último desenho
	var base := 1.0              # para onde a arte olha: 1 direita (de costas), -1 esquerda (de frente)
	var lado := 1.0              # para onde a fera olha
	var virou := -9.0
	var vira := 1.0              # escala na horizontal, já com o lado e a virada
	var pulo := 0.0              # altura do pulo, em casas
	var salta := 0.0             # quanto o pulo adianta ou atrasa a fera no caminho, em casas
	var sobe := 0.0              # tudo que tira a fera do chão (negativo sobe)
	var bote := 0.0              # avanço do golpe, em casas, na direção (dx, dy)
	var dx := 0.0
	var dy := 0.0
	var tam := 1.0               # o golpe cresce um instante
	var cab := Vector2.ZERO      # onde a cabeça está desenhada, na imagem, contada do pé
	var sobra := Vector2.ZERO    # o que falta para ela chegar à pose nova
	var gira := 0.0              # tonta ou presa: o corpo todo balança
	var folego := 0.0            # quanto ela respira (só parada)
	var peito := 0.0             # fase da respiração, que apressa na hora da briga
	var respira := 0.0

func desenha_unid(u: Dictionary) -> void:
	var k: float = 1.0 - u.nasce / D.T_NASCE if u.nasce > 0 else 1.0
	var cai := 0.0
	var sx := 1.0
	var sy := 1.0
	var a := 1.0
	if k < 1:
		if u.voa or u.predio:
			sx = 0.4 + 0.6 * k; sy = sx; a = 0.3 + 0.7 * k
		elif k < 0.55:
			var q := k / 0.55
			cai = -(1 - q) * (1 - q) * 2.6; sx = 0.9; sy = 1.12; a = 0.4 + 0.6 * q
		else:
			var pp := (k - 0.55) / 0.45
			var amp := 0.3 * sin(pp * PI) * (1 - pp)
			sx = 1 + amp; sy = 1 - amp
	var ps := pose_fera(u)
	var cor_lado: Color = D.COR.luar if u.lado == 0 else D.COR.ocaso
	var onde := vis(u)
	var pe := w2s(onde.x, onde.y)
	var ch: float = u.r * 0.62 if u.voa else maxf(u.r * 0.62, pe_fera(u.chave, u.r, u.predio) - u.r * 0.55)     # onde os pés do desenho tocam o chão
	var longe := 1.0 - 0.45 * ps.pulo      # no alto do pulo a sombra encolhe
	elipse(pe + Vector2(0.06, ch + u.r * 0.08) * esc, u.r * (0.9 if u.voa else 1.3) * longe * esc, u.r * (0.36 if u.voa else 0.56) * longe * esc, Color(0.02, 0.05, 0.05, 0.34 * a))
	# fera do elemento da maré (anda e bate mais): um anel pulsando da cor do elemento, por fora do pé
	var na_mare: bool = u.el == p.mare.atual and k >= 1
	# o anel é sempre do time (creme = seu, roxo = do rival) e tem a largura do corpo; a maré é só um brilho embaixo dele
	var rx := maxf(u.r * 1.36, larg_fera(u.chave, u.r, u.predio) * 0.44) * esc
	var ry := maxf(u.r * 0.6, rx / esc * 0.42) * esc
	var ca := pe + Vector2(0, ch) * esc
	var cor_anel: Color = cor_lado if u.lado == 0 else Color("#a45bff")
	if na_mare: elipse(ca, rx * 1.35, ry * 1.4, Color(D.COR[u.el], 0.45 + 0.2 * sin(tv * 4 + u.id)))
	var porte := 0 if rx < 0.62 * esc else (1 if rx < 1.05 * esc else 2)
	var ra := Rect2(ca - Vector2(rx, ry) * 1.12, Vector2(rx, ry) * 2.24)
	draw_texture_rect(anel_tx(porte, false), ra, false, Color(cor_anel, a))
	if u.cura and k >= 1:
		elipse(pe, u.raioCura * esc, u.raioCura * esc, Color(0.56, 0.86, 1, 0.16 + 0.1 * sin(tv * 3)), 1.5)
	if u.raiz > 0:
		for i in 5:
			var q: float = i * 1.257 + u.id
			draw_line(pe + Vector2(cos(q) * u.r * 1.3, u.r * 0.6 + sin(q) * u.r * 0.5) * esc, pe + Vector2(cos(q + 0.8) * u.r * 0.4, -u.r * 0.5) * esc, Color("#4f9a3f"), 0.1 * esc)
	var rc: Vector2 = recuo.get(u.id, Vector2.ZERO)
	if tv < congela.get(u.id, 0.0): rc.x += sin(tv * 95.0 + u.id) * 0.035      # no tranco a pose para, mas treme
	# os membros vêm do quadro; aqui só o que é do corpo inteiro, a partir dos pés: bote, pulo, respiração, virada, queda e pancada
	var pes := Vector2(0, u.r * 0.8 * esc)
	var m := Transform2D(0, pe + Vector2(ps.dx * ps.bote + u.dx * ps.salta + rc.x, ps.sobe + cai + ps.dy * ps.bote + u.dy * ps.salta + rc.y) * esc + pes)
	m = m * Transform2D(Vector2(sx * ps.tam * (1 - ps.respira) * ps.vira, 0), Vector2(0, sy * ps.tam * (1 + ps.respira)), Vector2.ZERO)
	m = m * Transform2D(ps.gira, Vector2.ZERO) * Transform2D(0, -pes)
	if u.flash > 0:
		var q: float = u.flash / 0.12
		m = m * Transform2D(Vector2(1 + 0.13 * q, 0), Vector2(0, 1 - 0.1 * q), Vector2.ZERO)
	var vis := 1.15 if u.predio else 1.38
	var s: float = escala_fera(u.chave, u.r, u.predio)
	m = m * Transform2D(0, Vector2(0, -u.r * (vis - 1) * 0.75 * esc)) * Transform2D(Vector2(s, 0), Vector2(0, s), Vector2.ZERO)
	if u.r >= 0.7 and not u.predio: a *= alfa_de(u, 1.7, 2.6)
	var qd: Array = ps.qs[ps.q]
	# a pose nova entra por cima da antiga e só então a antiga some, com as duas cabeças no mesmo lugar: só braços e pernas se misturam
	var e := (tv - ps.troca) / ps.dura if ps.dura > 0.0 else 1.0
	if e < 1.0:
		draw_set_transform_matrix(m * encaixa(ps, ps.q0))
		draw_texture_rect_region(ps.tx, ps.qs[ps.q0][1], ps.qs[ps.q0][0], Color(1, 1, 1, a * minf(1.0, 2.0 - 2.0 * e)))
	draw_set_transform_matrix(m * encaixa(ps, ps.q))
	draw_texture_rect_region(ps.tx, qd[1], qd[0], Color(1, 1, 1, a * minf(1.0, 2.0 * e)))
	if u.flash > 0:
		draw_texture_rect_region(ps.tx, qd[1], qd[0], Color(2, 2, 2, a * 0.6 * u.flash / 0.12))
	draw_set_transform(Vector2.ZERO)
	# a metade da frente do anel passa por cima dos pés: o corpo das feras largas tapava o anel todo
	var tf := anel_tx(porte, true)
	draw_texture_rect_region(tf, Rect2(ra.position.x, ca.y, ra.size.x, ra.size.y / 2), Rect2(0, tf.height / 2.0, tf.width, tf.height / 2.0), Color(cor_anel, a))
	if u.raiz > 0:   # presa: as raízes ficam na frente do corpo até soltar
		var cresce := minf(1.0, u.raiz * 5.0)
		for lr in [-1.0, 1.0]: efeito("raiz", ca + Vector2(lr * rx * 0.75, ry * 0.9), maxf(1.1, u.r * 2.1), cresce, a, 0.0, lr > 0)
		efeito("raiz", ca + Vector2(0, ry * 1.15), maxf(0.9, u.r * 1.6), cresce, a)
	if u.atord > 0:
		for i in 3:
			var q := tv * 7 + i * 2.094
			bola(pe + Vector2(cos(q) * u.r * 0.9, -u.r * 1.9 + sin(q) * u.r * 0.25 + ps.sobe) * esc, 0.09 * esc, D.COR.eletrico)

## Escolhe a pose da fera agora: andando (o ciclo segue as casas andadas, para o pé não escorregar), armando o bote, batendo,
## terminando ou parada, e para que lado ela olha. No tranco (congela) nada muda, e o golpe continua de onde parou.
func pose_fera(u: Dictionary) -> Pose:
	var ps: Pose = poses.get(u.id)
	if ps == null:
		ps = nova_pose(u.chave, u.lado, u.id)
		ps.lado = 1.0 if u.x < D.W / 2 else -1.0      # até ter para onde ir, olha para o meio do vale
		ps.fase = fposmod(u.id * 0.37, 1.0); ps.anda = u.anda      # o enxame não anda todo no mesmo passo
	var dt := minf(tv - ps.tv, 0.1)
	ps.tv = tv
	var ja: float = u.anda      # casas andadas, também entre um passo e outro da partida
	if p.t - u.tMov < D.PASSO * 1.5: ja -= (1.0 - quadro) * u.vel * D.PASSO
	var bateu: float = golpes.get(u.id, -9.0)
	if bateu != ps.golpe:
		ps.golpe = bateu; ps.fria = 0.0
	elif tv < congela.get(u.id, 0.0):
		ps.fria += dt; ps.anda = maxf(ps.anda, ja)
		return ps
	var peso := PESO if u.r >= 0.7 and not u.predio else 1.0
	var tg := (tv - bateu - ps.fria) / peso      # tempo desde o último golpe, sem contar o tranco
	var cd: float = u.cd
	var cad: float = u.cad
	var al = u.alvo
	var falta := 99.0                   # casas até o alvo entrar no alcance (a mesma conta da partida)
	if al != null and u.dano > 0.0 and (al.vivo or tg < T_ACABA):
		var d: float = maxf(0.01, Partida.dist(al.x, al.y, u.x, u.y))
		falta = d - al.r - u.r - u.alc
		ps.dx = (al.x - u.x) / d; ps.dy = (al.y - u.y) / d
	elif u.dano <= 0.0:                 # a Colmeia não bate: "golpeia" quando solta um Zangão
		cad = D.carta(u.chave).tGera; cd = u.tG if u.tG != null else cad
		tg = cad - cd if u.tG != null else 9.0
		falta = 0.0
	var andando: bool = u.nasce <= 0.0 and not u.predio and u.tMov >= 0.0 and p.t - u.tMov < 0.12
	var n := ps.n
	var solto := ps.laco > 0.0
	var ini := 0 if solto else 1        # onde começa o ciclo na folha
	var arma := minf(T_ARMA * peso, cad * 0.4)
	# arma o bote com o alvo no alcance, ou já no último passo antes dele; depois de armado, uma folga evita o vai e volta
	var vai: bool = p.fim == null and u.nasce <= 0.0 and u.atord <= 0.0 and tg >= T_ACABA and cd < arma and (falta <= (0.35 if ps.q == ini + n else 0.0) or (andando and falta < u.vel * 0.15 and cd < 0.15))
	var ritmo := ps.laco                # ciclos por segundo de agora
	if andando and ps.passo > 0.0:
		ritmo = u.vel / ps.passo
		if not ps.andava and ps.salto > 0.0: ps.fase = 0.0      # o pulo começa do chão
		ps.fase += maxf(0.0, ja - ps.anda) / ps.passo
	else: ps.fase += ps.laco * dt
	ps.anda = maxf(ps.anda, ja)
	ps.andava = andando
	var f := fposmod(ps.fase, 1.0)
	var ciclo := ini + int(f * n + 0.5) % n
	var q := 0
	var dura := 0.0                     # a mudança de pose escorrega uns quadros; o golpe entra seco
	if u.nasce > 0.0 and not u.voa and not u.predio and not solto:
		var k: float = 1.0 - u.nasce / D.T_NASCE      # cai armada e pousa agachada
		q = (ini + n if ps.salto == 0.0 else ini + n / 2) if k < 0.55 else (ini + n + 2 if k < 0.88 else 0)
		dura = 0.08 if k >= 0.88 else 0.0
	elif tg < T_BATE: q = ini + n + 1
	elif tg < T_ACABA: q = ini + n + 2; dura = 0.035
	elif vai: q = ini + n; dura = 0.05
	elif u.atord > 0.0 and not solto: q = ini + n + 2; dura = 0.05      # tonta: fica largada e balança (mais abaixo)
	elif andando or solto:
		q = ciclo
		dura = 0.07 if ps.q >= ini + n or ps.q < ini else (0.03 if n * ritmo < 10.0 else 0.0)      # ciclo lento: um quadro borra no outro, bem curto
		if solto and q == 0 and ps.pisca and int(ps.fase + 0.5) % 7 == u.id % 7: q = ps.qs.size() - 1
	else:
		dura = 0.07
		if ps.pisca and fmod(tv * 0.31 + u.id * 0.618, 1.0) > 0.96: q = ps.qs.size() - 1; dura = 0.0
	var festa := 0.0
	if p.fim != null and p.fim.vencedor >= 0 and not u.predio and u.nasce <= 0.0 and tg >= T_ACABA:      # acabou: quem venceu pula de alegria e quem perdeu fica largado
		if p.fim.vencedor == u.lado:
			festa = absf(sin(tv * 6.5 + u.id * 1.7))
			q = ini + n if festa > 0.35 else (0 if not solto else ciclo)
		elif not solto: q = ini + n + 2
		dura = 0.05
	# a cabeça: no ciclo corre lisa entre a deste quadro e a do vizinho; quando a pose muda, sai de onde estava e chega à nova macio.
	# No golpe e no pouso ela vai seca, para a pancada não perder a força
	var cab: Vector2 = ps.qs[q][2] - Vector2(0, ps.pe)
	if q == ciclo and n > 1:
		var i := ciclo - ini
		var g := wrapf(f * n - i, -n / 2.0, n / 2.0)
		cab = cab.lerp(ps.qs[ini + (i + (1 if g > 0.0 else n - 1)) % n][2] - Vector2(0, ps.pe), absf(g))
	if q != ps.q:
		var no_ciclo := q >= ini and q < ini + n and ps.q >= ini and ps.q < ini + n
		if not no_ciclo: ps.sobra = ps.cab - cab if q != ini + n + 1 and u.nasce <= 0.0 else Vector2.ZERO
		ps.q0 = ps.q; ps.q = q; ps.troca = tv; ps.dura = dura
	ps.sobra *= exp(-dt * 17.0 / peso)
	ps.cab = cab + ps.sobra
	ps.gira = 0.0
	if u.atord > 0.0: ps.gira = sin(tv * 7.0 + u.id) * 0.09
	elif u.raiz > 0.0 and tg >= T_ACABA: ps.gira = sin(tv * 17.0 + u.id) * 0.035      # presa: se debate
	# olha para o alvo quando está no alcance dele, ou para onde anda; no meio-termo fica como está, para não piscar de lado
	var olha: float = ps.dx if falta < 0.3 or tg < T_ACABA else u.dx
	var quer: float = signf(olha) if absf(olha) > 0.3 and u.dano > 0.0 else ps.lado
	if quer != ps.lado:
		if tg < T_BATE: ps.lado = quer; ps.virou = -9.0      # bateu: já sai virada para o alvo
		elif tv - ps.virou > 0.3: ps.lado = quer; ps.virou = tv
	var v := (tv - ps.virou) / 0.12
	ps.vira = ps.base * ps.lado if v >= 1.0 else ps.base * ps.lado * (1.0 if v >= 0.5 else -1.0) * (1.0 - 0.5 * sin(PI * v))
	# quem anda aos pulos fica no chão enquanto encolhe e corre no ar; quem voa ou flutua sobe quando a asa desce
	var ar := clampf((f - 0.12) / 0.76, 0.0, 1.0) if andando and not vai and tg >= T_ACABA else 0.0
	ps.pulo = move_toward(ps.pulo, sin(PI * ar) * ps.salto, dt * 6.0)
	ps.salta = move_toward(ps.salta, (ar - f) * ps.passo if ps.salto > 0.0 and andando and not vai else 0.0, dt * 4.0)
	ps.sobe = ps.boia * cos(TAU * (f - 0.06)) - ps.pulo - festa * (0.2 if u.r >= 0.7 else 0.4)
	if u.voa: ps.sobe += sin(tv * 1.9 + u.id) * 0.06 - 0.7
	# o corpo vai junto no bote (quem atira leva um coice) e volta macio
	if tg < T_ACABA:
		ps.bote = (0.0 if u.predio else (-0.09 if u.proj else (0.24 if u.r >= 0.7 else 0.34))) * (1.0 - smoothstep(0.05, T_ACABA, tg))
		ps.tam = 1.0 + 0.09 * (1.0 - smoothstep(0.0, 0.16, tg))
	else:
		var z := 1.0 - cd / arma if vai else 0.0
		ps.bote = move_toward(ps.bote, 0.0 if u.predio else -(0.05 if u.proj else 0.11) * z * (2.0 - z), dt * 2.0)
		ps.tam = 1.0
	ps.folego = move_toward(ps.folego, 1.0 if q == 0 or u.predio else 0.0, dt * 5.0)
	ps.peito += dt * (6.0 if falta < 0.3 and not u.predio else 2.6)      # na briga, respira ofegante
	ps.respira = sin(ps.peito + u.id * 1.3) * (0.02 if solto else 0.035) * ps.folego
	return ps

func nova_pose(chave: String, lado: int, id: int) -> Pose:
	var nome := chave + ("_costas" if lado == 0 else "")
	var f := Quadros.ficha(chave)
	var ps := Pose.new()
	ps.n = f.n; ps.passo = f.passo; ps.laco = f.laco; ps.salto = f.salto; ps.boia = f.boia; ps.mole = f.mole; ps.solta = f.solta; ps.pisca = f.pisca and lado == 1
	ps.qs = Quadros.quadros(nome); ps.tx = _t(Quadros.folha(nome)); ps.pe = Medidas.USADA[chave].end.y - 160.0
	ps.cab = ps.qs[0][2] - Vector2(0, ps.pe)
	ps.base = 1.0 if lado == 0 else -1.0; ps.lado = ps.base; ps.tv = tv
	poses[id] = ps
	return ps

## Quadro da animação de uma fera para outras telas (lobby, vitória). anim: "parado", "anda", "golpe" (arma, bate e termina) ou
## "pisca"; fase de 0 a 1 percorre a animação. Desenhe com draw_texture_rect_region(tx, em, de) na mesma transformação em que
## draw_texture(imagem de 256, Vector2(-128, -160)) mostraria a fera parada: o tamanho e o pé são os mesmos.
func quadro_fera(chave: String, costas: bool, anim: String, fase: float) -> Dictionary:
	var nome := chave + ("_costas" if costas else "")
	var f := Quadros.ficha(chave)
	var qs := Quadros.quadros(nome)
	var ini := 0 if f.laco > 0.0 else 1
	var i := 0
	match anim:
		"anda": i = ini + int(fposmod(fase, 1.0) * f.n)
		"golpe": i = ini + int(f.n) + clampi(int(fase * 3.0), 0, 2)
		"pisca": i = qs.size() - 1 if f.pisca and not costas else 0
	return {"tx": _t(Quadros.folha(nome)), "de": qs[i][0], "em": qs[i][1]}

## Encaixa um quadro na cabeça de agora: gira e estica em volta do pé, ou só muda de lugar se a fera flutua ou rola. É isto que deixa o
## corpo liso entre um quadro e outro e alinha o quadro que some com o que entra.
func encaixa(ps: Pose, q: int) -> Transform2D:
	var de: Vector2 = ps.qs[q][2] - Vector2(0, ps.pe)
	if ps.solta: return Transform2D(0.0, ps.cab - de)
	var k := clampf(ps.cab.length() / de.length(), 0.6, 1.6)
	var pe := Vector2(0, ps.pe)
	var m := Transform2D(clampf(de.angle_to(ps.cab), -0.7, 0.7), pe) * Transform2D(Vector2(1.0 / sqrt(k) if ps.mole else 1.0, 0), Vector2(0, k), Vector2.ZERO)
	return m * Transform2D(0.0, -pe)

## Anel do pé das feras: uma malha por tamanho, feita uma vez e só pintada depois (tipo 0 inteiro, 1 tracejado, 2 a metade da frente).
var _aros := {}
func aro(c: Vector2, rx: float, ry: float, cor: Color, w: float, tipo: int) -> void:
	var k := Vector4(roundf(rx * 4), roundf(ry * 4), roundf(w * 8), tipo)
	if not _aros.has(k):
		if _aros.size() > 150: _aros.clear()      # a janela mudou de tamanho muitas vezes
		var v := PackedVector2Array()
		var cs := PackedColorArray()
		var ix := PackedInt32Array()
		var fora := w / 2 + 1.25                  # a mesma borda suave do draw_polyline
		for i in (17 if tipo == 2 else 33):
			var t := TAU * i / 32.0
			var n := Vector2(cos(t) * ry, sin(t) * rx).normalized()
			for o: float in [-fora, -w / 2, w / 2, fora]:
				v.append(Vector2(cos(t) * rx, sin(t) * ry) + n * o)
				cs.append(Color(1, 1, 1, 1.0 if absf(o) < fora else 0.0))
			if i > 0 and (tipo != 1 or i % 2 == 1):
				for o in 3:
					var z := i * 4 - 4 + o
					ix.append_array([z, z + 1, z + 4, z + 1, z + 5, z + 4])
		_aros[k] = malha(v, ix, cs)
	draw_mesh(_aros[k], null, Transform2D(0.0, c), cor)

func malha(v: PackedVector2Array, ix: PackedInt32Array, cs := PackedColorArray()) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_INDEX] = ix
	if not cs.is_empty(): a[Mesh.ARRAY_COLOR] = cs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## A fera cai a partir da pose em que estava: é jogada para longe de quem bateu, girando, e some no alto do tombo.
## As grandes só tombam para o lado e as construções desabam no lugar.
func desenha_morte(q: Dictionary) -> void:
	var k: float = 1.0 - q.t / q.max
	# a sombra some junto com a fera
	elipse(w2s(q.x, q.y) + Vector2(0.06, q.r * 0.7) * esc, q.r * (0.9 if q.voa else 1.3) * esc, q.r * (0.36 if q.voa else 0.56) * esc, Color(0.02, 0.05, 0.05, 0.34 * (1 - k)))
	var ps: Pose = poses.get(q.id)
	if ps == null:      # caiu sem nunca ter sido desenhada
		ps = nova_pose(q.chave, q.get("lado", 1), q.id); ps.sobe = -0.7 if q.voa else 0.0
	if not q.has("vai"):      # de onde veio a pancada
		var rc: Vector2 = recuo.get(q.id, Vector2.ZERO)
		q.vai = rc.normalized() if rc.length() > 0.02 else Vector2(0, 1.0 if q.get("lado", 1) == 0 else -1.0)
	var foi := 1.0 - (1.0 - k) * (1.0 - k)
	var gira: float = (signf(q.vai.x) if absf(q.vai.x) > 0.15 else (1.0 if int(q.id) % 2 == 0 else -1.0)) * k
	var x: float = q.vai.x
	var y: float = q.vai.y
	var sobe: float = ps.sobe
	var sx := 1.0
	var sy := 1.0
	if q.predio:
		x = sin(tv * 70.0) * 0.05 * (1.0 - k); y = 0.0; gira *= 0.12
		sx = 1.0 + 0.22 * k; sy = 1.0 - 0.72 * k * k
	elif q.r >= 0.7:
		x *= 0.35 * foi; y *= 0.35 * foi; gira *= 0.55 * k; sx = 1.0 + 0.1 * k; sy = 1.0 - 0.35 * k * k
	else:
		x *= 0.85 * foi; y *= 0.6 * foi; gira *= 1.9
		sobe = lerpf(sobe, 0.0, k * k) - 0.8 * sin(PI * minf(1.0, k * 1.15))
		sx = 1.0 - 0.45 * k * k; sy = sx
	# mesma altura da fera viva: desenha_unid ergue a imagem r·(vis − 1)·0,75; sem isso ela caía uns pixels no 1º quadro
	var vis := 1.15 if q.predio else 1.38
	var s: float = escala_fera(q.chave, q.r, q.predio)
	var uso: Rect2 = Medidas.USADA[q.chave]
	# as pequenas giram em volta do meio do corpo; as grandes e as construções, em volta do pé
	var eixo := Vector2(0, uso.end.y - 160 if q.predio or q.r >= 0.7 else uso.get_center().y - 160) * s
	var onde := w2s(q.x + x, q.y + y + sobe) + Vector2(0, -q.r * (vis - 1) * 0.75 * esc) + eixo
	draw_set_transform_matrix(Transform2D(gira, onde) * Transform2D(Vector2(sx * s * ps.vira, 0), Vector2(0, sy * s), -Vector2(eixo.x * sx, eixo.y * sy)) * encaixa(ps, ps.q))
	var luz := 1.0 + 1.1 * maxf(0.0, 1.0 - k * 4.0)
	var qd: Array = ps.qs[ps.q]
	draw_texture_rect_region(ps.tx, qd[1], qd[0], Color(luz, luz, luz, 1.0 - smoothstep(0.5, 1.0, k)))
	draw_set_transform(Vector2.ZERO)
	# fiapo na cor do lado saindo da cabeça e subindo 1,2 casa em meio segundo: mostra de quem era a fera que caiu
	var e := clampf((q.max - q.t) / 0.5, 0, 1)
	if e < 1:
		var cor: Color = D.COR.luar if q.get("lado", 1) == 0 else D.COR.ocaso
		var c := w2s(q.x, q.y - (0.7 if q.voa else 0.0) - q.r * 2.4 - 1.2 * e)
		bola(c, (0.26 + 0.12 * e) * esc, Color(cor, 0.3 * (1 - e)))
		draw_set_transform(c, sin(tv * 9 + q.id) * 0.25, Vector2.ONE * (1.0 - 0.35 * e))
		_gota(0.19 * esc, Color(cor, 0.95 * (1 - e)))
		draw_set_transform(Vector2.ZERO)

## Totem ou Coração que acabou de cair: a peça rachada afunda, tomba para um lado e some sobre o entulho.
func desenha_desaba(q: Dictionary) -> void:
	var e: float = 1.0 - q.t / q.max
	var k := esc / ARTE_ESTR * (1.32 if q.totem else 1.4)
	var lado := 1.0 if int(q.id) % 2 == 0 else -1.0
	draw_set_transform(w2s(q.x, q.y + 0.3 * e), 0.2 * e * lado, Vector2(k * (1 + 0.15 * e), k * (1 - 0.8 * e * e)))
	draw_texture(_t("estruturas/" + tema_estr() + q.nome), Vector2(-128, -176), Color(1, 1, 1, 1 - pow(e, 1.5)))
	draw_set_transform(Vector2.ZERO)

## Peça de efeito (arte/efeitos) com o pé em 'pe': alt em casas; 'sobe' de 0 a 1 faz ela brotar do chão.
func efeito(nome: String, pe: Vector2, alt: float, sobe: float, a: float, gira := 0.0, espelha := false) -> void:
	if sobe <= 0.02 or a <= 0.0: return
	var tx := _t("efeitos/" + nome)
	var z := tx.get_size()
	var h := alt * esc
	var w := h * z.x / z.y
	draw_set_transform(pe, gira, Vector2(-1.0 if espelha else 1.0, 1.0))
	draw_texture_rect_region(tx, Rect2(-w / 2, -h * minf(sobe, 1.0), w, h * minf(sobe, 1.0)), Rect2(0, 0, z.x, z.y * minf(sobe, 1.0)), Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)

func desenha_fx() -> void:
	for q in fx:
		var k: float = 1.0 - q.t / q.max
		match q.tipo:
			"anel":
				var r: float = lerpf(q.r0, q.r1, 1 - pow(1 - k, 3))
				elipse(w2s(q.x, q.y), r * esc, r * esc * 0.62, Color(q.cor, (1 - k) * 0.9), maxf(1.5, 0.08 * esc * (1 - k) + 1))
			"invoca":
				var r := 0.4 + k * 1.2
				elipse(w2s(q.x, q.y), r * esc, r * esc * 0.55, Color(q.cor, (1 - k) * 0.7), 3.0)
				draw_line(w2s(q.x, q.y), w2s(q.x, q.y - 2.5 * (1 - k)), Color(q.cor, (1 - k) * 0.5), 0.5 * esc * (1 - k))
			"corte":
				var dir := Vector2(q.ux, q.uy).normalized()
				var ang := dir.angle()
				var rr := (0.9 if q.gr else 0.6) * esc
				draw_arc(w2s(q.x, q.y), rr, ang - 1.2 + k * 0.8, ang + 0.4 + k * 0.8, 12, Color(q.cor, 1 - k), 0.14 * esc * (1 - k) + 1)
				draw_arc(w2s(q.x, q.y), rr * 0.8, ang - 1.0 + k * 0.8, ang + 0.2 + k * 0.8, 12, Color(1, 1, 1, (1 - k) * 0.8), 0.05 * esc + 1)
			"elo":
				var pts := PackedVector2Array()
				var a := w2s(q.x, q.y)
				var b := w2s(q.x2, q.y2)
				var rng := RandomNumberGenerator.new()
				rng.seed = q.sem
				for i in 7:
					var f := i / 6.0
					var desvio := Vector2.ZERO if i == 0 or i == 6 else Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * esc
					pts.append(a.lerp(b, f) + desvio)
				draw_polyline(pts, Color(D.COR.eletrico, 1 - k), 0.12 * esc, true)
				draw_polyline(pts, Color(1, 1, 1, 1 - k), 0.04 * esc, true)
			"onda":
				var r := k * 6.0
				elipse(w2s(q.x, q.y), r * esc, r * esc * 0.6, Color(1, 1, 1, (1 - k) * 0.5), 3.0)
			"clarao":
				# o Coração se partiu: o vale todo pisca de branco
				var tv2 := get_viewport_rect().size
				draw_rect(Rect2(0, TOPO, tv2.x, tv2.y - TOPO - MAO), Color(1, 1, 1, 0.55 * (1 - k)))
			"feitico":
				var c := w2s(q.x, q.y)
				var r: float = q.raio * esc
				match q.chave:
					"geiser":
						elipse(c, r, r, Color(0.05, 0.25, 0.42, 0.35 * (1 - k)))                    # poça
						var ab := minf(1.0, k * 3.0)
						elipse(c, r * ab, r * ab, Color(0.85, 0.97, 1, (1 - k) * 0.85), 4.0)
						var sobe := sin(minf(k / 0.22, 1.0) * PI / 2) * (1.0 - smoothstep(0.6, 1.0, k))
						for j in [[-0.55, -0.12, 0.62, 0.05], [0.55, -0.05, 0.66, 0.1], [0.0, 0.18, 1.0, 0.0]]:
							efeito("jato", c + Vector2(j[0] * r, j[1] * r + 0.1 * esc), q.raio * 1.5 * j[2], sobe - j[3], 1.0)
					"trovoada":
						if k < 0.12: draw_rect(Rect2(Vector2(0, TOPO), get_viewport_rect().size), Color(1, 1, 0.9, 0.25 * (1 - k / 0.12)))
						elipse(c, r, r, Color(0.12, 0.09, 0.02, 0.35 * (1 - k)))                    # chão queimado
						elipse(c, r * (0.55 + k * 0.45), r * (0.55 + k * 0.45), Color(q.cor, 1 - k), 4.0)
						if k < 0.55:
							var acende := 1.0 if k < 0.16 or (k > 0.24 and k < 0.42) else 0.5                # o raio pisca duas vezes
							efeito("raio", c + Vector2(0, 0.2 * esc), 7.0, 1.0, acende * (1.0 - smoothstep(0.38, 0.55, k)), 0.0, int(q.x * 10) % 2 == 0)
					"enraizar":
						elipse(c, r, r, Color(0.2, 0.13, 0.06, 0.35 * (1 - k)))
						var ang := range(8).map(func(i): return i * TAU / 8 + 0.3)
						ang.sort_custom(func(a1, a2): return sin(a1) < sin(a2))                          # as de trás primeiro
						for i in 8:
							var a: float = ang[i]
							var sobe := clampf(k * 7.0 - i * 0.14, 0, 1) * (1.0 - smoothstep(0.78, 1.0, k))
							efeito("raiz", c + Vector2(cos(a) * r * 0.8, sin(a) * r * 0.75 + 0.15 * esc), 1.75, sobe, 1.0, 0.0, cos(a) > 0)
					"maremoto":
						elipse(c, r, r, Color(0.05, 0.25, 0.45, 0.32 * (1 - k)))
						var vai_o := lerpf(0.5, -0.45, smoothstep(0.0, 0.8, k)) * (1.0 if q.get("lado", 0) == 0 else -1.0)     # corre na direção em que empurra
						efeito("onda", c + Vector2(0, vai_o * r), q.raio * 1.0, pow(sin(clampf(k / 0.92, 0, 1) * PI), 0.5), 1.0)
					"seiva":
						elipse(c, r, r, Color(0.03, 0.3, 0.16, 0.36 * (1 - k)))                    # seiva no chão
						var ab := minf(1.0, k * 3.0)
						elipse(c, r * ab, r * ab, Color(0.86, 1, 0.88, (1 - k) * 0.9), 4.0)
						for i in 7:      # cruzes de cura subindo do círculo
							var a: float = i * 2.4 + q.x
							var cc := c + Vector2(cos(a) * r * 0.75, sin(a) * r * 0.7 - (0.3 + 1.6 * k) * esc)
							var m := 0.2 * esc * sin(clampf(k * 1.3, 0, 1) * PI)
							for cr in [[Color(0.03, 0.2, 0.1, 0.8), m * 0.95], [Color("#c8ffd2"), m * 0.6]]:
								draw_line(cc - Vector2(m, 0), cc + Vector2(m, 0), cr[0], cr[1]); draw_line(cc - Vector2(0, m), cc + Vector2(0, m), cr[0], cr[1])
					_:
						elipse(c, r, r, Color(q.cor, (1 - k) * 0.3))

func desenha_placar(vs: Vector2) -> void:
	# fundo com degradê e fio de luz embaixo
	draw_rect(Rect2(0, 0, vs.x, TOPO), Color(0.04, 0.06, 0.07, 0.94))
	draw_rect(Rect2(0, TOPO - 18, vs.x, 18), Color(0, 0, 0, 0.25))
	draw_line(Vector2(0, TOPO), Vector2(vs.x, TOPO), Color(1, 1, 1, 0.1), 2)
	var pt: Array = p.pontos()
	var nome: String = p.rival.nome if p.rival != null else "Rival"
	# plaquinhas de cada lado: nome em cima, pontos num círculo
	var pw := minf(vs.x * 0.27, 170.0)
	for lado in 2:
		var cor: Color = D.COR.luar if lado == 0 else D.COR.ocaso
		var x0: float = 8.0 if lado == 0 else vs.x - 8 - pw - 50
		if lado == 1: x0 = vs.x - 58 - pw
		var r := Rect2(x0, 10, pw, 44)
		caixa(r, Color(cor.darkened(0.78), 0.95), Color(cor, 0.45), 2, 22, false)
		var bola := Vector2(r.position.x + 22, r.get_center().y) if lado == 0 else Vector2(r.end.x - 22, r.get_center().y)
		bola(bola, 17, cor.darkened(0.35))
		draw_arc(bola, 17, 0, TAU, 24, cor, 2.0, true)
		escreve(str(pt[lado]), bola + Vector2(0, -1), 24, Color.WHITE, true, true)
		var txt: String = "Você" if lado == 0 else nome
		var tx := r.position.x + 44 + (pw - 52) / 2 if lado == 0 else r.position.x + 8 + (pw - 52) / 2
		escreve(txt, Vector2(tx, r.get_center().y), 16, cor.lightened(0.2), false)
	# relógio numa cápsula; a borda mostra a fase: azul na maré alta, laranja no último fôlego, vermelha nos 10 s finais
	var s := maxi(0, ceili(p.resta))
	var rel := "%d:%02d" % [s / 60, s % 60]
	var alerta: bool = p.resta <= 10 and p.fase != "partida"
	var cor_t := Color("#ff8a80") if alerta else Color.WHITE
	var borda_t: Color = {"partida": Color(cor_t, 0.35), "alta": Color("#8fdcff", 0.85), "folego": Color("#ffb74d", 0.85)}[p.fase]
	if alerta: borda_t = Color(cor_t, 0.5 + 0.4 * sin(tv * 10))
	var cap := Rect2(vs.x / 2 - 52, 4, 104, 36)
	caixa(cap, Color(0.02, 0.03, 0.04, 0.95), borda_t, 2 if p.fase == "partida" else 3, 18, false)
	escreve(rel, cap.get_center() + Vector2(0, -1), 28, cor_t, true, true)
	# selo da maré embaixo do relógio: o elemento da vez, o próximo e uma barrinha com o tempo até a troca
	var ma: String = p.mare.atual
	var mp: String = p.mare.prox
	var cm: Color = D.COR[ma]
	var selo := Rect2(vs.x / 2 - 85, 41, 170, 22)
	caixa(selo, Color(cm.darkened(0.8), 0.95), Color(cm, 0.6 if p.mare.t >= 3 else 0.5 + 0.45 * sin(tv * 10)), 1, 10, false)
	var n1: String = D.EL[ma]
	var w1 := fonte.get_string_size(n1, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(19 * 1.12)).x
	var sx := selo.get_center().x - (18 + 5 + w1 + 18 + 17) / 2   # glifo, nome, seta, glifo da próxima
	var sy := selo.position.y + 10
	glifo(ma, Vector2(sx + 9, sy + 0.5), 18, cm)
	escreve(n1, Vector2(sx + 23 + w1 / 2, sy), 19, cm.lightened(0.3), false)
	var sa := Vector2(sx + 23 + w1 + 9, sy)
	draw_polyline(PackedVector2Array([sa + Vector2(-2, -4), sa + Vector2(2, 0), sa + Vector2(-2, 4)]), Color(1, 1, 1, 0.5), 1.5, true)
	glifo(mp, Vector2(sx + 23 + w1 + 18 + 8.5, sy + 0.5), 17, D.COR[mp])
	draw_rect(Rect2(selo.position.x + 6, selo.end.y - 3, (selo.size.x - 12) * clampf(p.mare.t / D.T_MARE, 0, 1), 2), cm)
	botao(Rect2(vs.x - 50, 12, 40, 40), "II", alterna_pausa, Color("#203432"))
	botoes.append({"r": Rect2(vs.x - 76, 0, 76, TOPO), "f": alterna_pausa})   # área de toque maior que o desenho
	var abre_reacoes := func():
		if pausa or (p != null and p.fim != null): return      # na pausa e no final da partida a fileira não abre
		menu_reacao = not menu_reacao
		som.toca("clique")
	botao(Rect2(vs.x - 50, TOPO + 8, 40, 40), "!", abre_reacoes, Color("#3a3520") if not menu_reacao else Color("#6a5a20"))
	botoes.append({"r": Rect2(vs.x - 76, TOPO, 76, 76), "f": abre_reacoes})

func desenha_mao(vs: Vector2) -> void:
	var y0 := vs.y - MAO
	draw_rect(Rect2(0, y0, vs.x, MAO), Color(0.05, 0.08, 0.08, 0.95))
	draw_line(Vector2(0, y0), Vector2(vs.x, y0), Color(0.89, 0.94, 0.9, 0.15), 2)
	var pad := 10.0
	var prox_w := minf(78.0, vs.x * 0.14)
	var larg := (vs.x - pad * 2 - prox_w - pad * 4) / 4
	var alt := minf(larg * 1.32, MAO - 74)
	var ess: float = p.ess[0]
	# próxima carta
	var pr := Rect2(pad, y0 + 22, prox_w, minf(prox_w * 1.42, MAO - 30))
	escreve("Próxima", Vector2(pr.get_center().x, y0 + 12), 15, Color(0.89, 0.94, 0.9, 0.6), false)
	carta_pronta("prox", p.maos[0].prox, pr, true, false, false)
	caixa(pr, Color(0.02, 0.03, 0.05, 0.28), Color(0, 0, 0, 0), 0, 8, false)
	var sem_tecla := toque or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")   # no celular os números 1-4 não servem
	# as quatro da mão
	for i in 4:
		var chave: String = p.maos[0].mao[i]
		var c := D.carta(chave)
		var x := pad * 2 + prox_w + i * (larg + pad * 0.66)
		var r := Rect2(x, y0 + 14 - (18 if sel == i else 0), larg, alt)
		if sel != i and not toque and r.has_point(mouse): r.position.y -= 5   # sobe um pouco sob o mouse
		var pode: bool = ess >= c.custo
		if pode and not pronta[i] and contagem <= 0: brilho[i] = 0.35
		pronta[i] = pode
		if brilho[i] > 0:
			var q: float = brilho[i] / 0.35
			r = r.grow(4 * q)
			caixa(r.grow(4), Color(D.COR[c.el], 0.0), Color(D.COR[c.el], 0.8 * q), 4, 14, false)
		carta_pronta("mao%d" % i, chave, r, pode, sel == i, true, 0, Vector2(larg, alt))
		mao_r[i] = r
		if brilho[i] > 0:   # faixa de luz que cruza a carta quando ela fica pronta
			var q2: float = 1.0 - brilho[i] / 0.35
			var sx := r.position.x - r.size.x * 0.3 + q2 * r.size.x * 1.9
			var inc := r.size.y * 0.45
			var faixa := PackedVector2Array([Vector2(sx, r.position.y), Vector2(sx + 16, r.position.y), Vector2(sx + 16 - inc, r.end.y), Vector2(sx - inc, r.end.y)])
			var dentro := r.grow(-3)
			var caixa_r := PackedVector2Array([dentro.position, Vector2(dentro.end.x, dentro.position.y), dentro.end, Vector2(dentro.position.x, dentro.end.y)])
			for pedaco in Geometry2D.intersect_polygons(faixa, caixa_r):
				if pedaco.size() >= 3 and not Geometry2D.triangulate_polygon(pedaco).is_empty(): draw_colored_polygon(pedaco, Color(1, 1, 0.9, 0.4 * sin(q2 * PI)))
		if not pode:   # a carta vai se enchendo de essência por dentro, de baixo para cima, até dar para pagar
			# um véu escuro cobre a carta e desce conforme a essência chega: a arte aparece de baixo para cima, sem película roxa por cima
			var lvl := r.end.y - 3 - (r.size.y - 6) * clampf(ess / c.custo, 0, 1)
			var cima := PackedVector2Array([Vector2(r.position.x - 1, r.position.y - 1), Vector2(r.end.x + 1, r.position.y - 1), Vector2(r.end.x + 1, lvl), Vector2(r.position.x - 1, lvl)])
			for pedaco in Geometry2D.intersect_polygons(oct(r, r.size.x * 0.07), cima):
				if pedaco.size() >= 3 and not Geometry2D.triangulate_polygon(pedaco).is_empty(): draw_colored_polygon(pedaco, Color(0.03, 0.04, 0.09, 0.5))
		var da_mare: bool = c.el == p.mare.atual
		if da_mare:   # selo da maré: o elemento da vez anda mais rápido e bate mais forte
			var cm: Color = D.COR[c.el]
			var bc := Vector2(r.end.x - 15, r.position.y + 15)
			var ba := 0.75 + 0.25 * sin(tv * 4)
			bola(bc, 11, Color(cm.darkened(0.55), ba))
			draw_arc(bc, 11, 0, TAU, 24, Color(cm, ba), 2.0, true)
			glifo(c.el, bc, 14, Color(cm.lightened(0.35), ba))
		elif not sem_tecla:
			escreve(str(i + 1), Vector2(r.end.x - 10, r.position.y + 12), 11, Color(1, 1, 1, 0.55), false)
		if sel >= 0 and sel != i:   # com uma carta escolhida, as outras escurecem
			draw_colored_polygon(oct(r, r.size.x * 0.07), Color(0, 0, 0, 0.3))
		elif sel == i:   # e a escolhida ganha um brilho dourado em volta
			for g in 3:
				var o := oct(r.grow(2 + g * 2.5), r.size.x * 0.07 + g)
				o.append(o[0])
				draw_polyline(o, Color("#ffe9a8", (0.75 - g * 0.22) * (0.8 + 0.2 * sin(tv * 6))), 2.5, true)
		var idx := i
		if tela == "partida" and not pausa:   # no fim e na pausa as cartas não roubam o toque dos botões
			botoes.append({"r": r, "f": pega_carta.bind(idx)})
	# essência
	var by := vs.y - 40
	var bx := pad * 2 + prox_w
	var bw := vs.x - bx - pad - 44
	var cheia := ess >= D.ESS_MAX
	var dobro: bool = p.fase != "partida"     # maré alta e último fôlego: a essência enche em dobro
	# dez gomos arredondados num trilho: cada ponto de essência é uma peça que se conta de relance
	caixa_lisa(Rect2(bx - 5, by - 7, bw + 10, 36), Color(0.02, 0.02, 0.05, 0.95), 13)
	var gw := bw / 10.0
	for i in 10:
		var gomo := Rect2(bx + i * gw + 2, by - 2, gw - 4, 26)
		caixa_lisa(gomo, Color("#2a2416"), 7)
		var q := clampf(ess - i, 0.0, 1.0)
		if q > 0.06:
			var cg := Color("#ffd873") if q >= 1.0 else Color("#9a7a35")
			caixa_lisa(Rect2(gomo.position, Vector2(gomo.size.x * q, gomo.size.y)), cg.darkened(0.25), 7)
			caixa_lisa(Rect2(gomo.position, Vector2(gomo.size.x * q, gomo.size.y * 0.62)), cg, 7)
			if q >= 1.0: caixa_lisa(Rect2(gomo.position + Vector2(5, 3), Vector2(gomo.size.x - 10, 5)), Color(1, 1, 1, 0.45), 2)
	if dobro:   # um brilho corre pelos gomos cheios
		var cheios := floori(ess)
		if cheios > 0:
			var gi := int(tv * 9) % cheios
			caixa_lisa(Rect2(bx + gi * gw + 2, by - 2, gw - 4, 26), Color(1, 1, 1, 0.3), 7)
	# quanto a carta escolhida (ou, no PC, a que está sob o mouse) vai gastar, ou quanto ainda falta
	var ver := sel
	if ver < 0 and not toque:
		for i in 4:
			if mao_r[i].has_point(mouse): ver = i
	if ver >= 0:
		var cst: float = D.carta(p.maos[0].mao[ver]).custo
		var de := ess - cst if ess >= cst else ess      # o trecho que a carta gasta, ou o que ainda falta para ela
		var ate := ess if ess >= cst else cst
		for i in 10:      # gomo a gomo, para a luz acompanhar as peças arredondadas em vez de riscar os vãos
			var i0 := clampf(de - i, 0.0, 1.0)
			var i1 := clampf(ate - i, 0.0, 1.0)
			if i1 - i0 < 0.08: continue
			var peda := Rect2(bx + i * gw + 2 + (gw - 4) * i0, by - 2, (gw - 4) * (i1 - i0), 26)
			if ess >= cst: caixa_lisa(peda, Color(1, 1, 1, 0.34 + 0.14 * sin(tv * 8)), 7)
			else: contorno(peda, Color("#ff8a80", 0.95), 2, 7)
	if cheia:   # cheia, a essência para de encher: a barra pulsa para lembrar de gastar
		var qc := 0.5 + 0.5 * sin(tv * 6)
		contorno(Rect2(bx - 5, by - 7, bw + 10, 36).grow(1 + 2 * qc), Color("#fff1c4", 0.35 + 0.5 * qc), 3, 14)
	# gema com o número colada na ponta da barra (o rótulo "Essência" sai: a gema já diz o que é)
	var gc := Vector2(vs.x - pad - 21, by + 11)
	draw_colored_polygon(hexa(gc + Vector2(0, 2), 25), Color(0, 0, 0, 0.5))
	draw_colored_polygon(hexa(gc, 24), Color("#8a5f1c")); draw_colored_polygon(hexa(gc, 19), Color("#e0a83a"))
	var hg := hexa(gc, 24); hg.append(hg[0])
	draw_polyline(hg, Color("#fff1c4"), 2.0, true)
	escreve(str(floori(ess)), gc + Vector2(0, 1), 26, Color.WHITE)
	if dobro:   # selo "x2" na ponta da barra, embaixo da Próxima
		var xr := Rect2(pad + (prox_w - 44) / 2, by - 1, 44, 24)
		caixa(xr, Color("#0d2630"), Color("#8fdcff"), 2, 12, false)
		escreve("x2", xr.get_center() + Vector2(0, -1), 16, Color("#8fdcff"), false)
	# carta levada pelo ponteiro enquanto ainda está fora do vale
	if arrasta and sel >= 0 and tela == "partida" and not dentro_do_vale(mira()):
		var lw := minf(larg, 120.0) * 0.8
		var lh := lw * 1.42
		draw_set_transform(mouse, -0.08 + sin(tv * 4.0) * 0.025, Vector2.ONE)
		elipse(Vector2(6, lh * 0.5 + 8), lw * 0.5, 8, Color(0, 0, 0, 0.3))
		carta_mao(p.maos[0].mao[sel], Rect2(-lw / 2, -lh / 2, lw, lh), true, true, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if toque and arrasta and sel >= 0 and dentro_do_vale(mira()):
		draw_dashed_line(mouse, mira(), Color(1, 1, 1, 0.5), 2.0, 6.0)
	if not feed.is_empty():      # a última carta do rival em miniatura, embaixo da placa dele
		var ent := 1.0 - pow(1.0 - clampf((4.0 - feed.t) / 0.2, 0.0, 1.0), 3)
		var rf := Rect2(vs.x - 122, TOPO + 8 - 90.0 * (1.0 - ent) * 0.4 - 20.0 * (1.0 - clampf(feed.t / 0.3, 0.0, 1.0)), 60, 82)
		caixa(rf.grow(3), Color(D.COR.ocaso, 0.9 * minf(ent, clampf(feed.t / 0.3, 0.0, 1.0))), Color(0.05, 0.03, 0.1, 0.9), 2, 8, false)
		carta_mao(feed.chave, rf, true, false, false)
	# primeira partida: enquanto a dica pede para escolher, uma seta pula em cima da primeira carta que dá para pagar
	if sel < 0 and tela == "partida" and aviso.get("dica", "") == "inicio" and contagem <= 0 and vai <= 0:
		for i in 4:
			if ess >= D.carta(p.maos[0].mao[i]).custo and not D.carta(p.maos[0].mao[i]).feitico:
				var pt := Vector2(mao_r[i].get_center().x, mao_r[i].position.y - 6 + 6 * sin(tv * 6))
				var seta := PackedVector2Array([pt, pt + Vector2(-15, -17), pt + Vector2(-6, -17), pt + Vector2(-6, -32), pt + Vector2(6, -32), pt + Vector2(6, -17), pt + Vector2(15, -17)])
				draw_colored_polygon(seta, Color("#ffd54f"))
				seta.append(seta[0])
				draw_polyline(seta, Color(0.05, 0.07, 0.07, 0.9), 2.0, true)
				break

var palco_r := Rect2()           # onde o palco do lobby foi desenhado (arrastar nele troca de rival)
var nega_t := -9.0               # quando tentou jogar contra um rival trancado (o botão treme)
var troca_dir := 0               # de que lado o rival novo entra no palco (-1 esquerda, 1 direita)
var troca_rival_t := -9.0        # quando o rival do palco trocou
var rival_antes := 0             # o rival que estava no palco antes da troca (o fundo dele some aos poucos)
## Fundo do lobby cobrindo a tela sem esticar: corta os lados (tela alta) ou em cima e embaixo (tela larga).
func palco_fundo(tema: String, vs: Vector2, a: float) -> void:
	var tx := _t("palcos/" + tema)
	var tz := tx.get_size()
	var w := minf(tz.x, tz.y * vs.x / vs.y)
	var h := minf(tz.y, tz.x * vs.y / vs.x)
	draw_texture_rect_region(tx, Rect2(Vector2.ZERO, vs), Rect2((tz.x - w) / 2, (tz.y - h) / 2, w, h), Color(1, 1, 1, a))

func degrade(r: Rect2, de: Color, ate: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([de, de, ate, ate]))

func desenha_menu(vs: Vector2) -> void:
	var rv: Dictionary = D.RIVAIS[rival_ver]
	var livre: bool = perfil.rival_liberado(rival_ver)
	# troca de rival: o novo entra deslizando do lado da seta e o fundo antigo some aos poucos (entra vai de 0 a 1)
	var entra := 1.0 - pow(1.0 - clampf((tv - troca_rival_t) / 0.22, 0, 1), 3)
	var desliza := Vector2(troca_dir * 90.0 * (1.0 - entra), 0)
	var tema_antes: String = D.RIVAIS[rival_antes].tema
	# o palco é a tela inteira: o vale visto do seu lado (arte/palcos, 1080 × 1920), sem um quadro dentro de outro
	palco_fundo(rv.tema, vs, 1.0)
	if entra < 1: palco_fundo(tema_antes, vs, 1.0 - entra)
	degrade(Rect2(0, 88, vs.x, vs.y * 0.17), Color(0.02, 0.05, 0.08, 0.5), Color(0.02, 0.05, 0.08, 0.0))
	degrade(Rect2(0, vs.y * 0.66, vs.x, vs.y * 0.12), Color(0.02, 0.04, 0.06, 0.0), Color(0.02, 0.04, 0.06, 0.88))
	draw_rect(Rect2(0, vs.y * 0.78, vs.x, vs.y * 0.22), Color(0.02, 0.04, 0.06, 0.88))
	desenha_topo(vs)
	var lg := _t("marca/logo")
	var lh := minf(vs.y * 0.125, vs.x * 0.62 * lg.get_height() / lg.get_width())
	var lwid := lh * lg.get_width() / lg.get_height()
	draw_texture_rect(lg, Rect2(Vector2((vs.x - lwid) / 2, 94 + sin(tv * 1.6) * 3), Vector2(lwid, lh)), false)
	var pal := Rect2(0, 96, vs.x, vs.y - ABAS - 242 - 96)       # o botão, as missões e a versão ocupam 242 embaixo
	palco_r = pal
	# o rival em cima do disco de pedra, com um quinto da altura da tela
	var rosto: String = rv.baralho.filter(func(k): return not D.carta(k).feitico)[0]
	var rc := Vector2(vs.x / 2, vs.y * 0.45)
	var alt_r := vs.y * 0.205
	elipse(rc + desliza + Vector2(0, 2), alt_r * 0.42, alt_r * 0.1, Color(0.02, 0.04, 0.05, 0.4 * entra))
	var resp := 1.0 + 0.018 * sin(tv * 2.2)
	draw_set_transform(rc + desliza, 0, Vector2(2.0 - resp, resp))
	rosto_fera("g/" + rosto, Vector2(0, -alt_r * 0.48), alt_r, Color(1, 1, 1, entra) if livre else Color(0.12, 0.14, 0.2, 0.95 * entra))
	draw_set_transform(Vector2.ZERO)
	# placa do nome embaixo dele, com a dificuldade numa etiqueta colorida
	var faixa := Rect2(vs.x / 2 - 215 + desliza.x, rc.y + 26, 430, 74)
	caixa(faixa, Color(0.05, 0.05, 0.1, 0.86), Color(D.COR.ocaso, 0.9), 3, 16)
	escreve(rv.nome + ", " + rv.titulo, faixa.position + Vector2(215, 24), 28, Color("#f1e4ff") if livre else Color(1, 1, 1, 0.55), true, true)
	escreve(rv.fala if livre else "Vença " + D.RIVAIS[rival_ver - 1].nome + " para liberar", faixa.position + Vector2(215, 49), 14, Color(0.93, 0.95, 1.0, 0.9) if livre else Color("#ffd54f"), false)
	var cor_d: Color = {"facil": Color("#3fae5a"), "normal": Color("#e09a1e"), "dificil": Color("#d8423e")}[rv.dif]
	var nvr := nivel_rival(rival_ver)
	var txt_d: String = D.DIFS[rv.dif].nome + (" · nível %d" % nvr if nvr > 1 else "") + (" ✓" if perfil.venceu.get(rv.id, false) else "")
	var wd := fonte.get_string_size(txt_d, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 28
	var etq := Rect2(faixa.get_center().x - wd / 2, faixa.end.y - 9, wd, 26)
	caixa(etq, cor_d, Color(1, 1, 1, 0.5), 2, 13)
	escreve(txt_d, etq.get_center(), 16, Color.WHITE)
	if not livre and tv - nega_t < 0.6: contorno(faixa.grow(3), Color("#ffd54f", 1.0 - (tv - nega_t) / 0.6), 3, 19)
	desenha_novo_rival(faixa)
	for lado in [-1, 1]:
		var alvo: int = rival_ver + lado
		if alvo < 0 or alvo >= D.RIVAIS.size(): continue
		var br := Rect2(Vector2(14 if lado < 0 else vs.x - 74, rc.y - alt_r * 0.55 - 38), Vector2(60, 76))
		botao(br, "", ve_rival.bind(alvo), Color("#203432"))
		var afunda := 3.0 if br.has_point(mouse) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0.0
		var cs := br.get_center() + Vector2(0, afunda - 3)
		var seta := PackedVector2Array()
		for v: Vector2 in [Vector2(-7, -14), Vector2(7, 0), Vector2(-7, 14), Vector2(-14, 14), Vector2(0, 0), Vector2(-14, -14)]:
			seta.append(cs + Vector2((v.x + 3.5) * lado, v.y))
		draw_colored_polygon(seta, Color.WHITE)
	# o seu time na sua margem: as cinco primeiras feras do baralho, lado a lado, as do meio na frente
	var meu: Array = perfil.baralho.filter(func(k): return not D.carta(k).feitico).slice(0, 5)
	var lugares := [Vector2(0, 1.0), Vector2(-0.19, 0.9), Vector2(0.19, 0.9), Vector2(-0.36, 0.55), Vector2(0.36, 0.55)]
	var chao_y := pal.end.y - 14
	for i in range(meu.size() - 1, -1, -1):
		var l: Vector2 = lugares[i]
		var alt_f: float = vs.y * 0.098 * (0.86 + 0.28 * clampf(D.carta(meu[i]).r, 0.34, 0.8)) * lerpf(0.88, 1.06, l.y)
		var pf := Vector2(vs.x * (0.5 + l.x), chao_y - (1.0 - l.y) * vs.y * 0.045)
		var pulo := maxf(0.0, sin(tv * 3.0 + i * 1.3)) * 7.0
		elipse(pf + Vector2(0, -2), alt_f * 0.4, alt_f * 0.1, Color(0.02, 0.05, 0.05, 0.4))
		rosto_fera("g/" + meu[i], pf + Vector2(0, -alt_f * 0.48 - pulo), alt_f)
	# bolinhas: quantos rivais existem, quais você venceu e quais estão trancados (tocar numa leva até o rival)
	var nr := D.RIVAIS.size()
	var bol := Rect2(vs.x / 2 - (nr * 28 + 24) / 2.0, faixa.end.y + 26, nr * 28 + 24, 26)
	caixa(bol, Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.1), 1, 13, false)
	for i in nr:
		var cb := Vector2(bol.position.x + 26 + i * 28, bol.get_center().y)
		if i == rival_ver:
			bola(cb, 8, liga_cor())
			draw_arc(cb, 10.5, 0, TAU, 24, Color(1, 1, 1, 0.75), 1.5, true)
		elif perfil.venceu.get(D.RIVAIS[i].id, false): bola(cb, 6, Color("#9dffb0"))
		elif perfil.rival_liberado(i): bola(cb, 6, Color(1, 1, 1, 0.7))
		else: bola(cb, 5, Color(1, 1, 1, 0.18))
		if i != rival_ver: botoes.append({"r": Rect2(cb - Vector2(14, 32), Vector2(28, 64)), "f": ve_rival.bind(i)})
	# ---- botão de batalha
	var bb := Rect2(vs.x * 0.16, pal.end.y + 18, vs.x * 0.68, 84)
	if livre:
		var pulso := 0.5 + 0.5 * sin(tv * 3.2)
		caixa(bb.grow(3 + pulso * 3), Color(1, 0.8, 0.3, 0.16 + 0.14 * pulso), Color(1, 0.86, 0.42, 0.55 + 0.35 * pulso), 3, 24, false)
		botao(bb, "", comeca, Color("#7a3fd0"))
		escreve("Batalhar!", bb.get_center() + Vector2(0, -2), 40, Color("#fff6d8"), true, true)
	else:
		# trancado: tocar faz o botão tremer (com o cadeado) e a faixa do rival piscar
		var dn := tv - nega_t
		var bl := bb
		bl.position.x += sin(dn * 50.0) * 8.0 * maxf(0.0, 1.0 - dn / 0.35)
		caixa(bl, Color("#2a2533"), Color(1, 1, 1, 0.15), 2, 22)
		var tw := fonte_titulo.get_string_size("Trancado", HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		var cad := bl.get_center() + Vector2(-(tw + 34) / 2 + 11, -4)
		draw_rect(Rect2(cad + Vector2(-11, -2), Vector2(22, 17)), Color(1, 1, 1, 0.5))
		draw_arc(cad + Vector2(0, -3), 7, PI, TAU, 12, Color(1, 1, 1, 0.5), 3)
		escreve("Trancado", bl.get_center() + Vector2(17, 0), 28, Color(1, 1, 1, 0.45), true, true)
		botoes.append({"r": bb, "f": nega_rival})
	# ---- missões do dia: texto legível, progresso em números e o prêmio já pago marcado
	var lista: Array = perfil.missoes_do_dia()
	var my := bb.end.y + 16
	escreve("Missões de hoje · +%d moedas cada · novas em %s" % [perfil.MISSAO_PREMIO, novas_missoes_em()], Vector2(vs.x / 2, my + 8), 14, Color(0.89, 0.94, 0.9, 0.75), false)
	var mw := (vs.x - 32 - 16) / 3.0
	for i in lista.size():
		var m: Dictionary = lista[i]
		var meta: int = perfil.MISSOES[m.k]
		var r := Rect2(16 + i * (mw + 8), my + 22, mw, 74)
		caixa(r, Color(0.04, 0.08, 0.07, 0.85), Color("#9dffb0") if m.ok else Color(1, 1, 1, 0.12), 2 if m.ok else 1, 12)
		var com_el: bool = m.get("el") != null
		draw_multiline_string(fonte_texto, r.position + Vector2(10, 24), perfil.texto_missao(m), HORIZONTAL_ALIGNMENT_LEFT, mw - 20 - (22 if com_el else 0), 18, 2, Color(1, 1, 1, 0.7 if m.ok else 1.0))
		if com_el: glifo(m.el, Vector2(r.end.x - 16, r.position.y + 16), 16, D.COR[m.el])
		var q := minf(1.0, float(m.prog) / meta)
		var barra := Rect2(r.position.x + 10, r.end.y - 18, mw - 96, 8)
		draw_rect(barra, Color(1, 1, 1, 0.12))
		draw_rect(Rect2(barra.position, Vector2(barra.size.x * q, barra.size.y)), Color("#9dffb0") if m.ok else Color("#ffd54f"))
		var num: String = "✓ +%d" % perfil.MISSAO_PREMIO if m.ok else "%d/%d" % [int(m.prog), meta]
		var nw := fonte.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(fonte, Vector2(r.end.x - 10 - nw, r.end.y - 9), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#9dffb0") if m.ok else Color(1, 1, 1, 0.85))
	var placar := "%s, %s, %s" % [plural(perfil.v, "vitória", "vitórias"), plural(perfil.d, "derrota", "derrotas"), plural(perfil.e, "empate", "empates")]
	escreve(versao + " · " + placar, Vector2(vs.x / 2, vs.y - ABAS - 12), 13, Color(1, 1, 1, 0.5), false)
	desenha_abas(vs)

## "1 vitória", "2 vitórias": número com a palavra no singular ou no plural.
func plural(n: int, um: String, varios: String) -> String:
	return "%d %s" % [n, um if n == 1 else varios]

## Quanto falta para as missões do dia trocarem (elas mudam à meia-noite deste aparelho).
func novas_missoes_em() -> String:
	var t := Time.get_time_dict_from_system()
	var resta: int = (23 - int(t.hour)) * 60 + (60 - int(t.minute))
	return "%d h" % ceili(resta / 60.0) if resta >= 60 else "%d min" % resta

func ve_rival(i: int) -> void:
	if i == rival_ver: return
	troca_dir = signi(i - rival_ver)
	troca_rival_t = tv
	rival_antes = rival_ver
	rival_ver = i
	if perfil.rival_liberado(i): rival_i = i
	som.toca("clique")

## Enter, Espaço ou toque em "Trancado" com um rival trancado no palco: som de não e o botão treme.
func nega_rival() -> void:
	nega_t = tv
	som.toca("nega")

## Arrastar o palco do lobby para o lado troca de rival, como num carrossel. Só observa o evento, não o consome.
var palco_de := Vector2.ZERO     # onde o dedo (ou o mouse) apertou no palco
var palco_t := -9.0              # quando apertou; -9 quando não está arrastando o palco
func arrasta_palco(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT): return
	if ev.pressed:
		var em_botao := botoes.any(func(b): return b.r.has_point(ev.position))
		palco_t = tv if palco_r.has_point(ev.position) and not em_botao else -9.0
		palco_de = ev.position
	elif palco_t > -9.0:
		var d: Vector2 = ev.position - palco_de
		var rapido := tv - palco_t < 1.5
		palco_t = -9.0
		if rapido and absf(d.x) > 60 and absf(d.x) > absf(d.y):
			ve_rival(clampi(rival_ver + (1 if d.x < 0 else -1), 0, D.RIVAIS.size() - 1))

func liga_cor() -> Color:
	return Color(perfil.LIGAS[perfil.liga_de(perfil.trofeus)][2])

## Escudo da liga, com a inicial no meio.
func escudo(c: Vector2, t: float, cor: Color, letra: String) -> void:
	var pts := PackedVector2Array([c + Vector2(-t, -t * 1.1), c + Vector2(t, -t * 1.1), c + Vector2(t, t * 0.2), c + Vector2(0, t * 1.2), c + Vector2(-t, t * 0.2)])
	var borda := PackedVector2Array()
	for q in pts: borda.append(c + (q - c) * 1.18)
	draw_colored_polygon(borda, Color("#0b1412"))
	draw_colored_polygon(pts, cor.darkened(0.25))
	var topo := PackedVector2Array([pts[0], pts[1], c + Vector2(t, -t * 0.3), c + Vector2(-t, -t * 0.3)])
	draw_colored_polygon(topo, Color(cor.lightened(0.25), 0.8))
	escreve(letra, c + Vector2(0, -2), int(t * 1.15), Color.WHITE)

## Barra do alto do lobby: escudo da liga, troféus rumo à próxima liga, moedas e som.
## Tocar na liga abre o caminho das ligas; tocar nas moedas abre a melhoria de cartas.
func desenha_topo(vs: Vector2) -> void:
	caixa(Rect2(-4, -4, vs.x + 8, 92), Color(0.03, 0.06, 0.06, 0.88), Color(0, 0, 0, 0), 0, 0, false)
	draw_rect(Rect2(0, 87, vs.x, 1), Color(1, 1, 1, 0.1))      # o fio por cima do fundo escuro: como borda da caixa, deixava o céu claro aparecer
	var li: int = perfil.liga_de(perfil.trofeus)
	var liga: Array = perfil.LIGAS[li]
	var bw := vs.x * 0.36
	var lr := Rect2(8, 8, 84 + bw - 8, 72)
	if not toque and lr.has_point(mouse) and tela != "ligas":
		caixa(lr, Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.12), 1, 14, false)
	escudo(Vector2(46, 44), 24, Color(liga[2]), liga[1].left(1))
	draw_string(fonte, Vector2(84, 32), "Liga " + liga[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(liga[2]))
	var r := Rect2(84, 46, bw, 22)
	caixa(r, Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.15), 1, 11, false)
	if li + 1 < perfil.LIGAS.size():
		var de: int = liga[0]
		var ate: int = perfil.LIGAS[li + 1][0]
		var q := clampf(float(perfil.trofeus - de) / (ate - de), 0, 1)
		if q > 0: caixa(Rect2(r.position, Vector2(maxf(22, r.size.x * q), r.size.y)), Color(liga[2]), Color(0, 0, 0, 0), 0, 11, false)
		escreve("%d / %d" % [perfil.trofeus, ate], r.get_center() + Vector2(9, 0), 14, Color.WHITE)
	else:
		escreve("%d · liga máxima" % perfil.trofeus, r.get_center() + Vector2(9, 0), 14, Color.WHITE)
	taca(r.position + Vector2(15, 11), 0.78, Color.WHITE)
	botoes.append({"r": lr, "f": vai_aba.bind("ligas")})
	var mr := Rect2(vs.x - 210, 24, 130, 40)
	var sobre_m := not toque and mr.has_point(mouse)
	caixa(mr, Color(1, 1, 1, 0.1) if sobre_m else Color(0, 0, 0, 0.5), Color("#ffd54f"), 2, 20, false)
	draw_colored_polygon(PackedVector2Array([mr.position + Vector2(22, 8), mr.position + Vector2(34, 20), mr.position + Vector2(22, 32), mr.position + Vector2(10, 20)]), Color("#ffd54f"))
	escreve(str(perfil.moedas), mr.position + Vector2(80, 20), 20, Color("#fff3c4"))
	botoes.append({"r": Rect2(mr.position.x - 8, 0, mr.size.x + 16, 88), "f": abre_melhora})      # a altura toda da barra responde ao dedo
	var sr := Rect2(vs.x - 66, 24, 50, 40)
	botao(sr, "", troca_audio, Color("#203432"))
	botoes.append({"r": Rect2(vs.x - 76, 0, 76, 88), "f": troca_audio})
	var sc := sr.get_center() + Vector2(-6, 0)
	draw_colored_polygon(PackedVector2Array([sc + Vector2(-9, -5), sc + Vector2(-3, -5), sc + Vector2(4, -11), sc + Vector2(4, 11), sc + Vector2(-3, 5), sc + Vector2(-9, 5)]), Color.WHITE)
	if perfil.audio == 0:
		draw_line(sc + Vector2(8, -6), sc + Vector2(18, 6), Color("#ff8a80"), 3); draw_line(sc + Vector2(18, -6), sc + Vector2(8, 6), Color("#ff8a80"), 3)
	else:
		for w in perfil.audio:
			draw_arc(sc + Vector2(4, 0), 7 + w * 6, -0.8, 0.8, 8, Color.WHITE, 2.5, true)
	# logo depois de trocar o som, o nome do modo aparece embaixo do botão (o Mudo não faz barulho para avisar)
	var da := tv - audio_t
	if da < 1.2:
		var a := clampf(minf(da * 10.0, (1.2 - da) * 5.0), 0, 1)
		var pr := Rect2(vs.x - 150, 94, 134, 26)
		draw_colored_polygon(PackedVector2Array([Vector2(sr.get_center().x - 7, pr.position.y + 1), Vector2(sr.get_center().x, pr.position.y - 6), Vector2(sr.get_center().x + 7, pr.position.y + 1)]), Color(0.03, 0.06, 0.06, 0.95 * a))
		caixa(pr, Color(0.03, 0.06, 0.06, 0.95 * a), Color(1, 1, 1, 0.22 * a), 1, 13, false)
		escreve(nome_audio(), pr.get_center(), 13, Color(1, 1, 1, a), false)

## Taça dos troféus: bojo, haste, base e duas alças (sem coroa); s = 1 dá uma taça de 23 × 19.
func taca(c: Vector2, s: float, cor: Color) -> void:
	var bojo := PackedVector2Array()
	for v: Vector2 in [Vector2(-8, -9.5), Vector2(8, -9.5), Vector2(7.6, -6), Vector2(6.4, -2.8), Vector2(4.4, 0.2), Vector2(1.6, 2.5),
			Vector2(-1.6, 2.5), Vector2(-4.4, 0.2), Vector2(-6.4, -2.8), Vector2(-7.6, -6)]:
		bojo.append(c + v * s)
	var haste := Rect2(c + Vector2(-1.5, 2.4) * s, Vector2(3, 4.2) * s)
	var base := Rect2(c + Vector2(-6, 6.5) * s, Vector2(12, 3) * s)
	var alca := maxf(1.2, 2.0 * s)
	# primeiro um contorno escuro (como o dos textos), para a taça ler sobre a barra clara da liga
	var escura := Color(0.05, 0.07, 0.07, 0.85 * cor.a)
	var borda := bojo.duplicate(); borda.append(bojo[0])
	draw_polyline(borda, escura, 3.0, true)
	draw_rect(haste.grow(1.2), escura)
	draw_rect(base.grow(1.2), escura)
	for lado in [-1, 1]:
		draw_arc(c + Vector2(7.4 * lado, -5.5) * s, 3.5 * s, -PI / 2 * lado, -PI / 2 * lado + PI, 10, escura, alca + 2.4, true)
	draw_colored_polygon(bojo, cor)
	draw_rect(haste, cor)
	draw_rect(base, cor)
	for lado in [-1, 1]:
		draw_arc(c + Vector2(7.4 * lado, -5.5) * s, 3.5 * s, -PI / 2 * lado, -PI / 2 * lado + PI, 10, cor, alca, true)

## A pílula das moedas leva direto para a melhoria de cartas.
func abre_melhora() -> void:
	abre_baralho()
	if not modo_melhora: alterna_melhora()

const ABAS := 104.0
var aba_x := -1.0                # onde está o destaque da aba ativa (desliza até a aba nova)
var aba_tela := ""               # a última tela que desenhou as abas
var aba_quadro := -9             # o quadro em que as abas foram desenhadas pela última vez
var troca_t := -9.0              # quando a tela mudou (a tela nova clareia aos poucos)
var troca_cheia := false         # veio de uma tela sem abas (partida, fim, baralho): clareia a tela inteira
## Abas do lobby: Baralho, Lobby, Ligas e Como jogar. Desenhadas por último, também clareiam a tela que acabou de abrir.
func desenha_abas(vs: Vector2) -> void:
	var quadro := Engine.get_process_frames()
	if tela != aba_tela or quadro - aba_quadro > 1:
		troca_t = tv
		troca_cheia = quadro - aba_quadro > 1
		aba_tela = tela
		if troca_cheia: aba_x = -1.0      # chegou de fora das abas: o destaque já começa no lugar
	aba_quadro = quadro
	var y0 := vs.y - ABAS
	caixa(Rect2(-4, y0, vs.x + 8, ABAS + 4), Color(0.03, 0.06, 0.06, 0.95), Color(1, 1, 1, 0.12), 1, 0, false)
	var abas := [["Baralho", "baralho"], ["Lobby", "menu"], ["Ligas", "ligas"], ["Como jogar", "guia"]]
	var w := vs.x / abas.size()
	var alvo := 0.0
	for i in abas.size():
		if tela == abas[i][1]: alvo = i * w
	aba_x = alvo if aba_x < 0 else lerpf(aba_x, alvo, minf(1.0, get_process_delta_time() * 16.0))
	caixa(Rect2(aba_x + 6, y0 + 4, w - 12, ABAS - 12), Color("#24463d"), Color(liga_cor(), 0.8), 2, 16)
	for i in abas.size():
		var ativa: bool = tela == abas[i][1]
		var cel := Rect2(i * w, y0, w, ABAS)      # a aba inteira responde ao toque
		var r := Rect2(i * w + 6, y0 + (4 if ativa else 12), w - 12, ABAS - (12 if ativa else 22))
		var cor := Color("#fff6d8") if ativa else Color(0.8, 0.86, 0.84, 0.7)
		if not ativa and not toque and cel.has_point(mouse):
			caixa(r, Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.14), 1, 16, false)
			cor = cor.lightened(0.3)
		var c := Vector2(r.get_center().x, r.position.y + 30)
		icone_aba(abas[i][1], c, cor, 1.15 if ativa else 1.0)
		escreve(abas[i][0], Vector2(c.x, r.end.y - 18), 15, cor, false)
		var dest: String = abas[i][1]
		botoes.append({"r": cel, "f": vai_aba.bind(dest)})
	# troca de tela: a nova clareia em 0,18 s; entre abas, a barra de cima e as abas ficam paradas
	var e := clampf((tv - troca_t) / 0.18, 0, 1)
	if e < 1:
		var area := Rect2(Vector2.ZERO, vs) if troca_cheia else Rect2(0, 92, vs.x, vs.y - ABAS - 92)
		draw_rect(area, Color(0.055, 0.09, 0.08, (1.0 - e) * (1.0 - e)))

func vai_aba(dest: String) -> void:
	match dest:
		"baralho": abre_baralho()
		"menu": vai_menu(); som.toca("clique")
		_: tela = dest; som.toca("clique")

func icone_aba(qual: String, c: Vector2, cor: Color, s: float) -> void:
	match qual:
		"baralho":
			for k in 2:
				var r := Rect2(c + Vector2(-14 + k * 10, -16 + k * 4) * s, Vector2(18, 26) * s)
				caixa(r, Color("#6a3fb0") if k == 1 else Color("#3a2f4a"), cor, 2, 4, false)
		"menu":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -18) * s, c + Vector2(18, 0) * s, c + Vector2(12, 0) * s, c + Vector2(12, 14) * s, c + Vector2(-12, 14) * s, c + Vector2(-12, 0) * s, c + Vector2(-18, 0) * s]), cor)
			draw_rect(Rect2(c + Vector2(-4, 4) * s, Vector2(8, 10) * s), Color("#203432"))
		"ligas":
			escudo(c + Vector2(0, -2), 13 * s, liga_cor(), "")
		"guia":      # ajuda: um "?" num círculo
			draw_arc(c, 14 * s, 0, TAU, 32, cor, 2.5, true)
			escreve("?", c + Vector2(0, -1) * s, int(22 * s), cor, false, true)

## Ligas: o caminho de Bronze a Lenda, com o que cada uma libera.
func desenha_ligas(vs: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color("#0e1714"))
	desenha_topo(vs)
	escreve("Caminho das ligas", Vector2(vs.x / 2, 124), 34, Color("#f6e9bd"), true, true)
	var li: int = perfil.liga_de(perfil.trofeus)
	var n: int = perfil.LIGAS.size()
	var alto := (vs.y - ABAS - 170 - 20) / n
	var centros := []             # centro do escudo de cada liga (Bronze = 0), para desenhar o caminho
	centros.resize(n)
	for j in n:
		var i := n - 1 - j                       # Lenda em cima, Bronze embaixo
		var liga: Array = perfil.LIGAS[i]
		var r := Rect2(24, 164 + j * alto, vs.x - 48, alto - 14)
		var atual: bool = i == li
		var feita: bool = i < li
		centros[i] = r.position + Vector2(50, r.size.y / 2)
		caixa(r, Color("#24463d") if atual else Color("#152523"), Color(liga[2]) if atual else Color(1, 1, 1, 0.12), 3 if atual else 1, 16)
		escudo(r.position + Vector2(50, r.size.y / 2), 26, Color(liga[2]) if i <= li else Color(0.3, 0.32, 0.32), liga[1].left(1))
		draw_string(fonte, r.position + Vector2(96, r.size.y / 2 - 4), "Liga " + liga[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(liga[2]) if i <= li else Color(1, 1, 1, 0.5))
		# troféus: a liga atual mostra os seus e quanto falta; as trancadas, quanto falta para chegar
		var estado := ""
		if atual:
			estado = "%d · você está aqui · faltam %d para %s" % [perfil.trofeus, perfil.LIGAS[i + 1][0] - perfil.trofeus, perfil.LIGAS[i + 1][1]] if i + 1 < n else "%d · liga máxima" % perfil.trofeus
		elif feita:
			estado = "%d · conquistada" % liga[0]
		else:
			estado = "%d · faltam %d troféus" % [liga[0], liga[0] - perfil.trofeus]
		var ty: float = r.position.y + r.size.y / 2 + 22
		taca(Vector2(r.position.x + 105, ty - 5.5), 0.68, Color(0.89, 0.94, 0.9, 0.8))
		draw_string(fonte_texto, Vector2(r.position.x + 120, ty), estado, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.89, 0.94, 0.9, 0.8))
		if i == 0:   # o Bronze não libera fera nova: é onde as cartas do começo já estão
			var iniciais := D.todas().filter(func(k): return int(D.carta(k).liga) == 0).size()
			var txt := "%d cartas para começar" % iniciais
			var tw := fonte_texto.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(fonte_texto, Vector2(r.end.x - 24 - tw, r.position.y + r.size.y / 2 + 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.89, 0.94, 0.9, 0.6))
		var novas: Array = D.todas().filter(func(k): return int(D.carta(k).liga) == i and i > 0)
		var ch := minf(r.size.y - 18, 120.0)
		var cw := ch / 1.42
		for q in novas.size():   # as feras que a liga libera, como cartas de verdade
			var k: String = novas[q]
			var cr := Rect2(r.end.x - 14 - cw - q * (cw + 10), r.position.y + (r.size.y - ch) / 2, cw, ch)
			carta_pronta("liga " + k, k, cr, i <= li, false)
			if i > li:
				draw_colored_polygon(oct(cr, cr.size.x * 0.07), Color(0.03, 0.04, 0.09, 0.55))
				var cad := cr.get_center() + Vector2(0, -8)
				draw_rect(Rect2(cad + Vector2(-9, -2), Vector2(18, 14)), Color("#ffd54f"))
				draw_arc(cad + Vector2(0, -3), 6, PI, TAU, 12, Color("#ffd54f"), 3)
		if i <= li:   # brilho da cor da liga do lado do escudo
			for g in 6:
				bola(r.position + Vector2(50, r.size.y / 2), 28.0 + g * 3.0, Color(Color(liga[2]), 0.05))
		if feita:
			escreve("✓", r.position + Vector2(74, r.size.y / 2 + 18), 18, Color("#9dffb0"))
		if atual and i + 1 < n:
			var ate: int = perfil.LIGAS[i + 1][0]
			var q := clampf(float(perfil.trofeus - liga[0]) / (ate - liga[0]), 0, 1)
			draw_rect(Rect2(r.position.x + 96, r.end.y - 18, (r.size.x - 200) * q, 6), Color(liga[2]))
			draw_rect(Rect2(r.position.x + 96, r.end.y - 18, r.size.x - 200, 6), Color(1, 1, 1, 0.15), false, 1)
	# o caminho: uma linha de escudo a escudo, cheia onde você já passou e tracejada no que falta
	for i in n - 1:
		var de: Vector2 = centros[i] + Vector2(0, -35)        # topo do escudo de baixo
		var ate: Vector2 = centros[i + 1] + Vector2(0, 38)    # ponta do escudo de cima
		var cor := Color(perfil.LIGAS[i][2])
		if i + 1 <= li:
			draw_line(de, ate, cor, 4)
		else:
			var meio := de
			if i == li:      # o trecho da liga atual enche conforme os troféus
				var q := clampf(float(perfil.trofeus - perfil.LIGAS[i][0]) / (perfil.LIGAS[i + 1][0] - perfil.LIGAS[i][0]), 0, 1)
				meio = de.lerp(ate, q)
				draw_line(de, meio, cor, 4)
			draw_dashed_line(meio, ate, Color(1, 1, 1, 0.2), 4, 8)
	desenha_abas(vs)

## Ícone do elemento, os mesmos desenhos do protótipo (caminhos de 24×24).
func glifo(el: String, c: Vector2, tam: float, cor: Color) -> void:
	var k := tam / 24.0
	if not _formas.has(el):
		var pts := PackedVector2Array()
		match el:
			"eletrico": pts = PackedVector2Array([Vector2(13, 2), Vector2(5, 14), Vector2(10, 14), Vector2(9, 22), Vector2(17, 10), Vector2(12, 10)])
			"pedra": pts = PackedVector2Array([Vector2(12, 2), Vector2(20, 7), Vector2(20, 17), Vector2(12, 22), Vector2(4, 17), Vector2(4, 7)])
			"planta":
				for i in 13:
					var t := i / 12.0
					pts.append(Vector2(4, 21).lerp(Vector2(20, 4), t) + Vector2(-1, -1) * sin(t * PI) * 5)
				for i in range(12, -1, -1):
					var t := i / 12.0
					pts.append(Vector2(4, 21).lerp(Vector2(20, 4), t) + Vector2(1, 1) * sin(t * PI) * 5)
			_:
				for i in 32:
					var t := i / 32.0 * TAU
					var x := 7.5 * sin(t) * sin(t / 2)
					var y := -9.5 * cos(t)
					if el == "fogo": x += (1.0 + cos(t)) * 1.6   # ponta torta, como uma chama
					pts.append(Vector2(12 + x, 13 + y))
		_formas[el] = malha(pts, Geometry2D.triangulate_polygon(pts))
	tl.draw_mesh(_formas[el], null, Transform2D(0.0, Vector2(k, k), 0.0, c - Vector2(12, 12) * k), cor)

## Como jogar: a roda dos elementos e as regras em poucas linhas, com a mesma barra de cima das outras abas.
func desenha_regras(vs: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color("#0e1714"))
	desenha_topo(vs)
	escreve("Como jogar", Vector2(vs.x / 2, 124), 34, Color("#f6e9bd"), true, true)
	var lw := vs.x - 48
	var no_pc := not (toque or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"))
	var secoes := [
		["Objetivo", "Arraste ou toque uma carta e depois o seu lado do vale. Derrubar o Coração do rival vence na hora; cada totem derrubado vale um ponto."],
		["Essência e mão", "Cada carta custa essência: o número no hexágono. A barra dourada enche 1 ponto a cada %s s, até %d (em dobro no último minuto). Você segura 4 cartas; a que você joga dá lugar à Próxima." % [str(D.ESS_TEMPO).replace(".", ","), int(D.ESS_MAX)]],
		["Elementos", "Cada elemento bate 50% mais forte no seguinte da roda. Fogo queima Planta, Planta prende Pedra, Pedra aterra o Elétrico, o Elétrico eletrifica a Água e a Água apaga o Fogo. Com uma carta escolhida, uma seta verde marca quem ela pega forte e uma vermelha quem resiste."],
		["Maré", "A cada %d segundos o cristal do meio troca de elemento. As feras daquele elemento andam 25%% mais rápido e batem 20%% mais forte." % int(D.T_MARE)],
		["Totem caído", "Derrubar um totem abre aquele flanco: você passa a chamar feras do outro lado da fenda."],
		["Maré alta e último fôlego", "No último minuto a essência enche em dobro e nasce uma ponte de raízes no meio. Se acabar empatado, vem o último fôlego: quem derrubar um totem primeiro vence. No último fôlego os totens atiram com metade da força e racham mais fácil."],
	]
	# mede a página antes de desenhar. A altura que sobra (tela mais alta que 9:16) vai primeiro para o respiro
	# entre as seções, depois para uma roda um pouco maior, e o resto centraliza a página no espaço livre.
	var alturas := []
	var fim := 160.0 + 130.0 * 2 + 104 - 26
	for sc in secoes:
		alturas.append(fonte_texto.get_multiline_string_size(sc[1], HORIZONTAL_ALIGNMENT_LEFT, lw, 21).y)
		fim += 10 + alturas[-1] + 26
	var folga := maxf(0.0, vs.y - ABAS - 16 - (24 if no_pc else 0) - fim)
	var respiro := minf(folga / secoes.size(), 14.0)
	folga -= respiro * secoes.size()
	var raio := 130.0 + minf(folga * 0.25, 20.0)
	folga -= (raio - 130.0) * 2
	var cx := Vector2(vs.x / 2, 160 + raio + 40 + folga * 0.5)
	var no := 40.0 * raio / 130.0       # raio dos círculos dos elementos
	var pos := []
	for i in 5: pos.append(cx + Vector2.from_angle(-PI / 2 + i * TAU / 5) * raio)
	for i in 5:
		var a: Vector2 = pos[i]
		var b: Vector2 = pos[(i + 1) % 5]
		var d := (b - a).normalized()
		var p0 := a + d * (no + 8)
		var p1 := b - d * (no + 12)
		var cor: Color = D.COR[D.CICLO[i]]
		draw_line(p0, p1, Color(cor, 0.85), 5, true)
		draw_colored_polygon(PackedVector2Array([p1 + d * 14, p1 + d.orthogonal() * 9, p1 - d.orthogonal() * 9]), cor)
	for i in 5:
		var el: String = D.CICLO[i]
		var cor: Color = D.COR[el]
		var c: Vector2 = pos[i] + Vector2(0, sin(tv * 2 + i) * 3)
		bola(c, no, Color("#182624"))
		draw_arc(c, no, 0, TAU, 40, cor, 3, true)
		glifo(el, c + Vector2(0, -6), no * 0.95, cor)
		escreve(D.EL[el], c + Vector2(0, no * 0.68), 15, Color.WHITE)
	escreve("bate forte", cx + Vector2(0, -10), 17, Color(0.89, 0.94, 0.9, 0.8), false)
	escreve("no seguinte →", cx + Vector2(0, 12), 17, Color(0.89, 0.94, 0.9, 0.8), false)
	var y := cx.y + raio + 64 + respiro
	for k in secoes.size():
		var sc: Array = secoes[k]
		draw_string(fonte, Vector2(24, y), sc[0], HORIZONTAL_ALIGNMENT_LEFT, lw, 25, Color("#ffd54f"))
		y += 10
		draw_multiline_string(fonte_texto, Vector2(24, y + 20), sc[1], HORIZONTAL_ALIGNMENT_LEFT, lw, 21, -1, Color(0.89, 0.94, 0.9, 0.9))
		y += alturas[k] + 26 + respiro
	if no_pc:   # as teclas do PC não aparecem em lugar nenhum durante a partida
		escreve("No PC: 1 a 4 escolhem a carta · 5 a 8 reações · P pausa · M som", Vector2(vs.x / 2, vs.y - ABAS - 14), 14, Color(0.89, 0.94, 0.9, 0.55), false)
	desenha_abas(vs)

## Montar o baralho e melhorar cartas: grade com todas as cartas, as do baralho marcadas.
func desenha_baralho(vs: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color("#0e1714"))
	escreve("Melhorar cartas" if modo_melhora else "Seu baralho", Vector2(vs.x / 2, 34), 32, Color("#f6e9bd"), true, true)
	var n: int = perfil.baralho.size()
	var media := 0.0
	for k in perfil.baralho: media += D.carta(k).custo
	media = media / n if n > 0 else 0.0
	var topo := "%d de 8 cartas · custo médio %s     ◆ %d moedas" % [n, str(snappedf(media, 0.1)).replace(".", ","), perfil.moedas]
	escreve(topo, Vector2(vs.x / 2, 70), 17, Color(0.89, 0.94, 0.9, 0.85), false)
	var todas: Array = D.todas()
	var pad := 10.0
	# colunas que cabem: embaixo da grade sobram uns 270 px para o aviso e a ficha da carta, e 140 para os botões
	var area_h := vs.y - 92 - 140 - 270
	var cols := 5
	var w := 0.0
	while true:
		w = minf((vs.x - pad * (cols + 1)) / cols, 150.0)
		if ceili(todas.size() / float(cols)) * (w * 1.42 + pad) <= area_h or cols >= 12: break
		cols += 1
	var h := w * 1.42
	var gx := (vs.x - (cols * w + (cols - 1) * pad)) / 2
	for i in todas.size():
		var k: String = todas[i]
		var c := D.carta(k)
		var r := Rect2(gx + (i % cols) * (w + pad), 92 + (i / cols) * (h + pad), w, h)
		var dentro: bool = perfil.baralho.has(k)
		var livre: bool = perfil.liberada(k)
		var nv: int = perfil.nivel(k)
		carta_pronta("baralho " + k, k, r, livre, dentro, true, nv)
		# as 8 do baralho: contorno verde e selo de visto; as de fora ficam acesas também (só a trancada é apagada)
		if livre and not modo_melhora:
			if dentro:
				var o := oct(r.grow(2.5), r.size.x * 0.07 + 1.5); o.append(o[0])
				draw_polyline(o, Color("#7dffa0"), 3.0, true)
				var b := Vector2(r.end.x - 16, r.position.y + 17)
				bola(b, 13, Color("#0b1a12"))
				bola(b, 11, Color("#2fae5e"))
				draw_polyline(PackedVector2Array([b + Vector2(-5.5, 0.5), b + Vector2(-1.5, 4.5), b + Vector2(6, -4.5)]), Color.WHITE, 3.0, true)
		if toque_k == k:   # tocada uma vez com o dedo: brilho esperando o segundo toque
			var realce := oct(r.grow(6), r.size.x * 0.07 + 4.5); realce.append(realce[0])
			draw_polyline(realce, Color(1, 0.95, 0.7, 0.55 + 0.35 * sin(tv * 6)), 2.0, true)
		if not livre:
			draw_colored_polygon(oct(r, r.size.x * 0.07), Color(0.03, 0.04, 0.09, 0.55))
			var cad := r.get_center() + Vector2(0, -10)
			draw_rect(Rect2(cad + Vector2(-11, -2), Vector2(22, 17)), Color("#ffd54f"))
			draw_arc(cad + Vector2(0, -3), 7, PI, TAU, 12, Color("#ffd54f"), 3)
			escreve("Liga " + perfil.LIGAS[int(c.liga)][1], cad + Vector2(0, 30), 14, Color("#ffd54f"))
		elif modo_melhora:
			var custo: int = perfil.custo_nivel(k)
			var cor := Color("#9dffb0") if custo >= 0 and perfil.moedas >= custo else Color("#ff8a80")
			var etq := "máx" if custo < 0 else "◆ " + str(custo)
			var pl := Rect2(r.get_center() + Vector2(-30, -2), Vector2(60, 24))
			caixa(pl, Color(0.05, 0.06, 0.08, 0.82), Color(cor, 0.7), 1, 12, false)
			escreve(etq, pl.get_center(), 15, cor, false)
		if r.has_point(mouse): foco_k = k
		botoes.append({"r": r, "f": ficha_baralho.bind(k)})
	var linhas := ceili(todas.size() / float(cols))
	var y := 92 + linhas * (h + pad) + 4
	# coluna do meio para o aviso, a ficha e os botões (na tela deitada não se esticam de ponta a ponta)
	var col_w := minf(vs.x - pad * 2, 880.0)
	var col_x := (vs.x - col_w) / 2
	# aviso sobre o baralho, como no protótipo
	var aviso_b := ""
	if n == 8 and not modo_melhora:
		var ar := false
		var tot := false
		for k in perfil.baralho:
			if D.carta(k).ar: ar = true
			if D.carta(k).soEstr: tot = true
		if not ar: aviso_b = "Nenhuma carta sua acerta quem voa."
		elif not tot: aviso_b = "Falta uma fera que vá direto nos totens, como a Javabrasa ou o Pedregão."
		elif media > 3.9: aviso_b = "Baralho caro: você vai jogar poucas cartas por minuto."
	# a linha de explicação pode quebrar em duas; o que vem embaixo desce junto
	draw_multiline_string(fonte_texto, Vector2(col_x, y + 18), info, HORIZONTAL_ALIGNMENT_LEFT, col_w, 15, 2, Color(0.89, 0.94, 0.9, 0.85))
	var extra := maxf(0.0, fonte_texto.get_multiline_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, col_w, 15, 2).y - fonte_texto.get_height(15))
	if aviso_b != "":
		draw_string(fonte_texto, Vector2(col_x, y + 42 + extra), aviso_b, HORIZONTAL_ALIGNMENT_LEFT, col_w, 15, Color("#ffd54f"))
	var bw := (col_w - pad * 2) / 3
	var by := vs.y - 140
	if foco_k != "":
		desenha_guia(Rect2(col_x, y + 56 + extra, col_w, by - y - 68 - extra), foco_k)
	botao(Rect2(col_x, by, bw, 54), "Padrão", baralho_padrao, Color("#203432"))
	botao(Rect2(col_x + bw + pad, by, bw, 54), "Sortear", baralho_sorteado, Color("#203432"))
	botao(Rect2(col_x + (bw + pad) * 2, by, bw, 54), "Voltar ao baralho" if modo_melhora else "Melhorar", alterna_melhora, Color("#5a4a1c"))
	var pronto := "Pronto" if n == 8 else ("Falta 1 carta" if n == 7 else "Faltam %d cartas" % (8 - n))
	botao(Rect2(col_x, by + 66, col_w, 58), pronto, vai_menu if n == 8 else func(): som.toca("nega"), Color("#6a3fb0") if n == 8 else Color("#3a2f4a"))

## Ficha da carta: arte, papel, números do seu nível, o que ela acerta e contra quem é forte.
func desenha_guia(r: Rect2, k: String) -> void:
	if r.size.y < 90: return
	var c := D.carta(k)
	var cor: Color = D.COR[c.el]
	caixa(r, Color("#152523"), Color(cor, 0.6), 2, 12)
	# a carta grande à esquerda, no meio da altura do painel
	var alt := minf(r.size.y - 24, 270.0)
	var lado := alt / 1.42
	carta_pronta("ficha", k, Rect2(r.position + Vector2(12, (r.size.y - alt) / 2), Vector2(lado, alt)), true, false)
	var x := r.position.x + lado + 28
	var lw := r.end.x - x - 14
	var y := r.position.y + (r.size.y - alt) / 2 + 26
	draw_string(fonte_titulo, Vector2(x, y), c.nome, HORIZONTAL_ALIGNMENT_LEFT, lw, 34, Color("#f6e9bd"))
	y += 30
	var nv: int = perfil.nivel(k)
	draw_string(fonte, Vector2(x, y), "%s · %s · custo %d · nível %d" % [c.papel, D.EL[c.el], int(c.custo), nv], HORIZONTAL_ALIGNMENT_LEFT, lw, 18, cor)
	y += 28
	draw_multiline_string(fonte_texto, Vector2(x, y), c.desc, HORIZONTAL_ALIGNMENT_LEFT, lw, 19, 2, Color(0.89, 0.94, 0.9, 0.9))
	y += fonte_texto.get_multiline_string_size(c.desc, HORIZONTAL_ALIGNMENT_LEFT, lw, 19, 2).y - fonte_texto.get_height(19) + 34
	# números do seu nível: o feitiço mostra o círculo e o efeito; a Colmeia, a fera que ela solta
	var mult := 1.0 + (nv - 1) * D.NIVEL_GANHO
	var nums := ""
	if c.feitico:
		var cura: bool = c.curaArea > 0
		nums = "%s %d · círculo de %s casas" % ["Cura" if cura else "Dano", roundi((c.curaArea if cura else c.dano) * mult), decimal_br(c.raio)]
		if c.raiz > 0: nums += " · prende %s s" % decimal_br(c.raiz)
		elif c.atordoa > 0: nums += " · atordoa %s s" % decimal_br(c.atordoa)
		elif c.empurra > 0: nums += " · empurra %s casas" % decimal_br(c.empurra)
	elif c.gera != "":
		nums = "Vida %d · solta 1 %s a cada %s s" % [roundi(c.hp * mult), D.carta(c.gera).nome, decimal_br(c.tGera)]
	else:
		nums = "Vida %d%s · golpe %d a cada %s s" % [roundi(c.hp * mult), (" cada, ×%d" % int(c.qtd)) if c.qtd > 1 else "", roundi(c.dano * mult), decimal_br(c.cad)]
	draw_string(fonte, Vector2(x, y), nums, HORIZONTAL_ALIGNMENT_LEFT, lw, 18, Color.WHITE)
	y += 30
	if c.cura > 0:   # a curandeira: quanto cura por segundo e até onde
		draw_string(fonte, Vector2(x, y), "Cura %d por segundo · até %s casas" % [roundi(c.cura * mult), decimal_br(c.raioCura)], HORIZONTAL_ALIGNMENT_LEFT, lw, 18, Color("#9dffb0"))
		y += 30
	# no modo melhorar: como ela fica no próximo nível, antes de gastar as moedas
	if modo_melhora and perfil.liberada(k) and nv < D.NIVEL_MAX:
		var m2 := 1.0 + nv * D.NIVEL_GANHO
		var preco: int = perfil.custo_nivel(k)
		var prox := "No nível %d (◆ %d): " % [nv + 1, preco]
		if c.feitico: prox += ("cura %d" if c.curaArea > 0 else "dano %d") % roundi((c.curaArea if c.curaArea > 0 else c.dano) * m2)
		else: prox += "vida %d" % roundi(c.hp * m2) + (" · golpe %d" % roundi(c.dano * m2) if c.dano > 0 else "") + (" · cura %d" % roundi(c.cura * m2) if c.cura > 0 else "")
		draw_string(fonte, Vector2(x, y), prox, HORIZONTAL_ALIGNMENT_LEFT, lw, 18, Color("#9dffb0") if perfil.moedas >= preco else Color("#ff8a80"))
		y += 30
	# quem ela acerta (o ar, só o chão, só totens) e, embaixo, o passo e o alcance
	var linhas: Array[String] = ["Atinge " + alvos_de(c)]
	if c.gera != "":   # a Colmeia não ataca: mostra a cria, no nível da Colmeia
		var z := D.carta(c.gera)
		linhas[0] = "Cada %s: vida %d · golpe %d a cada %s s · %satinge %s" % [z.nome, roundi(z.hp * mult), roundi(z.dano * mult), decimal_br(z.cad), "voa e " if z.voa else "", alvos_de(z)]
	elif c.divide != "":   # a Bolhuda solta as filhas quando cai, no nível dela
		var z := D.carta(c.divide)
		linhas.append("Ao cair, solta 2 %ss: vida %d · golpe %d cada" % [z.nome, roundi(z.hp * mult), roundi(z.dano * mult)])
	if not c.feitico:
		var passo := "Não anda" if c.predio else "Velocidade " + vel_de(c)
		linhas.append(passo + ("" if c.gera != "" else " · " + ("corpo a corpo" if c.alc < 1 else "alcance %s casas" % decimal_br(c.alc))))
	for s in linhas:
		if y > r.end.y - 8: return
		draw_multiline_string(fonte, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, lw, 17, 2, Color(0.89, 0.94, 0.9))
		y += fonte.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, lw, 17, 2).y - fonte.get_height(17) + 28
	# forte e fraca contra, com o desenho do elemento (a Seiva só cura, não tem)
	if c.curaArea > 0 or y > r.end.y - 8: return
	var forte: String = D.FORTE[c.el]
	var fraco := ""
	for e in D.FORTE:
		if D.FORTE[e] == c.el: fraco = e
	glifo(forte, Vector2(x + 8, y - 6), 16, D.COR[forte])
	draw_string(fonte, Vector2(x + 20, y), "Forte contra " + D.EL[forte], HORIZONTAL_ALIGNMENT_LEFT, lw * 0.5 - 20, 18, D.COR[forte])
	glifo(fraco, Vector2(x + lw * 0.5 + 8, y - 6), 16, D.COR[fraco])
	draw_string(fonte, Vector2(x + lw * 0.5 + 20, y), "Fraca contra " + D.EL[fraco], HORIZONTAL_ALIGNMENT_LEFT, lw * 0.5 - 20, 18, D.COR[fraco])

var fim_tocou := 0            # linhas do painel do fim que já tocaram o seu som ao aparecer
## Painel do fim: entra subindo depois do final no vale, e as linhas (causa, placar, prêmios) aparecem uma a uma.
## Fica sempre acima da mão: se não couber, os botões vão lado a lado, as missões viram uma linha e o baú encolhe.
func desenha_fim(vs: Vector2) -> void:
	botoes.clear()     # só valem os botões do painel: as cartas da mão e o II ficam por baixo do escuro
	var tf := tv - fim_t0                                          # tempo desde que o painel abriu
	var ent := 1.0 - pow(1.0 - clampf(tf / 0.35, 0.0, 1.0), 3)     # entrada do painel
	var pronto := tf > 0.6        # folga: os últimos toques da partida não apertam nada sem querer
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.62 * ent))
	var v: int = p.fim.vencedor
	var titulo := "Vitória!" if v == 0 else ("Empate" if v < 0 else "Derrota")
	var cor := Color("#ffd54f") if v == 0 else (Color.WHITE if v < 0 else Color("#b77cff"))
	var pw := minf(vs.x - 32, 520.0)
	var lw := pw * 0.8
	var cx := vs.x / 2
	# ---- o que entra no painel, de cima para baixo, e quanto cada linha ocupa
	var conselho := dica_fim() if v != 0 else ""
	var dh := fonte_texto.get_multiline_string_size(conselho, HORIZONTAL_ALIGNMENT_CENTER, pw - 48, 17).y if conselho != "" else 0.0
	var cumpridas: Array = premio.get("cumpridas", [])
	var novo: int = premio.get("liberou_i", -1)
	var top := 92.0
	var lim := vs.y - MAO - 8           # o painel para acima da mão
	var aperto := 0                     # 1: botões lado a lado; 2: missões numa linha só; 3: baú menor
	var linhas: Array = []
	var alt := 0.0
	while true:
		linhas = [["causa", 34.0], ["placar", 40.0], ["numeros", 34.0]]
		if not premio.is_empty():
			linhas.append(["moedas", 42.0])
			linhas.append(["trofeus", 42.0])
			if premio.subiu != "": linhas.append(["liga", 42.0])
			if novo >= 0: linhas.append(["rival", 42.0])
			if not premio.novas.is_empty(): linhas.append(["novas", 156.0])
			if aperto >= 2 and cumpridas.size() >= 2: linhas.append(["missoes", 26.0])
			else:
				for m in cumpridas: linhas.append(["missao", 26.0, m])
		if conselho != "": linhas.append(["dica", dh + 14.0])
		alt = 66.0 + 4.0 + (154.0 if aperto < 1 else 88.0)
		if not bau.is_empty(): alt += 170.0 if aperto < 3 else 136.0
		for l in linhas: alt += l[1]
		if top + alt <= lim or aperto >= 3: break
		aperto += 1
	top = maxf(92.0, lerpf(92.0, lim - alt, 0.55))      # no meio do espaço livre: em celular alto os botões descem para perto do polegar
	fim_alt = alt
	# ---- entrada: o painel sobe 60 px e cresce de 92% a 100% em volta do centro
	var painel := Rect2(cx - pw / 2, top, pw, alt)
	var meio := painel.get_center()
	var cresce := lerpf(0.92, 1.0, ent)
	draw_set_transform_matrix(Transform2D(0.0, Vector2(cresce, cresce), 0.0, meio + Vector2(0, 60.0 * (1.0 - ent))) * Transform2D(0.0, -meio))
	var y := top + 20             # altura do título
	if v == 0:
		for i in 12:
			var a := tv * 0.4 + i * TAU / 12
			draw_line(Vector2(cx, y), Vector2(cx, y) + Vector2(cos(a), sin(a)) * vs.x * 0.6, Color(1, 0.85, 0.4, 0.07 * ent), 26)
	# quem venceu aparece em cima da faixa: na vitória, as três feras que você mais chamou, pulando; na derrota, a do rival
	var festa: Array = []
	if v >= 0:
		festa = p.baralhos[v].filter(func(k): return not D.carta(k).feitico)
		festa.sort_custom(func(a1, b1): return p.stats.uso[v].get(a1, 0) > p.stats.uso[v].get(b1, 0))
		festa = festa.slice(0, 3 if v == 0 else 1)
	var livre_f := 1.0 if premio.get("subiu", "") == "" else clampf((tf - 3.75) * 3.0, 0.0, 1.0)      # espera o escudo da liga pousar
	for i in range(festa.size() - 1, -1, -1):
		var ef := clampf((tf - 0.25 - i * 0.12) * 4.0, 0.0, 1.0) * livre_f
		if ef <= 0.0: continue
		var alt_f: float = minf([158.0, 122.0, 122.0][i], y - 24.0)      # painel alto: encolhe para a cabeça não sair da tela
		var pulo := absf(sin(tv * 4.5 + i * 1.2)) * 12.0 if v == 0 else 0.0
		var pf := Vector2(cx + [0.0, -140.0, 140.0][i], y - 22 + 40.0 * (1.0 - ef))
		rosto_fera("g/" + festa[i], pf + Vector2(0, -alt_f * 0.5 - pulo + 14), alt_f, Color(1, 1, 1, ef))
	caixa(painel, Color(0.07, 0.06, 0.13, 0.97), Color(cor, 0.9), 4, 22)
	caixa(painel.grow(-6), Color(0, 0, 0, 0), Color(1, 1, 1, 0.07), 1, 14, false)
	# faixa do título, com pontas cortadas
	var fw := pw * 0.86; var fh := 66.0; var fx := cx - fw / 2; var fy := y - 34
	var escura := cor.darkened(0.55)
	for lado in [-1, 1]:
		var px: float = cx + lado * fw / 2
		draw_colored_polygon(PackedVector2Array([Vector2(px - lado * 30, fy + 12), Vector2(px + lado * 26, fy + 12), Vector2(px + lado * 12, fy + fh / 2 + 6), Vector2(px + lado * 26, fy + fh), Vector2(px - lado * 30, fy + fh)]), escura.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(fx, fy), Vector2(fx + fw, fy), Vector2(fx + fw - 8, fy + fh - 10), Vector2(fx + 8, fy + fh - 10)]), escura)
	draw_rect(Rect2(fx + 6, fy + 4, fw - 12, 6), Color(1, 1, 1, 0.12))
	draw_polyline(PackedVector2Array([Vector2(fx, fy), Vector2(fx + fw, fy), Vector2(fx + fw - 8, fy + fh - 10), Vector2(fx + 8, fy + fh - 10), Vector2(fx, fy)]), cor, 2.0, true)
	escreve(titulo, Vector2(cx, y - 6), 54, cor.lightened(0.2), true, true)
	var textos_fim := {
		"coracao": ["Você derrubou o Coração do rival.", "O rival derrubou o seu Coração."],
		"tempo": ["O tempo acabou e você derrubou mais totens.", "O tempo acabou e o rival derrubou mais totens."],
		"folego": ["Você derrubou um totem no último fôlego.", "O rival derrubou um totem no último fôlego."],
		"vida": ["Seus totens ficaram mais inteiros no fim.", "Os totens do rival ficaram mais inteiros no fim."],
		"desistiu": ["", "Você desistiu da partida."]}
	var txt: String = "Os dois lados terminaram iguais." if v < 0 else textos_fim[p.fim.motivo][v]
	var pt: Array = p.pontos()
	# ---- as linhas, cada uma na sua vez (com um clique, ou moedas nas que pagam)
	var cy := top + 66.0
	var liga_ic := Vector2(cx, cy)       # escudo da linha "Nova liga": o escudo grande da subida pousa nele
	for i in linhas.size():
		var l: Array = linhas[i]
		var t_l := 0.25 + 0.12 * i
		if tf >= t_l and fim_tocou <= i:
			fim_tocou = i + 1
			if l[0] in ["moedas", "missao", "missoes"]: som.toca("moeda")
			elif l[0] != "liga": som.toca("clique")      # a subida de liga tem a fanfarra dela
		var ra := clampf((tf - t_l) / 0.15, 0.0, 1.0)
		var yy := cy + (1.0 - ra) * 10.0
		var lr := Rect2(cx - lw / 2, yy, lw, 34)          # caixa das linhas de prêmio
		if l[0] == "liga": liga_ic = Vector2(lr.position.x + 22, cy + 17)
		if ra > 0.0:
			match l[0]:
				"causa": escreve(txt, Vector2(cx, yy + 16), 18, Color(0.9, 0.94, 0.9, ra))
				"placar": escreve("%d × %d" % [pt[0], pt[1]], Vector2(cx, yy + 20), 34, Color(1, 1, 1, ra), true, true)
				"numeros": escreve("%s · %d de dano em totens" % [plural(p.stats.cartas[0], "carta jogada", "cartas jogadas"), roundi(p.stats.dano_estr[0])], Vector2(cx, yy + 14), 15, Color(1, 1, 1, 0.7 * ra), false)
				"moedas": linha_moedas(lr, ra, tf - t_l)
				"trofeus": linha_trofeus(lr, ra, tf - t_l)
				"liga": linha_liga(lr, ra, tf)
				"rival": linha_rival(lr, ra, tf - t_l, novo)
				"novas":
					var ks: Array = premio.novas
					escreve("Feras novas liberadas!" if ks.size() > 1 else "Fera nova liberada!", Vector2(cx, yy + 10), 18, Color(Color("#9dffb0"), ra))
					# as cartas liberadas, com um brilho atrás e entrada em pulo
					var cw := 82.0
					var ch := cw * 1.42
					var n: int = mini(ks.size(), 4)
					var x0 := cx - (n * cw + (n - 1) * 12) / 2
					for q in n:
						var e := clampf((tf - t_l - 0.1 - q * 0.15) * 3.0, 0.0, 1.0)
						if e <= 0.0: continue
						var sc := 0.6 + 0.4 * (1.0 - pow(1.0 - e, 3)) + 0.08 * sin(e * PI)
						var cc := Vector2(x0 + q * (cw + 12) + cw / 2, yy + 26 + ch / 2)
						for g in 3:
							bola(cc, cw * (0.62 + g * 0.14) * sc, Color(1, 0.86, 0.45, 0.07 * e))
						carta_mao(ks[q], Rect2(cc - Vector2(cw, ch) * sc / 2, Vector2(cw, ch) * sc), true, true)
				"missao": escreve("Missão cumprida: " + l[2] + " (+%d)" % perfil.MISSAO_PREMIO, Vector2(cx, yy + 12), 16, Color(Color("#9dffb0"), ra))
				"missoes": escreve("%d missões cumpridas (+%d)" % [cumpridas.size(), cumpridas.size() * perfil.MISSAO_PREMIO], Vector2(cx, yy + 12), 16, Color(Color("#9dffb0"), ra))
				"dica":
					# conselho da derrota, quebrado dentro do painel
					draw_multiline_string(fonte_texto, Vector2(painel.position.x + 24, yy + 4 + fonte_texto.get_ascent(17)), conselho, HORIZONTAL_ALIGNMENT_CENTER, pw - 48, 17, 3, Color(0.89, 0.94, 0.9, 0.85 * ra))
		cy += l[1]
	cy += 4
	# ---- baú da vitória (as moedas dele já entraram; abrir mostra quanto era)
	if not bau.is_empty():
		var tam := 190.0 if aperto < 3 else 150.0
		var t_b := 0.25 + 0.12 * linhas.size()
		if tf >= t_b and fim_tocou <= linhas.size():
			fim_tocou = linhas.size() + 1; som.toca("pouso")
		var rb := clampf((tf - t_b) / 0.25, 0.0, 1.0)
		if rb > 0.0:
			var cb := Vector2(cx, cy + tam * 0.495 - (1.0 - rb) * 30.0)
			desenha_bau(cb, tam, rb)
			if bau.fase == "fechado":
				if pronto: botoes.append({"r": Rect2(cx - tam * 0.47, cb.y - tam * 0.5, tam * 0.94, tam * 0.68), "f": abre_bau_clique})
				escreve(verbo() + " no baú", Vector2(cx, cb.y + tam * 0.3), 15, Color(1, 1, 1, 0.75 * rb), false)
		cy += 170.0 if aperto < 3 else 136.0
	# ---- botões: a revanche (ou já o rival novo) e o lobby
	var principal: String = ("Enfrentar " + D.RIVAIS[novo].nome) if novo >= 0 else "Jogar de novo"
	if aperto >= 1:
		botao_fim(Rect2(cx - 246, cy + 10, 236, 56), principal, proxima_partida, Color("#6a3fb0"), pronto)
		botao_fim(Rect2(cx + 10, cy + 10, 236, 56), "Lobby", vai_menu, Color("#2a5a4c"), pronto)
	else:
		botao_fim(Rect2(cx - 130, cy + 10, 260, 56), principal, proxima_partida, Color("#6a3fb0"), pronto)
		botao_fim(Rect2(cx - 130, cy + 76, 260, 56), "Lobby", vai_menu, Color("#2a5a4c"), pronto)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	# ---- subida de liga: escudo grande acima do título, com a fanfarra
	if premio.get("subiu", "") != "":
		desenha_subida(Vector2(cx, maxf(64.0, top - 14 - 64)), liga_ic, tf)

## Abre o painel do fim: a fanfarra pelo resultado e o baú da vitória.
func abre_fim() -> void:
	tela = "fim"
	final_t = 0.0
	fim_t0 = tv
	fim_tocou = 0
	if premio.bau > 0: bau = {"fase": "fechado", "valor": premio.bau, "t0": 0.0}
	var v: int = p.fim.vencedor
	som.toca("vitoria" if v == 0 else ("empate" if v < 0 else "derrota"))
	if premio.subiu != "": toca_no_fim("liga", 0.9)

## Som marcado para daqui a pouco, que só toca se o mesmo painel do fim ainda estiver aberto.
func toca_no_fim(nome: String, atraso: float) -> void:
	var t0 := fim_t0
	get_tree().create_timer(atraso).timeout.connect(func(): if tela == "fim" and fim_t0 == t0: som.toca(nome))

## Faixa do final, enquanto o vale ainda mostra o que aconteceu: o que decidiu, contado do lado de quem joga.
func cabeca_final() -> Array:
	var v: int = p.fim.vencedor
	if v < 0: return ["Empate!", "Os dois lados terminaram iguais"]
	match p.fim.motivo:
		"coracao": return ["Coração derrubado!", ""] if v == 0 else ["Seu Coração caiu!", ""]
		"tempo": return ["Fim do tempo!", "Você derrubou mais totens" if v == 0 else "O rival derrubou mais totens"]
		"folego": return ["Totem do rival caiu!", "O último fôlego é seu"] if v == 0 else ["Seu totem caiu!", "O último fôlego é do rival"]
		"vida": return ["Fim do último fôlego!", "Seus totens estão mais inteiros" if v == 0 else "Os totens do rival estão mais inteiros"]
		"desistiu": return ["Você desistiu", "A partida conta como derrota"]
	return ["Fim da partida", ""]

## "Toque" no celular e na tela de toque, "Clique" com mouse.
func verbo() -> String:
	return "Toque" if toque or OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") else "Clique"

## Botão do painel do fim: antes da folga fica meio apagado e ainda não responde; o texto encolhe se não couber.
func botao_fim(r: Rect2, txt: String, f: Callable, cor: Color, pronto: bool) -> void:
	botao(r, "", f, cor if pronto else Color(cor, 0.5))
	if not pronto: botoes.pop_back()
	var tam := 22
	while tam > 14 and fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(tam * 1.12)).x > r.size.x - 28: tam -= 1
	var desce := 3.0 if r.has_point(mouse) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0.0
	escreve(txt, r.get_center() + Vector2(0, -3 + desce), tam, Color(1, 1, 1, 1.0 if pronto else 0.5))

## Linha das moedas: o número conta subindo, e o total só ganha o valor do baú quando a tampa abre.
func linha_moedas(lr: Rect2, a: float, t: float) -> void:
	var dourado := Color("#ffd54f")
	caixa(lr, Color(1, 1, 1, 0.05 * a), Color(dourado, 0.25 * a), 1, 17, false)
	var ic := lr.position + Vector2(22, 17)
	draw_colored_polygon(PackedVector2Array([ic + Vector2(0, -10), ic + Vector2(9, 0), ic + Vector2(0, 10), ic + Vector2(-9, 0)]), Color(dourado, a))
	draw_colored_polygon(PackedVector2Array([ic + Vector2(0, -10), ic + Vector2(9, 0), ic, ic + Vector2(-9, 0)]), Color(1, 1, 1, 0.35 * a))
	# o total da partida: vitória, totens, subida de liga e missões cumpridas (o baú só entra quando a tampa abre)
	var ganho: int = premio.moedas + premio.get("cumpridas", []).size() * perfil.MISSAO_PREMIO
	var contado := roundi(ganho * clampf((t - 0.05) / 0.5, 0.0, 1.0))
	var do_bau: int = bau.valor if not bau.is_empty() and bau.fase != "aberto" else 0
	var agora: int = perfil.moedas - do_bau - (ganho - contado)
	var s1 := "+%d moedas" % contado if ganho > 0 else "0 moedas"
	escreve(s1, Vector2(lr.position.x + 44 + fonte.get_string_size(s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x / 2, lr.get_center().y), 20, Color(dourado, a), false)
	var s2 := "agora %d" % agora
	escreve(s2, Vector2(lr.end.x - 16 - fonte.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x / 2, lr.get_center().y), 16, Color(1, 1, 1, 0.6 * a), false)

## Linha dos troféus: quanto mudou de verdade e a barra rumo à próxima liga, enchendo de onde estava até agora.
func linha_trofeus(lr: Rect2, a: float, t: float) -> void:
	var cl := Color("#cfe6ec")
	caixa(lr, Color(1, 1, 1, 0.05 * a), Color(cl, 0.25 * a), 1, 17, false)
	escudo(lr.position + Vector2(22, 17), 11, Color(cl, a), "")
	var tr: int = premio.trofeus
	var s1 := ("+%d troféus" % tr) if tr > 0 else ("%d troféus" % tr)
	var cor_t := Color("#ff8a80") if tr < 0 else cl       # perdeu troféus: o mesmo vermelho do aviso da desistência
	escreve(s1, Vector2(lr.position.x + 44 + fonte.get_string_size(s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x / 2, lr.get_center().y), 20, Color(cor_t, a), false)
	var agora_t: int = perfil.trofeus
	var antes: int = premio.get("trofeus_antes", agora_t - tr)
	var q := 1.0 - pow(1.0 - clampf((t - 0.1) / 0.6, 0.0, 1.0), 2)
	var conta := lerpf(antes, agora_t, q)
	var li: int = perfil.liga_de(roundi(conta))       # quem sobe vê a barra da liga velha encher e virar a nova
	var lg: Array = perfil.LIGAS[li]
	var bw := lr.size.x * 0.38
	var br := Rect2(lr.end.x - 16 - bw, lr.get_center().y - 4, bw, 8)
	var enche := 1.0
	var s2 := "%d" % roundi(conta)
	if li + 1 < perfil.LIGAS.size():
		var de: int = lg[0]
		var ate: int = perfil.LIGAS[li + 1][0]
		enche = clampf((conta - de) / (ate - de), 0.0, 1.0)
		s2 = "%d/%d" % [roundi(conta), ate]
	caixa(br, Color(0, 0, 0, 0.45 * a), Color(1, 1, 1, 0.2 * a), 1, 4, false)
	if enche > 0.0:
		caixa(Rect2(br.position, Vector2(maxf(8.0, br.size.x * enche), br.size.y)), Color(Color(lg[2]), a), Color(0, 0, 0, 0), 0, 4, false)
	escreve(s2, Vector2(br.position.x - 8 - fonte.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x / 2, lr.get_center().y), 14, Color(1, 1, 1, 0.65 * a), false)

## Linha da liga nova; o escudo grande da subida pousa no escudo dela.
func linha_liga(lr: Rect2, a: float, tf: float) -> void:
	var lg: Array = perfil.LIGAS[perfil.liga_max]
	var cl := Color(lg[2])
	var nome: String = lg[1]
	caixa(lr, Color(cl, 0.08 * a), Color(cl, 0.45 * a), 1, 17, false)
	var ic := lr.position + Vector2(22, 17)
	var pousa := clampf((tf - 3.75) / 0.4, 0.0, 1.0)      # anel que abre quando o escudo grande chega
	if pousa > 0.0 and pousa < 1.0:
		draw_arc(ic, 12 + 18 * pousa, 0, TAU, 28, Color(cl, (1.0 - pousa) * 0.8 * a), 3.0, true)
	escudo(ic, 11, Color(cl, a), nome.left(1))
	var s1 := "Nova liga: " + nome
	escreve(s1, Vector2(lr.position.x + 44 + fonte.get_string_size(s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x / 2, lr.get_center().y), 20, Color(cl.lightened(0.2), a), false)
	var s2 := "+100 moedas"
	escreve(s2, Vector2(lr.end.x - 16 - fonte.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x / 2, lr.get_center().y), 16, Color(1, 0.84, 0.31, 0.75 * a), false)

## Linha do rival que esta vitória liberou: a fera dele num medalhão, que entra num pulo, e o nome.
func linha_rival(lr: Rect2, a: float, t: float, i: int) -> void:
	var rv: Dictionary = D.RIVAIS[i]
	var roxo := Color("#b77cff")
	caixa(lr, Color(roxo, 0.08 * a), Color(roxo, 0.45 * a), 1, 17, false)
	var e := clampf(t * 3.0, 0.0, 1.0)
	var sc := 0.6 + 0.4 * (1.0 - pow(1.0 - e, 3)) + 0.12 * sin(e * PI)
	var ic := lr.position + Vector2(24, 17)
	bola(ic, 19 * sc, Color(Color("#2a1a44"), a))
	draw_arc(ic, 19 * sc, 0, TAU, 28, Color(roxo, a), 2.0, true)
	var rosto: String = rv.baralho.filter(func(k): return not D.carta(k).feitico)[0]
	rosto_fera(rosto, ic + Vector2(0, -4) * sc, 40 * sc, Color(1, 1, 1, a))
	var s1: String = "Novo rival: " + rv.nome + ", " + rv.titulo
	escreve(s1, Vector2(lr.position.x + 52 + fonte.get_string_size(s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x / 2, lr.get_center().y), 18, Color(Color("#e4d2ff"), a), false)

## Fera desenhada pela parte visível da imagem, com a altura pedida e centrada em c.
func rosto_fera(chave: String, c: Vector2, alt: float, mod := Color.WHITE) -> void:
	var tx := _t("feras/" + chave)
	var u: Rect2 = Medidas.USADA[chave]
	var s := alt / maxf(1.0, u.size.y)
	draw_texture_rect_region(tx, Rect2(c - u.size * s / 2, u.size * s), u, mod)

## Subida de liga: escudo grande com raios acima do título, junto com a fanfarra; uns segundos depois ele voa
## e pousa no escudo da linha "Nova liga", que fica no painel.
func desenha_subida(c: Vector2, alvo: Vector2, tf: float) -> void:
	var e := clampf((tf - 0.9) * 3.0, 0.0, 1.0)
	var voo := clampf((tf - 3.3) / 0.45, 0.0, 1.0)
	if e <= 0.0 or voo >= 1.0: return
	var lg: Array = perfil.LIGAS[perfil.liga_max]
	var cl := Color(lg[2])
	var nome: String = lg[1]
	var n: int = premio.novas.size()
	var sub := "+100 moedas" + (" · %d feras novas" % n if n > 1 else (" · 1 fera nova" if n == 1 else ""))
	var tit := "Liga %s!" % nome
	# escudo à esquerda e o texto à direita, tudo centrado em c
	var wt := fonte_titulo.get_string_size(tit, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var ws := fonte.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var ce := Vector2(c.x - (94.0 + 18.0 + maxf(wt, ws)) / 2 + 47, c.y)
	var q := voo * voo * (3.0 - 2.0 * voo)
	var pos := ce.lerp(alvo, q)
	var pop := (0.5 + 0.5 * e) * (1.0 + 0.25 * sin(e * PI))
	var t := lerpf(40.0, 11.0, q) * pop
	for i in 12:
		var ang := tv * 0.6 + i * TAU / 12
		draw_line(pos, pos + Vector2(cos(ang), sin(ang)) * t * 2.4, Color(cl, 0.2 * e * (1.0 - q)), t * 0.45)
	escudo(pos, t, cl, nome.left(1))
	var ta := e * clampf(1.0 - voo * 3.0, 0.0, 1.0)
	if ta > 0.0:
		var tx := ce.x + 47 + 18
		escreve(tit, Vector2(tx + wt / 2, c.y - 12), 40, Color(cl.lightened(0.15), ta), true, true)
		escreve(sub, Vector2(tx + ws / 2, c.y + 26), 16, Color(1, 1, 1, 0.85 * ta))

## Selo "NOVO RIVAL!" sobre a faixa do rival que acabou de ser liberado, nos primeiros 4 segundos do lobby.
func desenha_novo_rival(faixa: Rect2) -> void:
	var d := tv - novo_rival_t
	if d < 0.0 or d > 4.0 or rival_ver != novo_rival_i: return
	var e := clampf(d / 0.25, 0.0, 1.0)
	var a := clampf((4.0 - d) / 0.4, 0.0, 1.0)
	var sc := (0.6 + 0.4 * (1.0 - pow(1.0 - e, 3))) * (1.0 + 0.06 * sin(tv * 6.0))
	draw_set_transform(faixa.position + Vector2(92, -4), -0.05, Vector2(sc, sc))
	caixa(Rect2(-100, -16, 200, 32), Color(Color("#7a3fd0"), a), Color(Color("#ffd54f"), a), 2, 16, false)
	escreve("NOVO RIVAL!", Vector2.ZERO, 22, Color(Color("#fff6d8"), a), true, true)
	draw_set_transform(Vector2.ZERO)

## Baú da vitória: pula fechado, chacoalha ao toque e abre mostrando quanto valia. tam é o lado da imagem.
func desenha_bau(c: Vector2, tam := 190.0, a := 1.0) -> void:
	var s := tam / 190.0
	var d: float = tv - bau.t0
	var pula := -absf(sin(tv * 2.6)) * 6.0 * s if bau.fase == "fechado" else 0.0
	var treme := sin(tv * 60) * 4.0 * minf(d * 2, 1.0) if bau.fase == "treme" else 0.0
	var abre := minf(1.0, d * 4) if bau.fase == "aberto" else 0.0
	var base := c + Vector2(treme, pula)
	# sombra no chão, sob os pés: o baú fechado fica mais alto na imagem que o aberto; no pulo ela encolhe
	var encolhe := 1.0 + pula / (40.0 * s)
	elipse(c + Vector2(0, 36.0 * s), 72 * s * encolhe, 14 * s * encolhe, Color(0, 0, 0, 0.35 * a))      # o baú novo tem o pé no mesmo lugar aberto e fechado
	if bau.fase == "aberto":
		for i in 16:
			var ang := i * TAU / 16 + tv * 0.5
			draw_line(base + Vector2(0, -10 * s), base + Vector2(0, -10 * s) + Vector2(cos(ang), sin(ang)) * 90 * s * abre, Color(1, 0.85, 0.4, 0.15 * abre * a), 8 * s)
	var pop := 1.0 + 0.18 * sin(minf(abre, 1.0) * PI)
	var lado := tam * pop
	var tx := _t("ui/bau_aberto" if bau.fase == "aberto" else "ui/bau")
	draw_texture_rect(tx, Rect2(base + Vector2(-lado / 2, -lado * 0.62), Vector2(lado, lado)), false, Color(1, 1, 1, a))
	if bau.fase == "aberto":
		escreve("+%d" % bau.valor, base + Vector2(0, (12 - abre * 8) * s), roundi(36 * s), Color("#fff1b0"), true, true)
