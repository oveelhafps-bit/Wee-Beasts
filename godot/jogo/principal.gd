## Wee Beasts · tela do jogo no Godot: menu dos rivais, vale, mão de cartas, efeitos e fim de partida.
## As regras ficam em regras/partida.gd e nunca leem nada daqui; esta tela só desenha a partida e manda as jogadas.
## Tudo é desenhado num _draw só, em coordenadas do vale (18 × 32 casas) convertidas para a tela por `esc`.
extends Node2D

const D := preload("res://regras/dados.gd")
const Partida := preload("res://regras/partida.gd")
const Perfil := preload("res://jogo/perfil.gd")
const Som := preload("res://jogo/som.gd")
const Medidas := preload("res://jogo/medidas.gd")      # parte visível de cada fera, para não ler a imagem de volta da placa

var TOPO := 64.0             # faixa do placar: cresce com o recorte da câmera do celular (veja mede_recorte)
var MAO := 236.0             # faixa das cartas e da essência: cresce com o que a tela perde embaixo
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
	ajusta_letras()
	RenderingServer.set_default_clear_color(Color("#0e1714"))
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS      # feras e cartas são desenhadas bem menores que a imagem: sem isso as bordas serrilham
	_disco_tx = _t("ui/disco")
	perfil = Perfil.new()
	confere_save(perfil.ARQUIVO)
	perfil.carrega()
	if perfil.leve: leveza.fixa(true)
	rival_i = maxi(0, perfil.indice_rival(perfil.rival))
	rival_ver = rival_i
	som = Som.new()
	add_child(som)
	choque = preload("res://jogo/onda.gd").new()      # onda de choque que entorta o chão, por baixo da luz
	choque.j = self
	add_child(choque)
	var luzes = preload("res://jogo/brilho.gd").new()      # luz somada por cima do vale (feitiços, tiros, fogo, cristais)
	luzes.j = self
	add_child(luzes)
	# a luz somada só desenha depois do «Vai!»: no navegador, que não guarda programa pronto, o dela seria montado ali, com a partida
	# já valendo. Um ponto que não se vê, com o mesmo material, monta esse programa agora, atrás da arte de abertura.
	var ponto := Node2D.new()
	ponto.material = luzes.material
	ponto.draw.connect(func(): ponto.draw_texture_rect(_disco_tx, Rect2(0, 0, 2, 2), false, Color(0, 0, 0, 0)))
	add_child(ponto)
	get_tree().create_timer(1.0).timeout.connect(ponto.queue_free)
	som.audio = perfil.audio
	perfil.missoes_do_dia()
	copia_save()

## As letras são feitas do tamanho que ocupam na tela (1,5 vez num celular de 1080 pontos). Cada tamanho de letra guarda folhas só dele na
## memória da placa: com 2 vezes para todo mundo elas passavam de 40 MB, mais que todas as cartas e feras da partida.
var _nitidez := 0.0
func ajusta_letras() -> void:
	var quer := clampf(ceilf(get_viewport().get_final_transform().x.x * 4.0 - 0.01) / 4.0, 1.0, 2.0)
	if quer == _nitidez: return
	_nitidez = quer
	for x: Font in [fonte, fonte_texto, fonte_titulo]:
		while x is FontVariation: x = x.base_font
		x.oversampling = quer
	solta_letras()      # as folhas do tamanho de antes

## Joga fora as folhas de letras já feitas (cada tamanho usado guarda pelo menos uma): a tela nova refaz só as que usa. Só com a fenda
## fechada, entre o lobby e a partida; nas trocas de aba o jogador veria as letras sendo refeitas.
func solta_letras() -> void:
	for x: Font in [fonte, fonte_texto, fonte_titulo]:
		while x is FontVariation: x = x.base_font
		for i in x.get_cache_count(): x.clear_size_cache(i)

## Confere o save antes de o perfil ler. Se ele estragou (o celular apagou no meio da gravação), volta a cópia do fim da última partida;
## se um campo veio com o tipo errado, ele sai do arquivo e o perfil usa o valor de começo, em vez de parar no meio da leitura.
static func confere_save(arq: String) -> void:
	if not FileAccess.file_exists(arq): return
	var s = _le_save(arq)
	var como_veio := JSON.stringify(s)
	if s == null: s = _le_save(arq + ".copia")
	if s == null:      # nem a cópia serve: guarda o que sobrou com outro nome e começa de novo
		DirAccess.rename_absolute(arq, arq + ".estragado"); return
	var numero := func(v) -> bool: return (v is float or v is int) and absf(v) < 1e9
	var texto_so := func(v) -> bool: return v is String
	var sim_nao := func(v) -> bool: return v is bool
	var missao := func(m) -> bool: return m is Dictionary and numero.call(m.get("prog")) and m.get("ok") is bool
	for k in ["audio", "v", "d", "e", "seq", "moedas", "trofeus", "ligaMax"]:
		if not numero.call(s.get(k)): s.erase(k)
	if not s.get("rival") is String: s.erase("rival")
	for k in ["tutor", "vibrar", "leve"]:
		if not s.get(k) is bool: s.erase(k)
	for q in [["baralho", texto_so], ["novas", texto_so]]:
		if s.get(q[0]) is Array: s[q[0]] = s[q[0]].filter(q[1])
		else: s.erase(q[0])
	for q in [["venceu", sim_nao], ["niveis", numero]]:
		if not s.get(q[0]) is Dictionary: s.erase(q[0]); continue
		for k in s[q[0]].keys():
			if not q[1].call(s[q[0]][k]): s[q[0]].erase(k)
	var ms = s.get("missoes")
	if not (ms is Dictionary and ms.get("dia") is String and ms.get("lista") is Array and ms.lista.all(missao)): s.erase("missoes")      # o dia é sorteado de novo
	if JSON.stringify(s) != como_veio:
		var f := FileAccess.open(arq, FileAccess.WRITE)
		if f != null: f.store_string(JSON.stringify(s))

static func _le_save(arq: String):
	var j := JSON.new()      # o parse_string reclamaria do arquivo estragado
	return j.data if FileAccess.file_exists(arq) and j.parse(FileAccess.get_file_as_string(arq)) == OK and j.data is Dictionary else null

## Uma cópia do save que abriu bem ou da partida que acabou de ser paga: gravar os dois nunca coincide, então um deles sempre está inteiro.
func copia_save() -> void:
	if _le_save(perfil.ARQUIVO) != null: DirAccess.copy_absolute(perfil.ARQUIVO, perfil.ARQUIVO + ".copia")

## Fonte da pasta fontes/, com a fonte do Godot por trás para os sinais que ela não tem (★ ✓ ▲ ◆).
func _fonte(nome: String) -> Font:
	var f: FontFile = load("res://fontes/" + nome + ".ttf")
	f.fallbacks = [ThemeDB.fallback_font]
	# letras em posição inteira: com a tela encolhida, a posição fracionada abria buracos no meio das palavras
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED      # a nitidez de cada letra quem escolhe é nitidez(), na hora de escrever
	if not nome.begins_with("Alegreya"): return f
	var v := FontVariation.new()      # o espaço da Alegreya é estreito: em letra miúda, no celular, as palavras grudavam
	v.base_font = f
	v.spacing_space = 2
	if nome.ends_with("Regular"): v.spacing_bottom = 2      # e um respiro entre as linhas das frases
	return v

## Imagem de arte/, guardada depois da primeira vez. A que já foi pedida a outra linha de execução (veja aquece) só é buscada.
func _t(caminho: String) -> Texture2D:
	var t: Texture2D = tex.get(caminho)
	if t == null:
		var arq := "res://arte/" + caminho + ".png"
		t = ResourceLoader.load_threaded_get(arq) if _vindo.erase(caminho) else load(arq)
		if t == null:      # arquivo que falta ou estragou: a tela segue sem essa imagem, em vez de reclamar a cada quadro
			t = ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
			t.set_size_override(Vector2i(256, 256))
		tex[caminho] = t
	return t

## Imagens que vão fazer falta daqui a pouco entram aos poucos, antes da hora. No aplicativo e no PC outra linha de execução abre cada
## uma e aqui só chega pronta; no navegador, que não tem outra linha, entra uma por vez, com um descanso do mesmo tamanho entre duas.
var aquecer: Array = []              # nomes, da última para a primeira a entrar
var com_linhas := OS.has_feature("threads")
var _vindo := {}                     # pedidas à outra linha e ainda não buscadas
var _descansa := 0                   # até quando (us) a próxima espera
func aquece() -> void:
	if com_linhas:
		for k: String in _vindo:
			if ResourceLoader.load_threaded_get_status("res://arte/" + k + ".png") != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				_t(k); break      # uma por quadro: mandar para a placa também custa
		while _vindo.size() < 3 and not aquecer.is_empty(): _pede(aquecer.pop_back())
		return
	while not aquecer.is_empty() and tex.has(aquecer[-1]): aquecer.pop_back()
	var agora := Time.get_ticks_usec()
	if aquecer.is_empty() or agora < _descansa: return
	var valendo: bool = tela == "partida" and contagem <= 0.0 and p.fim == null
	if valendo and p.unid.size() > 6 and p.resta > 15.0: return      # no meio da briga não: espera o vale acalmar
	_t(aquecer.pop_back())
	var fim := Time.get_ticks_usec()
	_descansa = fim + (1000000 if valendo else fim - agora)

func _pede(k: String) -> void:
	if not tex.has(k) and not _vindo.has(k) and ResourceLoader.load_threaded_request("res://arte/" + k + ".png") == OK: _vindo[k] = true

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
	zera_mao()
	premio = {}; bau = {}; ultimo_tic = 99; voos.clear(); alerta_totem.clear(); ult_apanhou.clear(); golpes.clear(); congela.clear()
	dicas = {}
	contagem = 3.0; vai = 0.0; baloes = [{}, {}]; menu_reacao = false; reacao_cd = 0.0
	prepara_imagens()
	# o que é só dos menus não fica na placa durante a partida; na volta, entra de novo com a fenda fechada. Na tela de um celular de verdade
	# (1080 × 2400) são uns 30 MB: cada carta pronta custa o dobro da imagem dela, porque leva junto uma de profundidade
	for l: String in _lugares.keys():
		if l.begins_with("baralho ") or l.begins_with("liga ") or l.begins_with("regra ") or l == "ficha": solta_lugar(l)
	for k: String in tex.keys():
		if k.begins_with("palcos/") or k == "marca/logo": tex.erase(k)
	solta_letras()      # as letras do Baralho, das Ligas, do Guia e do painel do fim também não ficam
	som.toca("tic"); som.toca("chega")
	acum = 0.0; pausa = false; sel = -1; arrasta = false
	textos.clear(); parts.clear(); fx.clear(); recuo.clear(); forte_cd.clear(); dano_acum.clear(); dano_cd.clear(); feed = {}

const PECA_DE := {"geiser": "jato", "trovoada": "raio", "enraizar": "raiz", "maremoto": "onda"}      # imagem de cada feitiço
const Quadros := preload("res://jogo/quadros.gd")      # recortes da animação das feras, feitos por ferramentas/animacoes.py
var poses := {}                # id da fera -> Pose (veja desenha_unid)
func prepara_imagens() -> void:
	var est: String = "estruturas/" + p.rival.tema + "_"
	# do que aparece primeiro ao que só faz falta no fim: a arena, a sua mão, a fera da apresentação, as folhas de animação (as das gigantes,
	# que pesam mais, antes) e o resto
	var l := ["fundos/" + p.rival.tema, est + "totem0_costas", est + "totem1", est + "coracao0", est + "coracao1"]
	for k: String in p.maos[0].mao + [p.maos[0].prox]: l.append("cartas/" + k)
	for k: String in p.rival.baralho:
		if not D.carta(k).feitico:
			l.append("feras/" + k); break
	var folhas := []
	var resto := []
	for lado in 2:
		for k: String in p.baralhos[lado]:
			var c := D.carta(k)
			resto.append("cartas/" + k)      # as do rival aparecem na miniatura da última jogada
			if PECA_DE.has(k): resto.append("efeitos/" + PECA_DE[k])
			if c.feitico: continue
			for f: String in [k, c.divide, c.gera]:
				if f != "": folhas.append([D.carta(f).r, Quadros.folha(f + ("_costas" if lado == 0 else ""))])      # a folha de animação vista deste lado
			if lado == 0: resto.append("feras/" + k + "_costas")      # a imagem parada é a da mira
	folhas.sort_custom(func(a, b): return a[0] > b[0])
	l += folhas.map(func(f): return f[1]) + resto
	for q in ["totem0_rachado_costas", "totem1_rachado", "totem0_caido", "totem1_caido", "coracao0_rachado", "coracao1_rachado", "coracao0_caido", "coracao1_caido"]:
		l.append(est + q)
	l.append("arena/ponte_raizes")
	poses.clear()
	for k: String in tex.keys():      # o que é só do lobby (palco, logotipo, feras grandes, cartas de fora) sai da memória da placa
		if not k in l and not k in ["ui/disco", "ui/botao", "ui/barra_topo", "ui/capsula", "ui/painel_face", "ui/painel_aro", "ui/medalha", "ui/emotes", "arena/cristal_mare"]: tex.erase(k)      # a barra do alto fica (1 MB): abrir as duas peças na volta ao lobby engasgava a fenda
	queue_redraw()      # o desenho guardado ainda aponta para as imagens soltas: refaz neste quadro, mesmo com o _process parado por um teste
	_fim_quente = false
	aquecer = l.filter(func(q): return not tex.has(q))
	aquecer.reverse()
	if com_linhas:
		for i in mini(5, aquecer.size()): _pede(aquecer.pop_back())
	else:
		var ate := Time.get_ticks_usec() + 600000      # a fenda está fechada: o grosso entra já, sem ninguém ver
		while not aquecer.is_empty() and Time.get_ticks_usec() < ate: _t(aquecer.pop_back())

## As feras grandes e o baú do painel do fim entram no último minuto, ou quando um Coração já está por um fio: assim o tombo dele não engasga.
var _fim_quente := false
func aquece_fim() -> void:
	_fim_quente = true
	for v in 2:      # a mesma escolha de festa_do_fim(), para os dois resultados
		var l: Array = p.baralhos[v].filter(func(k): return not D.carta(k).feitico)
		l.sort_custom(func(a, b): return p.stats.uso[v].get(a, 0) > p.stats.uso[v].get(b, 0))
		for k: String in l.slice(0, 3 if v == 0 else 1): aquecer.append(arte_fera(k))
	aquecer.append_array(["ui/bau", "ui/bau_aberto"])

func avisa(titulo: String, sub: String, dur: float) -> void:
	aviso = {"titulo": titulo, "sub": sub, "t": dur, "max": dur}

## O que só interessa no navegador, nos primeiros segundos: a página tira a arte da abertura quando o lobby já está desenhado (o primeiro
## quadro carrega ele inteiro) e, no celular de tela de 120 Hz, o jogo fica em 60 quadros, como no aplicativo: o dobro só esquentava o aparelho.
var _quadros := 0 if OS.has_feature("web") else -1
var _ritmo := 0.02
func acerta_pagina(delta: float) -> void:
	_quadros += 1
	if _quadros == 3: JavaScriptBridge.eval("window.vale_pronto && window.vale_pronto()", true)
	if _quadros < 60: return      # a carga do lobby ainda bagunça o ritmo
	_ritmo = lerpf(_ritmo, delta, 0.05)
	if _quadros > 200:
		if _ritmo < 0.0095 and (OS.has_feature("web_android") or OS.has_feature("web_ios")): Engine.max_fps = 60
		_quadros = -1

## No navegador, a página troca o jogo por uma versão nova quando ele está no lobby, sem nada aberto por cima, e o jogador longe
## (atualiza() em web/casca.html). Ela precisa saber quando é isso: o aviso vai a cada mudança, não a cada quadro.
var _na_pagina := OS.has_feature("web")
var _pagina_calma := false
func _avisa_pagina() -> void:
	var calma := tela == "menu" and not ajustes and not fenda_fecha and revela.is_empty()
	if calma == _pagina_calma: return
	_pagina_calma = calma
	JavaScriptBridge.eval("window.vale_tela && window.vale_tela('%s')" % ("menu" if calma else "ocupado"), true)

var _p_medida = null      # a partida que a qualidade automática está medindo
func _process(delta: float) -> void:
	if p != _p_medida:
		_p_medida = p
		if p != null: leveza.nova_partida()      # devolve um degrau do que a partida passada cortou
	if tela == "partida" and p != null and p.fim == null and not pausa and contagem <= 0: leveza.mede(delta)
	if _na_pagina: _avisa_pagina()
	delta = minf(delta, 0.1)
	tv += delta
	if _quadros >= 0: acerta_pagina(delta)
	ajusta_letras()
	var vs := area_jogo()
	acerta_margens(vs)
	var alto := vs.y - TOPO - MAO
	esc = minf(vs.x / D.W, alto / D.H)
	ori = Vector2((vs.x - D.W * esc) / 2, TOPO + (alto - D.H * esc) / 2)
	aquece()
	if tela == "menu" and not revela.is_empty() and perfil.novas.size() > 1 and revela.v0 >= 0.0 and tv - revela.v0 > 1.2 and aquecer.is_empty():
		for k in ["feras/g/" + perfil.novas[1], "cartas/" + perfil.novas[1]]:      # a próxima carta nova entra enquanto esta está parada
			if not tex.has(k) and not _vindo.has(k) and not (k.begins_with("feras") and D.carta(perfil.novas[1]).feitico): aquecer.append(k)
	if tela == "partida" and not pausa and p != null:
		if contagem > 0:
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
				copia_save()
				final_t = 1.0 if p.fim.motivo == "desistiu" else 1.6
				sel = -1; arrasta = false; menu_reacao = false
				var cab := cabeca_final()
				var dur := final_t - (0.325 if final_t > 1.1 else 0.0)    # a câmera lenta também segura o relógio da faixa
				aviso = {"titulo": cab[0], "sub": cab[1], "t": dur, "max": dur + 0.2, "fim": true}
				som.silencia(final_t + 2.8)
				aquecer = festa_do_fim().map(func(k): return arte_fera(k))      # quase sempre já estão prontas (aquece_fim)
				if premio.bau > 0: aquecer.append_array(["ui/bau", "ui/bau_aberto"])
			final_t -= delta
			if final_t <= 0.0: abre_fim()
		else:
			if not _fim_quente and (p.resta < 45.0 or p.estr.any(func(s): return s.tipo == "coracao" and s.hp < s.hpMax * 0.4)): aquece_fim()
			var seg := ceili(p.resta)
			if seg > 10: ultimo_tic = 99
			elif seg > 0 and seg != ultimo_tic:
				ultimo_tic = seg; som.toca("tic")
	if pausa:      # por qualquer caminho (II, Esc, P, voltar, perder o foco): larga a carta arrastada e fecha as reações
		arrasta = false; menu_reacao = false
	else: sair_conf = false
	if pausa and tela == "partida" and p != null and p.fim != null: pausa = false    # o final da partida não pausa
	som.ajusta_musica(tela == "partida" and p != null and p.fase != "partida", delta, pausa)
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
	if what in [NOTIFICATION_READY, NOTIFICATION_WM_SIZE_CHANGED, NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN]:
		mede_recorte()
		if what != NOTIFICATION_WM_SIZE_CHANGED:      # o Android só diz onde está a câmera um pouco depois de a janela abrir
			for seg: float in [0.3, 1.5]: get_tree().create_timer(seg).timeout.connect(mede_recorte)
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: volta()

## Voltar do Android (e Esc, fora da partida): fecha o que estiver por cima ou volta para o lobby. No lobby, duas vezes seguidas fecham o
## aplicativo, como nos outros jogos do celular.
func volta(tecla := false) -> void:
	if fenda_fecha: return
	if ajustes: fecha_ajustes()
	elif tela == "menu":
		if not revela.is_empty(): toca_revela()
		elif tecla: pass
		elif tv - sair_t < 2.0: get_tree().quit()
		else: sair_t = tv
	elif tela == "partida":
		if sair_conf: sair_conf = false      # na pergunta de desistir, voltar só fecha a pergunta
		elif p == null or p.fim == null: pausa = not pausa     # no final da partida, espera o painel
	elif tela == "fim":
		if tv - fim_t0 > 0.6: sai_do_fim()     # a mesma folga dos botões do painel
	elif not festa_nv.is_empty(): pula_festa_nv(0.0)
	else:
		vai_menu(); som.toca("clique")

## Recorte da câmera e cantos redondos do celular: quanto a tela perde em cima e embaixo, em unidades do jogo. No PC e no navegador é
## sempre 0 (lá a janela já começa fora do recorte). O fundo de cada tela vai até a beirada; o que se lê e se toca fica fora do recorte.
## Para ver no PC: -- recuo=80,40 (pixels da janela perdidos em cima e embaixo) e -- celular (mostra o que só o celular tem).
var rec_c := 0.0
var rec_b := 0.0
var BARRA := 88.0                    # a barra do alto dos menus, com o recorte
var recuo_px := Vector2(-1, -1)      # recorte de mentira, para os testes
var escala_px := 1.0                 # pixels da tela por unidade do jogo
var sair_t := -9.0                   # quando apertou voltar no lobby (o aviso de sair aparece)
func mede_recorte() -> void:
	if not is_inside_tree(): return
	for s in OS.get_cmdline_user_args():
		if recuo_px.x < 0.0 and s.begins_with("recuo="): recuo_px = Vector2(float(s.get_slice("=", 1).get_slice(",", 0)), float(s.get_slice(",", 1)))
	var vs := area_jogo()
	var px := Vector2.ZERO
	var minimo := Vector2.ZERO
	if recuo_px.x >= 0.0: px = recuo_px
	elif OS.has_feature("mobile"):
		var livre := DisplayServer.get_display_safe_area()
		if livre.has_area(): px = Vector2(maxf(0.0, livre.position.y), maxf(0.0, DisplayServer.window_get_size().y - livre.end.y))
		if vs.y > vs.x * 1.9: minimo = Vector2(10, 14)      # tela comprida tem cantos redondos, que o aparelho não conta como recorte
	escala_px = get_viewport().get_final_transform().x.x
	var u := px / escala_px      # pixels da tela em unidades do jogo
	rec_c = clampf(u.x, minimo.x, 140.0)      # com limite, para uma medida errada do aparelho não espremer a tela
	rec_b = clampf(u.y, minimo.y, 90.0)
	TOPO = 64.0 + rec_c
	MAO = 236.0 + rec_b
	BARRA = 88.0 + rec_c
	ABAS = 104.0 + rec_b

## O jogo é em pé. Numa janela mais larga que ele (PC, navegador, tablet deitado) ele ocupa uma coluna no meio, com a largura que a altura
## deixa (9 por 16), e tudo é desenhado e tocado dentro dela: é o tamanho que as telas usam no lugar do da janela.
func area_jogo() -> Vector2:
	var vs := get_viewport_rect().size
	return Vector2(minf(vs.x, vs.y * 0.5625), vs.y)

## O que sobra dos dois lados da coluna mostra o cenário do rival, escuro e fora de foco, com um friso na beirada, em vez de faixas pretas.
## Fica por cima de tudo, para o que passa da beirada da coluna (o vale, as cartas que voam, a fenda) não aparecer ali. No celular em pé
## não sobra nada e isto nem é criado.
const MARGEM_FOCO := """
shader_type canvas_item;
uniform float raio = 0.022;
varying vec4 cor;
void vertex() { cor = COLOR; }      // no fragment, COLOR já vem multiplicada pela imagem nítida
void fragment() {
	vec4 soma = vec4(0.0);
	for (int i = 0; i < 20; i++) {
		float a = float(i) * 2.39996;
		soma += texture(TEXTURE, UV + vec2(cos(a), sin(a)) * raio * sqrt((float(i) + 0.5) / 20.0));
	}
	COLOR = soma / 20.0 * cor;
}
"""
const MARGEM_TEMA := {"vale": Color("#1d3a30"), "vulcao": Color("#3a2019"), "pantano": Color("#27351f"), "neve": Color("#22344a")}      # a cor de cada arena, já escura
var margens: Node2D
var _margens_d := []                 # o que as margens mostram agora: [tamanho, sobra, imagem, nível de leveza]
var _margens_foco: ShaderMaterial
var _margens_tx: Texture2D           # a imagem que o desenho guardado das margens usa: fica segura aqui até ele ser refeito, mesmo que a tela a solte
func acerta_margens(vs: Vector2) -> void:
	var sobra := (get_viewport_rect().size.x - vs.x) / 2.0
	position.x = roundf(sobra) if sobra >= 1.0 else 0.0
	if sobra < 1.0:
		if margens != null: margens.visible = false
		return
	if margens == null:
		margens = Node2D.new()
		margens.z_index = 60      # acima da fenda
		margens.texture_filter = TEXTURE_FILTER_LINEAR
		margens.draw.connect(desenha_margens)
		add_child(margens)
		_margens_foco = ShaderMaterial.new()
		_margens_foco.shader = Shader.new(); _margens_foco.shader.code = MARGEM_FOCO
	margens.visible = true
	margens.modulate = Color(0.55, 0.55, 0.6) if ajustes or tela == "fim" or (pausa and tela == "partida") else Color.WHITE      # a coluna escureceu atrás de um painel: as margens também
	var arte: String = "fundos/" + (p.rival.tema if p.rival != null else "vale") if p != null and tela in ["partida", "fim"] else "palcos/" + D.RIVAIS[rival_ver].tema
	if not tex.has(arte): arte = ""      # ainda não chegou (ou a tela de agora não usa): só o fundo escuro, sem carregar nada a mais
	var d := [vs, sobra, arte, leveza.nivel]
	if d == _margens_d: return
	_margens_d = d
	margens.material = _margens_foco if leveza.nivel == 0 else null      # o fora de foco lê a imagem 20 vezes por ponto: só na qualidade cheia
	margens.queue_redraw()

func desenha_margens() -> void:
	var vs: Vector2 = _margens_d[0]
	var sobra: float = _margens_d[1] + 2.0
	var larg := vs.x + sobra * 2.0
	var tx: Texture2D = tex.get(_margens_d[2])
	_margens_tx = tx
	for lado in 2:
		var s := -1.0 if lado == 0 else 1.0
		var x0 := -sobra if lado == 0 else vs.x
		var r := Rect2(x0, 0, sobra, vs.y)
		margens.draw_rect(r, Color("#0b1412"))
		if _margens_d[3] > 0:      # sem o fora de foco a imagem nítida parecia um segundo vale ao lado do de verdade: só um degradê escuro na cor do tema
			var tema: Color = MARGEM_TEMA.get(String(_margens_d[2]).get_file(), MARGEM_TEMA.vale)
			var x1 := x0 + sobra
			margens.draw_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x1, 0), Vector2(x1, vs.y), Vector2(x0, vs.y)]), PackedColorArray([tema, tema, Color("#0b1412"), Color("#0b1412")]))
		elif tx != null:      # a imagem cobre a janela inteira sem esticar; cada margem mostra o pedaço dela
			var tz := tx.get_size()
			var w := minf(tz.x, tz.y * larg / vs.y)
			var h := minf(tz.y, tz.x * vs.y / larg)
			margens.draw_texture_rect_region(tx, r, Rect2((tz.x - w) / 2 + w * (x0 + sobra) / larg, (tz.y - h) / 2, w * sobra / larg, h), Color(0.36, 0.39, 0.44))
		# escurece para a beirada da janela e faz sombra ao pé da coluna, que fica na frente
		var beira := vs.x / 2 + s * vs.x / 2      # a beirada da coluna deste lado
		var fora := beira + s * sobra
		var perto := beira + s * minf(sobra, 150.0)
		var preto := Color(0.02, 0.04, 0.05)
		margens.draw_polygon(PackedVector2Array([Vector2(beira, 0), Vector2(fora, 0), Vector2(fora, vs.y), Vector2(beira, vs.y)]), PackedColorArray([Color(preto, 0.0), Color(preto, 0.6), Color(preto, 0.6), Color(preto, 0.0)]))
		margens.draw_polygon(PackedVector2Array([Vector2(beira, 0), Vector2(perto, 0), Vector2(perto, vs.y), Vector2(beira, vs.y)]), PackedColorArray([Color(preto, 0.75), Color(preto, 0.0), Color(preto, 0.0), Color(preto, 0.75)]))
		# friso: a pedra escura e o filete dourado das cartas
		margens.draw_rect(Rect2(beira if lado == 1 else beira - 7, 0, 7, vs.y), Color("#08090c"))
		margens.draw_rect(Rect2(beira + s * 3 - 1, 0, 2, vs.y), Color("#c9a24e", 0.75))

## Celular ou tablet, no aplicativo ou no navegador (com "celular" depois de --, o PC finge que é um).
var _e_celular := -1
func celular() -> bool:
	if _e_celular < 0:
		_e_celular = int(OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") or "celular" in OS.get_cmdline_user_args())
	return _e_celular == 1

## A partida anda 30 passos por segundo; a tela, 60 ou mais. Cada fera e cada tiro é desenhado entre onde estava antes do
## último passo e onde está agora, para andar liso em vez de pular de passo em passo (só na tela: a partida não muda).
var quadro := 1.0             # quanto do próximo passo já passou (0 a 1)
## Ganchos entre a animação das feras (desenha_unid) e o impacto dos golpes (le_eventos e efeitos):
var golpes := {}              # id da fera -> tv do último golpe ou tiro dela (a pose de golpe começa aqui)
var congela := {}             # id da fera -> tv até quando a pose dela fica parada (o tranco de um golpe forte)
func vis(o: Dictionary) -> Vector2:
	var v := Vector2(lerpf(o.get("ix", o.x), o.x, quadro), lerpf(o.get("iy", o.y), o.y, quadro))
	if not imp_leva.is_empty() and imp_leva.has(o.get("id", 0)): v += imp_leva[o.id].v      # no meio do Maremoto (veja imp_arrasta)
	return v

func w2s(x: float, y: float) -> Vector2:
	return ori + Vector2(x, y) * esc

func s2w(v: Vector2) -> Vector2:
	return (v - ori) / esc

# ---------- o que a partida conta, virando imagem ----------
var fase_t := 0.0                    # a maré acabou de virar (maré alta ou último fôlego): a borda do vale acende na cor da fase
var fase_cor := Color.WHITE
const FASE_DUR := 1.5
var alarme_t := 0.0                  # o seu Coração acabou de apanhar: a borda do vale acende em vermelho
var cristal := Vector2(9, 16)        # onde está o cristal da maré no vale (desliza para o lado quando a ponte sobe)
var imp_golpe := {}                  # o "corte" que acabou de sair: os danos seguintes são dele, até o do alvo principal, que a partida manda por último
var imp_feitico := {}                # idem para o feitiço que acabou de cair
var imp_ult := {}                    # quem levou o último dano: diz a altura do acerto e de onde sai cada pulo do choque em cadeia
var imp_elos := 0                    # pulos do choque neste passo: cada um estala um instante depois do outro
var imp_elo_de := {}                 # quem está na ponta de onde sai o próximo pulo
var imp_vida := {}                   # id -> vida da fera na última olhada (a partida avisa quem foi curada, mas não de quanto)
const IMP_LUZ := 0.12                # quanto dura o clarão no corpo de quem apanhou
var imp_luzes := {}                  # id da fera ou da peça -> Vector2(quando acendeu, força de 0 a 1)
const IMP_CRISTAL := 2.25            # altura do cristal no alto dos totens e Corações, de onde os tiros deles saem
const IMP_CURA := Color("#9dffb0")
## Acende e amassa o corpo na medida do golpe: 42 de dano numa Fagulha acende inteira, num Pedregão mal se nota. Golpes miúdos em fila não
## acendem de novo antes de 0,28 s: um tanque cercado piscava branco sem parar.
func imp_acende(a: Dictionary, valor: float, tranco: bool) -> void:
	var f := clampf(0.16 + 4.0 * valor / a.hpMax + (0.3 if tranco else 0.0), 0.0, 1.0)
	var q: Vector2 = imp_luzes.get(a.id, Vector2(-9, 0))
	if tv - q.x < 0.28 and tv >= q.x and f < q.y * 1.4: return
	imp_luzes[a.id] = Vector2(tv, f)

## Quanto o corpo está aceso agora, de 0 a 1 (dura: em quanto tempo apaga).
func clarao(id: int, dura := IMP_LUZ) -> float:
	var q: Vector2 = imp_luzes.get(id, Vector2(-9, 0))
	return q.y * clampf(1.0 - (tv - q.x) / dura, 0.0, 1.0)

var imp_partida := 0                 # de que partida são as listas guardadas por id (os números das feras recomeçam a cada uma)
func le_eventos() -> void:
	if p.get_instance_id() != imp_partida:
		imp_partida = p.get_instance_id(); imp_fim_t = -9.0; forte_em = -9.0; fase_t = 0.0
		for l: Dictionary in [imp_luzes, imp_num, imp_vida, imp_tranco, imp_leva, forte_ja, transp]: l.clear()
		casco_ja.clear(); barra_desce.clear()
	imp_golpe = {}; imp_feitico = {}; imp_ult = {}; imp_elos = 0; imp_elo_de = {}; imp_por = -1
	for e in p.eventos:
		som_do_evento(e)
		match e.tipo:
			"dano":
				var a: Dictionary = e.alvo
				imp_acende(a, e.valor, e.forte or (not imp_golpe.is_empty() and imp_peso(imp_golpe.de) == 2))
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
					imp_na_pedra(e)
				else: imp_na_fera(e)
				if e.forte and forte_cd.get(a.id, 0.0) <= 0:      # a palavra "Forte!" sai junto do número (veja imp_conta)
					if a.lado == 1: dica("forte", e.el, a.el)
					forte_cd[a.id] = 1.0
				imp_ult = a
				if not imp_golpe.is_empty() and a.id == imp_golpe.alvo.id: imp_golpe = {}
			"morte":
				var a: Dictionary = e.alvo
				var por: String = imp_feitico.chave if a.id == imp_por and not a.predio else ""
				var dur: float = IMP_QUEDA.get(por, 0.55)
				fx.append({"tipo": "morte", "chave": a.chave, "x": a.x, "y": a.y, "r": a.r, "voa": a.voa, "predio": a.predio, "lado": a.lado, "id": a.id, "el": a.el, "t": dur, "max": dur, "por": por,
					"cima": por != "" and por != "enraizar", "leva": Vector2(a.get("ix", a.x) - a.x, a.get("iy", a.y) - a.y) if por == "maremoto" else Vector2.ZERO})
				if por == "maremoto":      # se desfaz onde a onda pegou, e não onde ela larga
					var b := a.duplicate(); b.x += fx[-1].leva.x; b.y += fx[-1].leva.y
					imp_morte(b)
				else: imp_morte(a)
			"queda":
				var a: Dictionary = e.alvo
				var cor: Color = D.COR.luar if a.lado == 0 else D.COR.ocaso
				var pedra := imp_terra(1)
				imp_marca("rachadura1", a.x, a.y + 0.5, 3.6, 4.6, 3.0, Color.WHITE, 0.5)
				imp_folha("poeira", a.x, a.y + 0.4, 6.6, 0.9, imp_terra(0), true)
				imp_solta("lasca", a.x, a.y - 0.8, a.y + 1.0, 18, 6.0, Vector2.ZERO, pedra, 1.9)
				imp_solta("lasca", a.x, a.y - 1.8, a.y + 0.8, 12, 5.5, Vector2.ZERO, cor, 1.2)      # o cristal dele também se parte
				for i in 4:      # quatro estouros de pó, um atrás do outro, do pé até o alto
					var po := imp_folha("fumaca", a.x + [0.0, -0.95, 0.95, 0.1][i], a.y + [-0.6, -0.1, 0.0, -1.7][i], [3.4, 2.5, 2.7, 2.6][i], 0.75, imp_terra(0))
					po.t += 0.07 * i
				anel(a.x, a.y, 0.5, 4.2, cor, 0.7); treme(0.9)
				anel(a.x, a.y, 0.4, 6.0, Color(1, 1, 1, 0.6), 0.8)
				acende_luz(a.x, a.y - 1.2, 2.0, 5.6, Color(cor.lightened(0.3), 0.62), 0.7, 1.0, 0.0, 12)
				acende_luz(a.x, a.y - 1.2, 1.0, 2.4, Color(1, 0.98, 0.9, 0.5), 0.24)
				acende_luz(a.x, a.y - 3.2, 0.9, 0.35, Color(cor.lightened(0.5), 0.6), 0.55, 6.0)      # a coluna do cristal que se parte
				for i in 7:      # fagulhas do cristal subindo
					acende_luz(a.x + sin(i * 2.4) * 1.3, a.y - 1.4 - 0.5 * i, 0.3, 0.12, Color(cor.lightened(0.55), 0.8), 0.5 + 0.06 * i, 1.0, 0.08 + 0.07 * i)
				# a peça rachada desaba no lugar (afunda, tomba e some sobre o entulho) em vez de sumir de um quadro para o outro;
				# o y um tico maior faz ela ser desenhada por cima do entulho
				var rachado: String = a.tipo + str(a.lado) + "_rachado" + ("_costas" if a.tipo == "totem" and a.lado == 0 else "")
				fx.append({"tipo": "desaba", "nome": rachado, "totem": a.tipo == "totem", "x": a.x, "y": a.y + 0.01, "id": a.id, "t": 0.5, "max": 0.5})
				if a.tipo == "coracao":
					# o Coração se parte: estilhaços de cristal, anel branco, tremor forte e um clarão no vale
					faisca(a.x, a.y - 1.2, cor, 40, 6.0, "lasca")
					imp_folha("fumaca", a.x, a.y - 1.3, 5.2, 0.9, cor.lightened(0.45))
					anel(a.x, a.y, 0.5, 7.5, Color.WHITE, 1.0)
					treme(1.0)
					fx.append({"tipo": "clarao", "t": 0.35, "max": 0.35})
					acende_luz(a.x, a.y - 1.3, 3.0, 10.5, Color(cor.lightened(0.25), 0.55), 1.1, 1.0, 0.0, 18)
					acende_luz(a.x, a.y - 1.3, 1.6, 4.0, Color(1, 1, 1, 0.4), 0.35)
				if p.fim == null and a.tipo == "totem":
					if a.lado == 1: avisa("Totem do rival caiu", "Agora você pode chamar feras naquele flanco", 3.2)
					else: avisa("Você perdeu um totem", "O rival ganhou espaço no seu flanco", 3.2)
					var essa = p
					var fala: String = "Grrr!" if a.lado == 1 else "Haha!"
					get_tree().create_timer(1.1).timeout.connect(func(): if p == essa and p.fim == null and tela == "partida": balao(1, fala))
			"invoca":
				fx.append({"tipo": "invoca", "x": e.x, "y": e.y, "cor": D.COR[e.el], "t": 0.7, "max": 0.7})
				acende_luz(e.x, e.y - 1.3, 0.55, 0.22, Color((D.COR[e.el] as Color).lightened(0.4), 0.55), 0.45, 4.2)
				acende_luz(e.x, e.y, 0.5, 1.5, Color((D.COR[e.el] as Color).lightened(0.3), 0.45), 0.4, 0.55)
			"anel":
				anel(e.x, e.y, e.r0, e.r1, D.COR[e.el], e.dur)
			"pouso": imp_pouso(e.de)
			"corte":
				golpes[e.de.id] = tv
				imp_golpe = e
				imp_pancada(e.de, e.alvo)
			"tiro":
				golpes[e.de.id] = tv
				imp_disparo(e.de)
			"tiro_estr":
				# totem ou Coração atirando: um clarão rápido no cristal, apontado para o alvo
				var s: Dictionary = e.de
				var d := Vector2(s.alvo.x - s.x, s.alvo.y - s.y + 2.0).normalized() if s.alvo != null else Vector2.UP
				imp_fx("boca", s.x + d.x * 0.35, s.y - IMP_CRISTAL + d.y * 0.35, 0.5, 0.95, 0.13, cor_el("", s.lado).lightened(0.4), d.angle())
			"estouro": imp_estouro(e)
			"acerto": imp_acerto(e)
			"elo": imp_elo(e)
			"cura":
				var a: Dictionary = e.alvo
				var magia: bool = imp_feitico.get("chave", "") == "seiva" and a.lado == imp_feitico.lado
				parts.append({"x": a.x + randf_range(-0.3, 0.3) * a.r, "y": a.y - a.r, "vx": randf_range(-0.2, 0.2), "vy": -1.7, "t": 0.8, "max": 0.8, "cor": Color.WHITE, "r": 0.2, "f": "mais", "g": 0.0, "gi": 0.0, "p": 0.0, "at": 0.6, "ch": INF})
				if magia: fx.append({"tipo": "luz", "u": a, "cor": IMP_CURA, "t": 0.35, "max": 0.35})
				imp_conta(a, a.hp - float(imp_vida.get(a.id, a.hp)), IMP_CURA, magia, false, true)
				imp_vida[a.id] = a.hp
			"feitico":
				imp_feitico = e; imp_golpe = {}
				imp_magia(e)
				if e.chave == "maremoto": imp_arrasta(e)
			"alto": imp_alto(e)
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
				# a virada se vê no vale, e não só na faixa: a borda acende, o chão treme de leve e a luz corre de onde a fase nasce
				fase_t = FASE_DUR; fase_cor = Color("#8fdcff") if e.fase == "alta" else Color("#ffb74d")
				treme(0.32, 0.45)
				if e.fase == "alta":      # a água sobe: a onda sai do cristal e a fenda inteira respinga
					anel(cristal.x, cristal.y, 0.4, 9.5, fase_cor, 1.1)
					anel(cristal.x, cristal.y, 0.3, 5.5, Color(1, 1, 1, 0.7), 0.8)
					if leveza.nivel < 2:
						for i in 7: faisca(1.5 + i * 2.5, 16.0, fase_cor, 5, 2.6)
				else:      # os totens que sobraram enfraquecem: um anel em cada um, e nos Corações
					for s in p.estr:
						if s.hp > 0: anel(s.x, s.y, 1.2, 3.7 if s.tipo == "totem" else 4.3, fase_cor, 1.1)      # nasce já fora da base de pedra, que esconderia o começo
			"jogou":
				imp_chegada(e)
				if e.lado == 1:
					feed = {"chave": e.chave, "t": 4.0}
					# o nome sai de cima da briga: no alto do círculo do feitiço, ou no lugar livre mais perto da fera que chega
					var c := D.carta(e.chave)
					var o := Vector2(e.x, e.y - c.raio - 0.9) if c.feitico else imp_lugar({"id": -1, "x": e.x, "y": e.y, "r": minf(c.r, 0.69), "voa": c.voa, "predio": c.predio}, c.nome.length() * 0.27, 0.0, true)
					texto(o.x, o.y, c.nome, D.COR.ocaso.lightened(0.45), 0.6)
					textos[-1].t = 1.4; textos[-1].placa = true      # fica mais tempo e numa plaquinha escura: roxo sobre o aro roxo do feitiço não se lia
			"fim":
				AURA.festa(self)
				aviso = {}       # a faixa do final entra no lugar; o número do último golpe ainda sobe enquanto o Coração cai
				imp_final(e.vencedor)
	p.eventos.clear()
	for u in p.unid: imp_vida[u.id] = u.hp
	imp_toca()

# ---------- impacto: cada golpe, tiro, queda e feitiço com o peso e o elemento dele ----------
const IMP_TERRA := {"vale": [Color("#f6e9c6"), Color("#c6d0c4")], "vulcao": [Color("#e0b8a2"), Color("#a8928c")],      # [poeira, pedra] de cada arena
	"pantano": [Color("#d6dcb6"), Color("#b4c2ae")], "neve": [Color("#ffffff"), Color("#d2e0f2")]}
func imp_terra(i: int) -> Color:
	return IMP_TERRA[p.rival.tema if p != null and p.rival != null else "vale"][i]

## Peso de quem bate: 0 leve, 1 médio, 2 pesado (corpo grande ou golpe que pega em volta).
func imp_peso(u: Dictionary) -> int:
	return 2 if u.r >= 0.7 or D.carta(u.chave).areaCorpo > 0 else (0 if u.r < 0.5 else 1)

## Quantas casas acima do chão fica o meio do corpo: o golpe pega na fera, e não no pé dela.
func imp_meio(a: Dictionary) -> float:
	if a.estr: return 1.0
	return a.r * ((1.85 if a.predio else 2.2) * pow(a.r / 0.5, 0.3) - 0.6) + (0.7 if a.voa else 0.0)

## Largura do corpo na tela, em casas: rachadura e poeira precisam passar do corpo para aparecer (o Pedregão ocupa 5 casas).
func imp_larg(a: Dictionary) -> float:
	if a.estr: return 2.6 if a.tipo == "totem" else 3.4
	return larg_fera(a.chave, a.r, a.predio)

## De onde veio o dano: "corpo" (a pancada que está aberta na lista), "feitico" (mesmo ponto de origem do que acabou de cair) ou "tiro".
func imp_fonte(e: Dictionary) -> String:
	if not imp_golpe.is_empty(): return "corpo"
	if not imp_feitico.is_empty() and (e.ox == null or (e.ox == imp_feitico.x and e.oy == imp_feitico.y)): return "feitico"
	return "tiro"

## Fera que apanhou: empurrão do tamanho do golpe, pausa de pose nos fortes e nos pesados, clarão nos feitiços e o número quando importa.
func imp_na_fera(e: Dictionary) -> void:
	var a: Dictionary = e.alvo
	var de := imp_fonte(e)
	var parte: float = e.valor / a.hpMax
	var pesado: bool = de == "corpo" and imp_peso(imp_golpe.de) == 2
	var d := Vector2.ZERO if e.ox == null else Vector2(a.x - e.ox, a.y - e.oy).normalized()
	var x: float = imp_onde(a).x
	var y: float = imp_onde(a).y - imp_meio(a)
	var cor := cor_el(e.el, e.lado_atk)
	if not a.predio: imp_empurra(a.id, d * clampf(0.12 + 0.9 * parte, 0.12, 0.42) * lerpf(1.1, 0.7, clampf((a.r - 0.34) / 0.46, 0.0, 1.0)))
	if e.forte or pesado:
		imp_para(a.id, 0.07)
		if de == "corpo": imp_para(imp_golpe.de.id, 0.05)
	if e.forte:      # o elemento venceu: estrela na cor dele, com o miolo branco
		imp_fx("estrela", x, y, a.r * 1.5 + 0.4, a.r * 2.6 + 0.9, 0.17, cor.lightened(0.2), randf() * TAU)
		imp_fx("estrela", x, y, a.r * 0.9 + 0.3, a.r * 1.5 + 0.6, 0.12, Color.WHITE, fx[-1].g)
		acende_luz(x, y, a.r + 0.5, a.r * 2.0 + 1.3, Color(cor.lightened(0.4), 0.7), 0.24, 1.0, 0.0, 9)
	if e.get("casco", false):      # o casco segurou parte do tiro: lascas cinza voltam para o lado de quem atirou e, na primeira vez, a palavra
		if leveza.nivel < 2: imp_solta("lasca", x, y, a.y + 0.3, 3 if leveza.nivel == 0 else 2, 5.0, -d, Color("#e3e9e4"), 1.5)
		if not casco_ja.has(a.id) and a.vivo and not e.forte:      # no golpe forte a palavra fica para o próximo tiro: "Forte!" e "Casco!" juntos se contradizem
			casco_ja[a.id] = true
			var oc := imp_lugar(a, 1.7)
			texto(oc.x, oc.y, "Casco!", Color("#dfe6e2"), 0.5)
			imp_pede("casco", 2)
	imp_por = a.id if de == "feitico" else -1
	if de == "feitico":
		if a.vivo: fx.append({"tipo": "luz", "u": a, "cor": cor.lightened(0.45), "t": 0.24, "max": 0.24})
	elif de == "corpo" and a.id != imp_golpe.alvo.id:      # golpe em volta: quem está do lado também solta um pedaço
		imp_solta(FORMA[imp_golpe.de.el], a.x, y, a.y + a.r * 0.5, 2, 4.5, d, cor)
	imp_vida[a.id] = float(imp_vida.get(a.id, a.hpMax)) - e.valor
	# o número diz QUEM apanhou, como nos totens: dourado na fera do rival, vermelho claro na sua (o elemento já está nas faíscas e na estrela)
	imp_conta(a, e.valor, Color("#ffd54f") if a.lado == 1 else Color("#ff8a80"), de == "feitico" or (e.forte and e.valor >= minf(60.0, a.hpMax * 0.15)), e.forte)

## O tranco: a pose para um instante. Quem acabou de parar não para de novo antes de 0,22 s: apanhando de várias, a fera parecia travada.
func imp_para(id: int, dura: float) -> void:
	var ate: float = congela.get(id, -9.0)
	if ate <= tv and tv - ate < 0.22: return
	congela[id] = maxf(ate, tv + dura)

var imp_pedra_em := {}               # id da peça -> quando soltou lascas pela última vez
## Totem ou Coração que apanhou: lascas de pedra voltam para o lado de quem bateu, mais quanto maior o golpe.
func imp_na_pedra(e: Dictionary) -> void:
	var a: Dictionary = e.alvo
	if tv - float(imp_pedra_em.get(a.id, -9.0)) < 0.1: return
	imp_pedra_em[a.id] = tv
	var d := Vector2(e.ox - a.x, e.oy - a.y).normalized() if e.ox != null else Vector2(0, 1.0 if a.lado == 1 else -1.0)
	var n := clampi(1 + int(e.valor / 40.0), 2, 5)
	imp_solta("lasca", a.x + d.x * a.r * 0.7, a.y + d.y * a.r * 0.5 - 0.8, a.y + a.r * 0.8, n, 3.6, d, imp_terra(1), 1.15)
	if e.valor >= 60: imp_espalha("fumo", a.x + d.x * a.r * 0.7, a.y + d.y * a.r * 0.5 - 0.7, 0.3, 4, 3.4, imp_terra(0), 0.55)

## O golpe corpo a corpo: meia-lua na direção dele e o estilhaço do elemento; o pesado racha o chão, levanta poeira e treme.
var choque                  # a camada de onda de choque (jogo/onda.gd)
func imp_pancada(u: Dictionary, a: Dictionary) -> void:
	var peso := imp_peso(u)
	if peso >= 2: choque.solta(a.x, a.y + (0.7 if a.estr else a.r * 0.45), 8.0, 2.6)
	var cor: Color = D.COR[u.el]
	var d := Vector2(a.x - u.x, a.y - u.y).normalized()
	var chao: float = a.y + (0.7 if a.estr else a.r * 0.45)
	var x: float = a.x - d.x * a.r * 0.6
	var y: float = a.y - d.y * a.r * 0.45 - imp_meio(a)
	var volta: float = D.carta(u.chave).areaCorpo
	if peso < 2:
		if peso == 1 or u.chave == "dentuco":      # quem tem corpo ou espada para isso corta o ar
			var m := imp_fx("corte", x - d.x * 0.2, y - d.y * 0.2, 1.1, 1.8, 0.2, cor.lightened(0.7), d.angle() - 1.1)
			m.gi = 2.0; m.some = 0.45
		else:      # as pequenas também riscam o ar, num corte curto
			var m2 := imp_fx("corte", x - d.x * 0.15, y - d.y * 0.15, 0.75, 1.3, 0.17, cor.lightened(0.75), d.angle() - 1.1)
			m2.gi = 2.0; m2.some = 0.45
		imp_fx("estrela", x, y, [0.6, 0.95][peso], [1.15, 1.75][peso], [0.12, 0.15][peso], cor.lightened(0.75), randf() * TAU)
		imp_fx("estrela", x, y, [0.35, 0.55][peso], [0.7, 1.05][peso], [0.09, 0.11][peso], Color.WHITE, fx[-1].g + 0.6)      # miolo branco
		imp_fx("fino", x, y, 0.45, [1.5, 2.2][peso], [0.2, 0.25][peso], Color(cor.lightened(0.5), 0.85))
		acende_luz(x, y, [0.4, 0.6][peso], [1.05, 1.6][peso], Color(cor.lightened(0.55), [0.5, 0.6][peso]), 0.17)
		anel(a.x, chao, 0.25, [0.9, 1.5][peso] + a.r, Color(1, 1, 1, [0.45, 0.65][peso]), 0.26)      # o tranco corre pelo chão
		if not a.estr and leveza.nivel < 2: imp_poeira(a.x, chao, a.r * 0.6, 1.6, [3, 5][peso], [0.5, 0.7][peso])
		if peso == 1:      # golpe médio: a pose de quem apanha para um instante e a tela dá um tranco curto (o leve não congela ninguém)
			imp_para(a.id, 0.06)
			treme(0.17, 0.24)
		else: treme(0.05, 0.1)
	else:
		var l := maxf(imp_larg(u), imp_larg(a) * 0.8)
		var cx: float = a.x - d.x * a.r
		var cy: float = a.y - d.y * a.r * 0.7 + 0.3
		imp_fx("estrela", x, y, 1.2, 2.3, 0.13, Color.WHITE, randf() * TAU)
		acende_luz(x, y, 0.9, 2.1, Color(1, 0.95, 0.84, 0.62), 0.2)
		acende_luz(cx, cy, 1.0, l * 0.8 + 1.4, Color(cor.lightened(0.45), 0.4), 0.3, 0.5)
		anel(cx, cy, 0.4, l * 0.5 + 0.7, Color(1, 1, 1, 0.8), 0.3)      # o tranco corre pelo chão
		imp_marca("rachadura1" if randf() < 0.5 else "rachadura2", cx, cy, l * 0.95, l * 1.15 + 1.1, 1.5)
		imp_folha("poeira", cx, cy, l * 1.4 + 1.2, 0.55, imp_terra(0), true)
		imp_solta("lasca", x, cy - 0.4, cy + 0.15, 6, 5.5, d, imp_terra(1), 1.35)
		if volta > 0: anel(a.x, a.y, volta * 0.4, volta, cor.lightened(0.3), 0.32)
		imp_para(u.id, 0.05)      # num totem também: a pose para no instante da pancada
		treme(0.36, 0.4)
	imp_elemento(u.el, x, y, chao, peso, d, a)

## A marca de cada elemento num acerto: o fogo deixa brasas e um queimado no chão, a água espirra, a planta solta folhas, o elétrico
## estala em volta do corpo e a pedra lasca. a: quem apanhou (vazio quando o tiro caiu no chão).
func imp_elemento(el: String, x: float, y: float, chao: float, peso: int, d: Vector2, a: Dictionary, cor := Color.WHITE) -> void:
	match el:
		"fogo":
			if peso > 0: imp_folha("fogo", x, y - 0.1, 1.35 + 0.65 * peso, 0.42)
			if peso == 0: imp_folha("fogo", x, y - 0.1, 1.05, 0.34)
			imp_solta("chama", x, y, INF, 3 + peso, 7.0, d)
			imp_solta("brasa", x, y, INF, 4 + peso * 2, 6.5 + peso, d)
			if not a.get("voa", false):
				var l: float = imp_larg(a) * 0.55 + 0.4 if a.has("id") else 1.0
				imp_marca("queimado", x, chao + 0.05, l * 0.8, l * (1.0 + 0.15 * peso), 1.0 + 0.3 * peso)
		"agua":
			if peso > 0: imp_folha("agua", x, chao, 1.45 + 0.6 * peso, 0.46)
			else: imp_fx("respingo", x, y + 0.05, 0.45, 1.0, 0.24, Color.WHITE)
			if peso == 0: imp_folha("agua", x, chao, 1.1, 0.38)
			imp_solta("gota", x, y, chao, 5 + peso * 2, 4.2 + 0.8 * peso, d)
		"planta":
			if peso > 0: imp_folha("planta", x, y, 1.45 + 0.6 * peso, 0.5)
			if peso == 0: imp_folha("planta", x, y, 1.1, 0.4)
			imp_solta("folha", x, y, chao, 5 + peso, 9.0 + 2.0 * peso, d)
		"eletrico":
			if peso > 0: imp_folha("eletrico", x, y, 1.4 + 0.6 * peso, 0.36)
			else: fx.append({"tipo": "estalo", "x": x, "y": y, "r": 0.95, "n": 3, "sem": randi() % 1000, "t": 0.2, "max": 0.2})
			if peso == 0: imp_folha("eletrico", x, y, 1.05, 0.3)
			imp_solta("raio", x, y, INF, 4 + peso, 12.0, d)
		"pedra":
			imp_solta("lasca", x, y, chao, 5 + peso * 2, 4.4 + 0.8 * peso, d, D.COR.pedra)
			if not a.get("estr", false) and peso > 0: imp_folha("poeira", x, chao, 1.5 + 0.6 * peso, 0.5, imp_terra(0), true)
		_: imp_solta("lasca", x, y, chao, 3, 3.6, d, cor, 0.85)      # o cristal dos totens se quebra

## Quem atira: clarão na boca na direção do alvo e um coice pequeno para trás.
func imp_disparo(u: Dictionary) -> void:
	if u.alvo == null: return
	var d := Vector2(u.alvo.x - u.x, u.alvo.y - u.y).normalized()
	var h: float = 0.5 + (0.7 if u.voa else 0.0)
	var x: float = u.x + d.x * u.r * 0.8
	var y: float = u.y + d.y * u.r * 0.8 - h
	imp_fx("boca", x, y, 0.45 + u.r * 0.3, 0.75 + u.r * 0.6, 0.12, (D.COR[u.el] as Color).lightened(0.45), d.angle())
	acende_luz(x, y, 0.3 + u.r * 0.3, 0.6 + u.r * 0.6, Color((D.COR[u.el] as Color).lightened(0.4), 0.5), 0.12)
	if u.area > 0: imp_solta("fumo", x, y, INF, 2, 2.6, d, Color(1, 1, 1, 0.6), 0.6)
	if u.area > 0 and u.el == "fogo":      # Fornalha e Cinzalada cospem fogo de verdade
		imp_folha("fogo", x, y, 0.8 + u.r, 0.3)
		imp_solta("brasa", x, y, INF, 5, 5.5, d)
	if not u.predio: imp_empurra(u.id, -d * 0.11)

## Tiro que chegou num alvo só: o pedaço do elemento dele no corpo de quem apanhou.
func imp_acerto(e: Dictionary) -> void:
	var a: Dictionary = imp_ult if not imp_ult.is_empty() and absf(imp_ult.x - e.x) < 0.7 and absf(imp_ult.y - e.y) < 0.7 else {}
	imp_elo_de = a
	var h: float = imp_meio(a) if not a.is_empty() else (0.8 if e.get("voa", false) else 0.3)
	var cor := cor_el(e.el, e.lado)
	imp_fx("estrela", e.x, e.y - h, 0.45, 0.95, 0.11, cor.lightened(0.6), randf() * TAU)
	imp_fx("fino", e.x, e.y - h, 0.3, 1.0, 0.16, Color(cor.lightened(0.5), 0.8))
	acende_luz(e.x, e.y - h, 0.35, 0.85, Color(cor.lightened(0.5), 0.5), 0.14)
	imp_elemento(e.el, e.x, e.y - h, e.y + 0.3, 0, Vector2.ZERO, a if not a.is_empty() else {"voa": e.get("voa", false)}, cor)

## Tiro em área: aro no tamanho verdadeiro do estouro, clarão e o elemento se espalhando até a beirada.
func imp_estouro(e: Dictionary) -> void:
	var cor := cor_el(e.el, e.lado)
	var r: float = e.r
	imp_aro(e.x, e.y, r, cor.lightened(0.3), 0.36)
	imp_fx("brilho", e.x, e.y - 0.2, r * 1.6, r * 3.0, 0.16, Color(cor.lightened(0.5), 0.9))
	imp_fx("estrela", e.x, e.y - 0.3, r * 0.8, r * 1.5, 0.12, Color(1, 1, 1, 0.95), randf() * TAU)
	acende_luz(e.x, e.y - 0.25, r * 0.9, r * 2.3, Color(cor.lightened(0.35), 0.62), 0.3, 0.8)
	acende_luz(e.x, e.y - 0.3, r * 0.5, r * 1.0, Color(1, 0.97, 0.88, 0.5), 0.14)
	match e.el:
		"fogo":
			imp_marca("queimado", e.x, e.y + 0.1, r * 1.4, r * 1.9, 1.5)
			imp_folha("fogo", e.x, e.y - 0.25, r * 2.5, 0.5)
			imp_solta("brasa", e.x, e.y - 0.3, INF, 5, 8.0)
		"planta":
			imp_espalha("fumo", e.x, e.y - 0.1, r * 0.45, 7, r * 2.6, Color(0.7, 0.92, 0.45, 0.78), 0.95)      # a nuvem de esporos
			imp_folha("planta", e.x, e.y - 0.15, r * 2.4, 0.5)
		_:
			imp_elemento(e.el, e.x, e.y - 0.3, e.y + 0.4, 1, Vector2.ZERO, {}, cor)

## Choque em cadeia: um arco do corpo de um alvo até o do seguinte, cada pulo um instante depois do anterior.
func imp_elo(e: Dictionary) -> void:
	fx.append({"tipo": "elo", "de": imp_elo_de, "h0": imp_meio(imp_elo_de) if not imp_elo_de.is_empty() else 0.6, "x": e.x, "y": e.y,
		"ate": imp_ult, "h1": imp_meio(imp_ult), "x2": e.x2, "y2": e.y2, "sem": randi() % 1000, "t": 0.3 + 0.05 * imp_elos, "max": 0.3})
	imp_elo_de = imp_ult
	imp_elos += 1

## Fera ou construção que caiu: cada elemento se desfaz do seu jeito, do tamanho dela.
func imp_morte(a: Dictionary) -> void:
	var g := clampf(a.r / 0.5, 0.65, 1.7)
	var grande: bool = a.hpMax >= 800
	var h := imp_meio(a)
	var y: float = a.y - h
	var chao: float = a.y + a.r * 0.5
	var cor: Color = D.COR[a.el]
	imp_fx("estrela", a.x, y, 0.8 * g, 1.7 * g, 0.13, cor.lightened(0.55), randf() * TAU)
	acende_luz(a.x, y, 0.7 * g, 1.9 * g, Color(cor.lightened(0.3), 0.6), 0.34, 1.0, 0.0, 10 if grande else 0)
	match a.el:
		"fogo":      # some em fumaça, com brasas subindo
			imp_folha("fogo", a.x, y, 2.3 * g, 0.55)
			imp_solta("brasa", a.x, y, INF, roundi(6 * g), 6.5 * sqrt(g))
			imp_solta("chama", a.x, y + 0.2, INF, roundi(2 * g), 4.5, Vector2.ZERO, Color.WHITE, 1.2)
			if not a.voa: imp_marca("queimado", a.x, chao, 1.3 * g, 1.7 * g, 1.6)
		"agua":      # estoura em água e deixa uma poça que seca
			imp_folha("agua", a.x, y + 0.45 * g, 2.4 * g, 0.55)
			imp_solta("gota", a.x, y, chao, roundi(7 * g), 4.4 * sqrt(g), Vector2.ZERO, Color.WHITE, 1.15)
			var pc := imp_marca("poca", a.x, chao, 1.2 * g, 2.0 * g, 2.0, Color.WHITE, 0.7)
			if not pc.is_empty(): pc.seca = true
		"planta":
			imp_folha("planta", a.x, y, 2.5 * g, 0.6)
			imp_solta("folha", a.x, y, chao, roundi(5 * g), 9.0 * sqrt(g), Vector2.ZERO, Color.WHITE, 1.1)
		"eletrico":
			imp_folha("eletrico", a.x, y, 2.4 * g, 0.42)
			imp_solta("raio", a.x, y, INF, roundi(5 * g), 11.0, Vector2.ZERO, Color.WHITE, 1.1)
		"pedra":     # vira entulho que quica, assenta e some
			imp_solta("lasca", a.x, y, chao, roundi(6 * g), 4.2 * sqrt(g), Vector2.ZERO, imp_corpo(a.chave), 1.5 + 0.9 * g)
			imp_folha("fumaca", a.x, y + 0.1, 2.2 * g, 0.55, imp_terra(0))
	if a.predio:
		imp_solta("lasca", a.x, y, chao, 6, 4.2, Vector2.ZERO, imp_terra(1), 1.8)
		imp_folha("poeira", a.x, chao, 3.4, 0.6, imp_terra(0), true)
		imp_folha("fumaca", a.x, y, 2.6, 0.6, imp_terra(0))
	if grande:
		anel(a.x, chao, 0.3, 2.0, cor.lightened(0.2), 0.4); treme(0.3)
	elif not a.predio:      # toda fera que cai fecha com um aro da cor do elemento
		anel(a.x, chao, 0.2, 0.7 + 0.6 * g, Color(cor.lightened(0.3), 0.75), 0.3)

## Cor dos pedaços de cada fera de pedra.
func imp_corpo(chave: String) -> Color:
	return {"pedregao": Color("#aebfae"), "cascudo": Color("#cdbca4"), "rolapedra": Color("#d0c2ae"), "dentuco": Color("#ccd2dc")}.get(chave, D.COR.pedra)

## Fera que tocou o chão ao ser chamada: a grande racha e treme, a pequena só levanta um sopro de poeira.
func imp_pouso(u: Dictionary) -> void:
	var chao: float = u.y + u.r * 0.55
	if u.r >= 0.7:
		var l := imp_larg(u)
		imp_marca("rachadura2" if randf() < 0.5 else "rachadura1", u.x, chao, l * 0.95, l * 1.2 + 1.0, 1.7)
		anel(u.x, chao, l * 0.3, l * 0.6 + 0.9, Color(1, 1, 1, 0.85), 0.36)
		imp_folha("poeira", u.x, chao, l * 1.3 + 1.6, 0.6, imp_terra(0), true)
		for lado: float in [-0.36, 0.36]: imp_solta("lasca", u.x + lado * l, chao - 0.1, chao + 0.2, 4, 4.0, Vector2.ZERO, imp_terra(1), 1.5)
		treme(0.45)
	else:
		imp_folha("poeira", u.x, chao, imp_larg(u) * 0.85 + 0.6, 0.42, imp_terra(0), true)
		anel(u.x, chao, 0.15, imp_larg(u) * 0.5 + 0.55, Color(1, 1, 1, 0.6), 0.28)

## Carta jogada: a fera que voa chega num redemoinho de ar e a construção brota do chão (os pousos têm aviso próprio).
func imp_chegada(e: Dictionary) -> void:
	var c := D.carta(e.chave)
	if c.feitico: return
	# cada fera chega no elemento dela: labareda, respingo, folhas, choque ou pó
	imp_folha("fumaca" if c.el == "pedra" else c.el, e.x, e.y + (0.2 if c.el == "agua" else -0.35 - c.r * 0.5), 1.4 + c.r * 2.6, 0.5, imp_terra(0) if c.el == "pedra" else Color.WHITE)
	if c.predio: fx.append({"tipo": "brota", "x": e.x, "y": e.y, "r": c.r, "passou": 0.0, "t": D.T_NASCE, "max": D.T_NASCE}); treme(0.3, 0.3)
	elif c.voa:
		for i in 2:
			var v := imp_marca("vento", e.x, e.y + 0.2, 0.5 + 0.4 * i, 1.4 + c.r * 3.0 + 0.8 * i, 0.55, Color(1, 1, 1, 0.85), 0.7)
			v.gi = 3.4; v.ach = 0.58; v.g = i * 1.4; v.t += 0.12 * i
		imp_espalha("fumo", e.x, e.y + 0.3, 0.3, 4, 3.4, Color(imp_terra(0), 0.6), 0.65)

## O instante em que o feitiço cai: aro no raio verdadeiro, clarão no chão e o estrago do elemento; quem foi pego pisca em imp_na_fera.
func imp_magia(e: Dictionary) -> void:
	var cor: Color = D.COR[e.el]
	var r: float = e.raio
	var dur := 1.2 if e.chave == "enraizar" else 0.8
	var resto: bool = leveza.nivel < 2 and absf(e.y - 16.0) > 1.35 + r * 0.8      # o que o feitiço larga no chão; na água da fenda, nada
	fx.append({"tipo": "feitico", "chave": e.chave, "lado": e.lado, "x": e.x, "y": e.y, "raio": r, "cor": cor, "t": dur, "max": dur, "resto": resto})
	imp_aro(e.x, e.y, r, IMP_CURA if e.chave == "seiva" else cor.lightened(0.4), 0.7)
	imp_marca("brilho", e.x, e.y, r * 2.2, r * 2.9, 0.3, Color(IMP_CURA if e.chave == "seiva" else cor.lightened(0.6), 0.95), 0.9)
	var cor_luz: Color = IMP_CURA if e.chave == "seiva" else cor.lightened(0.3)
	acende_luz(e.x, e.y, r * 1.1, r * 2.5, Color(cor_luz, 0.34), 0.9 if e.chave == "seiva" else 0.5, 0.7)
	if e.chave != "seiva":      # a pancada do feitiço: onda de choque, estrela branca no meio, aro que corre até a beirada e pó levantado nela
		choque.solta(e.x, e.y, 9.0, r * 1.25)
		imp_fx("estrela", e.x, e.y - 0.3, r * 0.7, r * 1.6, 0.16, Color.WHITE, randf() * TAU)
		imp_fx("estrela", e.x, e.y - 0.3, r * 1.0, r * 2.1, 0.2, Color(cor.lightened(0.45), 0.85), randf() * TAU)
		anel(e.x, e.y, r * 0.25, r * 1.05, Color(1, 1, 1, 0.8), 0.32)
		if leveza.nivel < 2:
			for i in 6:
				var ab := TAU * i / 6.0 + randf() * 0.5
				imp_espalha("fumo", e.x + cos(ab) * r * 0.9, e.y + sin(ab) * r * 0.62, 0.2, 1, 2.6, Color(imp_terra(0), 0.55), 0.7)
	else:      # a cura sobe em folhas claras
		imp_solta("folha", e.x, e.y - 0.2, INF, 8, 6.0, Vector2(0, -1), Color(1.1, 1.2, 0.95), 1.0)
		anel(e.x, e.y, r * 0.3, r, Color(IMP_CURA, 0.7), 0.5)
	match e.chave:
		"trovoada":      # o raio acende o céu em cima do ponto, duas vezes
			acende_luz(e.x, e.y - 3.2, 1.1, 0.5, Color(1, 0.98, 0.75, 0.7), 0.16, 6.5)
			acende_luz(e.x, e.y - 3.2, 0.9, 0.4, Color(1, 0.98, 0.75, 0.5), 0.2, 6.5, 0.2)
			acende_luz(e.x, e.y - 0.2, r * 0.7, r * 1.7, Color(1, 0.97, 0.7, 0.42), 0.22, 0.8, 0.0, 12)
		"geiser": acende_luz(e.x, e.y - r * 1.2, r * 0.9, r * 0.6, Color(0.7, 0.9, 1.0, 0.32), 0.6, 2.3)
		"maremoto": acende_luz(e.x, e.y, r * 1.3, r * 2.2, Color(0.6, 0.85, 1.0, 0.35), 0.7, 0.6, 0.1)
		"enraizar": acende_luz(e.x, e.y, r * 0.8, r * 1.8, Color(0.75, 1.0, 0.5, 0.4), 0.6, 0.6, 0.12)
	match e.chave:
		"geiser":
			var pc := imp_marca("poca", e.x, e.y + 0.2, r * 1.1, r * 1.5, 1.6, Color(1, 1, 1, 0.8), 0.8)
			if not pc.is_empty(): pc.seca = true
			for i in 3:
				var a := TAU * i / 3.0 + 0.5
				var g := imp_folha("agua", e.x + cos(a) * r * 0.5, e.y + 0.3 + sin(a) * r * 0.45, r * 1.25, 0.55)
				g.t += 0.06 * i
			for i in 2:      # sobra vapor subindo
				var va := imp_folha("fumaca", e.x + [-0.35, 0.3][i] * r, e.y - 0.3, r * 0.75, 0.95, Color(0.93, 0.98, 1.0, 0.75))
				va.voa = 1.2; va.t += 0.5 + 0.2 * i
			imp_solta("gota", e.x, e.y - 0.6, e.y + r * 0.6, 14, 6.5, Vector2.ZERO, Color.WHITE, 1.2)
			treme(0.36)
		"trovoada":
			imp_marca("queimado", e.x, e.y, r * 1.5, r * 1.75, 1.5)
			imp_folha("eletrico", e.x, e.y - 0.2, r * 2.5, 0.5)
			var po := imp_folha("fumaca", e.x, e.y - 0.4, r * 1.6, 0.7, Color(0.45, 0.43, 0.5))      # o chão torrado solta fumaça
			po.t += 0.2
			for i in 3:      # e o chão ainda estala um pouco
				var fa := imp_folha("eletrico", e.x + randf_range(-0.6, 0.6) * r, e.y + randf_range(-0.4, 0.4) * r, 0.95, 0.3)
				fa.t += 0.35 + 0.22 * i
			imp_solta("raio", e.x, e.y - 0.3, INF, 7, 16.0, Vector2.ZERO, Color.WHITE, 1.2)
			treme(0.42)
		"enraizar":
			imp_marca("rachadura2", e.x, e.y, r * 1.2, r * 1.7, 5.0 if resto else 1.6, Color.WHITE, 0.4)
			if resto:      # as pontas das raízes ficam para fora e secam: entram quando o feitiço acaba, por baixo das feras
				imp_marcas().append({"resto": "raiz", "s": "", "x": e.x, "y": e.y, "w0": 0.0, "w1": 0.0, "raio": r, "salta": 2 if leveza.nivel == 1 else 1, "t": 4.2 + dur, "max": 4.2})
			imp_folha("poeira", e.x, e.y, r * 2.4, 0.6, Color("#d9b88c"), true)
			imp_folha("planta", e.x, e.y - 0.2, r * 2.4, 0.7)
			imp_solta("folha", e.x, e.y - 0.3, e.y + r * 0.5, 9, 13.0, Vector2.ZERO, Color.WHITE, 1.1)
			imp_solta("lasca", e.x, e.y - 0.1, e.y + 0.6, 6, 5.0, Vector2.ZERO, Color("#8a6844"), 1.2)
			treme(0.32)
		"maremoto":
			var s := 1.0 if e.lado == 0 else -1.0
			var pc := imp_marca("poca", e.x, e.y, r * 1.2, r * 1.55, 1.3, Color(1, 1, 1, 0.65), 0.9)
			if not pc.is_empty(): pc.seca = true
			for i in 3:
				var g := imp_folha("agua", e.x + (i - 1.0) * r * 0.62, e.y - s * r * 0.35, r * 1.2, 0.5)
				g.t += 0.1 * i
			imp_solta("gota", e.x, e.y - 0.5, e.y + r * 0.5, 16, 4.6, Vector2(0, -s), Color.WHITE, 1.25)
			if resto:      # o chão fica molhado por onde a onda passou, e as poças secam cada uma no seu tempo
				# no chão escuro do vulcão o molhado precisa ser mais claro para aparecer; na neve, mais carregado
				var molhado: Color = {"vulcao": Color(0.2, 0.46, 0.78, 0.4), "neve": Color(0.05, 0.24, 0.52, 0.46)}.get(p.rival.tema if p.rival != null else "vale", Color(0.07, 0.2, 0.42, 0.36))
				var mo := imp_marca("brilho", e.x, e.y, r * 2.2, r * 2.45, 5.2, molhado, 0.45)
				mo.ach = 0.66; mo.t += 0.3
				for i in (5 if leveza.nivel == 0 else 3):
					var v: float = [0.3, 0.1, -0.22, -0.42, -0.36][i]
					var pq := imp_marca("poca", e.x + [-0.62, 0.52, -0.12, 0.7, -0.74][i] * r, e.y + s * v * r, r * [0.4, 0.5, 0.36, 0.44, 0.3][i], r * [0.5, 0.6, 0.44, 0.52, 0.38][i], 2.8 + 0.55 * i, Color(1, 1, 1, 0.72), 0.5)
					if not pq.is_empty(): pq.seca = true; pq.t += 0.67 * (0.5 - v)      # cada poça aparece quando a onda passa por ali
			treme(0.4)
		"seiva":
			imp_folha("planta", e.x, e.y - 0.1, r * 2.3, 0.8, Color(1.1, 1.15, 0.95))

## A fera do chão que bate de perto passa por baixo de quem voa sem poder bater: ela mesma avisa, em letra pequena, e dois aros claros
## piscam em volta de quem está fora do alcance. Só nas feras de quem joga (é quem pergunta "por que ela não bate?") e um aviso de cada
## vez, com a partida já espaçando os de cada fera: sai perto de 1,5 por partida, e a briga cheia não vira texto.
var alto_t := -9.0
func imp_alto(e: Dictionary) -> void:
	if e.de.lado != 0 or tv - alto_t < 3.0 or not e.de.vivo or not e.alvo.vivo: return
	alto_t = tv
	var o := vis(e.de)
	texto(clampf(o.x, 2.4, D.W - 2.4), maxf(o.y - e.de.r * 2.75 - 0.55, 1.7), "não alcança quem voa", Color("#eef2fa"), 0.5)
	textos[-1].t = 1.6
	if leveza.nivel < 2: fx.append({"tipo": "alto", "de": e.de, "ate": e.alvo, "t": 1.0, "max": 1.0})
	dica("alto")      # na primeira partida, a faixa de dica explica o que fazer

## Quem cai por um feitiço leva mais tempo e cai do jeito dele (veja desenha_morte): no meio do jato ou da onda, uma queda comum não se via.
const IMP_QUEDA := {"geiser": 0.95, "maremoto": 0.85, "trovoada": 0.8, "enraizar": 0.85}
var imp_por := -1                    # id da última fera que um feitiço acertou (a "morte" vem logo depois do "dano")

## O Maremoto empurra tudo num passo só da partida; na tela a fera sai de onde estava quando a onda chega nela e vai na crista até o lugar novo.
const IMP_LEVA := 0.38
var imp_leva := {}                   # id -> {de: o que falta andar quando a onda pega, v: o que falta agora, t: tempo (negativo: a onda não chegou)}
func imp_arrasta(e: Dictionary) -> void:
	var s := 1.0 if e.lado == 0 else -1.0
	for u in p.unid:
		var d := Vector2(u.get("ix", u.x) - u.x, u.get("iy", u.y) - u.y)
		if u.lado == e.lado or u.voa or u.predio or d.length() < 0.5: continue
		var espera := clampf(0.5 - (u.iy - e.y) * s / (e.raio * 2.0), 0.0, 1.0) * 0.22
		imp_leva[u.id] = {"de": d, "v": d, "t": -espera}
		congela[u.id] = tv + espera + IMP_LEVA
		u.ix = u.x; u.iy = u.y

## Onde a fera está na tela logo depois de um golpe: no Maremoto, ainda onde a onda a pegou.
func imp_onde(a: Dictionary) -> Vector2:
	return Vector2(a.x, a.y) + (imp_leva[a.id].v if imp_leva.has(a.id) else Vector2.ZERO)

## Acabou: a luz de quem venceu corre o vale a partir do Coração dele, e o que sobrou do outro lado se apaga (desenha_estr e desenha_vale).
## Sem isto, no fim por tempo nada mudava no vale até o painel abrir.
var imp_fim_t := -9.0                # quando a partida acabou
func imp_final(v: int) -> void:
	imp_fim_t = tv
	if v < 0: return
	var cor: Color = D.COR.luar if v == 0 else D.COR.ocaso
	for s in p.estr:
		if s.lado != v or not s.vivo: continue
		imp_fx("brilho", s.x, s.y - 1.7, 2.0, 7.5, 0.7, Color(cor.lightened(0.4), 0.9))
		acende_luz(s.x, s.y - 1.7, 1.6, 4.6, Color(cor.lightened(0.35), 0.6), 0.9, 1.0, 0.0, 12 if s.tipo == "coracao" else 0)
		imp_solta("lasca", s.x, s.y - 2.0, s.y + 1.0, 9, 6.0, Vector2.ZERO, cor, 1.15)
		if s.tipo == "coracao":
			for i in 3:
				var q := imp_marca("onda", s.x, s.y, 1.5, 74.0, 1.5, Color(cor, 0.95), 0.55)      # chega ao outro lado quando as peças de lá se apagam
				q.t += 0.13 * i; q.ach = 0.8

## Quanto a peça já se apagou por ter perdido a partida (0 acesa, 1 apagada; negativo: a de quem venceu, que brilha).
func imp_apaga(s: Dictionary) -> float:
	if p.fim == null or p.fim.vencedor < 0 or not s.vivo: return 0.0
	if s.lado != p.fim.vencedor: return smoothstep(0.5, 1.2, tv - imp_fim_t)
	return -smoothstep(0.0, 0.5, tv - imp_fim_t) * (0.6 + 0.4 * sin(tv * 5.0 + s.id))

# ---------- impacto: empurrão, números e pedaços ----------
const IMP_VOLTA := 0.3               # quanto dura o empurrão na imagem, da pancada até voltar ao lugar
var imp_tranco := {}                 # id -> {de, ate, t}: chega ao máximo em 3 centésimos e volta freando
func imp_empurra(id: int, v: Vector2) -> void:
	var o: Vector2 = recuo.get(id, Vector2.ZERO)
	imp_tranco[id] = {"de": o, "ate": (o * 0.4 + v).limit_length(0.34), "t": 0.0}

const IMP_JANELA := 0.4
const IMP_NUMS := 4                  # com tantos números por perto, só entra mais um se for de feitiço ou de golpe que tira 30% da vida
var forte_ja := {}                   # feras que já mostraram o "Forte!": a palavra ensina, então sai uma vez por fera e nunca duas ao mesmo tempo
var forte_em := -9.0
var casco_ja := {}                   # feras de casco que já mostraram o "Casco!" (uma vez por fera, como o "Forte!")
var imp_num := {}                    # id da fera (negativo na cura) -> {v: soma, em: quando começou, q: o número na tela}
## Número do dano ou da cura numa fera: só quando importa (golpe forte, feitiço, ou 15% da vida e pelo menos 70), um por fera a cada 0,4 s,
## somando o que vier nesse tempo. As curas miúdas vão somando caladas até importar, e o bichinho que caiu já conta sozinho. O primeiro golpe
## forte numa fera leva a palavra "Forte!" de legenda.
func imp_conta(a: Dictionary, v: float, cor: Color, importa: bool, forte := false, cura := false) -> void:
	if v < 0.5: return
	var k: int = -a.id if cura else a.id
	var n: Dictionary = imp_num.get(k, {})
	if n.is_empty() or (tv - n.em > IMP_JANELA and not (cura and n.q == null)):
		n = {"v": 0.0, "em": tv, "q": null}
		imp_num[k] = n
	n.v += v
	var s := ("+" if cura else "-") + str(roundi(n.v))
	if n.q != null:
		n.q.s = s; n.q.p = tv; n.q.t = maxf(n.q.t, 0.6)
		if forte: n.q.e = 1.0; n.q.cor = cor
	elif importa or n.v >= maxf(a.hpMax * 0.15, 0.0 if cura else 70.0):
		if not cura and not a.vivo and a.hpMax < 300.0: return
		var perto := 0
		for q in textos:
			if q.has("num") and q.t > 0.3 and absf(q.x - a.x) < 4.0 and absf(q.y - a.y) < 5.0: perto += 1
		if cura and not importa and perto > 0: return      # a cura da Orvalha só ganha número quando não há outro por perto
		if not cura and perto >= IMP_NUMS and imp_por != a.id and n.v < a.hpMax * 0.3: return
		n.em = tv
		var tam := 1.0 if forte else 0.84
		var legenda: bool = forte and not forte_ja.has(a.id) and tv - forte_em > 1.1
		var feit: bool = not cura and imp_por == a.id      # número de feitiço: nasce acima do efeito e leva contorno grosso (amarelo sobre o raio amarelo sumia)
		var o := imp_lugar(a, maxf(s.length() * 0.3 * tam, 1.7 if legenda else 0.0), 0.5 if legenda else 0.0, false, 0.8 if feit and (a.r < 0.7 or a.predio) else 0.0)      # nas gigantes o número já fica no próprio corpo
		n.q = {"x": o.x, "y": o.y, "s": s, "cor": cor, "t": 0.8, "tam": 0.6, "num": true, "p": tv, "e": tam, "vy": -1.5}
		if legenda: n.q.forte = true; n.q.t = 1.0; forte_ja[a.id] = true; forte_em = tv
		if feit: n.q.grosso = true
		textos.append(n.q)

## Onde o número nasce: logo acima da barra de vida da fera; se ali estiver a barra ou o número de outra, ao lado da barra ou mais alto.
## Com tudo tomado, fica no lugar que tapa menos. cima: espaço a mais para a legenda, acima do número; corpos: foge também de cima das
## outras feras (o nome da carta do rival tapava o rosto de quem estava do lado).
const IMP_LUGARES_G: Array[Vector2] = [Vector2(0, 1.6), Vector2(-1.0, 1.6), Vector2(1.0, 1.6), Vector2(0, 2.3), Vector2(0, -0.52)]      # nas gigantes, em cima do próprio corpo: fora dele parecia ser de outra
func imp_lugar(a: Dictionary, larg: float, cima := 0.0, corpos := false, sobe := 0.0) -> Vector2:
	var ax: float = imp_onde(a).x
	var yb: float = imp_onde(a).y - a.r * 2.75 - (0.7 if a.voa else 0.0) - (0.2 if a.predio else 0.0) - sobe      # sobe: os lugares todos mais altos (número de feitiço)
	var meia: float = maxf(0.7, a.r * 2) / 2 + larg / 2 + 0.12
	var ocupado: Array[Rect2] = []
	for u in p.unid:
		if u.vivo and u.id != a.id and u.hp < u.hpMax and absf(u.x - ax) < 3.5:
			var lb := maxf(0.8, u.r * 2 + 0.1)
			ocupado.append(Rect2(u.x - lb / 2, u.y - u.r * 2.75 - (0.7 if u.voa else 0.0) - (0.2 if u.predio else 0.0) - 0.18, lb, 0.36))
		if corpos and u.nasce <= 0.0 and absf(u.x - ax) < 3.5: ocupado.append(Rect2(u.x - u.r, u.y - u.r * 2.6 - (0.7 if u.voa else 0.0), u.r * 2, u.r * 2.8))
	for s in p.estr:
		if s.vivo and absf(s.x - ax) < 4.0: ocupado.append(Rect2(s.x - 1.4, (s.y + (1.32 if s.tipo == "totem" else 1.62) if s.lado == 0 else maxf(s.y - 2.95, 0.45)) - 0.32, 2.8, 0.64))
	for q in textos:
		if absf(q.x - ax) < 3.5: ocupado.append(Rect2(q.x - q.s.length() * 0.15, q.y - 0.25, q.s.length() * 0.3, 0.5))
	var melhor := Vector2(clampf(ax, larg / 2, D.W - larg / 2), maxf(yb - 0.52, 0.6))
	var menos := 1e9
	for o: Vector2 in IMP_LUGARES_G if a.r >= 0.7 and not a.predio else [Vector2(0, -0.52), Vector2(meia, -0.05), Vector2(-meia, -0.05), Vector2(0, -1.05), Vector2(meia, 0.5), Vector2(-meia, 0.5), Vector2(meia, -0.75), Vector2(-meia, -0.75), Vector2(0, -1.6)]:
		var r := Rect2(ax + o.x - larg / 2, yb + o.y - 0.72 - cima, larg, 0.95 + cima)      # já conta a subida
		if r.position.x < 0.0 or r.end.x > D.W or r.position.y < -0.4: continue
		var tapa := 0.0
		for b in ocupado: tapa += r.intersection(b).get_area()
		if tapa < menos: menos = tapa; melhor = Vector2(ax + o.x, yb + o.y)
		if tapa <= 0.0: break
	return melhor

const AURA := preload("res://jogo/aura.gd")
var leveza := preload("res://jogo/leveza.gd").new()      # corta enfeites sozinha quando o aparelho não dá conta
const IMP_MAX := 340                 # pedaços na tela ao mesmo tempo
## Como cada pedaço se mexe: [peso em casas/s² (negativo sobe), freio por segundo, pulo ao nascer, vida, tamanho, giro]
const IMP_JEITO := {"chama": [-4.0, 7.0, 1.6, 0.38, 0.2, 0.0], "brasa": [-3.6, 3.6, 2.2, 0.8, 0.13, 0.0], "gota": [15.0, 0.6, 3.6, 0.6, 0.15, 0.0],
	"folha": [5.0, 6.5, 4.0, 0.95, 0.2, 7.0], "raio": [0.0, 9.0, 0.6, 0.22, 0.2, 0.0], "lasca": [17.0, 0.4, 4.0, 1.2, 0.13, 13.0], "fumo": [-0.9, 5.0, 0.5, 0.6, 0.42, 0.0]}
## Solta n pedaços de uma forma só a partir de um ponto: em roda, ou para os dois lados da direção d do golpe (quem briga está em cima e
## embaixo; é dos lados que sobra chão para ver o pedaço voar). chao: onde eles param de cair.
func imp_solta(f: String, x: float, y: float, chao: float, n: int, forca: float, d := Vector2.ZERO, cor := Color.WHITE, tam := 1.0) -> void:
	var j: Array = IMP_JEITO[f]
	var lado := 1.0 if randf() < 0.5 else -1.0
	if leveza.nivel == 0: n = ceili(n * 1.5)      # efeitos cheios: mais pedaços, maiores e que duram mais
	tam *= 1.3
	for i in mini(n, IMP_MAX - parts.size()):
		var a := d.angle() + randf_range(0.45, 1.45) * lado if d != Vector2.ZERO else randf() * TAU
		lado = -lado
		var v := forca * randf_range(0.6, 1.2)
		var vida: float = j[3] * randf_range(0.9, 1.45)
		parts.append({"x": x, "y": y, "vx": cos(a) * v, "vy": sin(a) * v * 0.6 - j[2] * randf_range(0.5, 1.2), "t": vida, "max": vida, "cor": cor, "r": j[4] * tam * randf_range(0.75, 1.2),
			"f": f, "g": randf() * TAU, "gi": randf_range(-1.0, 1.0) * j[5], "p": j[0], "at": j[1], "ch": chao + sin(a) * v * 0.22 + randf_range(-0.1, 0.2)})

## Como imp_solta, mas já nascendo numa roda de raio r em volta do ponto e andando para fora por igual.
func imp_espalha(f: String, x: float, y: float, r: float, n: int, forca: float, cor := Color.WHITE, tam := 1.0) -> void:
	var a0 := randf() * TAU
	for i in n:
		var d := Vector2.from_angle(a0 + TAU * i / n)
		var antes := parts.size()
		imp_solta(f, x + d.x * r, y + d.y * r * 0.7, INF, 1, 0.0, d, cor, tam)
		if parts.size() > antes: parts[-1].vx = d.x * forca * randf_range(0.8, 1.2); parts[-1].vy += d.y * forca * 0.7

## Peça de impacto.png por cima das feras: cresce de w0 a w1 casas freando e some no fim. Devolve a peça, para quem quiser girar ou atrasar.
func imp_fx(s: String, x: float, y: float, w0: float, w1: float, dur: float, cor := Color.WHITE, g := 0.0) -> Dictionary:
	if s != "aro": w0 *= 1.25; w1 *= 1.35      # o aro mostra o alcance verdadeiro: esse não cresce
	dur *= 1.35      # tudo maior e um pouco mais demorado, para dar tempo de ver
	var q := {"tipo": "peca", "s": s, "x": x, "y": y, "w0": w0, "w1": w1, "g": g, "gi": 0.0, "ach": 1.0, "some": 0.6, "cor": cor, "t": dur, "max": dur}
	fx.append(q)
	return q

## Efeito quadro a quadro com l casas de largura; embaixo: entra na fila das marcas do chão, por baixo das feras.
func imp_folha(nome: String, x: float, y: float, l: float, dur := 0.45, cor := Color.WHITE, embaixo := false) -> Dictionary:
	dur *= 1.25
	var q := {"tipo": "peca", "s": "", "folha": nome, "x": x, "y": y, "w0": l, "w1": l, "g": 0.0, "gi": 0.0, "ach": 1.0, "some": 0.6, "cor": cor, "vira": randf() < 0.5, "t": dur, "max": dur}
	if embaixo: imp_marcas().append(q)
	else: fx.append(q)
	return q

## As marcas do chão moram numa peça só da lista de efeitos: do tipo "desaba" e com o y lá em cima, ela entra na fila de quem fica de pé
## antes de todo mundo, então poça, rachadura e poeira ficam embaixo das feras e dos totens.
func imp_marcas() -> Array:
	if fx.is_empty() or not fx[0].has("marcas"):
		fx.push_front({"tipo": "desaba", "marcas": [], "x": 0.0, "y": -99.0, "t": 1.0, "max": 1.0})
	return fx[0].marcas

## Marca no chão. Queimado, poça e rachadura não entram na água da fenda (na ponte encolhem, na beira ficam mais achatados) e, no mesmo
## lugar, renovam a que já existe em vez de empilhar.
func imp_marca(s: String, x: float, y: float, w0: float, w1: float, dur: float, cor := Color.WHITE, some := 0.6) -> Dictionary:
	var l := imp_marcas()
	var ach := 1.0
	if s in ["queimado", "poca", "rachadura1", "rachadura2"]:
		var cabe := (absf(y - 16.0) - 0.9) * 3.0      # a largura que fica fora da água (a peça tem 3 de largura para 2 de altura)
		if absf(y - 16.0) < 1.35:
			var na_ponte := false
			for q in D.PONTES:
				if absf(x - q.x) < 1.2 and (not q.central or p.ponte >= 1.0): na_ponte = true; x = clampf(x, q.x - 0.25, q.x + 0.25)
			if not na_ponte: return {}
			w1 = minf(w1, 1.5)
		elif w1 > cabe:
			ach = maxf(0.4, cabe / w1); w1 = minf(w1, cabe / ach)
		w0 = minf(w0, w1)
		for m in l:
			if m.s.left(4) == s.left(4) and absf(m.x - x) < w1 * 0.3 and absf(m.y - y) < w1 * 0.25 and m.w1 >= w1 * 0.8:
				m.t = maxf(m.t, m.max * 0.85); return m
	if l.size() > 60: l.pop_front()
	var q := {"s": s, "x": x, "y": y, "w0": w0, "w1": w1, "g": 0.0, "gi": 0.0, "ach": ach, "some": some, "cor": cor, "t": dur, "max": dur, "vira": randf() < 0.5}
	l.append(q)
	return q

## Poeira rente ao chão: n tufos em roda, saindo de r casas do ponto e correndo mais "corre" casas para fora, embaixo das feras.
func imp_poeira(x: float, y: float, r: float, corre: float, n: int, tam: float) -> void:
	var a0 := randf() * TAU
	for i in n:
		var d := Vector2.from_angle(a0 + TAU * (i + randf_range(-0.25, 0.25)) / n)
		var w := tam * randf_range(0.7, 1.15)
		var q := imp_marca("fumaca1" if i % 2 == 0 else "fumaca2", x + d.x * r, y + d.y * r * 0.5, w, w * 1.3, randf_range(0.42, 0.66), imp_terra(0), 0.3)
		q.anda = Vector2(d.x, d.y * 0.5 - 0.12) * corre * randf_range(0.8, 1.2)

## Aro no raio verdadeiro de um golpe em área: abre depressa até o tamanho certo e fica ali enquanto some. É fino e passa por cima das
## feras, porque embaixo delas não dava para ver até onde o golpe pegou.
func imp_aro(x: float, y: float, r: float, cor: Color, dur: float) -> void:
	var q := imp_fx("aro", x, y, r * 1.2, r * 2.0 * 96.0 / 87.0, dur, cor)
	q.some = 0.7; q.depressa = true

var imp_sons := {}                   # sons pedidos neste passo: nome -> importância (0 miudeza, 1 golpe comum, 2 golpe grande, 3 sempre toca)
var imp_leve_ms := -1000             # quando tocou o último som miúdo
var imp_cala_ms := -1000             # até quando os miúdos esperam, logo depois de um som grande
## Som de cada acontecimento. Os da briga entram numa fila por passo e imp_toca escolhe: numa briga cheia, o miúdo cala para o grande passar.
func som_do_evento(e: Dictionary) -> void:
	match e.tipo:
		"som": som.toca(e.nome, e.get("el", ""))
		"corte":
			if imp_peso(e.de) == 2: imp_pede("pancada", 2)
			imp_pede("bate_" + e.de.el, 1)
		"tiro": imp_pede("tiro_" + e.de.el, 1)
		"tiro_estr": imp_pede("tiro_totem", 0)
		"acerto": imp_pede("bate_" + (e.el if e.el != "" else "cristal"), 0)
		"elo": imp_pede("choque", 2)
		"estouro": imp_pede("estouro_" + e.el if som.sons.has("estouro_" + e.el) else "estalo", 2)
		"morte":
			imp_pede("morte_grande" if e.alvo.hpMax >= 800 else "morte", 3 if e.alvo.hpMax >= 800 else 1)
			imp_pede("morre_" + e.alvo.el, 2)
		"dano":
			if e.alvo.estr: imp_pede("pedrinhas", 0)
			if e.forte and not forte_ja.has(e.alvo.id) and tv - forte_em > 1.1: imp_pede("forte", 1)      # tilinta junto com a palavra "Forte!" (veja imp_conta)
		"pouso": imp_pede("baque" if e.de.r >= 0.7 else "pousinho", 3 if e.de.r >= 0.7 else 1)
		"jogou":
			var c := D.carta(e.chave)
			if c.predio: imp_pede("ergue", 3)
			elif c.voa: imp_pede("vento", 2)
		"cura": imp_pede("cura", 0)
		"queda": som.toca("queda")
		"mare": som.toca("mare", e.el)
		"fase": som.toca("fase_alta" if e.fase == "alta" else "fase_folego")
		"feitico": imp_pede("f_" + e.chave, 3)
		"fim":
			if e.vencedor >= 0 and e.motivo != "desistiu": imp_pede("acabou_bem" if e.vencedor == 0 else "acabou_mal", 3)

func imp_pede(nome: String, importa: int) -> void:
	if importa > int(imp_sons.get(nome, -1)): imp_sons[nome] = importa

## Toca o que este passo pediu, do mais importante para o menos: no máximo um som miúdo a cada 45 ms, nenhum logo depois de um grande,
## e sempre sobra tocador livre para os grandes.
func imp_toca() -> void:
	if imp_sons.is_empty(): return
	var nomes: Array = imp_sons.keys()
	nomes.sort_custom(func(a, b): return imp_sons[a] > imp_sons[b])
	var livres := 0
	for t in som.tocadores:
		if not t.playing: livres += 1
	var agora := Time.get_ticks_msec()
	for nome in nomes:
		var i: int = imp_sons[nome]
		if i <= 1:
			if livres < 5 or agora < imp_cala_ms or agora - imp_leve_ms < 45: continue
			imp_leve_ms = agora
		elif i == 2 and livres < 3: continue
		som.toca(nome)
		livres -= 1
		if i == 3: imp_cala_ms = agora + 90
	imp_sons.clear()

func cor_el(el: String, lado: int) -> Color:
	if el != "":
		return D.COR[el]
	return D.COR.luar if lado == 0 else D.COR.ocaso

## teto: até onde este tremor pode somar com os outros (os golpes pesados de uma briga grande não viram terremoto).
func treme(q: float, teto := 1.0) -> void:
	trauma = maxf(trauma, minf(teto, trauma + q))
	if q >= 0.3 and teto > 0.3: vibra("queda" if q >= 0.9 else "golpe")      # celular: totem caindo; golpe pesado, feitiço, pouso ou queda de fera grande

## Dicas da primeira partida, como no protótipo; cada uma aparece uma vez só.
func dica(chave: String, a := "", b := "") -> void:
	if chave == "inicio" and sel >= 0: chave = "escolheu"   # já escolheu a carta na contagem: pula para o lugar
	if perfil.tutor or dicas.has(chave): return
	dicas[chave] = true
	var v := verbo()
	match chave:
		"inicio": avisa("Escolha uma carta", "Toque numa carta da sua mão" if v == "Toque" else "Clique nela ou aperte de 1 a 4", 7)
		"escolheu":
			var feit: bool = sel >= 0 and D.carta(p.maos[0].mao[sel]).feitico
			avisa("Agora o lugar", v + (" em cima das feras do rival" if feit else " no seu lado do vale, a parte de baixo"), 7)
		"jogou": avisa("A essência enche sozinha", "Guarde um pouco para se defender", 4)
		"mare": avisa("Maré de " + D.EL[a], "Feras de " + D.EL[a] + " ficam mais rápidas e fortes", 4)
		"forte": avisa(D.EL[a] + " bate forte em " + D.EL[b], "É a roda dos elementos: veja em Como jogar", 4)
		"alto": avisa("Ela não alcança quem voa", "Use uma fera que atira ou que voa", 4)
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
	var q := imp_marca("onda", x, y, r0 * 2.09, r1 * 2.09, dur, cor, 0.85)      # a beirada da onda fica a 92 dos 96 pixels da peça
	q.ach = 0.62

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
	var leve := fm == "chama"
	for i in mini(n, IMP_MAX - parts.size()):
		var a := randf() * TAU
		var v := (0.4 + randf()) * forca
		parts.append({"x": x, "y": y, "vx": cos(a) * v, "vy": sin(a) * v - forca * 0.4, "t": 0.4 + randf() * 0.4, "max": 0.8, "cor": cor, "r": 0.09 + randf() * 0.12, "f": fm,
			"g": randf() * TAU, "gi": randf_range(-9.0, 9.0), "p": 0.0 if leve else 4.0, "at": 0.0, "ch": INF})

func fumo(x: float, y: float, n: int) -> void:
	for i in mini(n, IMP_MAX - parts.size()):
		parts.append({"x": x + randf_range(-0.45, 0.45), "y": y + randf_range(-0.15, 0.15), "vx": randf_range(-0.65, 0.65), "vy": -0.3 - randf() * 0.6,
			"t": 0.5 + randf() * 0.4, "max": 0.9, "cor": Color(imp_terra(0), 0.85), "r": 0.3 + randf() * 0.24, "f": "fumo", "g": randf() * TAU, "gi": 0.0, "p": 0.0, "at": 0.0, "ch": INF})

const IMP_LASCAS := ["lasca1", "lasca2", "lasca3"]
func efeitos(dt: float) -> void:
	# pedaços: caem (ou sobem), freiam e param no chão; a lista se arruma no lugar, sem criar outra a cada quadro
	var n := 0
	for q in parts:
		q.t -= dt
		if q.t <= 0.0: continue
		q.vy += q.p * dt
		if q.at > 0.0:
			var fr := maxf(0.0, 1.0 - q.at * dt)
			q.vx *= fr; q.vy *= fr
		q.x += q.vx * dt; q.y += q.vy * dt; q.g += q.gi * dt
		if q.y > q.ch and q.vy > 0.0:
			if q.f == "lasca" and q.vy > 1.8:      # a pedra quica
				q.y = q.ch; q.vy *= -0.36; q.vx *= 0.55; q.gi *= 0.4
			elif q.f == "gota": continue
			else:      # assentou: vira marca no chão, embaixo de quem passar por cima
				var m := imp_marca("folha" if q.f == "folha" else IMP_LASCAS[int(q.r * 10000.0) % 3], q.x, q.ch, q.r * 2.8, q.r * 2.8, q.t + 0.25, q.cor, 0.5)
				m.g = q.g; m.ach = 0.85; m.vira = false
				continue
		parts[n] = q
		n += 1
	parts.resize(n)
	n = 0
	for q in textos:
		q.t -= dt
		if q.t <= 0.0: continue
		if q.has("num"):
			q.y += q.vy * dt; q.vy *= exp(-3.2 * dt)
		else: q.y -= dt * 0.9
		textos[n] = q
		n += 1
	textos.resize(n)
	n = 0
	var brotos := []
	for q in fx:
		if q.has("marcas"):      # a camada do chão
			var k := 0
			for m in q.marcas:
				m.t -= dt
				if m.t <= 0.0: continue
				q.marcas[k] = m
				k += 1
			q.marcas.resize(k)
			if k == 0: continue
		else:
			q.t -= dt
			if q.t <= 0.0: continue
			if q.tipo == "brota": brotos.append(q)
		fx[n] = q
		n += 1
	fx.resize(n)
	for q in brotos: imp_brota(q, dt)      # fora do laço: ele põe marcas novas na mesma lista
	for k in imp_tranco.keys():
		var q: Dictionary = imp_tranco[k]
		q.t += dt
		if q.t >= IMP_VOLTA:
			imp_tranco.erase(k); recuo.erase(k)
		else: recuo[k] = (q.de as Vector2).lerp(q.ate, q.t / 0.035) if q.t < 0.035 else (q.ate as Vector2) * pow(1.0 - (q.t - 0.035) / (IMP_VOLTA - 0.035), 3.0)
	for k in imp_leva.keys():
		var q: Dictionary = imp_leva[k]
		q.t += dt
		if q.t >= IMP_LEVA: imp_leva.erase(k)
		else: q.v = q.de * (1.0 - smoothstep(0.0, 1.0, sqrt(clampf(q.t / IMP_LEVA, 0.0, 1.0))))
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
		if p.fim == null:      # depois do fim o tiro que ia no ar para e some
			for q in p.projs: AURA.rastro(self, q, dt)
		for s in p.estr: AURA.ferido(self, s, dt)      # totem machucado solta fumaça e, perto do fim, pega fogo
		for u in p.unid:
			AURA.solta(self, u, dt)      # o efeito próprio das feras especiais
			if not u.voa and not u.predio and u.tMov >= 0 and p.t - u.tMov < 0.1 and randf() < dt * (5.0 if u.r >= 0.7 else 2.2):
				parts.append({"x": u.x - u.dx * 0.2, "y": u.y + u.r * 0.7, "vx": -u.dx * 0.4, "vy": -0.25, "t": 0.4, "max": 0.4, "cor": Color(imp_terra(0), 0.6), "r": 0.1 + u.r * 0.17,
					"f": "fumo", "g": randf() * TAU, "gi": 0.0, "p": 0.0, "at": 0.0, "ch": INF})
			# fera do elemento da maré (anda e bate mais): de vez em quando sobe do pé uma faísca com a forma do elemento,
			# pelos lados do corpo (por cima dele, na mesma cor, ela sumia)
			if u.vivo and u.nasce <= 0 and u.el == p.mare.atual and randf() < dt / 0.55:
				var bx: float = randf_range(0.6, 1.05) * u.r * (1.0 if randf() < 0.5 else -1.0)
				parts.append({"x": u.x + bx, "y": u.y + u.r * 0.5 - (0.7 if u.voa else 0.0), "vx": signf(bx) * 0.08, "vy": -1.0,
					"t": 0.75, "max": 0.75, "cor": D.COR[u.el], "r": 0.09 if u.el == "pedra" else 0.14, "f": FORMA[u.el], "g": randf() * TAU, "gi": 1.5, "p": 0.0, "at": 0.0, "ch": INF})
	if not aviso.is_empty() and contagem <= 0 and vai <= 0:
		aviso.t -= dt
		if aviso.t <= 0: aviso = {}
	if not feed.is_empty():
		feed.t -= dt
		if feed.t <= 0: feed = {}
	alarme_t = maxf(0.0, alarme_t - dt)
	fase_t = maxf(0.0, fase_t - dt)
	trauma = maxf(0.0, trauma - dt * 1.6)

## Construção brotando: terra e poeira saem do pé dela enquanto ela sobe, e o chão racha em volta.
func imp_brota(q: Dictionary, dt: float) -> void:
	var antes: float = q.passou
	q.passou += dt
	var chao: float = q.y + q.r * 0.45
	if antes == 0.0: imp_marca("rachadura1", q.x, chao, q.r * 2.2, q.r * 3.6, 1.7)
	if int(antes / 0.07) != int(q.passou / 0.07) and q.passou < 0.5:
		var l := 1.0 if int(q.passou / 0.07) % 2 == 0 else -1.0
		imp_solta("fumo", q.x + l * q.r * randf_range(0.6, 1.1), chao, INF, 1, 1.6, Vector2.ZERO, Color(imp_terra(0), 0.9), 0.95)
		imp_solta("lasca", q.x + l * q.r * 0.7, chao - 0.1, chao + 0.1, 1, 2.4, Vector2.ZERO, imp_terra(1), 1.1)
	if antes < 0.45 and q.passou >= 0.45: imp_poeira(q.x, chao, q.r * 1.2, 0.9, 8, 0.95)

# ---------- entrada ----------
var dedo_mouse := -1          # o dedo que o Godot está transformando em mouse
var _emul_q := -1             # quadro e lugar do último clique que o Godot fez de um toque
var _emul_pos := Vector2.ZERO
## O dedo que não virou mouse também aperta: o botão de cima que estiver embaixo dele responde. Numa carta da mão ele só escolhe (o arrasto
## continua sendo do primeiro dedo), e nem isso se o primeiro já carrega uma carta: ela viraria outra no meio do gesto.
func toca_outro_dedo(pos: Vector2) -> bool:
	if tela == "menu" and palco_t > -9.0 and tv - palco_t < 1.5: return true      # o primeiro dedo arrasta o palco (ainda pode trocar de rival): o outro não aperta nada do lobby
	for k in range(botoes.size() - 1, -1, -1):
		var b: Dictionary = botoes[k]
		if not b.r.has_point(pos): continue
		if b.f.get_method() == &"pega_carta":
			if not arrasta: escolhe(b.f.get_bound_arguments()[0])
		else: b.f.call()
		return true
	return false
func _unhandled_input(ev: InputEvent) -> void:
	if position.x != 0.0 and (ev is InputEventMouse or ev is InputEventScreenTouch): ev = make_input_local(ev)      # janela larga: o jogo é a coluna do meio
	if tela == "menu": arrasta_palco(ev)
	if ev is InputEventScreenTouch:      # o Godot só transforma em mouse o primeiro dedo: o outro polegar no vale também joga
		if ev.pressed and _emul_q == Engine.get_process_frames() and _emul_pos.distance_squared_to(ev.position) < 1.0:
			dedo_mouse = ev.index; _emul_q = -1      # este toque já respondeu como clique: uma resposta só, mesmo com dedo_mouse fora de passo
		elif ev.pressed and dedo_mouse < 0: dedo_mouse = ev.index
		elif ev.index == dedo_mouse:
			if not ev.pressed: dedo_mouse = -1
		elif ev.pressed and toca_outro_dedo(ev.position): pass      # o outro polegar numa carta ou num botão
		elif ev.pressed and tela == "partida" and not pausa and dentro_do_vale(ev.position) and not botoes.any(func(b): return b.r.has_point(ev.position)) and (sel >= 0 or retoma_da_fila()):
			arrasta = false
			solta(ev.position)
		return
	if ev is InputEventMouse:
		toque = ev.device == InputEvent.DEVICE_ID_EMULATION
	if ev is InputEventMouseMotion:
		mouse = ev.position
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		mouse = ev.position
		if toque:      # o Godot manda o clique emulado antes do toque que o gerou: é ele que diz qual dedo é o mouse
			if ev.pressed: _emul_q = Engine.get_process_frames(); _emul_pos = ev.position
			else: dedo_mouse = -1
		if ev.pressed:
			for k in range(botoes.size() - 1, -1, -1):   # o que foi desenhado por último está por cima e ganha o toque
				if botoes[k].r.has_point(ev.position):
					botoes[k].f.call(); return
			if tela == "partida" and not pausa and dentro_do_vale(ev.position) and (sel >= 0 or retoma_da_fila()):      # a que espera na fila muda de lugar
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
		elif ajustes:
			if ev.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]: fecha_ajustes()
		elif ev.keycode == KEY_ESCAPE and tela != "partida": volta(true)
		elif tela == "menu" and ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			if not revela.is_empty(): toca_revela()      # com uma carta nova na tela, a tecla passa a apresentação
			elif perfil.rival_liberado(rival_ver): batalha()
			else: nega_rival()
		elif tela == "menu" and ev.keycode in [KEY_LEFT, KEY_RIGHT]:
			var alvo_r: int = rival_ver + (1 if ev.keycode == KEY_RIGHT else -1)
			if revela.is_empty() and alvo_r >= 0 and alvo_r < D.RIVAIS.size(): ve_rival(alvo_r)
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
				elif carta_na_fila() >= 0 and not pausa: tira_da_fila()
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
	if lado == 1 and p != null and p.rival != null: txt = p.rival.get("falas", {}).get(txt, txt)      # cada rival responde do jeito dele
	baloes[lado] = {"txt": txt, "t": 2.4}
	som.toca("clique")

func desenha_baloes() -> void:
	for k in 2:
		var b: Dictionary = baloes[k]
		if b.is_empty(): continue
		var ent := clampf((2.4 - b.t) / 0.16, 0, 1)
		var larg := maxf(3.0, b.txt.length() * 0.34 + 1.1)      # largura em casas, antes de crescer
		var cabe := minf(1.0, 7.0 / (larg * 1.45))               # fala comprida: letra menor, para o balão não passar de 7 casas nem sair da tela
		var sc := (0.5 + 0.5 * ent + 0.12 * sin(ent * PI)) * 1.45 * cabe
		# o seu sai do seu Coração, à direita. O do rival fica à esquerda do Coração dele, com o bico para a direita: do outro lado
		# ele tapava a carta que o rival acabou de jogar e a vida do totem
		var c := w2s(13.6, 29.4) if k == 0 else w2s(7.2 - larg * 1.45 * cabe / 2, 1.6)
		var a := clampf(b.t / 0.3, 0, 1)
		var w := larg * esc * sc
		var h := 1.3 * esc * sc
		if k == 1 and menu_reacao and not pausa: c.y = maxf(c.y, TOPO + 102 + h / 2)      # a fileira de reações aberta fica por cima: a fala do rival desce para baixo dela
		var fundo := Color("#fbf1cf", a) if k == 0 else Color("#e4d2ff", a)
		var r := Rect2(c - Vector2(w, h) / 2, Vector2(w, h))
		if k == 0: draw_colored_polygon(PackedVector2Array([r.position + Vector2(2, h * 0.28), r.position + Vector2(-0.6 * esc * sc, h * 0.62), r.position + Vector2(2, h * 0.78)]), fundo)
		else: draw_colored_polygon(PackedVector2Array([Vector2(r.end.x - 2, r.position.y + h * 0.28), Vector2(r.end.x + 0.6 * esc * sc, r.position.y + h * 0.62), Vector2(r.end.x - 2, r.position.y + h * 0.78)]), fundo)
		caixa(r, fundo, Color(0, 0, 0, 0), 0, int(0.45 * esc * sc))
		draw_set_transform(c, 0.0, Vector2.ONE * sc / 1.45)      # um tamanho de letra só (veja a contagem)
		escreve(b.txt, Vector2(0, 1), int(0.62 * esc * 1.45), Color(0.11, 0.1, 0.05, a), false)
		draw_set_transform(Vector2.ZERO)
		var qual := REACOES.find(b.txt)      # a reação leva o rostinho dela na ponta do balão, que chega com um pulo
		if qual >= 0: emote(qual, Vector2(r.end.x if k == 0 else r.position.x, r.position.y + h * 0.1 - 0.35 * esc * sin(ent * PI)), h * 1.5, a)

## Rostinho de uma reação (arte/ui/emotes.png, na ordem de REACOES).
func emote(i: int, c: Vector2, lado: float, a := 1.0) -> void:
	draw_texture_rect_region(_t("ui/emotes"), Rect2(c - Vector2(lado, lado) / 2, Vector2(lado, lado)), Rect2(i * 128, 0, 128, 128), Color(1, 1, 1, a))

var pegou_em := Vector2.ZERO  # onde o dedo apertou na carta
var mirando := -9.0           # quando o dedo apertou no vale com a carta já escolhida
func mira() -> Vector2:
	if not (toque and arrasta): return mouse
	# toque rápido no vale: cai embaixo do dedo; segurando, a mira sobe para o dedo não tapar
	return mouse - Vector2(0, 1.6 * esc * (1.0 if mirando < 0.0 else smoothstep(0.1, 0.25, tv - mirando)))

## A arte passa do vale (mata dos dois lados): tocar ali vale como a beirada mais perto, em vez de não fazer nada.
func dentro_do_vale(v: Vector2) -> bool:
	var vs := area_jogo()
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
## Saiu do painel antes do escudo da liga nova bater: a fanfarra toca na saída, uma vez só.
func liga_na_saida() -> void:
	if fim_liga_t >= 0.0 and fim_liga_passo < 2:
		fim_liga_passo = 3
		som.toca("liga"); vibra("nivel")

func proxima_partida() -> void:
	if fenda_fecha: return      # já está saindo: o segundo Enter não repete a moeda
	liga_na_saida()
	if not bau.is_empty() and bau.fase == "fechado": som.toca("moeda")    # saiu sem abrir: as moedas já entraram
	var novo: int = premio.get("liberou_i", -1)
	if novo >= 0:
		rival_i = novo; rival_ver = novo
	batalha()

## Botão "Lobby" do painel do fim: a mesma saída do voltar do Android, passando pela fenda.
func sai_do_fim() -> void:
	liga_na_saida()
	pela_fenda(vai_menu)

var novo_rival_t := -9.0      # quando o lobby abriu no rival recém-liberado (selo "NOVO RIVAL!")
var novo_rival_i := -1        # qual rival ganha o selo
var final_t := 0.0            # o que falta do final (o vale parado mostrando o Coração cair) antes do painel
func vai_menu() -> void:
	if not bau.is_empty() and bau.fase == "fechado": som.toca("moeda")    # saiu sem abrir: as moedas já entraram
	bau = {}; festa_nv = {}; revela = {}
	for l in ["verso fim", "subida", "verso", "nova"] + (["regra carta", "regra preco"] if p != null else []): solta_lugar(l)      # as duas cartas do Guia ficam entre abas; só a partida as solta
	solta_imagens()
	aquece_revela()      # com a fenda fechada ninguém vê a carga das imagens
	var novo: int = premio.get("liberou_i", -1)
	if novo >= 0:
		# a vitória liberou o próximo rival: o lobby já abre nele, com o selo e a fanfarra (depois das feras novas, se houver)
		rival_i = novo; rival_ver = novo
		novo_rival_t = -9.0; novo_rival_i = novo
		premio.erase("liberou_i")
	tela = "menu"
	if p != null: solta_letras()      # vindo da partida (fenda fechada): as letras dela e do painel do fim saem; troca de aba não passa aqui
	p = null
	pausa = false
	sair_conf = false
	final_t = 0.0

## Selo "NOVO RIVAL!" e fanfarra: o lobby chama quando já não há carta nova para apresentar.
func anuncia_rival() -> void:
	novo_rival_t = tv + 0.25
	get_tree().create_timer(0.25).timeout.connect(func(): if tela == "menu": som.toca("liga"))

var audio_t := -9.0             # quando o som foi trocado (o nome do modo aparece um instante na barra)
func troca_audio() -> void:
	poe_audio((perfil.audio + 2) % 3)

func poe_audio(q: int) -> void:
	perfil.audio = q
	if perfil.audio == 0: som.toca("clique")      # o clique ainda sai antes de calar, para o som desligado não parecer travado
	som.audio = perfil.audio
	perfil.salva()
	if perfil.audio != 0: som.toca("clique")
	audio_t = tv

const NOMES_AUDIO := ["desligado", "sem música", "com música"]
func nome_audio() -> String:
	return "Som " + NOMES_AUDIO[perfil.audio]

# ---------- vibração do celular ----------
## Um toque curto no que a mão deve sentir: [duração em ms, força de 0 a 1, descanso em segundos até a próxima]. Durante o descanso só
## entra uma mais longa que a última, para uma briga grande não virar um zumbido. Desliga em Ajustes ou na pausa (perfil.vibrar).
const VIBRA := {"fila": [8, 0.3, 0.1], "carta": [14, 0.4, 0.1], "golpe": [22, 0.6, 0.45], "coracao": [40, 0.9, 0.8], "queda": [75, 1.0, 0.35],
	"vitoria": [60, 0.8, 0.2], "vitoria_fim": [150, 1.0, 0.4], "nivel": [35, 0.7, 0.2], "festa": [65, 1.0, 0.3]}
var vibra_ms := 0                # duração da última
var vibrou := {}                 # quantas vezes cada uma já tocou (os testes conferem)
func vibra(que: String) -> void:
	var q: Array = VIBRA[que]
	if not perfil.vibrar or not pode_vibrar() or (vibra_cd > 0.0 and q[0] <= vibra_ms): return
	vibra_ms = q[0]; vibra_cd = q[2]
	vibrou[que] = vibrou.get(que, 0) + 1
	Input.vibrate_handheld(q[0], q[1])

## O aparelho vibra? No PC não; no navegador, só onde ele oferece (o Safari do iPhone não oferece).
var _pode_vibrar := -1
func pode_vibrar() -> bool:
	if _pode_vibrar < 0:
		_pode_vibrar = int(celular())
		if OS.has_feature("web"):
			var tem = Engine.get_singleton("JavaScriptBridge").eval("'vibrate' in navigator", true)
			if tem == null or not tem: _pode_vibrar = 0
	return _pode_vibrar == 1

func poe_leve(sim: bool) -> void:
	perfil.leve = sim
	perfil.salva()
	leveza.fixa(sim)
	som.toca("clique")

func troca_vibrar() -> void: poe_vibrar(not perfil.vibrar)

func poe_vibrar(sim: bool) -> void:
	perfil.vibrar = sim
	perfil.salva()
	som.toca("clique")
	vibra_cd = 0.0
	vibra("nivel")      # ligou: já sente como é

var toque_k := ""             # carta tocada uma vez com o dedo na tela de baralho: o segundo toque é que mexe nela
func abre_baralho() -> void:
	tela = "baralho"; modo_melhora = false; toque_k = ""
	if foco_k == "" and not perfil.baralho.is_empty(): foco_k = perfil.baralho[0]
	info = dica_baralho()
	baralho_antes = []
	som.toca("clique")

func dica_baralho() -> String:
	if modo_melhora: return "Toque numa carta para ver o preço e o que muda no próximo nível." if toque else "Clique numa carta para ver o preço e o que muda. O botão Melhorar da ficha é que compra."
	return "Toque numa carta para ver a ficha dela." if toque else "Clique numa carta para pôr ou tirar do baralho."

func ficha_baralho(k: String) -> void:
	var c := D.carta(k)
	# vendo os preços, a grade nunca compra (nem no PC, nem no segundo toque): mostra a ficha, e o botão "Melhorar" dela, com o preço, é que gasta
	if modo_melhora:
		toque_k = ""; foco_k = k; som.toca("clique")
		var preco: int = perfil.custo_nivel(k)
		if not perfil.liberada(k): info = perfil.troca(k)          # trancada: só o aviso da liga, não muda nada
		elif preco < 0: info = c.nome + " já está no nível máximo."
		elif perfil.moedas < preco: info = "Faltam %s moedas para melhorar %s." % [Perfil.milhar(preco - perfil.moedas), c.nome]
		else: info = "Melhorar %s custa %s moedas: use o botão da ficha." % [c.nome, Perfil.milhar(preco)]
		return
	# com o dedo não há "passar por cima": o primeiro toque mostra a ficha e diz o que o segundo vai fazer
	if toque and toque_k != k:
		toque_k = k; foco_k = k; som.toca("clique")
		if not perfil.liberada(k): info = perfil.troca(k)          # trancada: só o aviso da liga, não muda nada
		elif perfil.baralho.has(k): info = "Toque de novo para tirar %s do baralho." % c.nome
		elif perfil.baralho.size() >= 8: info = "O baralho já tem 8 cartas. Tire uma para trocar."
		else: info = "Toque de novo para pôr %s no baralho." % c.nome
		return
	toque_k = ""
	poe_ou_tira(k)

## Sobe o nível da carta com as moedas: só pelo botão "Melhorar" da ficha, que mostra o preço.
func compra_nivel(k: String) -> void:
	var c := D.carta(k)
	toque_k = ""
	if not perfil.liberada(k):
		info = perfil.troca(k); som.toca("nega"); return
	var custo: int = perfil.custo_nivel(k)
	if custo < 0:
		info = c.nome + " já está no nível máximo."
	elif perfil.melhora(k):
		foco_k = k
		abre_festa_nv(k)
		info = c.nome + " subiu para o nível " + str(perfil.nivel(k)) + " (+" + str(roundi((perfil.nivel(k) - 1) * D.NIVEL_GANHO * 100)) + "% de vida e dano)."
	else:
		som.toca("nega")
		falta_moeda_t = tv
		info = "Faltam " + Perfil.milhar(custo - perfil.moedas) + " moedas para melhorar " + c.nome + ". Vença partidas e cumpra as missões."

## Põe a carta no baralho ou tira dele: segundo toque na grade ou o botão da ficha.
func poe_ou_tira(k: String) -> void:
	var c := D.carta(k)
	toque_k = ""
	var aviso_troca: String = perfil.troca(k)
	if aviso_troca != "":
		info = aviso_troca; som.toca("nega"); return
	baralho_antes = []      # mexeu à mão no baralho sorteado: ele já é seu
	som.toca("clique")
	chegou_carta[k] = tv      # a carta que entrou ou saiu dá um pulinho no lugar dela
	info = c.nome + (" entrou no baralho." if perfil.baralho.has(k) else " saiu do baralho. Escolha outra para o lugar dela.")

func alterna_melhora() -> void:
	modo_melhora = not modo_melhora
	toque_k = ""             # o toque pendente era de outro modo: não pode virar compra num toque só
	info = dica_baralho()
	som.toca("clique")

var baralho_antes: Array = []    # o baralho que o Padrão ou o Sortear trocou: o Desfazer traz de volta
func baralho_padrao() -> void:
	poe_baralho(D.BARALHO_PADRAO.duplicate(), "Este é o baralho do começo.")

func baralho_sorteado() -> void:
	var livres := D.todas().filter(func(k): return perfil.liberada(k))
	var r = preload("res://regras/rng.gd").new(randi())
	poe_baralho(D.baralho_rival(r, livres), "Oito cartas sorteadas entre as suas.")

## Troca o baralho inteiro de uma vez, guardando o que o jogador tinha montado: um toque sem querer não apaga o trabalho dele.
func poe_baralho(novo: Array, txt: String) -> void:
	toque_k = ""
	if baralho_antes.is_empty(): baralho_antes = perfil.baralho.duplicate()
	if novo == baralho_antes: baralho_antes = []
	perfil.baralho = novo; perfil.salva(); som.toca("vira")
	info = txt
	onda_cartas()

func desfaz_baralho() -> void:
	var volta := baralho_antes
	baralho_antes = []
	perfil.baralho = volta; perfil.salva(); som.toca("vira")
	info = "O seu baralho voltou."
	onda_cartas()

## As oito do baralho novo saltam uma a uma na grade, na ordem em que aparecem nela.
func onda_cartas() -> void:
	var i := 0
	for k in D.todas():
		if perfil.baralho.has(k):
			chegou_carta[k] = tv + i * 0.035; i += 1

## Toque no baú: chacoalha; de novo, abre na hora; e, com ele aberto, as moedas que ainda voam chegam de uma vez.
func abre_bau_clique() -> void:
	if tela != "fim" or bau.is_empty(): return
	match bau.fase:
		"fechado": bau.fase = "treme"; bau.t0 = tv; som.toca("chacoalha"); vibra("carta")
		"treme": bau.fase = "aberto"; bau.t0 = tv
		"aberto": bau.t0 = minf(bau.t0, tv - 2.0)

var ja_escolhida := false     # apertou uma carta que já estava escolhida: só desfaz se soltar em cima dela mesma
func pega_carta(i: int) -> void:
	var da_fila := carta_na_fila() == i
	ja_escolhida = sel == i or da_fila      # tocar na que espera na fila também desfaz; arrastar muda ela de lugar
	if da_fila: retoma_da_fila()
	elif not ja_escolhida: escolhe(i)
	arrasta = sel == i
	mirando = -9.0
	pegou_em = mouse

func escolhe(i: int) -> void:
	if pausa or p == null or p.fim != null:
		return
	var f := carta_na_fila()
	if f >= 0:      # escolher qualquer carta desfaz a fila; a própria carta dela só desfaz
		tira_da_fila()
		if f == i:
			sel = -1; return
	sel = -1 if sel == i else i
	if sel >= 0 and contagem <= 0: dica("escolheu")

## Fila: a carta pedida quando faltava pouca essência espera no lugar escolhido e entra sozinha (as regras ficam em Partida.na_fila).
## Devolve o lugar dela na mão, ou -1.
func carta_na_fila() -> int:
	return -1 if p == null or p.na_fila[0] == null else p.maos[0].mao.find(p.na_fila[0].chave)

func tira_da_fila() -> void:
	p.na_fila[0] = null
	som.toca("clique")

## Tira a carta da fila e deixa ela escolhida, para mirar de novo (tocar noutro ponto do vale ou arrastar a carta).
func retoma_da_fila() -> bool:
	var i := carta_na_fila()
	if i < 0 or pausa or p.fim != null: return false
	p.na_fila[0] = null
	sel = i
	return true

var fila_de := 1.0          # quanta essência faltava quando a carta entrou na fila (a etiqueta enche a partir daí)
var fila_t := -9.0          # quando ela entrou
const Y_OBJETIVO := 21.8   # altura, no vale, do "Derrube o Coração do rival" que a contagem mostra
func solta(pos: Vector2, levada := false) -> void:
	if p.fim != null: return
	var w := casa_de(pos)
	var chave: String = p.maos[0].mao[sel]
	var c := D.carta(chave)
	var perto: Dictionary = p.lugar_perto(0, chave, w.x, w.y)      # no campo do rival ou em cima de um totem: cai no ponto permitido mais perto
	w = Vector2(perto.x, perto.y)
	var ty := acima(chave, w.y)
	if contagem > 0:
		# o objetivo é desenhado por cima do vale: o aviso sobe de cima dele para não ficar escondido
		if ty > Y_OBJETIVO - 2.2 and ty < Y_OBJETIVO + 1.8: ty = Y_OBJETIVO - 2.2
		texto(w.x, ty, "Espere o Vai!", Color("#ffd54f"), 0.75); som.toca("nega"); return
	var falta: float = c.custo - p.ess[0]
	if falta > D.FILA_FALTA:
		texto(w.x, ty, "Faltam %d de essência" % ceili(falta), Color("#ff8a80"), 0.75); som.toca("nega"); return
	if not p.pode_colocar(0, chave, w.x, w.y):
		texto(w.x, ty, motivo_recusa(chave, w.x, w.y), Color("#ff8a80"), 0.75); som.toca("nega"); return
	if falta > 0.0:      # falta pouco: espera na fila, no lugar escolhido, e entra sozinha
		p.poe_na_fila(0, chave, w.x, w.y)
		fila_de = falta; fila_t = tv
		som.toca("fila")
		vibra("fila")
		sel = -1
		return
	if not levada: voos.append({"chave": chave, "de": mao_r[sel].get_center(), "tam": mao_r[sel].size, "ate": w2s(w.x, w.y), "t": 0.0, "max": 0.26})
	p.joga_carta(0, sel, w.x, w.y)
	le_eventos()
	dica("jogou")
	vibra("carta")
	sel = -1

## Altura do vale logo acima da fera fantasma que a mira desenha: dali sobem as recusas e ali fica a etiqueta da fila.
func acima(chave: String, y: float) -> float:
	var c := D.carta(chave)
	return maxf(0.8, y if c.feitico else y - c.r * 0.28 - c.r * (3.7 if c.predio else 4.4) * pow(c.r / 0.5, 0.3) * 0.8 - 0.35)

## Por que a carta não entrou. Desde que a carta solta no lugar errado cai no ponto permitido mais perto (Partida.lugar_perto), o lugar
## quase nunca recusa nada: "Só no seu lado", "Na fenda não", "Longe demais" e "Perto demais do totem" deixaram de acontecer. Sobra não
## haver espaço livre em volta (o seu lado tomado de construções, por exemplo).
func motivo_recusa(chave: String, _x: float, _y: float) -> String:
	return "Sem espaço para construir" if D.carta(chave).predio else "Sem espaço por perto"

## Mira da carta escolhida, por cima de feras e totens: a fera fantasma (ou o círculo do feitiço), o alcance de quem
## atira, um X onde ela não pode cair e setas nas feras do rival: verde para cima em quem ela vence, vermelha para baixo em quem resiste.
const COR_FILA := Color("#ffcf5a")      # dourado da fila: falta pouca essência e a carta espera
var abalo_px := Vector2.ZERO      # quanto o tremor deslocou o vale neste quadro (só durante o desenho dele)
func desenha_mira() -> void:
	if tela != "partida":
		return
	desenha_na_fila()
	if sel < 0:
		return
	var chave: String = p.maos[0].mao[sel]
	var cs := D.carta(chave)
	var alvo := mira() + abalo_px     # treme com o vale e julga o mesmo ponto em que a carta vai cair
	if dentro_do_vale(mira()) and (not toque or arrasta):      # com o dedo, a fera fantasma só aparece enquanto ele está na tela
		var w := casa_de(alvo)
		var dedo := w
		var perto: Dictionary = p.lugar_perto(0, chave, w.x, w.y)      # a fera fantasma aparece onde a carta vai nascer de verdade
		w = Vector2(perto.x, perto.y)
		alvo = w2s(w.x, w.y)
		if dedo.distance_to(w) > 0.8:
			# o ponteiro está onde a carta não pode nascer: um anel marca o lugar pedido e os traços correm dele até onde ela vai nascer
			var de := w2s(dedo.x, dedo.y)
			var rumo := (alvo - de).normalized()
			draw_arc(de, 0.3 * esc, 0, TAU, 20, Color(1, 1, 1, 0.55), 0.07 * esc, true)
			draw_dashed_line(de + rumo * (0.34 + fposmod(tv * 1.6, 0.56)) * esc, alvo, Color(1, 1, 1, 0.7), 0.09 * esc, 0.28 * esc, false, true)
		var falta: float = cs.custo - p.ess[0]
		var cabe: bool = p.pode_colocar(0, chave, w.x, w.y) and falta <= D.FILA_FALTA
		var espera: bool = cabe and falta > 0.0 and contagem <= 0      # falta pouca essência: soltar aqui põe na fila
		var cor := Color(1, 0.4, 0.4, 0.8)
		if cabe: cor = Color(COR_FILA if espera or falta > 0.0 else D.COR[cs.el], 0.8)
		fantasma(chave, alvo, cor, (0.62 if falta > 0.0 else 0.8) if cabe and contagem <= 0 else 0.35)
		if espera: etiqueta_fila(w2s(w.x, acima(chave, w.y)) + Vector2(0, -6), 0.9, "Vai para a fila")
		elif not cabe and not cs.feitico:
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

## A fera fantasma (de costas e na quantidade certa, como vai nascer), com o alcance de quem atira, ou o círculo do feitiço.
func fantasma(chave: String, alvo: Vector2, cor: Color, a: float) -> void:
	var cs := D.carta(chave)
	if cs.feitico:
		var rf: float = cs.raio * esc
		elipse(alvo, rf, rf, Color(cor.darkened(0.55), 0.2))
		elipse(alvo, rf, rf, Color(0.02, 0.05, 0.06, 0.45), 5.0)
		elipse(alvo, rf, rf, Color(cor.lightened(0.25), 0.95), 2.5)
		return
	if cs.alc > 1:   # alcance de quem atira: círculo tracejado com sombra, para ler até na neve
		alcance(alvo, (cs.alc + cs.r) * esc, Color(cor, 0.85))
	var tx := _t("feras/" + chave + "_costas")
	var ef: float = escala_fera(chave, cs.r, cs.predio)
	var casa := casa_de(alvo)
	for d: Vector2 in ([Vector2(0, -0.5), Vector2(-0.55, 0.4), Vector2(0.55, 0.4)] if cs.qtd == 3 else ([Vector2(-0.42, 0), Vector2(0.42, 0)] if cs.qtd == 2 else [Vector2.ZERO])):
		# cada fera aparece onde a partida vai pôr: presa na borda do vale e fora da água da fenda (as mesmas contas de joga_carta)
		var uy := clampf(casa.y + d.y, 0.5, D.H - 0.5)
		if not cs.voa and uy > D.FY0 and uy < D.FY1: uy = D.FY1 + 0.01 if casa.y >= D.FY1 else D.FY0 - 0.01
		var pe := w2s(clampf(casa.x + d.x, 0.5, D.W - 0.5), uy) if cs.qtd > 1 else alvo
		elipse(pe, cs.r * 1.4 * esc, cs.r * 0.65 * esc, cor, 2.0)
		draw_set_transform(pe + Vector2(0, -cs.r * 0.28) * esc, 0, Vector2(ef, ef))
		var pm := pintada_partida(chave, 0)
		if pm != null:      # a mira mostra a mesma pintura que vai entrar no vale
			var us: Rect2 = Medidas.USADA[chave]
			var hm := us.size.y * 1.12
			var wm := hm * pm.get_width() / pm.get_height()
			draw_texture_rect(pm, Rect2(us.get_center().x - 128 - wm / 2.0, us.end.y - 160 - hm, wm, hm), false, Color(1, 1, 1, a))
		else: draw_texture(tx, Vector2(-128, -160), Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)

## Círculo tracejado do alcance: uma malha por tamanho, feita uma vez (traço por traço eram 88 linhas suavizadas por quadro).
var _alcances := {}
var _alcances_velhos := {}
func alcance(c: Vector2, raio: float, cor: Color) -> void:
	var k := roundi(raio)
	if not _alcances.has(k):
		if _alcances.size() > 40:
			_alcances_velhos = _alcances; _alcances = {}      # a janela mudou de tamanho muitas vezes
		var v := PackedVector2Array()
		var cs := PackedColorArray()
		var ix := PackedInt32Array()
		for faixa: Array in [[2.0, 1.2, 0.0], [1.0, 1.0, 1.0]]:      # a sombra embaixo e o traço em cima: meia largura, borda suave e quanto da cor
			for i in 44:
				for j in 4:
					var z := v.size()
					for ang: float in [TAU * (i + j * 0.1375) / 44.0, TAU * (i + (j + 1) * 0.1375) / 44.0]:
						for o: float in [-faixa[0] - faixa[1], -faixa[0], faixa[0], faixa[0] + faixa[1]]:
							v.append(Vector2(cos(ang), sin(ang)) * (raio + o))
							var forte: bool = absf(o) <= faixa[0]
							cs.append(Color(1, 1, 1, 1.0 if forte else 0.0) if faixa[2] > 0.0 else Color(0, 0, 0, 0.35 if forte else 0.0))
					for o in 3: ix.append_array([z + o, z + o + 1, z + o + 4, z + o + 1, z + o + 5, z + o + 4])
		_alcances[k] = malha(v, ix, cs)
	draw_mesh(_alcances[k], null, Transform2D(0.0, c), cor)

## A carta que espera na fila: a fera fantasma pulsando no lugar escolhido e a etiqueta que enche até ela entrar.
func desenha_na_fila() -> void:
	var q = p.na_fila[0]
	if q == null: return
	var pos := w2s(q.x, q.y)
	var entra := clampf((tv - fila_t) / 0.18, 0.0, 1.0)
	fantasma(q.chave, pos, Color(COR_FILA, 0.6 + 0.25 * sin(tv * 6)), (0.55 + 0.2 * sin(tv * 6)) * entra)
	etiqueta_fila(w2s(q.x, acima(q.chave, q.y)) + Vector2(0, -6 - 10.0 * (1.0 - entra)), 1.0 + 0.25 * sin(entra * PI))

## Etiqueta da fila, com um fio que enche conforme a essência chega.
func etiqueta_fila(c: Vector2, s := 1.0, txt := "Na fila") -> void:
	var m := fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x / 2 + 13      # meia largura
	var r := Rect2(-m, -15, m * 2, 30)
	c.x = clampf(c.x, m + 5, area_jogo().x - m - 5)
	draw_set_transform(c, 0.0, Vector2(s, s))
	caixa_lisa(r.grow(2), Color(0.02, 0.03, 0.06, 0.9), 14)
	caixa_lisa(r, Color("#3b3016", 0.95), 13)
	var q = p.na_fila[0]
	if q != null:
		var cheio := clampf(1.0 - (D.carta(q.chave).custo - p.ess[0]) / maxf(fila_de, 0.05), 0.0, 1.0)
		caixa_lisa(Rect2(-m + 9, 7, m * 2 - 18, 4), Color(0, 0, 0, 0.55), 2)
		if cheio > 0.05: caixa_lisa(Rect2(-m + 9, 7, (m * 2 - 18) * cheio, 4), COR_FILA, 2)
	escreve(txt, Vector2(0, -4 if q != null else -1), 17, Color("#fff1d0"), false)
	draw_set_transform(Vector2.ZERO)

## Contagem do começo: a carta do rival entra deslizando (fera, nome, dificuldade e jeito de jogar) e o objetivo aparece no seu lado.
func desenha_apresentacao() -> void:
	var rv = p.rival
	if rv == null:
		return
	var t := 3.0 - contagem                              # segundos desde o começo
	var sai := clampf(1.0 - contagem / 0.28, 0.0, 1.0)      # nos últimos instantes ela sobe para fora
	var a := clampf(t / 0.12, 0.0, 1.0) * (1.0 - sai * sai)
	if a <= 0.0:
		return
	var vs := area_jogo()
	var cc := w2s(9, 10.2)     # no lado do rival, entre os totens dele e a fenda
	cc.x += vs.x * 0.85 * (1.0 - passa_e_volta(t / 0.42))
	cc.y -= 60.0 * sai * sai
	var r := Rect2(cc.x - 250, cc.y - 88, 500, 176)
	caixa(r, Color(0.03, 0.05, 0.06, 0.8 * a), Color(D.COR.ocaso, 0.7 * a), 2, 18, false)
	var rosto: String = rv.baralho.filter(func(k): return not D.carta(k).feitico)[0]
	var fc := Vector2(r.position.x + 80, r.end.y - 50)
	# a fera pula para dentro da carta: cresce passando um pouco do tamanho, sobe e assenta
	var pf := clampf((t - 0.22) / 0.34, 0.0, 1.0)
	var pulo := sin(pf * PI) * 26.0
	var tf := passa_e_volta(pf)
	var uso: Rect2 = Medidas.USADA[rosto]
	var alt := minf(122.0, 130.0 * uso.size.y / uso.size.x)      # todas do mesmo porte, seja qual for o enquadramento da imagem
	elipse(fc + Vector2(0, 32), 50 * minf(1.0, pf * 1.4), 12 * minf(1.0, pf * 1.4), Color(0, 0, 0, 0.35 * a))
	if pf > 0.0:
		var amassa := 0.1 * sin(clampf((t - 0.56) / 0.2, 0.0, 1.0) * PI)
		var resp := 0.02 * sin(tv * 2.6)
		draw_set_transform(fc + Vector2(0, 34 - pulo), 0, Vector2(tf * (1.0 + amassa - resp), tf * (1.0 - amassa + resp)))
		rosto_fera(rosto, Vector2(0, -alt / 2), alt, Color(1, 1, 1, a))
		draw_set_transform(Vector2.ZERO)
	var tx := r.position.x + 156
	var lw := r.end.x - tx - 16
	var nome: String = rv.nome + ", " + rv.titulo
	var tam := 30
	while tam > 20 and fonte_titulo.get_string_size(nome, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > lw:
		tam -= 1
	# as linhas chegam uma atrás da outra, cada uma de um tico mais à direita
	var l1 := 1.0 - pow(1.0 - clampf((t - 0.26) / 0.22, 0.0, 1.0), 3)
	var l2 := 1.0 - pow(1.0 - clampf((t - 0.36) / 0.22, 0.0, 1.0), 3)
	var l3 := 1.0 - pow(1.0 - clampf((t - 0.46) / 0.22, 0.0, 1.0), 3)
	linha_txt(fonte_titulo, Vector2(tx + 24 * (1.0 - l1), r.position.y + 52), nome, tam, Color("#e4d2ff", a * l1))
	var nv: int = int(rv.get("nivel", 1))
	linha_txt(fonte, Vector2(tx + 24 * (1.0 - l2), r.position.y + 84), D.DIFS[rv.dif].nome + (" · nível %d" % nv if nv > 1 else ""), 20, Color("#ffd54f", a * l2), lw)
	var fala := String(rv.get("fala", ""))
	var tf2 := letra_que_cabe(fonte_texto, fala, Vector2(lw, 28), 21, 18)      # numa linha só, se couber sem ficar miúda
	if fonte_texto.get_string_size(fala, HORIZONTAL_ALIGNMENT_LEFT, -1, tf2).x > lw: tf2 = 21
	texto_quebrado(Vector2(tx + 24 * (1.0 - l3), r.position.y + 116), fala, lw, tf2, Color(1, 1, 1, 0.9 * a * l3), 2)
	# o objetivo, no seu lado do vale, com uma seta apontando para o Coração do rival
	var lo := 1.0 - pow(1.0 - clampf((t - 0.5) / 0.3, 0.0, 1.0), 3)
	var oc := w2s(9, Y_OBJETIVO) + Vector2(0, 40.0 * (1.0 - lo))
	var b := sin(tv * 6) * 4
	var seta := PackedVector2Array([oc + Vector2(0, -50 + b), oc + Vector2(13, -32 + b), oc + Vector2(-13, -32 + b)])
	draw_colored_polygon(seta, Color("#f6e9bd", a * lo))
	seta.append(seta[0])
	draw_polyline(seta, Color(0.05, 0.07, 0.07, 0.85 * a * lo), 2.0, true)
	escreve("Derrube o Coração do rival", oc, 28, Color("#f6e9bd", a * lo), true, true)

## De 0 a 1 passando um pouco do ponto e voltando: entrada com vida, sem parecer travada no fim.
func passa_e_volta(e: float) -> float:
	e = clampf(e, 0.0, 1.0) - 1.0
	return 1.0 + 2.4 * e * e * e + 1.4 * e * e

## 3, 2, 1, Vai!: cada número chega grande e assenta; o "Vai!" estoura com riscos de luz em volta e some crescendo.
## Um tamanho de letra só, mudado pela transformação: cada tamanho novo faz o Godot guardar folhas de letras de 2 MB.
const LETRA_CONTA := 40
func desenha_contagem(vs: Vector2) -> void:
	var c := Vector2(vs.x / 2, w2s(0, 16).y)
	var abre := clampf((3.0 - contagem) / 0.25, 0.0, 1.0) if contagem > 0 else clampf(vai / 0.3, 0.0, 1.0)
	abre = 1.0 - pow(1.0 - abre, 3)
	draw_rect(Rect2(0, c.y - 2.6 * esc * abre, vs.x, 5.2 * esc * abre), Color(0.02, 0.05, 0.06, 0.5 * abre))
	letra_x = 4.1 * esc / LETRA_CONTA
	if contagem > 0:
		var e := ceilf(contagem) - contagem                  # de 0 a 1 dentro de cada segundo
		var sc := 1.0 + 0.75 * pow(1.0 - clampf(e / 0.2, 0.0, 1.0), 2) - 0.12 * smoothstep(0.7, 1.0, e)
		draw_set_transform(c, 0.0, Vector2.ONE * sc * letra_x)
		escreve(str(ceili(contagem)), Vector2.ZERO, LETRA_CONTA, Color(D.COR.luar, clampf(e / 0.1, 0.0, 1.0) * (1.0 - smoothstep(0.72, 1.0, e))), true, true)
	else:
		var e := 1.0 - vai / 0.7
		var solta_se := 1.0 - pow(1.0 - e, 3)
		disco(c, esc * lerpf(2.0, 7.0, solta_se), esc * lerpf(1.0, 2.2, solta_se), Color(1.0, 0.86, 0.45, 0.22 * pow(1.0 - e, 2)))
		for i in 14:
			var ang := TAU * (i + 0.5) / 14.0
			var compr := esc * (0.9 if i % 2 == 0 else 0.55) * (1.0 - e)
			draw_set_transform(c + Vector2(cos(ang) * 1.5, sin(ang) * 0.8) * esc * lerpf(1.2, 4.2, solta_se), Vector2(cos(ang) * 1.5, sin(ang) * 0.8).angle())
			disco(Vector2.ZERO, compr, 0.09 * esc, Color(1.0, 0.92, 0.6, 1.0 - e))
		var sc := passa_e_volta(e / 0.3) + 0.35 * smoothstep(0.6, 1.0, e)
		draw_set_transform(c, 0.06 * (1.0 - clampf(e / 0.3, 0.0, 1.0)), Vector2.ONE * maxf(0.05, sc) * letra_x)
		escreve("Vai!", Vector2.ZERO, LETRA_CONTA, Color(Color("#ffe08a"), 1.0 - smoothstep(0.62, 1.0, e)), true, true)
	draw_set_transform(Vector2.ZERO)
	letra_x = 1.0
	if contagem > 0: desenha_apresentacao()

## A carta jogada voa da mão até onde caiu, encolhe girando um pouco e some.
func desenha_voos() -> void:
	for i in voos.size():
		var v: Dictionary = voos[i]
		var lugar := "voo%d" % (i % 2)
		var t2: Vector2 = v.tam
		var meio: Vector2 = (v.de + v.ate) / 2 + Vector2(0, -90)
		for atras: float in [0.22, 0.11, 0.0]:      # dois rastros apagados e, por cima, a carta
			var e: float = v.t / v.max - atras
			if e < 0.0 or (atras > 0.0 and not _lugares.has(lugar)): continue
			var q := 1.0 - pow(1.0 - minf(e, 1.0), 2)
			var sc := lerpf(1.0, 0.14, pow(minf(e, 1.0), 1.4))      # sai do tamanho da mão, de um impulso só, e some pequena onde a fera cai
			draw_set_transform(v.de.lerp(meio, q).lerp(meio.lerp(v.ate, q), q), clampf((v.ate.x - v.de.x) / 900.0, -0.45, 0.45) * sin(q * PI * 0.75) - 0.1 * q, Vector2(sc, sc))
			if atras > 0.0: draw_texture_rect(_lugares[lugar].vp.get_texture(), Rect2(-t2 / 2 - Vector2(4, 4), t2 + Vector2(8, 8)), false, Color(1, 1, 1, 0.3 - atras))
			else: carta_pronta(lugar, v.chave, Rect2(-t2 / 2, t2), true, true, false)
	draw_set_transform(Vector2.ZERO)

# ---------- desenho ----------
func _draw() -> void:
	entrega_luz()
	cursor_maozinha()
	botoes.clear()
	_novas = 0
	var vs := area_jogo()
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
	# com o painel do fim aberto, o placar e a mão saem de cena: meio apagados em volta dele, só disputavam com o painel
	if tela != "fim" or tv - fim_t0 < FIM_ENTRA + 0.05:
		desenha_placar(vs)
		desenha_mao(vs)
		desenha_voos()
	if not aviso.is_empty() and tela == "partida" and contagem <= 0 and vai <= 0:
		var a := clampf(minf(aviso.t, aviso.max - aviso.t) * 4, 0, 1)
		var y := ori.y + D.H * esc * 0.42
		# a faixa cheia dura 1,2 s; depois o fundo apaga e as duas linhas encolhem: ela fica na boca das pontes, onde as feras se encontram.
		# As duas primeiras dicas (escolher a carta e o lugar) ficam inteiras: ainda não há briga para tapar
		var kf := 1.0 if aviso.has("fim") or aviso.get("dica", "") in ["inicio", "escolheu"] else clampf((aviso.t - (aviso.max - 1.6)) / 0.4, 0, 1)
		if kf > 0.0:
			draw_rect(Rect2(0, y - 48, vs.x, 98), Color(0.03, 0.05, 0.06, 0.45 * a * kf))
			escreve(aviso.titulo, Vector2(vs.x / 2, y - 10), 38, Color(1, 0.95, 0.8, a * kf), true, true)
			escreve(aviso.sub, Vector2(vs.x / 2, y + 28), 21, Color(0.93, 0.97, 0.94, a * kf))
		if kf < 1.0:
			escreve(aviso.titulo, Vector2(vs.x / 2, y - 9), 26, Color(1, 0.95, 0.8, a * (1.0 - kf)), true, true)
			escreve(aviso.sub, Vector2(vs.x / 2, y + 16), 17, Color(0.93, 0.97, 0.94, a * (1.0 - kf)))
	if tela == "partida":
		desenha_baloes()
		if (contagem > 0 or vai > 0) and not pausa: desenha_contagem(vs)      # na pausa, só o painel dela
		if p.fim == null and contagem <= 0 and p.resta > 0.0 and p.resta <= 5.0 and not pausa:
			var fs: float = p.resta - floorf(p.resta)
			letra_x = 4.1 * esc / LETRA_CONTA
			draw_set_transform(w2s(9, 12.6), 0.0, Vector2.ONE * (0.72 + 0.28 * fs) * letra_x)
			escreve(str(ceili(p.resta)), Vector2.ZERO, LETRA_CONTA, Color(Color("#fff4d6"), 0.3 + 0.6 * fs), true, true)
			draw_set_transform(Vector2.ZERO)
			letra_x = 1.0
		if menu_reacao and not pausa:
			var bw := (vs.x - 20 - 30 - 50) / 4.0   # a fileira termina antes do "!", que fica livre para fechar
			for i in 4:      # estouram uma atrás da outra, a partir do balãozinho; a área de toque já nasce no lugar
				var rr := Rect2(8 + i * (bw + 10), TOPO + 8, bw, 88)
				var er := maxf(0.01, passa_e_volta((tv - reacao_t) / 0.18 - (3 - i) * 0.2))
				draw_set_transform(rr.get_center() * (1.0 - er), 0.0, Vector2(er, er))
				botao(rr, "", reage.bind(i), Color("#2c3f7a"))
				botoes[-1].r = rr.grow_individual(4, 8, 4, 10)
				emote(i, rr.get_center() + Vector2(0, -14 + 2.5 * sin(tv * 3.0 + i)), 58.0)      # o rostinho da reação, balançando de leve, e a fala embaixo
				escreve(REACOES[i], rr.get_center() + Vector2(0, 26), 16, Color("#fff1d0"))
			draw_set_transform(Vector2.ZERO)
	if pausa and tela == "partida": desenha_pausa(vs)
	if tela == "fim":
		desenha_fim(vs)

## Painel da pausa, por cima da partida parada: continuar, som, vibração (só no celular) e desistir, que pede confirmação.
func desenha_pausa(vs: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.6))
	var com_vibra := pode_vibrar()
	var pn := Rect2(vs.x / 2 - 250, vs.y / 2 - 260, 500, 412.0 if sair_conf else (462.0 + (94.0 if com_vibra else 0.0)))
	var bx := vs.x / 2 - 190
	painel_pintado(pn.grow(10), Color(0.1, 0.085, 0.19, 0.98))
	degrade(pn.grow(-6), Color(0.3, 0.16, 0.55, 0.45), Color(0.3, 0.16, 0.55, 0.0))
	verniz(pn, 22.0)
	raios_menu(Vector2(vs.x / 2, pn.position.y + 64), 170, Color(0.75, 0.5, 1.0, 0.16), tv * 0.2)
	var y := pn.position.y
	if sair_conf:
		# confirmação: o "Sim" fica longe de onde estava o Desistir, para um toque duplo não sair sem querer
		escreve("Desistir?", Vector2(vs.x / 2, y + 64), 56, Color("#fff1d0"), true, true)
		var perde: int = mini(20, perfil.trofeus)
		escreve("A partida conta como derrota", Vector2(vs.x / 2, y + (124 if perde > 0 else 140)), 23, Color(0.89, 0.94, 0.9))
		if perde > 0: escreve("-%d troféus" % perde, Vector2(vs.x / 2, y + 160), 23, Color("#ff8a80"))
		botao_vivo(Rect2(bx, y + 206, 380, 76), "Sim, desistir", desiste, Color("#a83232"), 26)
		botao_vivo(Rect2(bx, y + 304, 380, 76), "Voltar", func(): sair_conf = false; som.toca("clique"), Color("#2f8a5a"), 26)
		return
	escreve("Pausa", Vector2(vs.x / 2, y + 64), 56, Color("#fff1d0"), true, true)
	botao_vivo(Rect2(bx, y + 122, 380, 80), "Continuar", continua, Color("#2f8a5a"), 28)
	y += 222
	botao_vivo(Rect2(bx, y, 380, 78), "Som: " + NOMES_AUDIO[perfil.audio], troca_audio, Color("#35506a"), 24)
	y += 94
	if com_vibra:
		botao_vivo(Rect2(bx, y, 380, 78), "Vibrar: " + ("ligado" if perfil.vibrar else "desligado"), troca_vibrar, Color("#35506a"), 24)
		y += 94
	botao_vivo(Rect2(bx, y + 14, 380, 78), "Desistir", pede_desistir, Color("#a83232"), 24)

func escreve(s: String, centro: Vector2, tam: int, cor: Color, contorno := true, tit := false, grosso := false) -> void:
	var fonte := fonte_titulo if tit else self.fonte
	if not tit: tam = roundi(tam * 1.12)      # a Alegreya é miúda; um pouco maior lê igual à anterior
	var w := fonte.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var pos := centro + Vector2(-w / 2, tam * 0.35)
	var k := nitidez(tam)
	if contorno:
		tl.draw_string_outline(fonte, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, maxi(3, tam / (4 if grosso else 7)), Color(0.05, 0.07, 0.07, cor.a * (1.0 if grosso else 0.85)), 3, 0, 0, k)
	tl.draw_string(fonte, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor, 3, 0, 0, k)

## Quantas vezes maior que o tamanho pedido a letra é guardada na placa: o bastante para sair nítida nesta tela, e não mais. O Godot guarda
## uma folha para cada tamanho de letra e outra para o contorno dele, de 0,1 MB (letra de até 32 pixels), 0,5 MB (até 64) ou 2 MB; sempre
## no dobro do tamanho, como era antes, só as letras ocupavam 40 MB na partida. Quem passa por pouco de um degrau fica nele.
var letra_x := 1.0               # o quanto o que está sendo desenhado cresce na tela (o painel do fim)
func nitidez(tam: int) -> float:
	var px := tam * escala_px * letra_x
	if px > 32.0 and px < 36.5: px = 32.0
	elif px > 64.0 and px < 85.0: px = 64.0
	return maxf(1.0, px / tam)

## Uma linha de texto a partir da esquerda (ou alinhada em larg), e um texto quebrado em linhas: como draw_string, na folha de letras certa.
func linha_txt(f: Font, pos: Vector2, txt: String, tam: int, cor: Color, larg := -1.0, alinha := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(f, pos, txt, alinha, larg, tam, cor, 3, 0, 0, nitidez(tam))

func texto_quebrado(pos: Vector2, txt: String, larg: float, tam: int, cor: Color, linhas := -1, alinha := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_multiline_string(fonte_texto, pos, txt, alinha, larg, tam, linhas, cor, 3, 3, 0, 0, nitidez(tam))

func elipse(c: Vector2, rx: float, ry: float, cor: Color, borda := -1.0, tracejada := false) -> void:
	if borda < 0:
		var m := Vector2(rx, ry) * 1.0079
		tl.draw_texture_rect(_disco_tx, Rect2(c - m, m * 2.0), false, cor)
	else: aro(c, rx, ry, cor, borda, 1 if tracejada else 0)      # só a linha: uma malha guardada por tamanho

## Elipse cheia feita com a imagem do disco branco (arte/ui/disco.png). O Godot junta retângulos com imagem num desenho só;
## um polígono (draw_circle, draw_colored_polygon) cria e apaga buffers na placa a cada quadro e custa dezenas de vezes mais.
var _disco_tx: Texture2D
func disco(c: Vector2, rx: float, ry: float, cor: Color) -> void:
	var m := Vector2(rx, ry) * 1.0079      # a imagem tem 1 px vazio em volta
	tl.draw_texture_rect(_disco_tx, Rect2(c - m, m * 2.0), false, cor)

func bola(c: Vector2, r: float, cor: Color) -> void:
	var m := Vector2(r, r) * 1.0079
	tl.draw_texture_rect(_disco_tx, Rect2(c - m, m * 2.0), false, cor)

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

## com que pressa a fera anda, para a ficha da carta
func passo_de(c: Dictionary) -> String:
	return "lento" if c.vel <= 0.85 else ("médio" if c.vel < 1.3 else ("rápido" if c.vel < 1.8 else "muito rápido"))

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
	if chave == "costas": verso_carta(r); return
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
		var cabe_tipo := ph >= 50      # só a carta grande (ficha, carta nova): nas menores o tipo saía com 5 a 8 px no celular
		var tam := clampi(int(minf(ph * (0.42 if cabe_tipo else 0.55), pl.size.x / maxf(5.0, nm.length()) * 1.45)), 9, 30)
		while tam > 9 and fonte.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(tam * 1.12)).x > pl.size.x - 8: tam -= 1
		var cy := pl.position.y + ph * (0.36 if cabe_tipo else 0.52)
		var cor_txt := Color("#fff1d0") if pode else Color(1, 1, 1, 0.6)
		escreve(nm, Vector2(pl.get_center().x, cy), tam, cor_txt)
		if cabe_tipo:
			var tt := clampi(int(ph * 0.3), 15, 18)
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
		var sh := clampf(gr * 1.15, 17.0, 24.0)
		var sr := Rect2(r.position.x + 5, r.position.y + gr * 2.05, sh * 2.0, sh)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.05, 0.07, 0.9)
		sb.border_color = Color("#ffd54f") if pode else Color(0.62, 0.62, 0.62)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(roundi(sh / 2))
		sb.anti_aliasing = true
		tl.draw_style_box(sb, sr)
		escreve("Nv %d" % nv, sr.get_center(), roundi(sh * 0.78), Color("#ffe08a") if pode else Color(1, 1, 1, 0.6), false)
	if nv >= D.NIVEL_MAX and tl == self: pulso_carta(r, pode)

## Verso das cartas: a roda dos elementos em volta do cristal da maré, na mesma moldura da frente (chave "costas" em carta_pronta).
func verso_carta(r: Rect2) -> void:
	var w := r.size.x
	var k := w * 0.07
	var c := r.get_center()
	var ouro := Color("#f2cf73")
	tl.draw_colored_polygon(oct(Rect2(r.position + Vector2(0, 3), r.size), k), Color(0, 0, 0, 0.45))
	tl.draw_colored_polygon(oct(r, k), Color("#08090c"))
	tl.draw_colored_polygon(oct(r.grow(-1.5), k - 0.5), Color("#4a3580"))
	var a := oct(r.grow(-maxf(4.0, w * 0.05)), k * 0.55)
	var cs := PackedColorArray()
	for q in a: cs.append(Color("#5b3f9e").lerp(Color("#170f30"), (q.y - r.position.y) / r.size.y))
	tl.draw_polygon(a, cs)
	for i in 5:      # raios saindo do meio, um para cada elemento
		var g := -PI / 2 + i * TAU / 5
		tl.draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(g - 0.2) * w * 0.44, c + Vector2.from_angle(g + 0.2) * w * 0.44]), Color(D.COR[D.CICLO[i]], 0.16))
	tl.draw_arc(c, w * 0.31, 0, TAU, 48, Color("#08090c"), w * 0.045, true)
	tl.draw_arc(c, w * 0.31, 0, TAU, 48, ouro, w * 0.018, true)
	for i in 5:
		var g := c + Vector2.from_angle(-PI / 2 + i * TAU / 5) * w * 0.31
		bola(g, w * 0.095, Color("#08090c"))
		bola(g, w * 0.08, D.COR[D.CICLO[i]].darkened(0.6))
		glifo(D.CICLO[i], g, w * 0.105, D.COR[D.CICLO[i]])
	var lc := w * 0.5
	tl.draw_texture_rect(_t("arena/cristal_mare"), Rect2(c - Vector2(lc, lc) / 2, Vector2(lc, lc)), false, Color("#e9dcff"))
	for y: float in [r.position.y + r.size.y * 0.115, r.end.y - r.size.y * 0.115]:      # losangos em cima e embaixo
		tl.draw_colored_polygon(PackedVector2Array([Vector2(c.x, y - w * 0.05), Vector2(c.x + w * 0.04, y), Vector2(c.x, y + w * 0.05), Vector2(c.x - w * 0.04, y)]), ouro)
		for lado in [-1, 1]: tl.draw_line(Vector2(c.x + lado * w * 0.09, y), Vector2(c.x + lado * w * 0.27, y), Color(ouro, 0.8), maxf(1.0, w * 0.01), true)
	var f1 := oct(r.grow(-2.5), k - 1.0); f1.append(f1[0])
	tl.draw_polyline(f1, ouro, maxf(1.2, w * 0.014), true)
	a.append(a[0])
	tl.draw_polyline(a, Color("#08090c"), 2.0, true)
	var f3 := oct(r.grow(-maxf(4.0, w * 0.05) + 1.8), k * 0.55 + 0.8); f3.append(f3[0])
	tl.draw_polyline(f3, ouro.darkened(0.15), maxf(1.0, w * 0.01), true)

## Borda dourada que pulsa nas cartas do nível 5.
func pulso_carta(r: Rect2, pode: bool) -> void:
	var b5 := oct(r.grow(1), r.size.x * 0.07); b5.append(b5[0])
	draw_polyline(b5, Color(1, 0.88, 0.45, (0.6 + 0.3 * sin(tv * 4)) * (1.0 if pode else 0.45)), 2.5, true)

## Ao abrir o baralho ou a partida, as cartas chegam aos poucos: cada uma espera a arte dela, e só entram as que cabem no tempo do quadro
## (umas quatro com a arte já na memória, uma quando é preciso abrir).
func _cabe_mais(chave: String) -> bool:
	if _novas == 0: _novas_us = 0
	if _novas_us >= 4000: return false
	var arte := "cartas/" + chave
	if chave != "costas" and not tex.has(arte):
		if com_linhas:
			_pede(arte)
			if _vindo.has(arte): return false
		var t0 := Time.get_ticks_usec()
		_t(arte)
		_novas_us += Time.get_ticks_usec() - t0
	_novas += 1; _novas_us += 2500
	return true

## Carta de um lugar fixo da tela (mão, Próxima, grade do baralho, ligas): moldura, arte e nome ficam prontos numa imagem, refeita
## só quando a carta daquele lugar muda. Desenhada de novo a cada quadro, cada carta custava uns 40 polígonos.
var tl: CanvasItem = self      # onde a carta é desenhada: a tela, ou a imagem de um lugar
var _lugares := {}             # lugar -> {vp: a imagem, d: o que está desenhado nela}
var _novas := 0                # cartas refeitas neste quadro, ao abrir o baralho ou a partida
var _novas_us := 0             # e quanto do tempo do quadro elas já levaram
func carta_pronta(lugar: String, chave: String, r: Rect2, pode: bool, escolhida: bool, nome := true, nv := 0, tam := Vector2.ZERO) -> void:
	if tam == Vector2.ZERO: tam = r.size          # tam: o tamanho normal da carta, quando r está crescendo numa animação
	if nv == 0 and nome: nv = 1 if p != null and p.rede and (tela == "partida" or tela == "fim") else perfil.nivel(chave)
	var s := get_viewport().get_final_transform().x.x      # pixels da tela por unidade do jogo
	var d := [chave, tam, pode, escolhida, nome, nv, s]
	var q: Dictionary = _lugares.get(lugar, {})
	var muda: bool = q.is_empty() or q.d != d
	if muda and (tela in ["baralho", "ligas", "guia"] or contagem > 0) and not _cabe_mais(chave):
		if q.is_empty() or (contagem > 0 and q.d[0] != chave):
			if r.size.x > 4.0 and r.size.y > 4.0: draw_colored_polygon(oct(r, r.size.x * 0.07), Color("#121318"))      # carta ainda crescendo do nada: polígono sem área dá erro
			return
		muda = false      # mostra o que já estava neste lugar até chegar a vez da carta nova
	if q.is_empty():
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
	if muda:
		q.d = d
		q.vp.size = Vector2i(((tam + Vector2(8, 8)) * s).ceil())
		q.vp.get_child(0).scale = Vector2(s, s)
		q.vp.get_child(0).queue_redraw()
		q.vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var z := r.size / tam
	draw_texture_rect(q.vp.get_texture(), Rect2(((r.position - Vector2(4, 4) * z) * s).round() / s, Vector2(q.vp.size) / s * z), false)
	if nv >= D.NIVEL_MAX: pulso_carta(r, pode)

## As três peças são sempre as mesmas, pintadas na hora: criar duas por caixa a cada quadro era lixo à toa.
var _sb_caixa := StyleBoxFlat.new()
var _sb_luz := StyleBoxFlat.new()
var _sb_fio := StyleBoxFlat.new()
func caixa(r: Rect2, fundo: Color, borda := Color(1, 1, 1, 0.18), larg := 2, raio := 10, sombra := true) -> void:
	var sb := _sb_caixa
	sb.bg_color = fundo
	sb.border_color = borda
	sb.set_border_width_all(larg)
	sb.set_corner_radius_all(raio)
	sb.shadow_color = Color(0, 0, 0, 0.35 * minf(1.0, fundo.a * 1.5))
	sb.shadow_size = 6 if sombra else 0
	sb.shadow_offset = Vector2(0, 3)
	draw_style_box(sb, r)
	if fundo.a <= 0.0: return      # só a borda
	var luz := 0.06 * minf(1.0, fundo.a * 2.0)      # some junto com a caixa
	_sb_luz.bg_color = Color(1, 1, 1, luz)
	_sb_luz.corner_radius_top_left = raio
	_sb_luz.corner_radius_top_right = raio
	# luz de cima: faixa curta que some aos poucos (em painel grande, a faixa de 42% fazia uma emenda dura)
	var hb := minf(r.size.y * 0.42, 34.0)
	draw_style_box(_sb_luz, Rect2(r.position + Vector2(larg, larg), Vector2(r.size.x - larg * 2, hb)))
	for q in 4:
		draw_rect(Rect2(r.position.x + larg, r.position.y + larg + hb + q * hb * 0.25, r.size.x - larg * 2, hb * 0.25), Color(1, 1, 1, luz * (1.0 - (q + 1) / 5.0)))

func contorno(r: Rect2, cor: Color, larg := 2, raio := 10) -> void:
	_sb_fio.draw_center = false
	_sb_fio.border_color = cor
	_sb_fio.set_border_width_all(larg)
	_sb_fio.set_corner_radius_all(raio)
	draw_style_box(_sb_fio, r)

## botão com relevo (peça do Kenney UI Pack, CC0) pintado na cor pedida; afunda quando o ponteiro está em cima
var _sb_botao: StyleBoxTexture
var _sb_baixo: StyleBoxTexture      # a mesma peça pela metade, para botões de menos de 52 de altura (II, !, som e reações)
var _sb_pintado := []
func botao(r: Rect2, txt: String, f: Callable, cor := Color("#2a5a4c")) -> void:
	if _sb_pintado.is_empty():      # o botão pintado em três tamanhos, cada um com a face (que recebe a cor) e o aro dourado por cima
		for q in 3:
			var par := []
			for nome: String in ["ui/botao_face", "ui/botao_aro"]:
				var sbp := StyleBoxTexture.new()
				if q == 0: sbp.texture = _t(nome)
				else:
					var imp := _t(nome).get_image()
					if imp.is_compressed(): imp.decompress()
					imp.resize(imp.get_width() >> q, imp.get_height() >> q, Image.INTERPOLATE_LANCZOS)
					sbp.texture = ImageTexture.create_from_image(imp)
				sbp.set_texture_margin_all(36 >> q)
				par.append(sbp)
			_sb_pintado.append(par)
	# com o dedo, o botão só acende enquanto está apertado (senão o último lugar tocado ficava aceso)
	var sobre := r.has_point(mouse) and (not toque or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	var desce := 3.0 if sobre and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0.0
	var qual := 0 if minf(r.size.x, r.size.y) >= 74 else (1 if minf(r.size.x, r.size.y) >= 38 else 2)
	var onde := Rect2(r.position + Vector2(0, desce), r.size)
	_sb_pintado[qual][0].modulate_color = Color(cor.lightened(0.34 if sobre else 0.2), cor.a)
	draw_style_box(_sb_pintado[qual][0], onde)
	_sb_pintado[qual][1].modulate_color = Color(1, 1, 1, cor.a)
	draw_style_box(_sb_pintado[qual][1], onde)
	if txt != "":
		escreve(txt, r.get_center() + Vector2(0, -3 + desce), 22, Color.WHITE)
	botoes.append({"r": r, "f": f})

## No PC, a seta do mouse vira mãozinha em cima do que dá para clicar (olha os botões do quadro anterior).
## Só troca quando muda: o Godot manda um movimento de mouse a cada troca de cursor.
var cursor_mao := false
func cursor_maozinha() -> void:
	if toque: return
	var mao := false
	for k in range(botoes.size() - 1, -1, -1):      # só a área de cima conta; a que não faz nada fica com a seta
		if botoes[k].r.has_point(mouse):
			mao = not botoes[k].has("mudo"); break
	if mao != cursor_mao:
		cursor_mao = mao
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if mao else Input.CURSOR_ARROW)

## O vale não para quando ninguém briga: a água ou a lava da fenda corre e, no ar, passam folhas, brasas, vaga-lumes ou neve. Tudo sai do
## relógio, sem guardar nada, e fica embaixo das feras, para não disputar atenção com a briga.
var _risco: ImageTexture      # risco de pontas finas, como os que já vêm pintados na água do fundo; feito uma vez
func risco_tx() -> ImageTexture:
	if _risco == null:
		var im := Image.create(128, 12, false, Image.FORMAT_RGBA8)
		for y in 12:
			for x in 128:
				var meia := 5.0 * pow(maxf(0.0, 1.0 - pow(absf((x + 0.5) / 64.0 - 1.0), 1.7)), 0.8)
				im.set_pixel(x, y, Color(1, 1, 1, clampf(meia - absf(y - 5.5) + 0.5, 0.0, 1.0)))
		im.generate_mipmaps()
		_risco = ImageTexture.create_from_image(im)
	return _risco

const RIO := {"vale": [Color("#8af2fb"), 0.75], "vulcao": [Color("#ffb51f"), 0.32], "pantano": [Color("#c9a2ff"), 0.42], "neve": [Color("#ffffff"), 0.6]}      # [cor do brilho, casas por segundo]
func desenha_rio(tema: String) -> void:
	var cor: Color = RIO[tema][0]
	for i in 12:
		var h := 0.4 + 0.4 * _acaso(i, 1)      # meia largura do brilho
		var x := fposmod(22.0 * _acaso(i, 2) + tv * RIO[tema][1] * (0.75 + 0.5 * _acaso(i, 3)), 22.0) - 2.0
		var al := 0.8
		for b in D.PONTES:      # some antes de chegar na ponte, que faz parte do fundo
			if not b.central: al *= clampf((absf(x - b.x) - 1.3 - h) / 0.5, 0.0, 1.0)
		if al > 0.0: draw_texture_rect(risco_tx(), Rect2(w2s(x - h, 15.45 + 1.05 * fposmod(i * 0.618, 1.0)), Vector2(h * 2.0, 0.11) * esc), false, Color(cor, al))
	if tema != "vulcao" and tema != "pantano": return
	for i in 5:      # bolhas que incham, estouram e nascem em outro lugar
		var q := tv * (0.4 + 0.06 * i) + i * 0.37
		var t := fposmod(q, 1.0)
		var c := w2s(4.95 + 8.1 * _acaso(int(q) * 5 + i, 5), 15.6 + 0.8 * _acaso(int(q) * 5 + i, 6))
		var r: float = (0.1 + 0.07 * _acaso(i, 7)) * esc
		if t < 0.8:
			var k := smoothstep(0.0, 0.7, t)
			disco(c, r * k, r * 0.85 * k, cor.darkened(0.12)); disco(c - Vector2(r, r) * 0.3 * k, r * 0.35 * k, r * 0.3 * k, cor.lightened(0.55))
		else:
			var k := (t - 0.8) / 0.2
			for g in 4: disco(c + Vector2.from_angle(g * 1.57 + 0.6) * r * (0.7 + 1.1 * k), r * 0.22 * (1.0 - k), r * 0.22 * (1.0 - k), cor)

## Um ponto no ar: a peça 'qual' de impacto.png, com r casas de raio.
func ponto_ar(x: float, y: float, r: float, qual: String, cor: Color) -> void:
	draw_texture_rect_region(IMP_TX, Rect2(w2s(x - r, y - r), Vector2(r, r) * 2.0 * esc), IMP[qual], cor)

func desenha_ar(tema: String) -> void:
	match tema:
		"vale":
			for i in 6:      # folhas que o vento leva
				var q := tv * (0.05 + 0.01 * (i % 3)) + i * 0.37
				var t := fposmod(q, 1.0)
				draw_set_transform(w2s(20.0 * _acaso(int(q) * 6 + i, 8) - 5.0 * t + 1.2 * sin(tv * 0.9 + i * 2.0), 30.0 * t + 1.0), tv * (0.7 + 0.2 * (i % 3)) + i, Vector2(1.0, 0.3 + 0.5 * absf(sin(tv * 1.6 + i))))
				var r := 0.17 * esc
				draw_texture_rect_region(IMP_TX, Rect2(-r, -r, r * 2.0, r * 2.0), IMP.folha, Color(1, 1, 1, 0.75 * sin(PI * t)))
			draw_set_transform(Vector2.ZERO)
		"vulcao":
			for i in 12:      # brasas subindo da lava
				var q := tv * (0.11 + 0.02 * (i % 4)) + i * 0.27
				var t := fposmod(q, 1.0)
				ponto_ar(18.0 * _acaso(int(q) * 12 + i, 9) + 0.5 * sin(tv * 1.6 + i * 2.3), 16.0 + (6.0 if i % 3 == 0 else 0.0) - 13.0 * t, 0.12 + 0.03 * (i % 3), "brasa", Color(1, 1, 1, sin(PI * t) * (0.6 + 0.3 * sin(tv * 13.0 + i * 5))))
		"pantano":
			for i in 9:      # vaga-lumes
				var x := 18.0 * _acaso(i, 10) + 1.3 * sin(tv * (0.35 + 0.05 * (i % 5)) + i * 2.1)
				var y := 2.0 + 28.0 * _acaso(i, 11) + 0.9 * sin(tv * (0.5 + 0.07 * (i % 4)) + i)
				var br := pow(0.5 + 0.5 * sin(tv * (1.1 + 0.2 * (i % 3)) + i * 1.9), 2.0)
				ponto_ar(x, y, 0.55, "brilho", Color(0.72, 1.0, 0.45, 0.45 * br)); ponto_ar(x, y, 0.16, "brilho", Color(0.97, 1.0, 0.85, br))
		"neve":
			for i in 18:      # flocos
				var q := tv * (0.06 + 0.015 * (i % 4)) + i * 0.618
				var t := fposmod(q, 1.0)
				ponto_ar(21.0 * _acaso(int(q) * 18 + i, 12) - 3.0 * t + 0.5 * sin(tv * 0.8 + i), 32.0 * t, 0.15 + 0.05 * (i % 3), "brilho", Color(1, 1, 1, minf(1.0, 4.0 * sin(PI * t))))

func desenha_vale() -> void:
	var tema: String = p.rival.tema if p.rival != null else "vale"
	var fundo := _t("fundos/" + tema)
	var area := Rect2(w2s(-5, -1), Vector2(28, 34) * esc)      # a imagem tem 5 casas de mata de cada lado e 1 em cima e embaixo
	draw_texture_rect(fundo, area, false)
	# tela mais alta que a arte (passando de uns 20,7:9): a beirada espelhada cobre o que sobra em cima e embaixo
	var fz := fundo.get_size()
	var cima := area.position.y - TOPO
	var baixo := area_jogo().y - MAO - area.end.y
	if cima > 0: draw_texture_rect_region(fundo, Rect2(area.position.x, TOPO, area.size.x, cima), Rect2(0, 0, fz.x, -fz.y * cima / area.size.y))
	if baixo > 0: draw_texture_rect_region(fundo, Rect2(area.position.x, area.end.y, area.size.x, baixo), Rect2(0, fz.y * (1.0 - baixo / area.size.y), fz.x, -fz.y * baixo / area.size.y))
	desenha_rio(tema)
	var cor_mare: Color = D.COR[p.mare.atual]
	# luz dos Corações e totens no chão
	for s in p.estr:
		if s.vivo:
			var cor: Color = D.COR.luar if s.lado == 0 else D.COR.ocaso
			var pulso := (0.12 + 0.04 * sin(tv * 2 + s.id)) * (1.0 - imp_apaga(s))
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
	# feitiços a caminho (no fim da partida eles não caem mais)
	for f in p.feit if p.fim == null else []:
		var cf := D.carta(f.chave)
		var cf_c := w2s(f.x, f.y)
		elipse(cf_c, cf.raio * esc, cf.raio * esc, Color(D.COR.luar if f.lado == 0 else Color("#a45bff"), 0.3))
		elipse(cf_c, cf.raio * esc, cf.raio * esc, Color(0.02, 0.05, 0.06, 0.6), 5.0)
		elipse(cf_c, cf.raio * esc, cf.raio * esc, D.COR[cf.el].lightened(0.3), 2.5)
		# o aviso de que vai cair: o chão acende na cor do elemento, um anel fecha até a borda no instante da queda e saem faíscas do elemento
		var kq := 1.0 - clampf(f.t / D.T_FEITICO, 0.0, 1.0)
		elipse(cf_c, cf.raio * esc, cf.raio * esc, Color(D.COR[cf.el], 0.08 + 0.2 * kq * kq))
		aro(cf_c, cf.raio * esc, cf.raio * esc, Color(D.COR[cf.el].lightened(0.55), 0.15 + 0.75 * kq), 3.0, 0, 1.6 - 0.6 * kq)
		if not pausa and leveza.nivel < 2 and randf() < (0.3 + 0.5 * kq) * (0.5 if leveza.nivel == 1 else 1.0):
			var af := randf() * TAU
			var df: float = sqrt(randf()) * cf.raio * 0.9
			faisca(f.x + cos(af) * df, f.y + sin(af) * df * 0.9, D.COR[cf.el], 1, 1.1 + 1.6 * kq)
	desenha_ar(tema)
	# tudo que fica de pé, de cima para baixo (quem está mais embaixo passa na frente)
	var coisas: Array = p.estr.duplicate()
	coisas.append_array(p.unid)
	for q in fx:
		if (q.tipo == "morte" and not q.cima) or q.tipo == "desaba": coisas.append(q)      # quem voa num feitiço sai em desenha_fx, por cima dele
	# as gigantes de chão (Pedregão, Nevasco) entram na fila como se estivessem mais atrás: a fera pequena que briga com elas aparece por cima, em vez de sumir atrás do corpo
	var ordem_y := func(o) -> float: return o.y + (2.0 if o.has("voa") and o.voa else (-o.r * 1.6 if o.has("chave") and o.has("hpMax") and not o.get("predio", false) and o.r >= 0.7 else 0.0))
	coisas.sort_custom(func(a, b2): return ordem_y.call(a) < ordem_y.call(b2))
	for o in coisas:
		if o.has("estr") and o.estr: desenha_estr(o)
		elif o.has("tipo") and o.tipo == "morte": desenha_morte(o)
		elif o.has("tipo") and o.tipo == "desaba": desenha_desaba(o)
		else: desenha_unid(o)
	# tiros
	desenha_tiros()
	desenha_fx()
	desenha_clar()
	# a maré tinge as bordas do vale; embaixo das barras, dos números e da mira, para não mudar a cor deles
	var vs := area_jogo()
	luz_borda(Rect2(0, TOPO, vs.x, vs.y - TOPO - MAO), 2.6 * esc, Color(cor_mare, 0.24 + 0.05 * sin(tv * 1.6)))
	if p.fim == null and (fase_t > 0.0 or p.fase == "folego"):
		# a fase virou: a borda acende forte e apaga devagar; no último fôlego fica um pulso lento, como um coração
		var kf := fase_t / FASE_DUR
		var af := 0.62 * kf * kf + (0.07 + 0.07 * pow(maxf(0.0, sin(tv * 3.6)), 4.0) if p.fase == "folego" else 0.0)
		luz_borda(Rect2(0, TOPO, vs.x, vs.y - TOPO - MAO), 3.0 * esc, Color(fase_cor if fase_t > 0.0 else Color("#ffb74d"), af))
	if alarme_t > 0.0 and p.fim == null:      # o seu Coração apanhou: as bordas acendem em vermelho
		luz_borda(Rect2(0, TOPO, vs.x, vs.y - TOPO - MAO), 2.2 * esc, Color(1, 0.16, 0.14, 0.5 * alarme_t / 0.7))
	# as barras de vida das feras por cima de todos os corpos: um totem ou uma fera grande não esconde a barra de quem está atrás
	for u in p.unid:
		if u.vivo and u.hp < u.hpMax:
			var ob := vis(u)
			barra(ob.x, ob.y - u.r * 2.75 - (0.7 if u.voa else 0.0) - (0.2 if u.predio else 0.0), maxf(0.7, u.r * 2), u.hp / u.hpMax, D.COR.luar if u.lado == 0 else D.COR.ocaso)
	for s in p.estr:
		if s.vivo: vida_estr(s)
	for q in textos:
		if q.has("num"): continue      # os números das feras já saíram em desenha_fx, por baixo das barras
		var al := clampf(q.t / 0.3, 0, 1)
		var tq := int(q.tam * esc * 0.9)
		var pq := w2s(q.x, q.y)
		var mq := fonte.get_string_size(q.s, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(tq * 1.12)).x / 2 + 6      # meia largura: o aviso não sai pela beirada da tela
		var lq := area_jogo().x
		if mq * 2 < lq: pq.x = clampf(pq.x, mq, lq - mq)
		if q.has("placa"):
			pq.y = maxf(pq.y, TOPO + tq * 0.68 + 6.0)      # a plaquinha para de subir antes de entrar por baixo do placar
			var rq := Rect2(pq.x - mq - 3, pq.y - tq * 0.68, mq * 2 + 6, tq * 1.4)
			caixa_lisa(rq.grow(2), Color(D.COR.ocaso, 0.75 * al), int(tq * 0.45) + 2)
			caixa_lisa(rq, Color(0.07, 0.05, 0.12, 0.9 * al), int(tq * 0.45))
		escreve(q.s, pq, tq, Color(q.cor, al))
	desenha_mira()

## Luz que entra pelas bordas do retângulo e some em 'g' pixels para dentro, sem emenda.
func luz_borda(r: Rect2, g: float, cor: Color) -> void:
	var k := Vector3(r.size.x, r.size.y, g)      # uma moldura guardada por tamanho, só pintada a cada quadro
	if not _bordas.has(k):
		if _bordas.size() > 7:
			_bordas_velhas = _bordas; _bordas = {}      # a janela mudou de tamanho
		var v := PackedVector2Array()
		var cs := PackedColorArray()
		var ix := PackedInt32Array()
		for i in 4:
			var q := Vector2([0, 1, 1, 0][i], [0, 0, 1, 1][i])
			v.append(q * r.size); cs.append(Color.WHITE)
			v.append(q * r.size + (Vector2.ONE - q * 2.0) * g); cs.append(Color(1, 1, 1, 0))
			var a := i * 2
			var b := (i + 1) % 4 * 2
			ix.append_array([a, b, b + 1, a, b + 1, a + 1])
		_bordas[k] = malha(v, ix, cs)
	draw_mesh(_bordas[k], null, Transform2D(0.0, r.position), cor)
var _bordas := {}
var _bordas_velhas := {}

## As peças dos golpes, tiros, quedas e feitiços: o lugar de cada uma em arte/efeitos/impacto.png (feita por testes/faz_impacto.gd, com o dobro dos pontos: as contas das peças seguem na medida antiga).
## Tudo que sai da mesma imagem vira um desenho só na placa; linha com borda lisa e polígono custam um desenho cada.
const IMP := {
	"onda": Rect2(0, 0, 384, 384), "aro": Rect2(384, 0, 384, 384), "estrela": Rect2(768, 0, 256, 256), "rachadura1": Rect2(1024, 0, 384, 256),
	"rachadura2": Rect2(1408, 0, 384, 256), "corte": Rect2(1792, 0, 160, 256), "mais": Rect2(1952, 0, 96, 96), "brasa": Rect2(1952, 96, 64, 64),
	"chama": Rect2(768, 256, 128, 128), "gota": Rect2(896, 256, 128, 128), "folha": Rect2(1024, 256, 128, 128), "raio": Rect2(1152, 256, 128, 128),
	"lasca1": Rect2(1280, 256, 128, 128), "lasca2": Rect2(1408, 256, 128, 128), "lasca3": Rect2(1536, 256, 128, 128), "t_agua": Rect2(1664, 256, 128, 128),
	"t_fogo": Rect2(1792, 256, 128, 128), "t_esporo": Rect2(1920, 256, 128, 128), "fumaca1": Rect2(0, 384, 192, 192), "fumaca2": Rect2(192, 384, 192, 192),
	"queimado": Rect2(384, 384, 256, 176), "poca": Rect2(640, 384, 256, 176), "respingo": Rect2(896, 384, 256, 192), "fino": Rect2(1152, 384, 192, 192),
	"vento": Rect2(1344, 384, 192, 192), "brilho": Rect2(1536, 384, 128, 128), "boca": Rect2(1664, 384, 128, 128), "t_espinho": Rect2(1792, 384, 128, 128),
	"t_raio": Rect2(1920, 384, 128, 128), "arco1": Rect2(0, 580, 264, 80), "arco2": Rect2(272, 580, 264, 80), "risca": Rect2(544, 592, 256, 48),
	"t_cristal": Rect2(808, 580, 128, 80)}
const IMP_TX := preload("res://arte/efeitos/impacto.png")      # já entra na abertura do jogo: a primeira pancada da partida não espera por ela

## Efeitos quadro a quadro feitos no Blender (ferramentas/folhas.py): uma linha por efeito, 12 quadros de 320 pontos. O segundo número é
## quanto o meio da imagem fica acima do ponto pedido, em larguras: água e poeira nascem no chão, o resto estoura em volta do ponto.
const FOLHA_TX := preload("res://arte/efeitos/folhas.png")
const FOLHA := {"fogo": [0, 0.0], "agua": [1, 0.135], "planta": [2, 0.0], "eletrico": [3, 0.0], "poeira": [4, 0.045], "fumaca": [5, 0.0]}

## Um pedaço solto (chama, brasa, gota, folha, raio, lasca, fumo ou mais), tirado de impacto.png. Quem chama devolve a transformação no fim.
func desenha_parte(q: Dictionary, al: float) -> void:
	var k: float = 1.0 - q.t / q.max
	var r: float = q.r * esc
	var c := w2s(q.x, q.y)
	var cor := Color(1, 1, 1, al)
	var qual := ""
	match q.f:
		"chama":
			qual = "chama"; r *= 1.8 - k
			draw_set_transform(c)
		"brasa":
			qual = "brasa"; r *= (1.5 - 0.6 * k) * (1.0 + 0.2 * sin(tv * 30.0 + q.g))
			draw_set_transform(c)
		"gota":
			qual = "gota"; r *= 1.3
			draw_set_transform(c, atan2(q.vy, q.vx) - PI / 2)      # a barriga vai na frente
		"folha":
			qual = "folha"; r *= 1.5
			draw_set_transform(c, q.g, Vector2(1.0, 0.5 + 0.5 * absf(cos(q.g * 1.3 + q.r * 90.0))))      # rodopia: ora de frente, ora de lado
		"raio":
			qual = "raio"; r *= 1.4
			if int(q.t * 36.0) % 2 == 0: cor = Color(1.5, 1.5, 1.5, al)
			draw_set_transform(c, q.g)
		"lasca":
			qual = IMP_LASCAS[int(q.r * 10000.0) % 3]; r *= 1.4; cor = Color(q.cor, al)
			draw_set_transform(c, q.g)
		"fumo":
			qual = "fumaca1" if int(q.r * 10000.0) % 2 == 0 else "fumaca2"; r *= imp_incha(k) * 1.25; cor = Color(q.cor, q.cor.a * al)
			draw_set_transform(c)
		"mais":
			qual = "mais"
			draw_set_transform(c)
		"bolha":      # esporo, floco ou bolha: um ponto de luz macio (a bola desenhada na hora, deste tamanho, ficava quadrada)
			qual = "brilho"; r *= 2.0; cor = Color(q.cor, al)
			draw_set_transform(c)
		_:
			draw_set_transform(Vector2.ZERO)
			bola(c, r, Color(q.cor, al)); return
	draw_texture_rect_region(IMP_TX, Rect2(-r, -r, r * 2.0, r * 2.0), IMP[qual], cor)

## Fumaça de desenho: incha de uma vez e murcha até sumir, em vez de ficar transparente em cima das feras.
func imp_incha(k: float) -> float:
	return 0.35 + 0.65 * smoothstep(0.0, 0.22, k) if k < 0.4 else 1.0 - 0.92 * pow((k - 0.4) / 0.6, 1.6)

## Peça de impacto.png com o meio em (x, y): cresce freando de w0 a w1 casas de largura e some no fim da vida.
func imp_desenha(q: Dictionary) -> void:
	var k: float = 1.0 - q.t / q.max
	if k < 0.0: return      # ainda não chegou a vez dela
	if q.has("resto") and leveza.nivel >= 2: return
	if q.has("resto"):      # as raízes do Enraizar secando: as pontas perdem a cor, murcham, tombam e somem
		var c := w2s(q.x, q.y)
		var cor := Color.WHITE.lerp(Color(0.7, 0.58, 0.44), smoothstep(0.0, 0.4, k))
		for n in 8 / q.salta:      # no aparelho fraco, uma sim, uma não
			var i: int = n * q.salta
			var a := i * TAU / 8 + 0.3
			var lado := 1.0 if cos(a) > 0 else -1.0
			var sobe := IMP_RESTO * (1.0 - smoothstep(0.1, 1.0, k) * (0.4 + 0.07 * (i * 3 % 8)))
			efeito("raiz", c + Vector2(cos(a) * 0.8, sin(a) * 0.75) * q.raio * esc + Vector2(0, 0.15 * esc), 1.75, sobe, 1.0 - smoothstep(0.72, 1.0, k), lado * 0.3 * smoothstep(0.05, 0.7, k), lado > 0, cor)
		return
	if q.has("folha"):
		var l: float = q.w0 * esc * (0.95 + 0.1 * k)      # cresce um tico sem parar, para não se ver a troca dos quadros
		draw_set_transform(w2s(q.x, q.y - q.get("voa", 0.0) * k), 0.0, Vector2(-1.0 if q.vira else 1.0, 1.0))
		draw_texture_rect_region(FOLHA_TX, Rect2(-l / 2.0, -l * (0.5 + FOLHA[q.folha][1]), l, l), Rect2(mini(int(k * 12.0), 11) * 320, FOLHA[q.folha][0] * 320, 320, 320), q.cor)
		return
	var o: Rect2 = IMP[q.s]
	var e := 1.0 - pow(1.0 - (minf(1.0, k * 3.5) if q.has("depressa") else k), 3.0)
	var w: float = lerpf(q.w0, q.w1, e) * esc
	var cor: Color = q.cor
	cor.a *= minf(1.0, q.t / (q.max * q.some))
	if q.has("seca"): w *= 1.0 - 0.3 * smoothstep(0.45, 1.0, k)      # a poça encolhe enquanto seca
	elif q.has("anda"): w *= imp_incha(k)
	var h: float = w * o.size.y / o.size.x
	var m := Vector2(w, h) / 2.0
	if q.s == "corte": m = Vector2(w * 0.075, h / 2.0)      # a meia-lua gira em volta do centro do círculo dela
	var g: float = q.g + q.gi * e
	var c := w2s(q.x, q.y) if not q.has("anda") else w2s(q.x + q.anda.x * e, q.y + q.anda.y * e)
	draw_set_transform_matrix(Transform2D(Vector2(cos(g), sin(g) * q.ach), Vector2(-sin(g), cos(g) * q.ach), c))
	if q.get("vira", false): o = Rect2(o.position, Vector2(-o.size.x, o.size.y))
	draw_texture_rect_region(IMP_TX, Rect2(-m, Vector2(w, h)), o, cor)

## Arco elétrico de a até b (na tela): tiras em zigue-zague emendadas, que trocam de desenho 20 vezes por segundo.
func imp_arco(a: Vector2, b: Vector2, larg: float, sem: int, alfa: float) -> void:
	var v := b - a
	var n := maxi(1, roundi(v.length() / (1.5 * esc)))
	var q := int(tv * 20.0) * 7 + sem
	var lado := v.orthogonal().normalized() * 0.16 * esc
	var de := a
	for i in n:
		var ate := b if i == n - 1 else a + v * (i + 1) / n + lado * (((q + i * 5) % 7) / 3.0 - 1.0)
		draw_set_transform(de, (ate - de).angle())
		draw_texture_rect_region(IMP_TX, Rect2(-1.0, -larg / 2.0, de.distance_to(ate) + 2.0, larg if (q + i) % 3 > 0 else -larg), IMP.arco1 if (q + i) % 2 == 0 else IMP.arco2, Color(1, 1, 1, alfa))
		de = ate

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
	if p.fim != null and tv - imp_fim_t > 0.1: return      # a partida parou: o tiro que ia no ar não fica pendurado nele
	var tam := 1.2 * esc
	for q in p.projs:
		var cor := cor_el(q.el, q.lado)
		var oq := vis(q)
		var tot := Vector2(q.ax - q.x0, q.ay - q.y0).length()
		var falta := Vector2(q.ax - oq.x, q.ay - oq.y).length()
		var fr := clampf(1.0 - falta / tot, 0, 1) if tot > 0.01 else 1.0
		var he: float = imp_meio(q.alvo) if q.alvo != null else 0.3
		var arco: float = minf(tot * 0.3, 1.5) if q.area > 0 else 0.0
		var d := Vector2(q.ax - oq.x, q.ay - oq.y) / falta if falta > 0.001 else Vector2(0, -1.0 if q.lado == 0 else 1.0)
		var andou := Vector2(oq.x - q.x0, oq.y - q.y0).length()
		var pos := w2s(oq.x, oq.y - _altura_tiro(q, he, arco, fr))
		# direção na tela: o andar no chão mais a subida (ou descida) do arco
		var sobe: float = he - _altura_tiro(q, he, 0.0, 0.0) + arco * 4.0 * (1.0 - 2.0 * fr)
		var ang := (d * maxf(tot, 0.01) - Vector2(0, sobe)).angle()
		if arco > 0: disco(w2s(oq.x, oq.y + 0.25), 0.2 * esc, 0.08 * esc, Color(0, 0, 0, 0.25))
		# rastro: um risco que nasce fino atrás; em volta, um brilho da cor do elemento
		draw_set_transform(pos, ang)
		var cauda := minf(andou, 1.7) * esc
		draw_texture_rect_region(IMP_TX, Rect2(-cauda, -0.2 * tam, cauda + 0.1 * tam, 0.4 * tam), IMP.risca, Color(cor.lightened(0.3), 0.85))
		draw_texture_rect_region(IMP_TX, Rect2(-0.5 * tam, -0.5 * tam, tam, tam), IMP.brilho, Color(cor, 0.6))
		luz_p(pos, 0.62 * tam, Color(cor.lightened(0.2), 0.34))
		var qual := "t_cristal"
		var s := 0.43 * tam
		match q.el:
			"agua": qual = "t_agua"
			"fogo": qual = "t_fogo"; s = (0.46 + 0.03 * sin(tv * 40 + q.x0 * 7)) * tam
			"planta":
				qual = "t_esporo" if q.area > 0 else "t_espinho"
				if q.area > 0: draw_set_transform(pos, tv * 6.0)      # os esporos vão girando
			"eletrico":
				qual = "t_raio"
				draw_set_transform(pos, ang, Vector2(1.0, 1.0 if int(tv * 20) % 2 == 0 else -1.0))      # o zigue-zague estala
			"pedra": qual = "lasca1"; draw_set_transform(pos, tv * 9.0)
		var o: Rect2 = IMP[qual]
		var h := s * o.size.y / o.size.x
		draw_texture_rect_region(IMP_TX, Rect2(-s, -h, s * 2.0, h * 2.0), o, cor.lightened(0.15) if q.el == "" else (D.COR.pedra if q.el == "pedra" else Color.WHITE))
	draw_set_transform(Vector2.ZERO)

## altura do tiro (em casas acima do chão) no ponto f do caminho, de 0 a 1: sai da boca da fera ou do cristal do totem
func _altura_tiro(q: Dictionary, he: float, arco: float, f: float) -> float:
	return lerpf(q.e0 + (0.5 if q.el != "" else IMP_CRISTAL - 1.2), he, f) + 4.0 * f * (1.0 - f) * arco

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
	var tr := sin(tv * 80.0) * 0.08 * clarao(s.id, 0.2) if p.fim == null else 0.0      # treme na medida do golpe
	var f: float = s.hp / s.hpMax
	var nome: String = s.tipo + str(s.lado) + ("_caido" if not s.vivo else ("_rachado" if f < 0.6 else "")) + ("_costas" if s.tipo == "totem" and s.lado == 0 and s.vivo else "")
	var sx := 1.0
	var sy := 1.0
	if s.vivo and s.alvo != null and s.cd > s.cad - 0.16:
		var rec: float = (s.cd - (s.cad - 0.16)) / 0.16
		sx = 1 + 0.08 * rec; sy = 1 - 0.07 * rec
	# apanhou: amassa um pouco e acende (com a partida parada no fim, o clarão não fica congelado)
	var fl := clarao(s.id) if s.vivo and p.fim == null else 0.0
	sx *= 1 + 0.04 * fl; sy *= 1 - 0.04 * fl
	var k := esc / ARTE_ESTR * (1.32 if s.tipo == "totem" else 1.4)
	var base := w2s(s.x + tr, s.y)
	draw_set_transform(base + Vector2(0, 0.9 * esc * (1 - sy)), 0, Vector2(k * sx, k * sy))
	var apaga := imp_apaga(s)
	var tinta := Color.WHITE.lerp(Color(0.4, 0.4, 0.5), maxf(0.0, apaga))
	draw_texture(_t("estruturas/" + tema_estr() + nome), Vector2(-128, -176), Color(tinta, alfa_de(s, 1.4, 2.6) if s.vivo else 1.0))
	if apaga < 0.0: draw_texture(_t("estruturas/" + tema_estr() + nome), Vector2(-128, -176), Color(1.7, 1.7, 1.6, -0.4 * apaga))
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
var barra_desce := {}         # id da sua peça -> Vector3(quanto a barra apagou, de 0 a 1; quando foi medido; para onde vai): ela fica no lugar de sempre e deixa ver a fera que você chamou atrás
const BARRA_APAGA := 0.35     # alfa da barra com uma fera sua embaixo dela
func vida_estr(s: Dictionary) -> void:
	var f: float = s.hp / s.hpMax
	# nas suas peças, aos pés (quem ataca chega por trás); nas do rival, em cima do cristal: as suas feras batem bem na frente dos pés
	var by: float = s.y + (1.32 if s.tipo == "totem" else 1.62) if s.lado == 0 else maxf(s.y - 2.95, 0.45)
	var alfa := 1.0
	if s.lado == 0:
		# só as suas feras contam. A barra não muda de lugar (pulava várias vezes com uma fera só passando): enquanto houver corpo de fera sua
		# embaixo dela, fica translúcida, indo e voltando em 0,2 s; para voltar, a fera precisa sair com uma folga, e assim não pisca na beirada
		var bd: Vector3 = barra_desce.get(s.id, Vector3(0.0, tv, 0.0))
		var rb := Rect2(s.x - 1.35, by - 0.3, 2.7, 0.6).grow(0.12 if bd.z > 0.5 else 0.0)
		var tapa := 0.0
		for u in p.unid:
			if tapa == 0.0 and u.lado == 0 and u.vivo and rb.intersects(Rect2(u.x - u.r * 1.1, u.y - u.r * 2.6 - (0.7 if u.voa else 0.0), u.r * 2.2, u.r * 2.6 + 0.15)): tapa = 1.0
		bd = Vector3(move_toward(bd.x, tapa, clampf(tv - bd.y, 0.0, 0.1) * 5.0), tv, tapa)
		barra_desce[s.id] = bd
		alfa = lerpf(1.0, BARRA_APAGA, smoothstep(0.0, 1.0, bd.x))
	var onde := w2s(s.x, by)
	var cor_v: Color = Color("#e0b84a") if s.lado == 0 else D.COR.ocaso
	if f < 0.25: cor_v = cor_v.lerp(Color("#ff4f4f"), 0.5 + 0.5 * sin(tv * 9))
	var al: float = tv - float(alerta_totem.get(s.id, -99.0))      # acabou de começar a apanhar: a moldura pulsa por um instante
	if f < 0.25: caixa_lisa(Rect2(w2s(s.x - 1.35, by - 0.28), Vector2(2.7, 0.56) * esc).grow(6), Color(1, 0.3, 0.3, (0.45 + 0.45 * sin(tv * 9)) * alfa), int(0.28 * esc) + 6)      # a moldura toda pisca: o pedaço cheio fica pequeno demais
	elif al < 1.4: caixa_lisa(Rect2(w2s(s.x - 1.35, by - 0.28), Vector2(2.7, 0.56) * esc).grow(6), Color(1, 0.35, 0.3, (1.0 - al / 1.4) * (0.55 + 0.45 * sin(al * 14)) * alfa), int(0.28 * esc) + 6)
	barra(s.x, by, 2.7, f, Color(cor_v, alfa), 0.56)
	escreve(str(ceili(s.hp)), onde, int(0.5 * esc), Color(1, 1, 1, lerpf(alfa, 1.0, 0.3)))      # o número apaga menos: é ele que se lê

func barra(x: float, y: float, larg: float, f: float, cor: Color, alt := 0.26) -> void:
	var r := Rect2(w2s(x - larg / 2, y - alt / 2), Vector2(larg, alt) * esc)
	var raio := int(r.size.y / 2)
	caixa_lisa(r.grow(2.5), cor.darkened(0.68), raio + 2, 3)      # a parte vazia tem a cor do lado: quase sem vida, a barra ainda diz de quem é
	var cheio := Rect2(r.position, Vector2(r.size.x * clampf(f, 0, 1), r.size.y))
	if cheio.size.x < 2: return
	caixa_lisa(cheio, cor.darkened(0.3), raio)                                                    # metade de baixo, mais escura
	caixa_lisa(Rect2(cheio.position, Vector2(cheio.size.x, cheio.size.y * 0.62)), cor, raio)     # luz de cima

## Retângulo arredondado de uma cor só, em 9 fatias de arte/ui/lisas.png (feita por testes/faz_lisas.gd, com os raios de 0 a 23 na mesma
## imagem): o Godot junta todas as barras e gomos num desenho só. Um StyleBoxFlat vira um polígono por chamada e custa umas 50 vezes mais.
const LISAS_TX := preload("res://arte/ui/lisas.png")
var _lisas := {}
func caixa_lisa(r: Rect2, cor: Color, raio: int, borda := 0) -> void:
	if borda > 0:      # a borda é a mesma peça escura por baixo, e o miolo entra por cima
		caixa_lisa(r, Color(0.04, 0.05, 0.08, 0.95), raio)
		r = r.grow(-borda); raio = maxi(raio - borda, 0)
	raio = clampi(raio, 0, mini(23, int(minf(r.size.x, r.size.y) / 2)))
	var sb: StyleBoxTexture = _lisas.get(raio)
	if sb == null:
		var n := raio * 2 + 4            # 1 px vazio, o canto, 2 px de meio, o canto, 1 px vazio
		sb = StyleBoxTexture.new()
		sb.texture = LISAS_TX
		sb.region_rect = Rect2(Vector2(raio % 5, raio / 5) * 51.0, Vector2(n, n))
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
	var x0 := -1                 # onde começam as seis poses a mais na folha (-1: folha antiga, sem elas)
	var qv := 0                  # o quadro que aparece: o de "q" ou uma pose a mais no caminho dele
	var qv0 := 0
	var trocav := -9.0
	var durav := 0.0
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
	var rumo := 0.0              # para que lado ela vem andando, na média do último quarto de segundo: contornar alguém não é virar de lado
	var vira := 1.0              # escala na horizontal, já com o lado e a virada
	var pulo := 0.0              # altura do pulo, em casas
	var salta := 0.0             # quanto o pulo adianta ou atrasa a fera no caminho, em casas
	var sobe := 0.0              # tudo que tira a fera do chão (negativo sobe)
	var bote := 0.0              # avanço do golpe, em casas, na direção (bx, by)
	var bx := 0.0                # presa do golpe até ele terminar: se o alvo cai e ela já olha outro, o corpo não pula para o lado
	var by := 0.0
	var dx := 0.0                # para onde está o alvo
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
	var m := Transform2D(0, pe + Vector2(ps.bx * ps.bote + u.dx * ps.salta + rc.x, ps.sobe + cai + ps.by * ps.bote + u.dy * ps.salta + rc.y) * esc + pes)
	var m0 := m
	m = m * Transform2D(Vector2(sx * ps.tam * (1 - ps.respira) * ps.vira, 0), Vector2(0, sy * ps.tam * (1 + ps.respira)), Vector2.ZERO)
	m = m * Transform2D(ps.gira, Vector2.ZERO) * Transform2D(0, -pes)
	# a pintura não vira de lado afinando até sumir (isso é o que parece papel): troca de lado quase inteira, e tomba só um terço
	var vp: float = signf(ps.vira) * (0.82 + 0.18 * absf(ps.vira))
	var mp := m0 * Transform2D(Vector2(sx * ps.tam * vp, 0), Vector2(0, sy * ps.tam), Vector2.ZERO) * Transform2D(ps.gira * 0.35, Vector2.ZERO) * Transform2D(0, -pes)
	var luz := clarao(u.id)
	if luz > 0.0: m = m * Transform2D(Vector2(1 + 0.13 * luz, 0), Vector2(0, 1 - 0.1 * luz), Vector2.ZERO)
	var vis := 1.15 if u.predio else 1.38
	var s: float = escala_fera(u.chave, u.r, u.predio)
	var porte_m := Transform2D(0, Vector2(0, -u.r * (vis - 1) * 0.75 * esc)) * Transform2D(Vector2(s, 0), Vector2(0, s), Vector2.ZERO)
	m = m * porte_m
	mp = mp * porte_m
	if u.r >= 0.7 and not u.predio: a *= alfa_de(u, 1.7, 2.6)
	var pt := pintada_partida(u.chave, u.lado)
	if pt != null:
		desenha_pintada(u, ps, pt, mp, a, luz)
	else:
		var qd: Array = ps.qs[ps.qv]
		# a pose nova entra por cima da antiga e só então a antiga some, com as duas cabeças no mesmo lugar: só braços e pernas se misturam
		var e := (tv - ps.trocav) / ps.durav if ps.durav > 0.0 else 1.0
		if e < 1.0:
			draw_set_transform_matrix(m * encaixa(ps, ps.qv0))
			draw_texture_rect_region(ps.tx, ps.qs[ps.qv0][1], ps.qs[ps.qv0][0], Color(1, 1, 1, a * minf(1.0, 2.0 - 2.0 * e)))
		draw_set_transform_matrix(m * encaixa(ps, ps.qv))
		draw_texture_rect_region(ps.tx, qd[1], qd[0], Color(1, 1, 1, a * minf(1.0, 2.0 * e)))
		if luz > 0.0: draw_texture_rect_region(ps.tx, qd[1], qd[0], Color(2, 2, 2, a * 0.6 * luz))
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
	if p.t - u.tMov < D.PASSO * 1.5: ja -= (1.0 - quadro) * p._vel(u) * D.PASSO
	var bateu: float = golpes.get(u.id, -9.0)
	var agora := bateu != ps.golpe      # o golpe saiu neste quadro
	if agora:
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
	if agora or tg >= T_ACABA: ps.bx = ps.dx; ps.by = ps.dy
	var andando: bool = u.nasce <= 0.0 and not u.predio and u.tMov >= 0.0 and p.t - u.tMov < 0.12
	var n := ps.n
	var solto := ps.laco > 0.0
	var ini := 0 if solto else 1        # onde começa o ciclo na folha
	var arma := minf(T_ARMA * peso, cad * 0.4)
	# arma o bote com o alvo no alcance, ou um instante antes de ele entrar (os dois podem estar vindo); depois de armado, uma folga evita o vai e volta
	var chega: float = (u.vel if andando else 0.0) + (al.vel if al != null and not al.estr and al.tMov > p.t - 0.12 else 0.0)
	var vai: bool = p.fim == null and u.nasce <= 0.0 and u.atord <= 0.0 and tg >= T_ACABA and cd < arma and (falta <= (0.35 if ps.q == ini + n else 0.0) or (cd < 0.2 and falta < chega * 0.2))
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
	# poses a mais: o golpe passa por um quadro no meio de cada troca, a fera parada respira e quem apanha se encolhe
	var qv := q
	var dv := dura
	if ps.x0 >= 0 and festa == 0.0 and u.nasce <= 0.0:
		var ha := 0.0 if q != ps.q else tv - ps.troca      # há quanto tempo está nesta pose
		if q == ini + n and u.atord <= 0.0:
			dv = 0.03
			if cd < 0.045 and falta <= 0.35: qv = ps.x0 + 1; dv = 0.0
			elif ha < arma * 0.38: qv = ps.x0
		elif q == ini + n + 1:
			dv = 0.0
		elif q == ini + n + 2 and tg < T_ACABA:
			dv = 0.03
			if tg < T_BATE + 0.05: qv = ps.x0 + 2
			elif tg > T_ACABA - 0.06: qv = ps.x0 + 3
		elif q == 0 and not solto and not andando and u.atord <= 0.0:
			if clarao(u.id) > 0.45: qv = ps.x0 + 5; dv = 0.0
			elif fmod(tv * 0.45 + u.id * 0.37, 1.0) < 0.5: qv = ps.x0 + 4; dv = 0.35
			else: dv = 0.35 if ps.qv == ps.x0 + 4 else dura
		elif q == ciclo and clarao(u.id) > 0.6 and not andando: qv = ps.x0 + 5; dv = 0.0
	var cab: Vector2 = ps.qs[qv][2] - Vector2(0, ps.pe)
	if q == ciclo and qv == q and n > 1:
		var i := ciclo - ini
		var g := wrapf(f * n - i, -n / 2.0, n / 2.0)
		cab = cab.lerp(ps.qs[ini + (i + (1 if g > 0.0 else n - 1)) % n][2] - Vector2(0, ps.pe), absf(g))
	if qv != ps.qv:
		if q == ps.q and qv != ps.x0 + 1 and qv != ps.x0 + 5: ps.sobra = ps.cab - cab      # a cabeça chega macia à pose a mais
		ps.qv0 = ps.qv; ps.qv = qv; ps.trocav = tv; ps.durav = dv
	if q != ps.q:
		var no_ciclo := q >= ini and q < ini + n and ps.q >= ini and ps.q < ini + n
		if not no_ciclo: ps.sobra = ps.cab - cab if q != ini + n + 1 and u.nasce <= 0.0 else Vector2.ZERO
		ps.q0 = ps.q; ps.q = q; ps.troca = tv; ps.dura = dura
	ps.sobra *= exp(-dt * 17.0 / peso)
	ps.cab = cab + ps.sobra
	ps.gira = 0.0
	if u.atord > 0.0: ps.gira = sin(tv * 7.0 + u.id) * 0.09
	elif u.raiz > 0.0 and tg >= T_ACABA: ps.gira = sin(tv * 17.0 + u.id) * 0.035      # presa: se debate
	# olha para o alvo quando está chegando nele, ou para onde anda; no meio-termo fica como está, para não piscar de lado
	ps.rumo = lerpf(u.dx, ps.rumo, exp(-dt * 4.0)) if andando else 0.0
	var briga: bool = falta < 0.3 or tg < T_ACABA
	var olha: float = ps.dx if briga or falta < 1.6 else ps.rumo
	var quer: float = signf(olha) if absf(olha) > (0.3 if briga else 0.42) and u.dano > 0.0 else ps.lado
	if quer != ps.lado:
		if tg < T_BATE: ps.lado = quer; ps.virou = -9.0      # bateu: já sai virada para o alvo
		elif tv - ps.virou > (0.3 if briga else 0.6): ps.lado = quer; ps.virou = tv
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
		ps.bote = (0.0 if u.predio else (-0.09 if u.proj else (0.3 if u.r >= 0.7 else 0.46))) * (1.0 - smoothstep(0.05, T_ACABA, tg))
		ps.tam = 1.0 + 0.09 * (1.0 - smoothstep(0.0, 0.16, tg))
	else:
		var z := 1.0 - cd / arma if vai else 0.0
		ps.bote = move_toward(ps.bote, 0.0 if u.predio else -(0.05 if u.proj else 0.11) * z * (2.0 - z), dt * 2.0)
		ps.tam = 1.0
	ps.folego = move_toward(ps.folego, 1.0 if q == 0 or u.predio else 0.0, dt * 5.0)
	ps.peito += dt * (6.0 if falta < 0.3 and not u.predio else 2.6)      # na briga, respira ofegante
	ps.respira = sin(ps.peito + u.id * 1.3) * (0.02 if solto else 0.035) * ps.folego
	return ps

## A fera pintada da partida (arte/feras/m): frente para a do rival, costas para a sua. Sem pintura, fica o boneco de quadros.
## Desligada em 25/12: o movimento da pintura parecia papel (reprovado quatro vezes). Na partida valem os bonecos 3D de quadros.
const FERAS_PINTADAS := false
var _pint_m := {}
func pintada_partida(chave: String, lado: int) -> Texture2D:
	if not FERAS_PINTADAS: return null
	var nome := "feras/m/" + chave + ("_costas" if lado == 0 else "")
	if not _pint_m.has(nome): _pint_m[nome] = ResourceLoader.exists("res://arte/" + nome + ".png")
	return _t(nome) if _pint_m[nome] else null

## A pintura é uma imagem só, mas se mexe como boneco articulado: uma malha por cima dela dobra com «ossos» (cabeça, braços, pernas)
## marcados à mão em cada pintura. Onde um osso manda, a malha gira em volta da junta; entre ele e o corpo a dobra é suave, sem abrir
## buraco. Por cima disso o corpo inteiro amassa e estica a partir dos pés, e a cabeça chega atrasada. Fera sem ossos marcados só amassa.
## Cada osso: [nome, junta x, junta y, ponta x, ponta y, raio], em fração da imagem (raio em fração da altura).
const OSSOS := {
	"pedregao": [["cab", 0.5, 0.52, 0.5, 0.15, 0.3], ["be", 0.2, 0.42, 0.13, 0.72, 0.17], ["bd", 0.8, 0.42, 0.85, 0.72, 0.17], ["pe", 0.38, 0.72, 0.36, 0.93, 0.11], ["pd", 0.62, 0.72, 0.64, 0.93, 0.11]],
	"cascudo": [["cab", 0.4, 0.5, 0.35, 0.3, 0.2], ["be", 0.15, 0.55, 0.12, 0.9, 0.15], ["bd", 0.85, 0.6, 0.85, 0.9, 0.14]],
	"cascudo_costas": [["be", 0.15, 0.45, 0.1, 0.7, 0.12], ["bd", 0.85, 0.45, 0.9, 0.7, 0.12], ["pe", 0.25, 0.72, 0.2, 0.93, 0.13], ["pd", 0.75, 0.72, 0.8, 0.93, 0.13]],
	"nevasco": [["cab", 0.33, 0.35, 0.3, 0.18, 0.15], ["be", 0.27, 0.45, 0.1, 0.37, 0.14], ["bd", 0.75, 0.5, 0.72, 0.85, 0.14], ["pe", 0.2, 0.68, 0.22, 0.9, 0.12]],
	"nevasco_costas": [["be", 0.2, 0.45, 0.15, 0.85, 0.13], ["bd", 0.82, 0.45, 0.85, 0.85, 0.13], ["pe", 0.4, 0.7, 0.38, 0.9, 0.1], ["pd", 0.62, 0.7, 0.64, 0.9, 0.1]],
	"dentuco": [["cab", 0.35, 0.45, 0.35, 0.15, 0.3], ["bd", 0.6, 0.5, 0.75, 0.6, 0.2], ["pe", 0.3, 0.72, 0.2, 0.85, 0.1], ["pd", 0.55, 0.75, 0.65, 0.92, 0.1]],
	"dentuco_costas": [["cab", 0.4, 0.4, 0.4, 0.15, 0.25], ["be", 0.32, 0.5, 0.1, 0.5, 0.2], ["bd", 0.6, 0.55, 0.78, 0.65, 0.2], ["pe", 0.35, 0.82, 0.33, 0.95, 0.08], ["pd", 0.55, 0.82, 0.57, 0.95, 0.08]],
	"fagulhas": [["cab", 0.55, 0.55, 0.55, 0.3, 0.28], ["bd", 0.8, 0.6, 0.9, 0.5, 0.1], ["pe", 0.45, 0.8, 0.4, 0.93, 0.09], ["pd", 0.62, 0.8, 0.68, 0.93, 0.09]],
	"fagulhas_costas": [["cab", 0.5, 0.5, 0.5, 0.25, 0.3], ["be", 0.2, 0.62, 0.17, 0.75, 0.08], ["bd", 0.82, 0.62, 0.85, 0.75, 0.08], ["pe", 0.4, 0.85, 0.38, 0.96, 0.08], ["pd", 0.6, 0.85, 0.62, 0.96, 0.08]],
	"javabrasa": [["cab", 0.6, 0.5, 0.6, 0.3, 0.25], ["ae", 0.25, 0.35, 0.05, 0.33, 0.14], ["ad", 0.8, 0.3, 0.88, 0.18, 0.1]],
	"javabrasa_costas": [["cab", 0.5, 0.3, 0.5, 0.12, 0.14], ["ae", 0.35, 0.4, 0.1, 0.45, 0.2], ["ad", 0.65, 0.4, 0.9, 0.45, 0.2]],
	"coralina": [["cab", 0.5, 0.4, 0.5, 0.2, 0.25], ["bd", 0.65, 0.5, 0.72, 0.45, 0.1], ["pe", 0.3, 0.82, 0.25, 0.93, 0.09], ["pd", 0.5, 0.85, 0.55, 0.95, 0.09]],
	"coralina_costas": [["cab", 0.45, 0.35, 0.45, 0.12, 0.28], ["be", 0.25, 0.55, 0.15, 0.68, 0.09], ["bd", 0.65, 0.55, 0.72, 0.65, 0.08], ["pe", 0.3, 0.82, 0.27, 0.95, 0.1], ["pd", 0.52, 0.82, 0.55, 0.95, 0.1]],
	"espinheiro": [["cab", 0.45, 0.35, 0.45, 0.12, 0.25], ["be", 0.3, 0.55, 0.08, 0.57, 0.13], ["bd", 0.68, 0.53, 0.9, 0.52, 0.13], ["pe", 0.38, 0.82, 0.33, 0.95, 0.1], ["pd", 0.55, 0.82, 0.6, 0.95, 0.1]],
	"espinheiro_costas": [["cab", 0.5, 0.3, 0.5, 0.1, 0.25], ["be", 0.25, 0.6, 0.08, 0.65, 0.12], ["bd", 0.75, 0.6, 0.93, 0.6, 0.12], ["pe", 0.38, 0.82, 0.35, 0.95, 0.1], ["pd", 0.6, 0.82, 0.62, 0.95, 0.1]],
	"cogumago": [["cab", 0.5, 0.45, 0.5, 0.15, 0.32], ["bd", 0.75, 0.48, 0.85, 0.42, 0.1]],
	"cogumago_costas": [["cab", 0.4, 0.4, 0.4, 0.12, 0.3], ["bd", 0.72, 0.48, 0.85, 0.3, 0.13]],
	"fornalha": [["cab", 0.65, 0.5, 0.8, 0.4, 0.2], ["bd", 0.55, 0.6, 0.6, 0.7, 0.1]],
	"cogulinhos": [["cab", 0.5, 0.5, 0.5, 0.2, 0.35], ["be", 0.3, 0.62, 0.1, 0.72, 0.1], ["bd", 0.72, 0.6, 0.9, 0.55, 0.1], ["pe", 0.4, 0.82, 0.35, 0.95, 0.09], ["pd", 0.65, 0.75, 0.75, 0.78, 0.1]],
	"cogulinhos_costas": [["cab", 0.5, 0.4, 0.5, 0.15, 0.35], ["be", 0.28, 0.6, 0.15, 0.68, 0.08], ["bd", 0.72, 0.6, 0.85, 0.68, 0.08], ["pe", 0.4, 0.88, 0.38, 0.97, 0.07], ["pd", 0.6, 0.88, 0.62, 0.97, 0.07]],
	"zunivolt": [["cab", 0.5, 0.4, 0.5, 0.15, 0.2], ["ae", 0.3, 0.35, 0.08, 0.25, 0.2], ["ad", 0.7, 0.35, 0.92, 0.25, 0.2]],
	"zunivolt_costas": [["ae", 0.3, 0.35, 0.08, 0.3, 0.2], ["ad", 0.7, 0.35, 0.92, 0.3, 0.2]],
	"cinzalada": [["ae", 0.38, 0.45, 0.1, 0.3, 0.25], ["ad", 0.62, 0.45, 0.9, 0.3, 0.25]],
	"cinzalada_costas": [["ae", 0.38, 0.45, 0.12, 0.45, 0.22], ["ad", 0.62, 0.45, 0.88, 0.42, 0.22]],
	"zangao": [["ae", 0.45, 0.3, 0.15, 0.2, 0.17]],
	"zangao_costas": [["ae", 0.4, 0.4, 0.1, 0.42, 0.17], ["ad", 0.65, 0.38, 0.92, 0.3, 0.17]],
	"pedregao_costas": [["cab", 0.5, 0.2, 0.5, 0.04, 0.13], ["be", 0.2, 0.33, 0.12, 0.8, 0.17], ["bd", 0.82, 0.33, 0.9, 0.78, 0.17], ["pe", 0.36, 0.68, 0.33, 0.93, 0.12], ["pd", 0.64, 0.68, 0.67, 0.93, 0.12]],
}
const MALHA_N := Vector2i(14, 16)
var _malhas := {}
func malha_pint(nome: String, asp: float) -> Dictionary:
	if _malhas.has(nome): return _malhas[nome]
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var pesos := []
	var ossos: Array = OSSOS.get(nome, [])
	for y in MALHA_N.y + 1:
		for x in MALHA_N.x + 1:
			var q := Vector2(float(x) / MALHA_N.x, float(y) / MALHA_N.y)
			uv.append(q)
			var p := Vector2(q.x * asp, q.y)
			var ws := []
			var soma := 0.0
			for i in ossos.size():
				var o: Array = ossos[i]
				var a := Vector2(o[1] * asp, o[2])
				var b := Vector2(o[3] * asp, o[4])
				var t := (p - a).dot(b - a) / (b - a).length_squared()
				var d := p.distance_to(a + (b - a) * clampf(t, 0.0, 1.3))
				var w := (1.0 - smoothstep(o[5] * 0.55, o[5] * 1.15, d)) * smoothstep(-0.15, 0.3, t)
				if (o[0] as String).begins_with("b"):      # o braço não arrasta o que está do lado de dentro dele (barriga, coxa)
					var dentro: float = (p.x - (a + (b - a) * clampf(t, 0.0, 1.0)).x) * (1.0 if o[1] < 0.5 else -1.0)
					w *= 1.0 - smoothstep(o[5] * 0.3, o[5] * 0.62, dentro)
				if w > 0.01: ws.append([i, w]); soma += w
			if soma > 1.0:
				for w in ws: w[1] /= soma
			pesos.append(ws)
	for y in MALHA_N.y:
		for x in MALHA_N.x:
			var i0 := y * (MALHA_N.x + 1) + x
			idx.append_array([i0, i0 + 1, i0 + MALHA_N.x + 2, i0, i0 + MALHA_N.x + 2, i0 + MALHA_N.x + 1])
	_malhas[nome] = {uv = uv, idx = idx, pesos = pesos, ossos = ossos}
	return _malhas[nome]

var pint_jeito := {}                 # id -> Vector3(pende, largura, altura) do corpo, que corre atrás do alvo
var pint_topo := {}                  # id -> quanto a cabeça pende: segue o corpo com atraso
var pint_oss := {}                   # id -> um Vector3(giro, desvio x, desvio y) por osso
func desenha_pintada(u: Dictionary, ps: Pose, pt: Texture2D, m: Transform2D, a: float, luz: float) -> void:
	var r0: Rect2 = ps.qs[0][1]      # onde o quadro parado é desenhado: a pintura ocupa o mesmo lugar
	var hh := r0.size.y * 1.12
	var asp := float(pt.get_width()) / pt.get_height()
	var ww := hh * asp
	if ww > r0.size.x * 1.3:      # pintura mais larga que o boneco (asas abertas): cabe pela largura, para não tomar o vale
		hh *= r0.size.x * 1.3 / ww; ww = r0.size.x * 1.3
	var base := Vector2(r0.get_center().x, r0.end.y)
	var ini := 0 if ps.laco > 0.0 else 1
	var dt := get_process_delta_time()
	var lado: float = ps.bx if absf(ps.bx) > 0.3 else -0.4 * ps.base      # para onde o golpe vai, na tela
	var ml := malha_pint(u.chave + ("_costas" if u.lado == 0 else ""), asp)
	var tem: bool = not ml.ossos.is_empty()
	var mole := 0.5 if tem else 1.0      # com ossos, o corpo inteiro amassa menos: quem conta o golpe são os braços
	var alvo := Vector3(0, 1, 1)
	var sobe := 0.0
	var passo := 0.0                 # os pés vão para um lado e a cabeça para o outro
	var pressa := 13.0
	var fase := 0                    # 0 parada, 1 andando, 2 arma, 3 bate, 4 assenta
	var f := ps.fase * TAU
	if ps.q == ini + ps.n: alvo = Vector3(-0.13 * lado, 1.13, 0.85); pressa = 11.0; fase = 2          # arma: afunda nos pés e puxa o corpo para trás
	elif ps.q == ini + ps.n + 1: alvo = Vector3(0.2 * lado, 0.88, 1.18); pressa = 30.0; fase = 3      # bate: dispara para cima e para a frente
	elif ps.q == ini + ps.n + 2: alvo = Vector3(0.05 * lado, 1.07, 0.93); pressa = 16.0; fase = 4     # assenta, mais baixa e larga
	elif ps.q >= ini and ps.q < ini + ps.n:
		fase = 1
		var chao := maxf(0.0, cos(f * 2.0))      # perto de 1 quando o pé bate no chão
		alvo = Vector3(sin(f) * 0.03, 1.0 + 0.07 * chao, 1.0 - 0.08 * chao)
		sobe = absf(sin(f)) * hh * (0.05 if u.voa else 0.09) * mole
		passo = sin(f) * ww * 0.035 * mole
	alvo = Vector3(alvo.x * mole, 1.0 + (alvo.y - 1.0) * mole, 1.0 + (alvo.z - 1.0) * mole)
	var j: Vector3 = pint_jeito.get(u.id, alvo)
	j = j.lerp(alvo, 1.0 - exp(-dt * pressa))
	pint_jeito[u.id] = j
	var topo: float = pint_topo.get(u.id, j.x)
	topo = lerpf(topo, j.x + (j.x - topo) * 0.6, 1.0 - exp(-dt * 7.0))      # atrasa e passa um pouco do ponto
	pint_topo[u.id] = topo
	var folego := sin(ps.peito + u.id * 1.3) * 0.03
	# para onde vai cada osso
	var os: Array = pint_oss.get(u.id, [])
	if tem:
		if os.size() != ml.ossos.size():
			os = []
			for o in ml.ossos: os.append(Vector3.ZERO)
		for i in ml.ossos.size():
			var o: Array = ml.ossos[i]
			var esq: float = 1.0 if o[1] < 0.5 else -1.0      # de que lado da pintura o membro está
			var t := Vector3.ZERO
			match o[0].left(1):
				"b":      # braço: balança no passo, abre para armar e desce com tudo no golpe
					if fase == 1: t = Vector3(-0.16 * esq * sin(f), 0, 0.03 * esq * sin(f))
					elif fase == 2: t = Vector3(0.46 * esq, 0, -0.035)
					elif fase == 3: t = Vector3(-0.3 * esq, 0, 0.05)
					elif fase == 4: t = Vector3(-0.12 * esq, 0, 0.02)
					else: t = Vector3(0.05 * esq * sin(ps.peito + u.id), 0, 0)
				"a":      # asa: bate sem parar; abre para armar e fecha no golpe
					t = Vector3(esq * (0.2 * sin(tv * 15.0 + u.id) + (0.25 if fase == 2 else (-0.3 if fase == 3 else 0.0))), 0, 0)
				"p":      # perna: uma sobe enquanto a outra apoia
					if fase == 1: t = Vector3(0.1 * esq * sin(f), 0, -0.055 * maxf(0.0, esq * sin(f)))
					elif fase == 2: t = Vector3(0.09 * esq, 0, 0)
					elif fase == 3: t = Vector3(-0.05 * esq, 0, 0)
				"c":      # cabeça: acompanha o passo e mergulha no golpe
					if fase == 1: t = Vector3(0.05 * sin(f), 0, 0.012 * cos(f * 2.0))
					elif fase == 2: t = Vector3(-0.06 * signf(lado), 0, -0.025)
					elif fase == 3: t = Vector3(0.09 * signf(lado), 0, 0.035)
					else: t = Vector3(0, 0, 0.008 * sin(ps.peito + u.id))
			os[i] = (os[i] as Vector3).lerp(t, 1.0 - exp(-dt * (40.0 if o[0].left(1) == "a" else [16.0, 16.0, 24.0, 34.0, 14.0][fase])))
		pint_oss[u.id] = os
	draw_set_transform_matrix(m * encaixa(ps, 0) if ps.solta else m)      # fera solta do chão: só o deslocamento do corpo, sem girar a figura
	var uvs: PackedVector2Array = ml.uv
	var pts := PackedVector2Array()
	pts.resize(uvs.size())
	for k in uvs.size():
		var q := uvs[k]
		if tem:
			var p := Vector2(q.x * asp, q.y)
			var soma := Vector2.ZERO
			for w in ml.pesos[k]:
				var o: Array = ml.ossos[w[0]]
				var e: Vector3 = os[w[0]]
				var junta := Vector2(o[1] * asp, o[2])
				soma += (junta + (p - junta).rotated(e.x) + Vector2(e.y, e.z) - p) * w[1]
			p += soma
			q = Vector2(p.x / asp, p.y)
		var alto := 1.0 - q.y            # 0 nos pés, 1 no alto da cabeça
		var am := maxf(alto, 0.0)
		var pende := lerpf(j.x, topo, am) * hh * pow(am, 1.35)
		var meia := ww * 0.5 * lerpf(1.0, j.y, pow(am, 0.5) * 0.4 + 0.6 * sin(PI * minf(1.0, am * 1.15))) * (1.0 + folego * sin(PI * clampf(q.y, 0.0, 1.0)))
		var v3 := (1.0 - am) * (1.0 - am) * (1.0 - am)
		pts[k] = Vector2(base.x + pende - passo * v3 + passo * 0.5 * am + (q.x - 0.5) * 2.0 * meia, base.y - sobe * (0.35 + 0.65 * am) - hh * j.z * alto)
	var item := get_canvas_item()
	RenderingServer.canvas_item_add_triangle_array(item, ml.idx, pts, PackedColorArray([Color(1, 1, 1, a)]), uvs, PackedInt32Array(), PackedFloat32Array(), pt.get_rid())
	if luz > 0.0: RenderingServer.canvas_item_add_triangle_array(item, ml.idx, pts, PackedColorArray([Color(2, 2, 2, a * 0.6 * luz)]), uvs, PackedInt32Array(), PackedFloat32Array(), pt.get_rid())

func nova_pose(chave: String, lado: int, id: int) -> Pose:
	var nome := chave + ("_costas" if lado == 0 else "")
	var f := Quadros.ficha(chave)
	var ps := Pose.new()
	ps.n = f.n; ps.passo = f.passo; ps.laco = f.laco; ps.salto = f.salto; ps.boia = f.boia; ps.mole = f.mole; ps.solta = f.solta; ps.pisca = f.pisca and lado == 1
	ps.qs = Quadros.quadros(nome); ps.tx = _t(Quadros.folha(nome)); ps.pe = Medidas.USADA[chave].end.y - 160.0
	ps.cab = ps.qs[0][2] - Vector2(0, ps.pe)
	var ini := 0 if f.laco > 0.0 else 1
	if ps.qs.size() >= ini + int(f.n) + 9: ps.x0 = ini + int(f.n) + 3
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
var _aros_velhos := {}
func aro(c: Vector2, rx: float, ry: float, cor: Color, w: float, tipo: int, aumento := 1.0) -> void:      # aumento: anel que cresce ou fecha usa a MESMA malha esticada (tamanho novo a cada quadro enchia e esvaziava a lista)
	var k := Vector4(roundf(rx * 4), roundf(ry * 4), roundf(w * 8), tipo)
	if not _aros.has(k):
		if _aros.size() > 150:      # a janela mudou de tamanho muitas vezes. As malhas velhas ficam guardadas até a próxima limpa: quem já foi desenhado NESTE quadro ainda precisa delas (sem isso: "mesh is null")
			_aros_velhos = _aros; _aros = {}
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
	draw_mesh(_aros[k], null, Transform2D(0.0, Vector2(aumento, aumento), 0.0, c), cor)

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
	var falta: Vector2 = q.leva * (1.0 - smoothstep(0.0, 0.6, k))      # o que ainda falta a onda carregar
	# a sombra some junto com a fera
	elipse(w2s(q.x + falta.x, q.y + falta.y) + Vector2(0.06, q.r * 0.7) * esc, q.r * (0.9 if q.voa else 1.3) * esc, q.r * (0.36 if q.voa else 0.56) * esc, Color(0.02, 0.05, 0.05, 0.34 * (1 - k)))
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
	var tinta := Color.WHITE
	var grande: bool = q.r >= 0.7
	if q.predio:
		x = sin(tv * 70.0) * 0.05 * (1.0 - k); y = 0.0; gira *= 0.12
		sx = 1.0 + 0.22 * k; sy = 1.0 - 0.72 * k * k
	elif q.por == "geiser":      # sobe na ponta do jato, rodopiando
		x *= 0.9 * foi; y *= 0.5 * foi; gira *= 1.2 if grande else 4.5
		sobe = lerpf(sobe, 0.0, k) - (1.2 if grande else 2.9) * sin(PI * minf(1.0, 0.08 + k * 0.92))
	elif q.por == "maremoto":    # vai de roldão na crista da onda
		x = 0.4 * x * foi + falta.x; y = falta.y; gira *= 0.8 if grande else 3.6
		sobe = lerpf(sobe, 0.0, k) - (0.4 if grande else 0.9) * absf(sin(PI * k * 1.6))
	elif q.por == "trovoada":    # acende como um raio-x, fica chamuscada um instante e só então tomba
		var cai := smoothstep(0.42, 1.0, k)
		x = sin(tv * 90.0) * 0.06 * (1.0 - cai); y = 0.0; gira = signf(gira) * 1.35 * cai * cai; sobe = lerpf(sobe, 0.0, cai * cai)
		tinta = Color(2.6, 2.5, 1.5) if k < 0.1 or (k > 0.2 and k < 0.3) else Color(0.26, 0.23, 0.3)
	elif q.por == "enraizar":    # as raízes puxam para baixo da terra
		var some := smoothstep(0.15, 0.85, k)
		x = sin(tv * 40.0) * 0.07 * (1.0 - some); y = 0.35 * some; gira = sin(tv * 22.0) * 0.14 * (1.0 - some)
		sx = 1.0 + 0.12 * some; sy = 1.0 - 0.95 * some
	elif grande:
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
	var no_pe: bool = q.predio or (grande and q.por == "") or q.por in ["trovoada", "enraizar"]
	var eixo := Vector2(0, uso.end.y - 160 if no_pe else uso.get_center().y - 160) * s
	var onde := w2s(q.x + x, q.y + y + sobe) + Vector2(0, -q.r * (vis - 1) * 0.75 * esc) + eixo
	draw_set_transform_matrix(Transform2D(gira, onde) * Transform2D(Vector2(sx * s * ps.vira, 0), Vector2(0, sy * s), -Vector2(eixo.x * sx, eixo.y * sy)) * encaixa(ps, ps.q))
	var luz := 1.0 + 1.1 * maxf(0.0, 1.0 - k * 4.0)
	var qd: Array = ps.qs[ps.q]
	draw_texture_rect_region(ps.tx, qd[1], qd[0], Color(luz * tinta.r, luz * tinta.g, luz * tinta.b, 1.0 - smoothstep(0.5 if q.por == "" else 0.72, 1.0, k)))
	draw_set_transform(Vector2.ZERO)
	# fiapo na cor do lado saindo da cabeça e subindo 1,2 casa em meio segundo: mostra de quem era a fera que caiu
	var e := clampf((q.max - q.t) / 0.5, 0, 1)
	if e < 1:
		var cor: Color = D.COR.luar if q.get("lado", 1) == 0 else D.COR.ocaso
		var c := w2s(q.x + falta.x, q.y + falta.y - (0.7 if q.voa else 0.0) - q.r * 2.4 - 1.2 * e)
		var tf := clampf(q.r / 0.5, 0.8, 1.6)
		bola(c, (0.26 + 0.12 * e) * tf * esc, Color(cor, 0.3 * (1 - e)))
		draw_set_transform(c, sin(tv * 9 + q.id) * 0.25, Vector2.ONE * (1.0 - 0.35 * e))
		_gota(0.19 * tf * esc, Color(cor, 0.95 * (1 - e)))
		draw_set_transform(Vector2.ZERO)

## Totem ou Coração que acabou de cair: a peça rachada afunda, tomba para um lado e some sobre o entulho.
func desenha_desaba(q: Dictionary) -> void:
	if q.has("marcas"):      # a camada do chão entra na fila por aqui (veja imp_marcas)
		for m in q.marcas: imp_desenha(m)
		draw_set_transform(Vector2.ZERO)
		return
	var e: float = 1.0 - q.t / q.max
	var k := esc / ARTE_ESTR * (1.32 if q.totem else 1.4)
	var lado := 1.0 if int(q.id) % 2 == 0 else -1.0
	draw_set_transform(w2s(q.x, q.y + 0.3 * e), 0.2 * e * lado, Vector2(k * (1 + 0.15 * e), k * (1 - 0.8 * e * e)))
	draw_texture(_t("estruturas/" + tema_estr() + q.nome), Vector2(-128, -176), Color(1, 1, 1, 1 - pow(e, 1.5)))
	draw_set_transform(Vector2.ZERO)

## Peça de efeito (arte/efeitos) com o pé em 'pe': alt em casas; 'sobe' de 0 a 1 faz ela brotar do chão.
const IMP_RESTO := 0.34      # quanto da raiz fica para fora do chão quando o Enraizar acaba
func efeito(nome: String, pe: Vector2, alt: float, sobe: float, a: float, gira := 0.0, espelha := false, cor := Color.WHITE) -> void:
	if sobe <= 0.02 or a <= 0.0: return
	var tx := _t("efeitos/" + nome)
	var z := tx.get_size()
	var h := alt * esc
	var w := h * z.x / z.y
	draw_set_transform(pe, gira, Vector2(-1.0 if espelha else 1.0, 1.0))
	draw_texture_rect_region(tx, Rect2(-w / 2, -h * minf(sobe, 1.0), w, h * minf(sobe, 1.0)), Rect2(0, 0, z.x, z.y * minf(sobe, 1.0)), Color(cor.r, cor.g, cor.b, a))
	draw_set_transform(Vector2.ZERO)

func desenha_fx() -> void:
	for q in fx:
		var k: float = 1.0 - q.t / q.max
		match q.tipo:
			"peca": imp_desenha(q)
			"luz":      # clarão em cima da fera que o feitiço pegou, acompanhando ela
				var o: Vector2 = vis(q.u) if q.u.vivo else Vector2(q.u.x, q.u.y)
				var w: float = (q.u.r * 3.6 + 0.9) * (0.8 + 0.4 * k) * esc
				draw_set_transform(w2s(o.x, o.y - imp_meio(q.u)))
				draw_texture_rect_region(IMP_TX, Rect2(-w / 2, -w / 2, w, w), IMP.brilho, Color(q.cor, 1.0 - k * k))
			"elo":
				if k < 0.0: continue
				var o0: Vector2 = vis(q.de) if not q.de.is_empty() and q.de.vivo else Vector2(q.x, q.y)
				var o1: Vector2 = vis(q.ate) if q.ate.vivo else Vector2(q.x2, q.y2)
				var a := w2s(o0.x, o0.y - q.h0)
				var b := w2s(o1.x, o1.y - q.h1)
				var al := 1.0 - k * k
				imp_arco(a, a.lerp(b, minf(1.0, k * 6.0 + 0.35)), (0.75 - 0.25 * k) * esc, q.sem, al)      # o arco corre de um corpo ao outro
				draw_set_transform(b)
				var w := (1.5 - 0.6 * k) * esc
				draw_texture_rect_region(IMP_TX, Rect2(-w / 2, -w / 2, w, w), IMP.brilho, Color(1, 0.95, 0.6, al))
				luz_p(b, w * 0.8, Color(1, 0.93, 0.55, al * 0.6))
				luz_p(a.lerp(b, 0.5), a.distance_to(b) * 0.6 + w * 0.3, Color(0.75, 0.8, 1.0, al * 0.22))
			"estalo":      # arcos curtos saindo do corpo para os lados
				var c := w2s(q.x, q.y)
				for i in q.n:
					var g: float = i * TAU / q.n + sin(float(q.sem + i * 13 + int(tv * 16.0) * 5)) * 0.6
					var d: Vector2 = Vector2(cos(g), sin(g) * 0.8) * q.r * esc
					imp_arco(c + d * (0.15 + 0.35 * k), c + d * (0.8 + 0.35 * k), 0.6 * esc, q.sem + i * 3, 1.0 - k * k)
			"invoca":
				var w := (0.8 + k * 2.4) * esc
				draw_set_transform(w2s(q.x, q.y), 0.0, Vector2(1.0, 0.55))
				draw_texture_rect_region(IMP_TX, Rect2(-w / 2, -w / 2, w, w), IMP.aro, Color((q.cor as Color).lightened(0.2), (1 - k) * 0.8))
				draw_set_transform(w2s(q.x, q.y), -PI / 2)
				draw_texture_rect_region(IMP_TX, Rect2(0, -0.45 * esc * (1 - k), 3.0 * esc * (1 - 0.5 * k), 0.9 * esc * (1 - k)), Rect2(IMP.risca.position, Vector2(-IMP.risca.size.x, IMP.risca.size.y)), Color((q.cor as Color).lightened(0.3), (1 - k) * 0.7))
			"clarao":
				# o Coração se partiu: o vale todo pisca de branco
				var tv2 := area_jogo()
				draw_set_transform(Vector2.ZERO)
				draw_rect(Rect2(0, TOPO, tv2.x, tv2.y - TOPO - MAO), Color(1, 1, 1, 0.55 * (1 - k)))
			"feitico":
				draw_set_transform(Vector2.ZERO)
				imp_feitico_fx(q, k)
			"alto":      # quem voa e a fera do chão não alcança: dois aros claros em volta dele, para se ver de quem o aviso fala
				if not q.ate.vivo: continue
				var o1: Vector2 = vis(q.ate)
				var kk := fposmod(k * 2.0, 1.0)
				var w: float = (q.ate.r * 2.0 + 1.0) * (0.75 + 0.5 * kk) * esc
				draw_set_transform(w2s(o1.x, o1.y - imp_meio(q.ate)))
				draw_texture_rect_region(IMP_TX, Rect2(-w / 2, -w / 2, w, w), IMP.aro, Color(1, 1, 1, 0.85 * (1.0 - kk * kk)))
	draw_set_transform(Vector2.ZERO)
	for q in fx:
		if q.tipo == "morte" and q.cima: desenha_morte(q)
	for q in parts: desenha_parte(q, clampf(q.t / q.max * 1.8, 0, 1))
	# números das feras: por baixo das barras de vida, que vêm depois. Um tamanho de letra só, encolhido pela transformação
	for q in textos:
		if not q.has("num"): continue
		var pulo := 1.0 + 0.4 * pow(clampf(1.0 - (tv - q.p) / 0.13, 0, 1), 2)
		draw_set_transform(w2s(q.x, q.y), 0.0, Vector2.ONE * q.e * pulo)
		var al := clampf(q.t / 0.25, 0, 1)
		escreve(q.s, Vector2.ZERO, int(q.tam * esc * 0.9), Color(q.cor, al), true, false, q.has("grosso"))
		if q.has("forte"): escreve("Forte!", Vector2(0, -0.54 * esc), int(q.tam * esc * 0.9), Color(q.cor, al), true, false, q.has("grosso"))
	draw_set_transform(Vector2.ZERO)

## O corpo de cada feitiço (as peças de arte/efeitos); o aro, o clarão e as marcas do chão nascem em imp_magia.
func imp_feitico_fx(q: Dictionary, k: float) -> void:
	var c := w2s(q.x, q.y)
	var r: float = q.raio * esc
	match q.chave:
		"geiser":
			var sobe := sin(minf(k / 0.22, 1.0) * PI / 2) * (1.0 - smoothstep(0.6, 1.0, k))
			for j in [[-0.55, -0.12, 0.62, 0.05], [0.55, -0.05, 0.66, 0.1], [0.0, 0.18, 1.0, 0.0]]:
				efeito("jato", c + Vector2(j[0] * r, j[1] * r + 0.1 * esc), q.raio * 1.5 * j[2], sobe - j[3], 1.0)
		"trovoada":
			if k < 0.12: draw_rect(Rect2(Vector2(0, TOPO), area_jogo()), Color(1, 1, 0.9, 0.25 * (1 - k / 0.12)))
			if k < 0.55:
				var acende := 1.0 if k < 0.16 or (k > 0.24 and k < 0.42) else 0.5                # o raio pisca duas vezes
				efeito("raio", c + Vector2(0, 0.2 * esc), 7.0, 1.0, acende * (1.0 - smoothstep(0.38, 0.55, k)), 0.0, int(q.x * 10) % 2 == 0)
		"enraizar":
			var ang := range(8).map(func(i): return i * TAU / 8 + 0.3)
			ang.sort_custom(func(a1, a2): return sin(a1) < sin(a2))                          # as de trás primeiro
			for i in 8:
				var a: float = ang[i]
				var sobe := clampf(k * 7.0 - i * 0.14, 0, 1) * (1.0 - (1.0 - IMP_RESTO if q.get("resto", false) else 1.0) * smoothstep(0.78, 1.0, k))      # não se recolhem de todo: a ponta fica
				efeito("raiz", c + Vector2(cos(a) * r * 0.8, sin(a) * r * 0.75 + 0.15 * esc), 1.75, sobe, 1.0, 0.0, cos(a) > 0)
		"maremoto":
			var vai_o := lerpf(0.5, -0.45, smoothstep(0.0, 0.8, k)) * (1.0 if q.get("lado", 0) == 0 else -1.0)     # corre na direção em que empurra
			efeito("onda", c + Vector2(0, vai_o * r), q.raio * 1.0, pow(sin(clampf(k / 0.92, 0, 1) * PI), 0.5), 1.0)
		"seiva":
			var al := sin(clampf(k * 1.3, 0, 1) * PI)
			for i in 7:      # cruzes de cura subindo do círculo
				var a: float = i * 2.4 + q.x
				var m := 0.34 * esc * al
				draw_texture_rect_region(IMP_TX, Rect2(c + Vector2(cos(a) * r * 0.75 - m, sin(a) * r * 0.7 - (0.3 + 1.6 * k) * esc - m), Vector2(m, m) * 2.0), IMP.mais, Color(1, 1, 1, minf(1.0, al * 1.5)))

var ponto_ant: Array = [0, 0]      # pontos do quadro anterior e quando cada lado marcou, para o número pular
var ponto_t: Array = [-9.0, -9.0]
var reacao_t := -9.0              # quando a fileira de reações abriu
## O rosto de cada lado no placar: a primeira fera do baralho. Guardado por partida.
var _retratos := {}
func retrato_de(lado: int) -> String:
	var quem: int = p.get_instance_id()
	if _retratos.get("de", 0) != quem:
		_retratos = {"de": quem}
		for l in 2:
			var b: Array = perfil.baralho if l == 0 else (p.rival.baralho if p.rival != null else [])
			var fs := b.filter(func(k): return not D.carta(k).feitico and not D.carta(k).predio)
			_retratos[l] = fs[0] if not fs.is_empty() else "cascudo"
	return _retratos[lado]

func desenha_placar(vs: Vector2) -> void:
	# fundo com degradê e fio de luz embaixo
	draw_rect(Rect2(0, 0, vs.x, TOPO - 6), Color(0.03, 0.05, 0.14))
	draw_rect(Rect2(0, TOPO, vs.x, 6), Color(0, 0, 0, 0.28))
	peca_larga(_t("ui/barra_topo"), Rect2(-18, rec_c - 7, vs.x + 36, 78), 0.13)      # a mesma barra pintada dos menus
	var pt: Array = p.pontos()
	if p.fim != null and p.fim.motivo == "coracao" and p.fim.vencedor >= 0: pt[p.fim.vencedor] = 3      # o Coração caiu: os três acendem
	var nome: String = p.rival.nome if p.rival != null else "Rival"
	# plaquinhas de cada lado: nome em cima, pontos num círculo
	var y0 := rec_c      # o recorte da câmera: o fundo escuro vai até a beirada, o resto desce
	var pw := minf(vs.x * 0.27, 170.0)
	for lado in 2:
		var cor: Color = D.COR.luar if lado == 0 else D.COR.ocaso
		var x0: float = 8.0 if lado == 0 else vs.x - 8 - pw - 50
		if lado == 1: x0 = vs.x - 58 - pw
		var r := Rect2(x0, y0 + 10, pw, 44)
		peca_larga(_t("ui/capsula"), r, 0.1)      # a cápsula pintada, com um fundo na cor do lado
		caixa_lisa(r.grow(-4), Color(cor.darkened(0.55), 0.7), 18)
		if pt[lado] != ponto_ant[lado]:
			if pt[lado] > ponto_ant[lado]: ponto_t[lado] = tv
			ponto_ant[lado] = pt[lado]
		var pp := clampf(1.0 - (tv - ponto_t[lado]) / 0.6, 0.0, 1.0)      # marcou: o número pula com um clarão
		var cx := r.get_center().x + (20.0 if lado == 0 else -20.0)      # o retrato fica na ponta de fora
		var cr := Vector2(r.position.x + 23 if lado == 0 else r.end.x - 23, r.get_center().y)
		draw_texture_rect(_t("ui/medalha"), Rect2(cr - Vector2(30, 30), Vector2(60, 60)), false)      # o retrato num medalhão dourado
		bola(cr, 19, cor.darkened(0.6))
		rosto_fera(retrato_de(lado), cr, 34)
		escreve("Você" if lado == 0 else nome, Vector2(cx, r.position.y + 12), 17, cor.lightened(0.35), false)
		# três cristais: cada totem derrubado acende um, o Coração acende todos
		for i in 3:
			var ordem := i if lado == 0 else 2 - i      # os dois lados enchem de fora para dentro
			var cc := Vector2(cx + (i - 1) * 24.0, r.position.y + 31)
			var tem: bool = ordem < pt[lado]
			var novo: float = pp if tem and ordem == pt[lado] - 1 else 0.0
			if novo > 0.0: bola(cc, 8 + 26 * (1.0 - novo), Color(cor, 0.55 * novo))
			# de relance, o placar é quantos brilham: o aceso é maior e tem um halo da cor do lado; o apagado é só o encaixe escuro
			# (o mesmo cristal acinzentado se confundia com o aceso, ainda mais no roxo do rival)
			if tem:
				if leveza.nivel < 2: brilho_menu(cc, 17.0, Color(cor.lightened(0.35), 0.55))      # o halo é enfeite: aparelho no limite fica só com o cristal aceso
				icone("luar" if lado == 0 else "ocaso", cc, 28.0 * (1.0 + 0.8 * novo * absf(sin(novo * PI * 1.5))))
			else: icone("luar" if lado == 0 else "ocaso", cc, 21.0, Color(0.27, 0.28, 0.37, 0.95))
	# relógio numa cápsula; a borda mostra a fase: azul na maré alta, laranja no último fôlego, vermelha nos 10 s finais
	var s := maxi(0, ceili(p.resta))
	var rel := "%d:%02d" % [s / 60, s % 60]
	var alerta: bool = p.resta <= 10 and p.fase != "partida"
	var cor_t := Color("#ff8a80") if alerta else Color.WHITE
	var borda_t: Color = {"partida": Color(cor_t, 0.35), "alta": Color("#8fdcff", 0.85), "folego": Color("#ffb74d", 0.85)}[p.fase]
	if alerta: borda_t = Color(cor_t, 0.5 + 0.4 * sin(tv * 10))
	var cap := Rect2(vs.x / 2 - 52, y0 + 4, 104, 36)
	if p.fase != "partida" or alerta: caixa_lisa(cap.grow(3), borda_t, 21)      # a fase acende um aro em volta da cápsula
	peca_larga(_t("ui/capsula"), cap, 0.1)
	escreve(rel, cap.get_center() + Vector2(0, -1), 28, cor_t, true, true)
	# selo da maré embaixo do relógio: o elemento da vez, o próximo e uma barrinha com o tempo até a troca
	var ma: String = p.mare.atual
	var mp: String = p.mare.prox
	var cm: Color = D.COR[ma]
	var selo := Rect2(vs.x / 2 - 85, y0 + 41, 170, 22)
	caixa_lisa(selo, cm.darkened(0.4 if p.mare.t >= 3 else 0.35 - 0.35 * sin(tv * 10)), 10)
	caixa_lisa(selo.grow(-1), cm.darkened(0.82), 9)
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
	var bp := Rect2(vs.x - 52, y0 + 10, 44, 44)
	botao(bp, "", alterna_pausa, Color("#203432"))
	for lado: float in [-1.0, 1.0]: caixa_lisa(Rect2(bp.get_center() + Vector2(lado * 6.0 - 3.0, -12), Vector2(6, 18)), Color.WHITE, 2)
	botoes.append({"r": Rect2(vs.x - 96, maxf(0.0, y0 - 10), 96, TOPO + 4 - maxf(0.0, y0 - 10)), "f": alterna_pausa})   # área de toque maior que o desenho
	var abre_reacoes := func():
		if pausa or (p != null and p.fim != null): return      # na pausa e no final da partida a fileira não abre
		menu_reacao = not menu_reacao; reacao_t = tv
		som.toca("clique")
	var br := Rect2(vs.x - 52, TOPO + 8, 44, 44)      # reações: um balãozinho de fala
	botao(br, "", abre_reacoes, Color("#3a3520") if not menu_reacao else Color("#6a5a20"))
	icone("fala", br.get_center() + Vector2(0, -1), 38.0)
	botoes.append({"r": Rect2(vs.x - 76, TOPO + 4, 76, 76), "f": abre_reacoes})

## A mão em movimento, só na imagem: a área de toque de cada carta continua parada no lugar dela. A escolhida sobe e assenta como
## numa molinha, a nova vem da Próxima enquanto as vizinhas se chegam para o vão, e cada gomo de essência pula quando enche.
const MAO_ENTRA := 0.24                          # segundos da carta nova entre a Próxima e o lugar dela
var mao_ch: Array = ["", "", "", ""]             # a carta que cada lugar mostrava no quadro anterior
var mao_t: Array = [-9.0, -9.0, -9.0, -9.0]      # quando a carta de cada lugar começou a entrar
var mao_dada := false                            # começo da partida: as cartas sobem de baixo, uma por uma
var ergue: Array = [0.0, 0.0, 0.0, 0.0]          # quanto cada carta está erguida, em pixels, e com que pressa
var ergue_v: Array = [0.0, 0.0, 0.0, 0.0]
var prox_ch := ""
var prox_t := -9.0
var gomo_t: Array = [-9.0, -9.0, -9.0, -9.0, -9.0, -9.0, -9.0, -9.0, -9.0, -9.0]      # quando cada gomo encheu
var ess_antes := 0.0
var gasto := {}                                  # o trecho de essência que acabou de ser pago: {de, ate, t}
var mao_tv := 0.0
var mao_sob := -1                                # carta sob o mouse no quadro anterior
func desenha_mao(vs: Vector2) -> void:
	anda_mao()
	var y0 := vs.y - MAO
	draw_rect(Rect2(0, y0 + 12, vs.x, MAO - 12), Color(0.03, 0.05, 0.12))
	painel_pintado(Rect2(-16, y0 - 3, vs.x + 32, MAO + 34), Color(0.09, 0.13, 0.27), 34.0)      # a bandeja das cartas: o painel pintado, com a moldura dourada no alto
	var pad := 10.0
	var prox_w := minf(78.0, vs.x * 0.14)
	var larg := (vs.x - pad * 2 - prox_w - pad * 4) / 4
	var alt := minf(larg * 1.32, MAO - rec_b - 74)
	var ess: float = p.ess[0]
	var na_fila := carta_na_fila()
	# próxima carta: a que acabou de virar a próxima cresce no lugar dela
	var pr := Rect2(pad, y0 + 26, prox_w, minf(prox_w * 1.42, MAO - rec_b - 34))
	quadro_pintado(pr.grow(5).grow_individual(0, 18, 0, 0))      # o nicho da próxima carta
	escreve("Próxima", Vector2(pr.get_center().x, y0 + 14), 16, Color(0.89, 0.94, 0.9, 0.8), false)
	var kp := (tv - prox_t) / 0.2
	if kp > 0.0:
		var pv := pr if kp >= 1.0 else Rect2(pr.get_center() - pr.size * passa_e_volta(kp) / 2, pr.size * passa_e_volta(kp))
		carta_pronta("prox", p.maos[0].prox, pv, true, false, false, 0, pr.size)
		caixa_lisa(pv, Color(0.02, 0.03, 0.05, 0.28), 8)
	var sem_tecla := toque or celular()   # no celular os números 1-4 não servem
	# as quatro da mão; a que está entrando e a escolhida passam por cima das vizinhas
	mao_sob = -1
	for vez in 2:
		for i in 4:
			var entra := clampf((tv - mao_t[i]) / MAO_ENTRA, 0.0, 1.0)
			if (1 if entra < 1.0 or sel == i else 0) != vez: continue
			var chave: String = p.maos[0].mao[i]
			var c := D.carta(chave)
			var x := pad * 2 + prox_w + i * (larg + pad * 0.66)
			var r := Rect2(x, y0 + 14 - (18 if sel == i else 0), larg, alt)
			if sel != i and not toque and r.has_point(mouse):   # sobe um pouco sob o mouse
				r.position.y -= 5; mao_sob = i
			var pode: bool = ess >= c.custo
			if pode and not pronta[i] and contagem <= 0: brilho[i] = 0.35
			pronta[i] = pode
			if brilho[i] > 0: r = r.grow(4 * brilho[i] / 0.35)
			mao_r[i] = r
			if tela == "partida" and not pausa:   # no fim e na pausa as cartas não roubam o toque dos botões
				botoes.append({"r": r, "f": pega_carta.bind(i)})
			if tv < mao_t[i]: continue      # ainda não foi dada
			# daqui para baixo é só a imagem
			r = Rect2(x, y0 + 14 - ergue[i], larg, alt)
			for k in 4:      # as vizinhas se chegam para o vão da que saiu e voltam quando a nova encosta
				var ek: float = (tv - mao_t[k]) / MAO_ENTRA
				if k != i and ek < 1.0 and not mao_dada: r.position.x += signf(k - i) * (9.0 if absi(k - i) == 1 else 4.0) * sin(ek * PI)
			if entra < 1.0:
				var k := 1.0 - pow(1.0 - entra, 3)
				var de := Rect2(x, vs.y + 12, larg, alt) if mao_dada else pr
				r = Rect2(de.position.lerp(r.position, k) - Vector2(0, sin(entra * PI) * (5.0 if mao_dada else 18.0)), de.size.lerp(r.size, k))
			if brilho[i] > 0:
				var q: float = brilho[i] / 0.35
				r = r.grow(4 * q)
				caixa(r.grow(4), Color(D.COR[c.el], 0.0), Color(D.COR[c.el], 0.8 * q), 4, 14, false)
			carta_pronta("mao%d" % i, chave, r, pode, sel == i, true, 0, Vector2(larg, alt))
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
			var da_mare: bool = c.el == p.mare.atual and c.curaArea <= 0      # a Seiva só cura: a maré não muda nada nela
			if da_mare: selo_mare(Vector2(r.end.x - 15, r.position.y + 16), D.COR[c.el])
			elif not sem_tecla:
				escreve(str(i + 1), Vector2(r.end.x - 12, r.position.y + 14), 15, Color(1, 1, 1, 0.65), false)
			if sel >= 0 and sel != i:   # com uma carta escolhida, as outras escurecem
				draw_colored_polygon(oct(r, r.size.x * 0.07), Color(0, 0, 0, 0.3))
			elif sel == i:   # e a escolhida ganha um brilho dourado em volta
				for g in 3:
					var o := oct(r.grow(2 + g * 2.5), r.size.x * 0.07 + g)
					o.append(o[0])
					draw_polyline(o, Color("#ffe9a8", (0.75 - g * 0.22) * (0.8 + 0.2 * sin(tv * 6))), 2.5, true)
			elif na_fila == i:   # e a que espera na fila, um contorno que pulsa e a etiqueta
				var o := oct(r.grow(3), r.size.x * 0.07 + 1)
				o.append(o[0])
				draw_polyline(o, Color(COR_FILA, 0.55 + 0.35 * sin(tv * 6)), 2.5, true)
				etiqueta_fila(r.get_center() + Vector2(0, r.size.y * 0.09))      # entre o selo do nível e o nome
	# essência
	var by := vs.y - rec_b - 40
	var bx := pad * 2 + prox_w
	var bw := vs.x - bx - pad - 44
	var cheia := ess >= D.ESS_MAX
	var dobro: bool = p.fase != "partida"     # maré alta e último fôlego: a essência enche em dobro
	# dez gomos arredondados num trilho: cada ponto de essência é uma peça que se conta de relance
	peca_larga(_t("ui/capsula"), Rect2(bx - 9, by - 10, bw + 18, 42), 0.1)      # o trilho pintado
	var gw := bw / 10.0
	for i in 10:
		var gomo := Rect2(bx + i * gw + 2, by - 2, gw - 4, 26)
		caixa_lisa(gomo, Color("#2a2416"), 7)
		var q := clampf(ess - i, 0.0, 1.0)
		if q > 0.06:
			var cg := Color("#ffd873") if q >= 1.0 else Color("#9a7a35")
			var pula: float = clampf(1.0 - (tv - gomo_t[i]) / 0.24, 0.0, 1.0) if q >= 1.0 else 0.0      # acabou de encher: dá um pulinho claro
			if pula > 0.0: gomo = gomo.grow(4.0 * sin(pula * PI))
			caixa_lisa(Rect2(gomo.position, Vector2(gomo.size.x * q, gomo.size.y)), cg.darkened(0.25), 7)
			caixa_lisa(Rect2(gomo.position, Vector2(gomo.size.x * q, gomo.size.y * 0.62)), cg, 7)
			if q >= 1.0: caixa_lisa(Rect2(gomo.position + Vector2(5, 3), Vector2(gomo.size.x - 10, 5)), Color(1, 1, 1, 0.45), 2)
			if pula > 0.0: caixa_lisa(gomo, Color(1, 1, 1, 0.75 * pula), 7)
	if not gasto.is_empty():      # a essência paga some num sopro de luz, para se ver de onde saiu
		var eg: float = (tv - gasto.t) / 0.28
		if eg >= 1.0: gasto = {}
		else:
			for i in 10:
				var i0 := clampf(gasto.de - i, 0.0, 1.0)
				var i1 := clampf(gasto.ate - i, 0.0, 1.0)
				if i1 - i0 > 0.08: caixa_lisa(Rect2(bx + i * gw + 2 + (gw - 4) * i0, by - 2 - 8.0 * eg, (gw - 4) * (i1 - i0), 26), Color(1.0, 0.93, 0.7, 0.8 * (1.0 - eg)), 7)
	if dobro:   # um brilho corre pelos gomos cheios
		var cheios := floori(ess)
		if cheios > 0:
			var gi := int(tv * 9) % cheios
			caixa_lisa(Rect2(bx + gi * gw + 2, by - 2, gw - 4, 26), Color(1, 1, 1, 0.3), 7)
	# quanto a carta escolhida (ou a que espera na fila, ou, no PC, a que está sob o mouse) vai gastar, ou quanto ainda falta
	var ver := sel if sel >= 0 else na_fila
	if ver < 0 and not toque:
		for i in 4:
			if mao_r[i].has_point(mouse): ver = i
	if ver >= 0:
		var cst: float = D.carta(p.maos[0].mao[ver]).custo
		var de := ess - cst if ess >= cst else ess      # o trecho que a carta gasta, ou o que ainda falta para ela
		var ate := ess if ess >= cst else cst
		var perto: bool = cst - ess <= D.FILA_FALTA      # falta pouco: a carta pode esperar na fila
		for i in 10:      # gomo a gomo, para a luz acompanhar as peças arredondadas em vez de riscar os vãos
			var i0 := clampf(de - i, 0.0, 1.0)
			var i1 := clampf(ate - i, 0.0, 1.0)
			if i1 - i0 < 0.08: continue
			var peda := Rect2(bx + i * gw + 2 + (gw - 4) * i0, by - 2, (gw - 4) * (i1 - i0), 26)
			if ess >= cst: caixa_lisa(peda, Color(1, 1, 1, 0.34 + 0.14 * sin(tv * 8)), 7)
			else: contorno(peda, Color(COR_FILA, 0.75 + 0.25 * sin(tv * 6)) if perto else Color("#ff8a80", 0.95), 2, 7)
	if cheia:   # cheia, a essência para de encher: a barra pulsa para lembrar de gastar
		var qc := 0.5 + 0.5 * sin(tv * 6)
		contorno(Rect2(bx - 5, by - 7, bw + 10, 36).grow(1 + 2 * qc), Color("#fff1c4", 0.35 + 0.5 * qc), 3, 14)
	# gema com o número colada na ponta da barra (o rótulo "Essência" sai: a gema já diz o que é)
	var gc := Vector2(vs.x - pad - 21, by + 11)
	var gp: float = clampf(1.0 - (tv - gomo_t[clampi(floori(ess) - 1, 0, 9)]) / 0.24, 0.0, 1.0)      # pula junto com o gomo
	if gp > 0.0: draw_set_transform(gc * -0.12 * sin(gp * PI), 0.0, Vector2.ONE * (1.0 + 0.12 * sin(gp * PI)))
	icone("essencia", gc, 70.0)
	escreve(str(floori(ess)), gc + Vector2(0, 1), 26, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	if dobro:   # selo "×2" na ponta da barra, embaixo da Próxima: nas cores da gema, para ser lido como essência em dobro (era um fio azul apagado)
		var xr := Rect2(pad + (prox_w - 52) / 2, by - 4, 52, 30)
		caixa_lisa(xr, Color("#08090c"), 15)
		caixa_lisa(xr.grow(-2), Color("#e6861a"), 13)
		caixa_lisa(Rect2(xr.position + Vector2(5, 4), Vector2(xr.size.x - 10, 10)), Color(1, 0.84, 0.45, 0.75 + 0.25 * sin(tv * 6.0)), 5)
		escreve("×2", xr.get_center() + Vector2(0, -1), 20, Color.WHITE)
	# carta levada pelo ponteiro enquanto ainda está fora do vale
	if arrasta and sel >= 0 and tela == "partida" and not dentro_do_vale(mira()):
		var lw := minf(larg, 120.0) * 0.8
		var lh := lw * 1.42
		draw_set_transform(mouse, -0.08 + sin(tv * 4.0) * 0.025, Vector2.ONE)
		elipse(Vector2(6, lh * 0.5 + 8), lw * 0.5, 8, Color(0, 0, 0, 0.3))
		carta_pronta("levada", p.maos[0].mao[sel], Rect2(-lw / 2, -lh / 2, lw, lh), true, true, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if toque and arrasta and sel >= 0 and dentro_do_vale(mira()):
		draw_dashed_line(mouse, mira(), Color(1, 1, 1, 0.5), 2.0, 6.0)
	if not feed.is_empty() and not menu_reacao:      # a última carta do rival em miniatura, embaixo da placa dele (a fileira de reações aberta fica no lugar dela)
		var ent := 1.0 - pow(1.0 - clampf((4.0 - feed.t) / 0.2, 0.0, 1.0), 3)
		var rf := Rect2(vs.x - 122, TOPO + 8 - 90.0 * (1.0 - ent) * 0.4 - 20.0 * (1.0 - clampf(feed.t / 0.3, 0.0, 1.0)), 60, 82)
		caixa_lisa(rf.grow(3), Color(D.COR.ocaso, 0.9 * minf(ent, clampf(feed.t / 0.3, 0.0, 1.0))), 8)
		carta_pronta("feed", feed.chave, rf, true, false, false)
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

## Selo da maré: as cartas do elemento da vez ganham uma seta para cima (batem mais forte, e as feras correm mais).
func selo_mare(c: Vector2, cor: Color) -> void:
	var pisca := 0.5 + 0.5 * sin(tv * 4)
	bola(c, 14, Color(0.02, 0.03, 0.05, 0.9))
	bola(c, 12.5, cor.darkened(0.15 - 0.15 * pisca))
	bola(c, 10.5, cor.darkened(0.68))
	var sobe := 1.5 * pisca
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7 - sobe), c + Vector2(6.5, 0.5 - sobe), c + Vector2(2.6, 0.5 - sobe), c + Vector2(2.6, 6.5 - sobe), c + Vector2(-2.6, 6.5 - sobe), c + Vector2(-2.6, 0.5 - sobe), c + Vector2(-6.5, 0.5 - sobe)]), cor.lightened(0.45))

## Um quadro da mão: vê o que mudou (carta que saiu ou entrou, essência que encheu ou foi paga, carta da fila que entrou no vale) e
## move as molinhas.
func anda_mao() -> void:
	var dt := clampf(tv - mao_tv, 0.0, 0.05)
	mao_tv = tv
	if pausa or p.fim != null: p.na_fila[0] = null      # pausar ou acabar a partida desfaz a fila
	elif alarme_t > 0.6: vibra("coracao")      # o seu Coração acabou de apanhar
	var s = p.saiu_da_fila[0]
	if s != null:
		p.saiu_da_fila[0] = null
		if s.jogou:
			voos.append({"chave": s.chave, "de": mao_r[s.i].get_center(), "tam": mao_r[s.i].size, "ate": w2s(s.x, s.y), "t": 0.0, "max": 0.26})
			vibra("carta")
		else:
			texto(s.x, acima(s.chave, s.y), motivo_recusa(s.chave, s.x, s.y), Color("#ff8a80"), 0.75); som.toca("nega")
	for i in 4:
		if p.maos[0].mao[i] != mao_ch[i]:
			mao_ch[i] = p.maos[0].mao[i]; mao_t[i] = tv; mao_dada = false
			ergue[i] = 0.0; ergue_v[i] = 0.0; brilho[i] = 0.0
			pronta[i] = p.ess[0] >= D.carta(mao_ch[i]).custo      # se já chega paga, não pisca de novo
		var alvo := 18.0 if sel == i else (5.0 if mao_sob == i else 0.0)
		for q in 2:
			ergue_v[i] += ((alvo - ergue[i]) * 900.0 - ergue_v[i] * 40.0) * dt * 0.5
			ergue[i] += ergue_v[i] * dt * 0.5
	if p.maos[0].prox != prox_ch:
		prox_ch = p.maos[0].prox; prox_t = tv + 0.06
	for i in range(maxi(0, floori(ess_antes)), mini(10, floori(p.ess[0]))): gomo_t[i] = tv
	if p.ess[0] < ess_antes - 0.5: gasto = {"de": p.ess[0], "ate": ess_antes, "t": tv}
	ess_antes = p.ess[0]

## Começo da partida: as cartas da mão são dadas uma por uma, de baixo para cima.
func zera_mao() -> void:
	for i in 4:
		mao_ch[i] = p.maos[0].mao[i]; mao_t[i] = tv + 0.1 + i * 0.07
		ergue[i] = 0.0; ergue_v[i] = 0.0; pronta[i] = false; brilho[i] = 0.0
	mao_dada = true
	prox_ch = p.maos[0].prox; prox_t = tv + 0.4
	gomo_t.fill(-9.0)
	ess_antes = p.ess[0]; gasto = {}; mao_tv = tv

var palco_r := Rect2()           # onde o palco do lobby foi desenhado (arrastar nele troca de rival)
var nega_t := -9.0               # quando tentou jogar contra um rival trancado (o botão treme)
var troca_dir := 0               # de que lado o rival novo entra no palco (-1 esquerda, 1 direita)
var troca_rival_t := -9.0        # quando o rival do palco trocou
var rival_antes := 0             # o rival que estava no palco antes da troca (o fundo dele some aos poucos)
## Fundo do lobby cobrindo a tela sem esticar: corta os lados (tela alta) ou em cima e embaixo (tela larga).
## O palco pintado de cada arena. Em PEDESTAL, onde fica o disco de pedra na pintura (fração da imagem): ele vai parar embaixo dos
## pés do rival, e a pintura respira (aproxima e afasta bem devagar) em volta desse ponto.
const PEDESTAL := {"vale": Vector2(0.51, 0.62), "pantano": Vector2(0.52, 0.617), "vulcao": Vector2(0.51, 0.59), "neve": Vector2(0.52, 0.545)}
func palco_fundo(tema: String, vs: Vector2, a: float) -> void:
	var tx := _t("palcos/" + tema)
	var tz := tx.get_size()
	var ped: Vector2 = PEDESTAL.get(tema, Vector2(0.5, 0.6))
	var k := maxf(vs.x / tz.x, vs.y / tz.y) * (1.24 + 0.02 * sin(tv * 0.35))
	var alvo := Vector2(vs.x / 2, vs.y * 0.45 + 6)
	var canto := alvo - ped * tz * k
	canto.x = clampf(canto.x, vs.x - tz.x * k, 0.0)
	canto.y = minf(canto.y, 0.0)
	draw_texture_rect(tx, Rect2(canto, tz * k), false, Color(1, 1, 1, a))

## Sinal de "feito", desenhado: no navegador do celular a letra ✓ não existe na fonte e saía um quadradinho.
func visto(c: Vector2, s := 1.0, cor := Color.WHITE, larg := 3.0) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(-5.5, 0.5) * s, c + Vector2(-1.5, 4.5) * s, c + Vector2(6, -4.5) * s]), cor, larg * s, true)

const COR_TEMA := {"vale": Color("#8be07a"), "vulcao": Color("#ff8a4a"), "pantano": Color("#5fe0d0"), "neve": Color("#9fd0ff")}
func degrade(r: Rect2, de: Color, ate: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([de, de, ate, ate]))

# ---------- peças vivas dos menus ----------
## Fundo das telas de menu: degradê, raios de luz que giram devagar no alto, manchas de cor passeando, os cinco elementos subindo
## bem apagados e vaga-lumes. Nada guardado: tudo sai da hora (tv), como os estouros.
const ELS_FUNDO := ["fogo", "agua", "planta", "eletrico", "pedra"]
func fundo_vivo(vs: Vector2, tom: Color, cena := "") -> void:
	if cena != "":      # cenário pintado, enchendo a tela, com a câmera passeando devagar (aproxima, afasta e desliza)
		var img := _t("menus/" + cena)
		var ts := img.get_size()
		var cabe := maxf(vs.x / ts.x, vs.y / ts.y) * (1.07 + 0.05 * sin(tv * 0.11))
		var sobra := ts * cabe - vs
		var canto := -sobra * Vector2(0.5 + 0.45 * sin(tv * 0.07), 0.5 + 0.45 * cos(tv * 0.05))
		draw_texture_rect(img, Rect2(canto, ts * cabe), false)
		degrade(Rect2(Vector2.ZERO, vs), Color(0.03, 0.02, 0.08, 0.38), Color(0.03, 0.02, 0.08, 0.12))
	else:
		degrade(Rect2(Vector2.ZERO, vs), tom.darkened(0.6), Color("#2a1458"))
	for i in 10:      # bolhas de luz grandes subindo devagar
		var pb := fmod(tv * (0.012 + (i % 4) * 0.004) + i * 0.213, 1.0)
		var rb := 26.0 + (i % 4) * 16.0
		disco(Vector2(vs.x * fmod(0.07 + i * 0.277, 1.0) + sin(tv * 0.4 + i * 2.3) * 30.0, vs.y * (1.1 - 1.2 * pb)), rb, rb, Color(tom.lightened(0.4), 0.07 * sin(pb * PI)))
	var alto := Vector2(vs.x * 0.5, -vs.y * 0.05)
	raios_menu(alto, vs.y * 1.3, Color(tom.lightened(0.2), 0.12 if cena != "" else 0.2), tv * 0.03)
	raios_menu(alto, vs.y * 1.05, Color(Color("#ffd98a"), 0.11), -tv * 0.021 + 0.4)
	var manchas := [tom, Color("#8a55e6"), Color("#e0a63c")]
	for i in (0 if cena != "" else 3):
		brilho_menu(Vector2(vs.x * (0.5 + 0.44 * sin(tv * 0.07 * (i + 1) + i * 2.1)), vs.y * (0.2 + 0.3 * i + 0.06 * cos(tv * 0.09 + i))), vs.x * 0.62, Color(manchas[i], 0.2 if i == 0 else 0.14))
	for i in 9:
		var vel := 9.0 + (i * 7 % 5) * 3.0
		var y := vs.y + 120.0 - fmod(tv * vel + i * 173.0, vs.y + 240.0)
		var x := vs.x * fmod(0.13 + i * 0.381, 1.0) + sin(tv * 0.3 + i) * 14.0
		glifo(ELS_FUNDO[i % 5], Vector2(x, y), 46.0 + (i * 5 % 4) * 18.0, Color(D.COR[ELS_FUNDO[i % 5]], 0.11))
	for i in 24:
		var p := fmod(tv * (0.018 + (i % 5) * 0.006) + i * 0.137, 1.0)
		var pisca := 0.5 + 0.5 * sin(tv * (1.5 + i % 3) + i)
		brilho_menu(Vector2(vs.x * fmod(i * 0.618, 1.0) + sin(tv * 0.6 + i * 1.7) * 22.0, vs.y * (1.05 - 1.1 * p)), 5.0 + (i % 3) * 2.5, Color(tom.lightened(0.55), 0.6 * pisca * sin(p * PI)))
	degrade(Rect2(0, vs.y - 260, vs.x, 260), Color(0.02, 0.01, 0.05, 0.0), Color(0.02, 0.01, 0.05, 0.55))

## Acabamento de painel de menu, por cima de uma caixa já pintada: luz no alto, sombra embaixo, um fio claro por dentro da borda e um
## losango dourado em cada canto.
func verniz(r: Rect2, raio := 16.0, cor := Color("#ffd98a"), cantos := true) -> void:
	var d := r.grow_individual(-raio * 0.45, -3, -raio * 0.45, -3)
	degrade(Rect2(d.position, Vector2(d.size.x, d.size.y * 0.42)), Color(1, 1, 1, 0.085), Color(1, 1, 1, 0.0))
	degrade(Rect2(d.position.x, d.end.y - d.size.y * 0.38, d.size.x, d.size.y * 0.38), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.22))
	contorno(r.grow(-5), Color(1, 1, 1, 0.07), 1, int(maxf(2.0, raio - 4)))
	if not cantos: return
	for q in 4:
		var c := Vector2(r.position.x + 11 if q % 2 == 0 else r.end.x - 11, r.position.y + 11 if q < 2 else r.end.y - 11)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4.5), c + Vector2(4.5, 0), c + Vector2(0, 4.5), c + Vector2(-4.5, 0)]), Color(cor, 0.8))

## Título numa faixa de pano, com as pontas dobradas para trás, debrum dourado e estrelinhas que piscam; chega esticando quando a tela abre.
func faixa_titulo(txt: String, c: Vector2, tam: int, cor := Color("#7a3fd0")) -> void:
	var abriu := tv - troca_t
	var e := 1.0 + 0.35 * exp(-7.0 * abriu) * cos(13.0 * abriu) if abriu < 0.9 else 1.0
	var w := (fonte_titulo.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x / 2 + 34) * e
	var h := tam * 0.72
	var esc0 := Color(0.04, 0.02, 0.09)
	for s: float in [-1.0, 1.0]:      # as pontas, mais escuras e um pouco abaixo, com o corte em V
		var x0 := c.x + s * (w - 14)
		var x1 := c.x + s * (w + 30)
		var pts := PackedVector2Array([Vector2(x0, c.y - h + 9), Vector2(x1, c.y - h + 9), Vector2(x1 - s * 13, c.y + 9), Vector2(x1, c.y + h + 9), Vector2(x0, c.y + h + 9)])
		draw_colored_polygon(pts, cor.darkened(0.45))
		pts.append(pts[0]); draw_polyline(pts, esc0, 3.0, true)
	var corpo := Rect2(c.x - w, c.y - h, w * 2, h * 2)
	draw_rect(corpo.grow(3), esc0)
	degrade(corpo, cor.lightened(0.18), cor.darkened(0.22))
	degrade(Rect2(corpo.position, Vector2(corpo.size.x, h * 0.7)), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0.0))
	var ouro := Color("#ffd98a")
	draw_rect(Rect2(corpo.position.x, corpo.position.y + 4, corpo.size.x, 2), Color(ouro, 0.9))
	draw_rect(Rect2(corpo.position.x, corpo.end.y - 6, corpo.size.x, 2), Color(ouro, 0.9))
	lustro(corpo, fmod(tv, 5.0) / 0.9, 0.22, 60.0)
	escreve(txt, c + Vector2(0, -1), tam, Color("#fff6d8"), true, true)
	for q in 3:      # estrelinhas
		var ph := fmod(tv * 0.9 + q * 0.37, 1.0)
		var pe := Vector2(c.x + (q - 1) * w * 0.86, c.y + (-h if q != 1 else h) * 0.95)
		var k := sin(ph * PI)
		brilho_menu(pe, 16.0 * k, Color(1, 0.97, 0.8, 0.9 * k))
		draw_line(pe - Vector2(9 * k, 0), pe + Vector2(9 * k, 0), Color(1, 1, 1, k), 1.5)
		draw_line(pe - Vector2(0, 9 * k), pe + Vector2(0, 9 * k), Color(1, 1, 1, k), 1.5)

## Título de tela com enfeite: um traço que some para fora de cada lado e um losango que pulsa na ponta de dentro.
func titulo_menu(txt: String, c: Vector2, tam: int) -> void:
	escreve(txt, c, tam, Color("#f6e9bd"), true, true)
	var w := fonte_titulo.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x / 2 + 18
	var ouro := Color("#ffd98a")
	var p := 0.75 + 0.25 * sin(tv * 2.4)
	for s: float in [-1.0, 1.0]:
		var a := c + Vector2(s * w, 1)
		var b := a + Vector2(s * minf(92.0, c.x - w - 14), 0)
		draw_polygon(PackedVector2Array([a + Vector2(0, -1.5), b + Vector2(0, -0.5), b + Vector2(0, 0.5), a + Vector2(0, 1.5)]), PackedColorArray([Color(ouro, 0.85), Color(ouro, 0.0), Color(ouro, 0.0), Color(ouro, 0.85)]))
		brilho_menu(a, 13.0 * p, Color(ouro, 0.5))
		draw_colored_polygon(PackedVector2Array([a + Vector2(0, -6), a + Vector2(5, 0), a + Vector2(0, 6), a + Vector2(-5, 0)]), ouro)

## Uma luz que atravessa o retângulo da esquerda para a direita (lz de 0 a 1), sem sair dele.
func lustro(dentro: Rect2, lz: float, a := 0.26, larg := 44.0) -> void:
	if lz < 0.0 or lz >= 1.0: return
	var xl := lerpf(dentro.position.x - larg, dentro.end.x + larg, lz)
	for q in 2:
		var x0 := clampf(xl - larg + q * larg, dentro.position.x, dentro.end.x)
		var x1 := clampf(xl + q * larg, dentro.position.x, dentro.end.x)
		if x1 - x0 < 1.0: continue
		var c0 := Color(1, 1, 1, 0.0 if q == 0 else a); var c1 := Color(1, 1, 1, a if q == 0 else 0.0)
		# a faixa cortada na beirada nasce já no meio do brilho: a cor da ponta acompanha o corte
		var f0 := (x0 - (xl - larg + q * larg)) / larg
		var f1 := (x1 - (xl - larg + q * larg)) / larg
		draw_polygon(PackedVector2Array([Vector2(x0, dentro.position.y), Vector2(x1, dentro.position.y), Vector2(x1, dentro.end.y), Vector2(x0, dentro.end.y)]), PackedColorArray([c0.lerp(c1, f0), c0.lerp(c1, f1), c0.lerp(c1, f1), c0.lerp(c1, f0)]))

## Brilho redondo que some na beirada: uma textura só, pintada na hora (halos, clarões, vaga-lumes e a bruma do pântano).
var _brilho_menu: GradientTexture2D
## ---- Camada de luz: um nó por cima de tudo que SOMA a cor ao que está embaixo (como o brilho que estoura numa foto). Clarões,
## raios e faíscas das festas vão nela: ficam luminosos em vez de parecerem tinta amarela por cima da cena. Quem desenha pede com
## luz(), luz_raios(), luz_forma(); o pedido de um quadro aparece no seguinte.
var luzes: Node2D
var fila_luz: Array = []
var luz_pronta: Array = []
func luz(c: Vector2, r: float, cor: Color, achata := 1.0) -> void:
	if r < 0.5 or cor.a <= 0.004: return
	fila_luz.append([0, base_menu * c, r * base_menu.get_scale().x, cor, achata])

## Raios finos saindo de um ponto, cada um de um comprimento, tremulando; somem na ponta.
## Com furo > 0 os raios nascem a essa fração do raio, não no centro: a luz fica em volta da carta ou do escudo, sem riscar a arte.
func luz_raios(c: Vector2, r: float, cor: Color, giro: float, n := 14, larg := 0.05, furo := 0.0) -> void:
	if r < 4.0 or cor.a <= 0.004: return      # sem tamanho não há triângulo para desenhar
	fila_luz.append([1, base_menu * c, r * base_menu.get_scale().x, cor, giro, n, larg, furo])

func luz_forma(pontos: PackedVector2Array, cores: PackedColorArray) -> void:
	var cx := Rect2(pontos[0], Vector2.ZERO)
	for pt in pontos: cx = cx.expand(pt)
	if cx.size.x < 2.0 or cx.size.y < 2.0: return
	fila_luz.append([2, base_menu * pontos, cores])

func entrega_luz() -> void:
	entrega_luz_p()
	if fila_luz.is_empty() and luz_pronta.is_empty(): return
	if luzes == null:
		luzes = Node2D.new()
		var soma := CanvasItemMaterial.new()
		soma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		luzes.material = soma
		luzes.z_index = 40
		luzes.draw.connect(desenha_luzes.bind(false))
		add_child(luzes)
	luz_pronta = fila_luz
	fila_luz = []
	luzes.queue_redraw()

## ---- A mesma luz dentro da partida: outra camada que soma, presa numa janela do tamanho do vale para o clarão de um golpe perto da
## beirada não vazar por cima do placar nem da mão. Os golpes pedem com acende_luz() (em casas do vale, com tempo para apagar) e quem
## desenha a cada quadro (tiros, choque em cadeia) pede com luz_p() (em pixels). No aparelho no limite (leveza 2) não há nada disto.
var luzes_p: Node2D
var janela_p: Control
var fila_luz_p: Array = []
var luz_pronta_p: Array = []
var clar: Array = []
func acende_luz(x: float, y: float, r0: float, r1: float, cor: Color, dur: float, achata := 1.0, espera := 0.0, raios := 0) -> void:
	if leveza.nivel >= 2 or clar.size() >= 48: return
	r1 *= 1.25; dur *= 1.3; cor.a = minf(cor.a * 1.25, 0.9)
	clar.append({"x": x, "y": y, "r0": r0, "r1": r1, "cor": cor, "t0": tv + espera, "dur": dur, "ach": achata, "raios": raios})

func luz_p(c: Vector2, r: float, cor: Color, achata := 1.0) -> void:
	if leveza.nivel >= 2 or r < 0.5 or cor.a <= 0.004: return
	fila_luz_p.append([0, c, r, cor, achata])

func desenha_clar() -> void:
	var n := 0
	for q: Dictionary in clar:
		var k: float = (tv - q.t0) / q.dur
		if k >= 1.0 or k < -20.0: continue
		clar[n] = q
		n += 1
		if k < 0.0: continue
		var some := (1.0 - k) * (1.0 - k)
		var r: float = lerpf(q.r0, q.r1, 1.0 - some) * esc
		var c := w2s(q.x, q.y)
		var cor: Color = q.cor
		luz_p(c, r, Color(cor, cor.a * some), q.ach)
		if q.raios > 0 and r * 1.6 >= 8.0:
			fila_luz_p.append([1, c, r * 1.6, Color(cor.lightened(0.3), cor.a * some * 0.55), q.t0 * 3.0, q.raios, 0.07, 0.12])
	clar.resize(n)

func entrega_luz_p() -> void:
	if fila_luz_p.is_empty() and luz_pronta_p.is_empty(): return
	if luzes_p == null:
		janela_p = Control.new()
		janela_p.clip_contents = true
		janela_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		janela_p.z_index = 39
		add_child(janela_p)
		luzes_p = Node2D.new()
		var soma := CanvasItemMaterial.new()
		soma.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		luzes_p.material = soma
		luzes_p.draw.connect(desenha_luzes.bind(true))
		janela_p.add_child(luzes_p)
	var vj := area_jogo()
	janela_p.position = Vector2(0, TOPO)
	janela_p.size = Vector2(vj.x, vj.y - TOPO - MAO)
	luzes_p.position = -janela_p.position
	luz_pronta_p = fila_luz_p
	fila_luz_p = []
	luzes_p.queue_redraw()

func desenha_luzes(da_partida: bool) -> void:
	faz_brilho()
	var luzes := luzes_p if da_partida else self.luzes
	for l: Array in (luz_pronta_p if da_partida else luz_pronta):
		match l[0]:
			0:
				var rr: float = l[2]
				var ach: float = l[4]
				var pc: Vector2 = l[1]
				luzes.draw_texture_rect(_brilho_menu, Rect2(pc - Vector2(rr, rr * ach), Vector2(rr, rr * ach) * 2.0), false, l[3])
			1:
				var cr: Color = l[3]
				var po: Vector2 = l[1]
				var nr: int = l[5]
				for i in nr:
					var ang: float = l[4] + i * TAU / nr + sin(i * 12.9898) * 0.25
					var comp: float = l[2] * (0.55 + 0.45 * absf(sin(i * 78.233 + tv * 0.9)))
					var meia: float = l[6] * (0.6 + 0.8 * absf(sin(i * 3.7)))
					var cc := Color(cr, cr.a * (0.55 + 0.45 * sin(tv * 2.3 + i * 1.7)))
					var fu: float = l[7]
					if fu <= 0.0:
						luzes.draw_polygon(PackedVector2Array([po, po + Vector2.from_angle(ang - meia) * comp, po + Vector2.from_angle(ang + meia) * comp]), PackedColorArray([cc, Color(cr, 0.0), Color(cr, 0.0)]))
					else:      # um losango comprido: nasce apagado na beira do furo, acende no meio e some na ponta
						var ini: float = l[2] * fu
						if comp < ini + 8.0: continue
						var md := lerpf(ini, comp, 0.3)
						luzes.draw_polygon(PackedVector2Array([po + Vector2.from_angle(ang) * ini, po + Vector2.from_angle(ang - meia * 0.6) * md, po + Vector2.from_angle(ang) * comp, po + Vector2.from_angle(ang + meia * 0.6) * md]), PackedColorArray([Color(cr, 0.0), cc, Color(cr, 0.0), cc]))
			2:
				luzes.draw_polygon(l[1], l[2])

## A luz de uma revelação (carta nova, subida de nível, subida de liga), na camada que soma: halo na cor da coisa, raios finos nos
## dois sentidos, um risco de lente que estoura no começo (t = segundos desde a revelação) e faíscas subindo em volta.
func luz_festa(c: Vector2, r: float, cor: Color, a: float, t: float, faiscas := 22) -> void:
	if a <= 0.01 or r < 4.0: return
	var quente := exp(-2.4 * maxf(t, 0.0))
	var clara := cor.lightened(0.45)
	luz(c, r * (1.15 + 0.5 * quente), Color(cor, (0.13 + 0.55 * quente) * a))
	luz(c, r * 0.5, Color(1, 0.97, 0.85, 0.7 * quente * a))
	luz(c, r * (1.7 + 1.3 * quente), Color(clara, 0.85 * quente * a), 0.045)
	var cresce := minf(1.0, 0.3 + t * 4.0)
	luz_raios(c, r * 2.0 * cresce, Color(clara, (0.3 + 0.3 * quente) * a), tv * 0.3, 16, 0.07, 0.33)
	luz_raios(c, r * 1.5 * cresce, Color(1, 0.96, 0.8, (0.2 + 0.25 * quente) * a), -tv * 0.5, 11, 0.05, 0.4)
	for q in faiscas:
		var dura := 1.2 + 0.9 * fposmod(q * 0.377, 1.0)
		var u := fposmod((t + q * 0.17) / dura, 1.0)
		if t < q * 0.025: continue
		var sem := fposmod(q * 0.618034, 1.0)
		var ang := sem * TAU + tv * 0.25
		var p := c + Vector2(cos(ang) * r * (0.55 + 0.5 * u), sin(ang) * r * 0.45 - u * r * 0.9)
		var af := sin(u * PI) * a * (0.6 + 0.4 * sin(tv * 11.0 + q * 2.3))
		luz(p, 5.0 + 5.0 * sem, Color(clara, af))
		luz(p + Vector2(0, 9), 3.0, Color(cor, af * 0.5), 2.2)

func faz_brilho() -> void:
	if _brilho_menu == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.3, 0.65, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.0)])
		_brilho_menu = GradientTexture2D.new()
		_brilho_menu.width = 128; _brilho_menu.height = 128
		_brilho_menu.fill = GradientTexture2D.FILL_RADIAL; _brilho_menu.fill_from = Vector2(0.5, 0.5); _brilho_menu.fill_to = Vector2(1.0, 0.5)
		_brilho_menu.gradient = g

func brilho_menu(c: Vector2, r: float, cor: Color, achata := 1.0) -> void:
	faz_brilho()
	draw_texture_rect(_brilho_menu, Rect2(c - Vector2(r, r * achata), Vector2(r, r * achata) * 2.0), false, cor)

## Leque de raios de luz atrás de um prêmio: malha feita uma vez (cheia no meio, some na ponta), girada e pintada na hora.
func raios_menu(c: Vector2, r: float, cor: Color, giro: float) -> void:
	if not _formas.has("raios_menu"):
		var v := PackedVector2Array()
		var cs := PackedColorArray()
		for i in 14:
			var a := i * TAU / 14
			var l := 1.0 if i % 2 == 0 else 0.74
			v.append_array([Vector2.ZERO, Vector2.from_angle(a - 0.13) * l, Vector2.from_angle(a + 0.13) * l])
			cs.append_array([Color.WHITE, Color(1, 1, 1, 0), Color(1, 1, 1, 0)])
		_formas["raios_menu"] = malha(v, PackedInt32Array(range(v.size())), cs)
	draw_mesh(_formas["raios_menu"], null, Transform2D(giro, Vector2(r, r), 0.0, c), cor)

## Ícones em 3D feitos no Blender (ferramentas/icones.py): placa de 4 colunas, 96 pontos cada, com o contorno escuro das feras.
const ICONES := preload("res://arte/ui/icones.png")
const ICONE := {"baralho": 0, "menu": 1, "guia": 2, "engrenagem": 3, "moeda": 4, "trofeu": 5, "cadeado": 6, "essencia": 7, "fala": 8,
	"liga0": 9, "liga1": 10, "liga2": 11, "liga3": 12, "liga4": 13, "luar": 14, "ocaso": 15}
func icone(qual: String, c: Vector2, lado: float, cor := Color.WHITE, achata := 1.0) -> void:
	var n: int = ICONE[qual]
	draw_texture_rect_region(ICONES, Rect2(c - Vector2(lado * achata, lado) / 2.0, Vector2(lado * achata, lado)), Rect2((n % 4) * 96, floori(n / 4.0) * 96, 96, 96), cor)

## Moeda do jogo (o losango dourado) com contorno e facetas; gira: largura de 0 a 1, para ela rodar no ar.
func moeda_menu(c: Vector2, t: float, a := 1.0, gira := 1.0) -> void:
	icone("moeda", c, 3.3 * t, Color(1, 1, 1, a), maxf(absf(gira), 0.12))


## Estouro de faíscas na tela dos menus, com a forma do elemento ("" = pontos de luz). Nada fica guardado além da hora:
## a posição de cada faísca sai da conta do voo.
var estouros_menu: Array = []    # {c, el, cor, n, f, t0, dur}
func estoura_menu(c: Vector2, el: String, cor: Color, n: int, forca: float, dur := 0.8, atraso := 0.0) -> void:
	if estouros_menu.size() >= 6: estouros_menu.pop_front()
	estouros_menu.append({"c": c, "el": el, "cor": cor, "n": n, "f": forca, "t0": tv + atraso, "dur": dur})

func desenha_estouros_menu() -> void:
	for q in estouros_menu:
		var t: float = tv - q.t0
		if t < 0.0 or t > q.dur: continue
		var k: float = t / q.dur
		for i in q.n:
			var a: float = (i + 0.8 * _acaso(i, 1)) / q.n * TAU
			var v: float = q.f * (0.45 + 0.55 * _acaso(i, 2))
			var pos: Vector2 = q.c + Vector2(cos(a), sin(a) * 0.92) * v * (1.0 - exp(-5.0 * t)) / 5.0 + Vector2(0, 260.0 * t * t)
			var tam := (18.0 + 18.0 * _acaso(i, 3)) * (1.0 - k * k)
			if q.el == "" or i % 3 == 0: bola(pos, tam * 0.24, Color(q.cor.lightened(0.5), 1.0 - k * k))
			else: glifo(q.el, pos, tam, Color(q.cor.lightened(0.15), 1.0 - k * k))

## Número de 0 a 1 sempre igual para o mesmo i e k: espalha as faíscas sem guardar nada.
func _acaso(i: int, k: int) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)

## Número que corre até o valor novo em vez de trocar de repente (moedas, troféus, missões); na primeira vez já nasce no valor.
var contas_menu := {}            # nome -> {de, ate, t0, dur}
func conta_menu(nome: String, valor: float, espera := 0.0, dur := 0.9) -> float:
	var q: Dictionary = contas_menu.get(nome, {})
	if q.is_empty():
		contas_menu[nome] = {"de": valor, "ate": valor, "t0": -99.0, "dur": dur}
		return valor
	if q.ate != valor and not (tela == "menu" and not perfil.novas.is_empty()):      # com carta nova para apresentar no lobby, os números esperam
		q.de = lerpf(q.de, q.ate, _conta_andou(q)); q.ate = valor; q.t0 = tv + espera; q.dur = dur
	return lerpf(q.de, q.ate, _conta_andou(q))

func _conta_andou(q: Dictionary) -> float:
	return 1.0 - pow(1.0 - clampf((tv - q.t0) / q.dur, 0.0, 1.0), 2.0)

## Mola do que se aperta nos menus: encolhe enquanto o dedo está em cima e volta passando um pouco do tamanho. Devolve a escala.
var mola_em := Vector2(-9, -9)   # canto do que foi apertado por último
var mola_apertou := -9.0
var mola_soltou := -9.0
var mola_presa := false          # o dedo continua na tela desde a tela anterior: não aperta o que apareceu embaixo dele
func mola_menu(r: Rect2) -> float:
	var dedo := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if not dedo: mola_presa = false
	var aperta := dedo and not mola_presa and r.has_point(mouse)
	if aperta and (mola_em != r.position or mola_soltou >= mola_apertou):
		mola_em = r.position; mola_apertou = tv
	elif not aperta and mola_em == r.position and mola_soltou < mola_apertou: mola_soltou = tv
	if mola_em != r.position: return 1.0
	var fundo := clampf(17.0 / r.size.x, 0.05, 0.12)          # os pequenos encolhem mais, para o tranco parecer o mesmo
	var x := tv - maxf(mola_soltou, mola_apertou + 0.06)      # um toque bem curto também afunda inteiro antes de voltar
	if mola_soltou < mola_apertou or x < 0.0: return 1.0 - fundo * smoothstep(0.0, 0.06, tv - mola_apertou)
	return 1.0 if x > 0.6 else 1.0 - fundo * exp(-6.0 * x) * cos(20.0 * x)

## Texto que cresce e encolhe pela transformação, sempre no mesmo tamanho de letra (cada tamanho novo guarda folhas de 2 MB).
var base_menu := Transform2D.IDENTITY      # a entrada do painel do fim, por baixo da transformação de cada peça
func escreve_em(txt: String, c: Vector2, tam: int, cor: Color, s: float, tit := false, contorno := true) -> void:
	draw_set_transform_matrix(base_menu * Transform2D(0.0, Vector2(s, s), 0.0, c))
	escreve(txt, Vector2.ZERO, tam, cor, contorno, tit)
	draw_set_transform_matrix(base_menu)

## Botão com mola; a área de toque fica parada. Devolve a escala, para quem desenha alguma coisa por cima dele.
func botao_vivo(r: Rect2, txt: String, f: Callable, cor := Color("#2a5a4c"), tam := 22) -> float:
	var s := mola_menu(r)
	botao(Rect2(r.get_center() - r.size * s / 2, r.size * s), "", f, cor)
	botoes[-1].r = r
	if txt != "": escreve_em(txt, r.get_center() + Vector2(0, -3.0 if s > 0.95 else 0.0), tam, Color.WHITE, s)
	return s

## O último botão desenhado responde um pouco além da beirada: o dedo é maior que a seta do mouse.
func folga_toque(v: float) -> void:
	botoes[-1].r = botoes[-1].r.grow(v)

## A fenda fecha e abre entre o lobby e a partida: a metade do rival desce, a sua sobe, as duas se encaixam e, quando se afastam,
## a tela já é outra. O carregamento da arena acontece enquanto está fechada.
var fenda: Node2D                # por cima de tudo, com desenho próprio
var fenda_q := 0.0               # 0 aberta, 1 fechada
var fenda_fecha := false         # ainda fechando: a tela de baixo já não responde
var _fenda_formas := []          # [tamanho da tela, metade de cima, metade de baixo, beirada]
var _fenda_tw: Tween             # o movimento da fenda em curso
var _fenda_n := 0                # qual passagem é a dona da fenda (a de antes desiste de abrir)
func pela_fenda(f: Callable) -> void:
	if fenda_fecha: return
	_fenda_n += 1
	var n := _fenda_n
	if _fenda_tw != null: _fenda_tw.kill()      # ainda abrindo da passagem anterior: fecha de onde está, sem pular
	if fenda == null:
		fenda = Node2D.new()
		fenda.z_index = 50
		fenda.draw.connect(desenha_fenda)
		add_child(fenda)
	fenda_fecha = true
	som.toca("fenda")
	var de := tela
	var ida := create_tween()
	_fenda_tw = ida
	ida.tween_method(_move_fenda, fenda_q, 1.0, maxf(0.01, 0.18 * (1.0 - fenda_q))).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await ida.finished
	fenda_fecha = false
	if tela == de: f.call()
	for i in 3: await get_tree().process_frame      # a tela nova carrega as imagens dela com a fenda fechada
	if n != _fenda_n: return      # outra passagem tomou a fenda nesse meio-tempo: é ela que abre
	_fenda_tw = create_tween()
	_fenda_tw.tween_method(_move_fenda, 1.0, 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _move_fenda(q: float) -> void:
	fenda_q = q
	fenda.queue_redraw()

func desenha_fenda() -> void:
	if fenda_q <= 0.0: return
	var vs := area_jogo()
	var meio := vs.y * 0.5
	if _fenda_formas.is_empty() or _fenda_formas[0] != vs:
		# a beirada quebrada é a mesma nas duas metades, para elas se encaixarem
		var beira := PackedVector2Array()
		for i in 15: beira.append(Vector2(vs.x * i / 14.0, (24.0 if i % 2 == 0 else -20.0) * (0.55 + 0.45 * fposmod(i * 0.618, 1.0))))
		var metades := []
		for lado in 2:
			var v := PackedVector2Array(); var cs := PackedColorArray(); var ix := PackedInt32Array()
			var s := -1.0 if lado == 0 else 1.0
			var cores := [Color("#6b4a9a"), Color("#33224f"), Color("#120c1e")] if lado == 0 else [Color("#5f8a52"), Color("#1f3d31"), Color("#0a1512")]
			for i in 15:      # três faixas: a beirada clara de pedra, o corpo e o fundo escuro
				for k in 4:
					v.append(beira[i] + Vector2(0, s * [0.0, 16.0, 17.0, meio + 60.0][k]))
					cs.append(cores[[0, 0, 1, 2][k]])
				if i > 0:
					for k in 3:
						var n := i * 4 + k
						ix.append_array([n - 4, n - 3, n, n - 3, n + 1, n])
			metades.append(malha(v, ix, cs))
		_fenda_formas = [vs, metades[0], metades[1], beira]
	var abre := (1.0 - fenda_q) * (meio + 60.0)
	for lado in 2:
		fenda.draw_set_transform(Vector2(0, meio + (-abre if lado == 0 else abre)))
		fenda.draw_mesh(_fenda_formas[1 + lado], null)
		fenda.draw_polyline(_fenda_formas[3], Color("#d9b8ff") if lado == 0 else Color("#f6e9bd"), 4.0)
	fenda.draw_set_transform(Vector2.ZERO)
	# o cristal da maré acende no encontro das metades
	var br := smoothstep(0.72, 1.0, fenda_q)
	if br > 0.0:
		var lc := 190.0 * (0.7 + 0.3 * br)
		fenda.draw_texture_rect(_t("arena/cristal_mare"), Rect2(Vector2(vs.x / 2, meio) - Vector2(lc, lc) / 2, Vector2(lc, lc)), false, Color(1.0, 0.96, 0.82, br))

func desenha_menu(vs: Vector2) -> void:
	var rv: Dictionary = D.RIVAIS[rival_ver]
	var livre: bool = perfil.rival_liberado(rival_ver)
	# troca de rival: o novo entra deslizando do lado da seta e o fundo antigo some aos poucos (entra vai de 0 a 1)
	var entra := 1.0 - pow(1.0 - clampf((tv - troca_rival_t) / 0.22, 0, 1), 3)
	var desliza := Vector2(troca_dir * 90.0 * (1.0 - entra), 0)
	var tema_antes: String = D.RIVAIS[rival_antes].tema
	# o palco é a tela inteira: o vale visto do seu lado (arte/palcos, 1080 × 1920), sem um quadro dentro de outro
	palco_fundo(rv.tema, vs, 1.0)
	if entra < 1:
		palco_fundo(tema_antes, vs, 1.0 - entra)
		clima_lobby(vs, tema_antes, 1.0 - entra, false)
	clima_lobby(vs, rv.tema, entra, false)
	degrade(Rect2(0, BARRA, vs.x, vs.y * 0.17), Color(0.02, 0.05, 0.08, 0.5), Color(0.02, 0.05, 0.08, 0.0))
	var y_base := vs.y - ABAS - 124.0      # daqui para baixo, o botão de batalha
	var abriu_l := maxf(0.0, tv - troca_t)      # há quanto tempo o lobby abriu: as peças chegam uma depois da outra
	degrade(Rect2(0, y_base - 80, vs.x, 80), Color(0.02, 0.04, 0.06, 0.0), Color(0.03, 0.03, 0.08, 0.9))
	degrade(Rect2(0, y_base, vs.x, vs.y - y_base), Color(0.03, 0.03, 0.08, 0.9), Color(0.09, 0.04, 0.17, 0.98))
	desenha_topo(vs)
	var lg := _t("marca/logo")
	var lh := minf(minf(vs.y * 0.125, vs.x * 0.62 * lg.get_height() / lg.get_width()), vs.y * 0.245 - BARRA - 14)      # com o recorte da câmera, encolhe para não entrar no rival
	var lwid := lh * lg.get_width() / lg.get_height()
	var cai := 1.0 - clampf(abriu_l / 0.45, 0, 1)      # o logotipo cai do alto e quica
	draw_texture_rect(lg, Rect2(Vector2((vs.x - lwid) / 2, BARRA + 6 + sin(tv * 1.6) * 3 - 160.0 * cai * cai + 14.0 * exp(-7.0 * abriu_l) * sin(abriu_l * 16.0)), Vector2(lwid, lh)), false)
	var pal := Rect2(0, BARRA + 8, vs.x, y_base - BARRA - 8)       # embaixo dele, só o botão: as missões e o baú são botões nos cantos
	palco_r = pal
	# o rival em cima do disco de pedra, com um quinto da altura da tela
	var rosto: String = rv.baralho.filter(func(k): return not D.carta(k).feitico)[0]
	var rc := Vector2(vs.x / 2, vs.y * 0.45)
	var alt_r := vs.y * 0.205
	var cutucou: float = cutucada.t if cutucada.k == "rival" else -9.0
	var forca := 1.0
	if troca_rival_t > cutucou:      # quem acabou de entrar no palco pousa com um pulinho
		cutucou = troca_rival_t; forca = 0.3
	var cor_t: Color = COR_TEMA.get(rv.tema, Color.WHITE)
	if livre:      # holofote: raios e clarão atrás do rival, um anel de runas girando no disco e centelhas subindo
		var meio_r := rc + desliza + Vector2(0, -alt_r * 0.48)
		raios_menu(meio_r, alt_r * 1.5, Color(cor_t.lightened(0.6), 0.36 * entra), tv * 0.1)
		raios_menu(meio_r, alt_r * 1.15, Color(1, 0.95, 0.75, 0.24 * entra), -tv * 0.07 + 0.3)
		brilho_menu(meio_r, alt_r * 1.15, Color(cor_t, (0.26 + 0.08 * sin(tv * 1.8)) * entra))
		var rx_p := alt_r * 0.66
		var ry_p := alt_r * 0.17
		aro(rc + desliza + Vector2(0, 5), rx_p, ry_p, Color(cor_t.lightened(0.3), (0.65 + 0.3 * sin(tv * 2.2)) * entra), 5.0, 0)
		for q in 10:
			var ang := tv * 0.7 + q * TAU / 10.0
			var pr_ := rc + desliza + Vector2(cos(ang) * rx_p, 5 + sin(ang) * ry_p)
			brilho_menu(pr_, 9.0 + 3.0 * sin(tv * 3.0 + q), Color(cor_t.lightened(0.5), 0.85 * entra))
		for q in 9:
			var sf := fmod(tv * (0.28 + (q % 3) * 0.07) + q * 0.111, 1.0)
			brilho_menu(rc + desliza + Vector2(sin(q * 2.1 + tv * 0.8) * rx_p * 0.9, 4 - sf * alt_r * 1.2), 7.0 * sin(sf * PI), Color(cor_t.lightened(0.6), 0.8 * sin(sf * PI) * entra))
	fera_lobby(rosto, rc + desliza + Vector2(0, 2), alt_r, 7, Color(1, 1, 1, entra) if livre else Color(0.12, 0.14, 0.2, 0.95 * entra), cutucou, livre, forca)
	botoes.append({"r": Rect2(rc.x - alt_r * 0.5, rc.y - alt_r * 0.95, alt_r, alt_r * 0.95), "f": cutuca_fera.bind("rival", rosto), "fera": true})
	if entra < 1: clima_lobby(vs, tema_antes, 1.0 - entra, true)
	clima_lobby(vs, rv.tema, entra, true)
	# placa do nome embaixo dele, com a dificuldade numa etiqueta colorida
	var fw := minf(570.0, vs.x - 172.0)
	var faixa := Rect2(vs.x / 2 - fw / 2 + desliza.x, rc.y + 22, fw, 86)
	peca_larga(_t("ui/placa_rival"), faixa.grow_individual(30, 10, 30, 10), 0.16, Color.WHITE if livre else Color(0.62, 0.62, 0.68))      # a placa pintada, com folhas douradas nas pontas
	if livre:
		degrade(faixa.grow_individual(-12, -6, -12, -30), Color(cor_t, 0.3), Color(cor_t, 0.0))
		lustro(faixa.grow(-8), fmod(tv + 1.0, 5.0) / 1.0, 0.12, 110.0)
	var etq_r := Rect2(faixa.get_center().x - 46, faixa.position.y - 14, 92, 26)      # a etiqueta "RIVAL" presa no alto da placa
	caixa(etq_r, cor_t.darkened(0.45), Color(cor_t.lightened(0.2), 0.95), 2, 13)
	escreve("RIVAL", etq_r.get_center() + Vector2(0, -1), 15, Color("#fff6d8"), false)
	escreve(rv.nome + ", " + rv.titulo, faixa.position + Vector2(fw / 2, 30), 32 if fw > 500 else 27, Color("#f1e4ff") if livre else Color(1, 1, 1, 0.55), true, true)
	escreve(rv.fala if livre else "Vença " + D.RIVAIS[rival_ver - 1].nome + " para liberar", faixa.position + Vector2(fw / 2, 60), 19 if fw > 500 else 16, Color(0.93, 0.95, 1.0, 0.95) if livre else Color("#ffd54f"), false)
	var cor_d: Color = {"facil": Color("#3fae5a"), "normal": Color("#e09a1e"), "dificil": Color("#d8423e")}[rv.dif]
	var nvr := nivel_rival(rival_ver)
	var txt_d: String = D.DIFS[rv.dif].nome + (" · nível %d" % nvr if nvr > 1 else "") 
	var ja_venceu: bool = perfil.venceu.get(rv.id, false)
	var wd := fonte.get_string_size(txt_d, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 32 + (22.0 if ja_venceu else 0.0)
	var etq := Rect2(faixa.get_center().x - wd / 2, faixa.end.y - 9, wd, 30)
	caixa(etq, cor_d, Color(1, 1, 1, 0.5), 2, 15)
	escreve(txt_d, etq.get_center() + Vector2(-11.0 if ja_venceu else 0.0, -1), 18, Color.WHITE)
	if ja_venceu: visto(Vector2(etq.end.x - 20, etq.get_center().y), 1.0)
	if not livre and tv - nega_t < 0.6: contorno(faixa.grow(3), Color("#ffd54f", 1.0 - (tv - nega_t) / 0.6), 3, 19)
	desenha_novo_rival(faixa)
	for lado in [-1, 1]:
		var alvo: int = rival_ver + lado
		if alvo < 0 or alvo >= D.RIVAIS.size(): continue
		var br := Rect2(Vector2(10 if lado < 0 else vs.x - 74, rc.y + 22), Vector2(64, 86))      # as setas ladeiam a placa: troca de rival como quem vira página
		var sm := mola_menu(br)
		var lmd := 78.0 * sm      # a seta mora num medalhão pintado, igual aos do baú e das missões
		bola(br.get_center() + Vector2(0, 4), lmd * 0.4, Color(0.02, 0.02, 0.06, 0.5))
		draw_texture_rect(_t("ui/medalha"), Rect2(br.get_center() - Vector2(lmd, lmd) / 2, Vector2(lmd, lmd)), false)
		botoes.append({"r": br.grow_individual(12, 30, 12, 30), "f": ve_rival.bind(alvo)})      # área de toque maior que o desenho
		var cs := br.get_center() + Vector2(lado * 2.0 * absf(sin(tv * 2.4)), 0.0 if sm < 0.95 else -3.0)      # a seta aponta o caminho de leve
		var seta := PackedVector2Array()
		for v: Vector2 in [Vector2(-7, -14), Vector2(7, 0), Vector2(-7, 14), Vector2(-14, 14), Vector2(0, 0), Vector2(-14, -14)]:
			seta.append(cs + Vector2((v.x + 3.5) * lado, v.y) * sm)
		draw_colored_polygon(seta, Color.WHITE)
	# o seu time na sua margem: as cinco primeiras feras do baralho, lado a lado, as do meio na frente
	var meu: Array = perfil.baralho.filter(func(k): return not D.carta(k).feitico).slice(0, 5)
	var lugares := [Vector2(0, 1.0), Vector2(-0.19, 0.9), Vector2(0.19, 0.9), Vector2(-0.36, 0.55), Vector2(0.36, 0.55)]
	var chao_y := pal.end.y - 14
	for q in 14:      # a água do riacho cintila
		var kq := pow(maxf(0.0, sin(tv * 1.7 + q * 1.9)), 6.0)
		if kq < 0.02: continue
		var pq_ := Vector2(vs.x * fmod(q * 0.618 + 0.11, 1.0), lerpf(rc.y + 170.0, chao_y + 6.0, fmod(q * 0.37 + 0.2, 1.0)))
		brilho_menu(pq_, 11.0 * kq, Color(1, 1, 1, 0.8 * kq))
		draw_line(pq_ - Vector2(9 * kq, 0), pq_ + Vector2(9 * kq, 0), Color(1, 1, 1, kq), 1.5)
		draw_line(pq_ - Vector2(0, 9 * kq), pq_ + Vector2(0, 9 * kq), Color(1, 1, 1, kq), 1.5)
	var nome_em := Vector2.ZERO       # a fera tocada há pouco mostra o nome em cima dela
	var topo_time := INF              # onde começa a área de toque da fera mais alta: a das bolinhas para ali
	for i in range(meu.size() - 1, -1, -1):
		var l: Vector2 = lugares[i]
		var alt_f: float = (vs.y - rec_c - rec_b) * 0.118 * (0.86 + 0.28 * clampf(D.carta(meu[i]).r, 0.34, 0.8)) * lerpf(0.88, 1.06, l.y)
		var vem := 1.0 - pow(1.0 - clampf((abriu_l - 0.12 - i * 0.07) / 0.32, 0, 1), 3)
		var pf := Vector2(vs.x * (0.5 + l.x * (1.0 + 0.5 * (1.0 - vem))), chao_y - (1.0 - l.y) * vs.y * 0.045 + (1.0 - vem) * 60.0)
		var cor_f: Color = D.COR[D.carta(meu[i]).el]      # cada fera do time num disco de luz da cor do elemento dela
		disco(pf + Vector2(0, 3), alt_f * 0.46, alt_f * 0.12, Color(0.02, 0.02, 0.06, 0.4))
		aro(pf + Vector2(0, 3), alt_f * 0.42, alt_f * 0.105, Color(cor_f.lightened(0.3), 0.5 + 0.3 * sin(tv * 2.4 + i * 1.3)), 2.5, 0)
		brilho_menu(pf + Vector2(0, 2), alt_f * 0.5, Color(cor_f, 0.28), 0.3)
		fera_lobby(meu[i], pf, alt_f, i, Color.WHITE, cutucada.t if cutucada.k == meu[i] else -9.0)
		botoes.append({"r": Rect2(pf.x - alt_f * 0.48, pf.y - alt_f, alt_f * 0.96, alt_f + 8), "f": cutuca_fera.bind(meu[i], meu[i]), "fera": true})
		topo_time = minf(topo_time, pf.y - alt_f)
		if cutucada.k == meu[i]: nome_em = pf - Vector2(0, alt_f)
	if nome_em != Vector2.ZERO: placa_fera(cutucada.k, nome_em, tv - cutucada.t, vs)
	# bolinhas: quantos rivais existem, quais você venceu e quais estão trancados (tocar numa leva até o rival)
	var nr := D.RIVAIS.size()
	var bol := Rect2(vs.x / 2 - (nr * 72 + 12) / 2.0, faixa.end.y + 28, nr * 72 + 12, 28)
	caixa(bol, Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.1), 1, 14, false)
	for i in nr:
		var cb := Vector2(bol.position.x + 42 + i * 72, bol.get_center().y)
		if i == rival_ver:
			bola(cb, 8, liga_cor())
			draw_arc(cb, 10.5, 0, TAU, 24, Color(1, 1, 1, 0.75), 1.5, true)
		elif perfil.venceu.get(D.RIVAIS[i].id, false): bola(cb, 6, Color("#9dffb0"))
		elif perfil.rival_liberado(i): bola(cb, 6, Color(1, 1, 1, 0.7))
		else: bola(cb, 5, Color(1, 1, 1, 0.18))
		if i != rival_ver: botoes.append({"r": Rect2(cb - Vector2(36, 32), Vector2(72, clampf(topo_time - cb.y, 16.0, 44.0) + 32)), "f": ve_rival.bind(i)})      # a área de toque é bem maior que a bolinha, mas não desce sobre as feras do time
	# ---- botão de batalha
	var bb := Rect2(vs.x * 0.1, pal.end.y + 14, vs.x * 0.8, 96)
	var sobe_b := 1.0 - pow(1.0 - clampf((abriu_l - 0.25) / 0.4, 0, 1), 3)
	draw_set_transform(Vector2(0, (1.0 - sobe_b) * 150.0))
	if livre:
		var pulso := 0.5 + 0.5 * sin(tv * 3.2)
		var sb := mola_menu(bb)
		raios_menu(bb.get_center(), bb.size.x * 0.66, Color(1, 0.82, 0.4, 0.13 + 0.09 * pulso), tv * 0.22)
		brilho_menu(bb.get_center(), bb.size.x * 0.62, Color(0.6, 0.35, 1.0, 0.3 + 0.1 * pulso), 0.42)
		for q in 10:      # centelhas subindo de trás do botão
			var sq := fmod(tv * (0.35 + (q % 3) * 0.08) + q * 0.1, 1.0)
			brilho_menu(Vector2(bb.position.x + bb.size.x * fmod(0.05 + q * 0.097, 1.0), bb.position.y + 10 - sq * 46.0), 6.0 * sin(sq * PI), Color(1, 0.9, 0.55, 0.85 * sin(sq * PI)))
		var bd := Rect2(bb.get_center() - bb.size * sb / 2, bb.size * sb)
		brilho_menu(bb.get_center(), bb.size.x * 0.5, Color(1, 0.82, 0.4, 0.22 + 0.2 * pulso), 0.3)
		peca_larga(_t("ui/botao_batalha"), bd.grow_individual(22, 14, 22, 10), 0.3)      # o botão pintado: moldura dourada, esmalte roxo e pedras
		botoes.append({"r": bb, "f": batalha})
		# de tempos em tempos uma luz atravessa o botão
		var lz := fmod(tv, 3.6) / 0.7
		if lz < 1.0:
			var dentro := bb.grow_individual(-14, -9, -14, -16)
			var xl := lerpf(dentro.position.x - 40, dentro.end.x + 40, lz)
			for q in 2:
				var x0 := clampf(xl - 44 + q * 44, dentro.position.x, dentro.end.x)
				var x1 := clampf(xl + q * 44, dentro.position.x, dentro.end.x)
				if x1 - x0 < 1.0: continue
				var c0 := Color(1, 1, 1, 0.0 if q == 0 else 0.26); var c1 := Color(1, 1, 1, 0.26 if q == 0 else 0.0)
				draw_polygon(PackedVector2Array([Vector2(x0, dentro.position.y), Vector2(x1, dentro.position.y), Vector2(x1, dentro.end.y), Vector2(x0, dentro.end.y)]), PackedColorArray([c0, c1, c1, c0]))
		escreve_em("Batalhar!", bb.get_center() + Vector2(0, -2.0 if sb > 0.95 else 1.0), 46, Color("#fff6d8"), sb, true)
		for sl: float in [-1.0, 1.0]:      # um losango dourado girando de cada lado da palavra
			var cl := bb.get_center() + Vector2(sl * bb.size.x * 0.36, -3)
			var gl := absf(cos(tv * 2.0))
			brilho_menu(cl, 20, Color(1, 0.9, 0.5, 0.6))
			draw_colored_polygon(PackedVector2Array([cl + Vector2(0, -12), cl + Vector2(9 * gl + 1, 0), cl + Vector2(0, 12), cl + Vector2(-9 * gl - 1, 0)]), Color("#ffd98a"))
	else:
		# trancado: tocar faz o botão tremer (com o cadeado) e a faixa do rival piscar
		var dn := tv - nega_t
		var bl := bb
		bl.position.x += sin(dn * 50.0) * 8.0 * maxf(0.0, 1.0 - dn / 0.35)
		peca_larga(_t("ui/botao_batalha"), bl.grow_individual(22, 14, 22, 10), 0.3, Color(0.42, 0.4, 0.5))      # o mesmo botão pintado, apagado
		caixa(bl.grow_individual(-34, -14, -34, -18), Color(0.05, 0.04, 0.1, 0.45), Color(0, 0, 0, 0), 0, 18)
		var tw := fonte_titulo.get_string_size("Trancado", HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		var cad := bl.get_center() + Vector2(-(tw + 34) / 2 + 11, -4)
		icone("cadeado", cad + Vector2(0, 1), 30.8, Color(1, 1, 1, 0.8))
		escreve("Trancado", bl.get_center() + Vector2(17, 0), 28, Color(1, 1, 1, 0.45), true, true)
		botoes.append({"r": bb, "f": nega_rival})
	draw_set_transform(Vector2.ZERO)
	# ---- nos cantos, ao lado do logotipo: o baú do dia e as missões
	var lista: Array = perfil.missoes_do_dia()
	var vem_l := 1.0 - pow(1.0 - clampf((abriu_l - 0.3) / 0.35, 0, 1), 3)
	var raio_b := clampf(vs.x * 0.075, 36.0, 50.0)
	var cy_b := BARRA + 22 + raio_b
	var pronto_b: bool = perfil.bau_dia != Perfil.hoje()
	var c_bau := Vector2(14 + raio_b - (1.0 - vem_l) * 140.0, cy_b)
	var s_bau := botao_redondo(c_bau, raio_b, Color("#8a5a1c") if pronto_b else Color("#2b2f3a"), abre_bau_dia, "Baú" if pronto_b else novas_missoes_em(), pronto_b)
	var bt := _t("ui/bau" if pronto_b else "ui/bau_aberto")
	var lb := raio_b * 1.5 * s_bau
	draw_set_transform(c_bau + Vector2(0, raio_b * 0.1), sin(tv * 9.0) * 0.09 * maxf(0.0, sin(tv * 1.6)) if pronto_b else 0.0)
	draw_texture_rect(bt, Rect2(-lb / 2, -lb * 0.62, lb, lb), false, Color(1, 1, 1, 1.0 if pronto_b else 0.6))
	draw_set_transform(Vector2.ZERO)
	if pronto_b: aviso_redondo(c_bau + Vector2(raio_b * 0.72, -raio_b * 0.72), "!")
	var feitas := lista.filter(func(m): return m.ok).size()
	var c_mis := Vector2(vs.x - 14 - raio_b + (1.0 - vem_l) * 140.0, cy_b)
	var s_mis := botao_redondo(c_mis, raio_b, Color("#2f6fb0"), abre_missoes, "Missões", feitas < lista.size())
	for q in 3:      # o desenho: três linhas de uma lista, as cumpridas com visto
		var yl := c_mis.y + (q - 1) * raio_b * 0.36 * s_mis
		draw_rect(Rect2(c_mis.x - raio_b * 0.12, yl - 2.5, raio_b * 0.55 * s_mis, 5), Color(1, 1, 1, 0.9))
		if q < feitas: visto(Vector2(c_mis.x - raio_b * 0.38, yl), 0.75 * s_mis, Color("#9dffb0"))
		else: draw_rect(Rect2(c_mis.x - raio_b * 0.46, yl - 4, 8, 8), Color(1, 1, 1, 0.55))
	aviso_redondo(c_mis + Vector2(raio_b * 0.72, -raio_b * 0.72), "%d/%d" % [feitas, lista.size()], Color("#2fae5e") if feitas == lista.size() else Color("#d8423e"))
	desenha_abas(vs)
	if missoes_abertas: desenha_missoes(vs, lista)
	desenha_bau_dia(vs)
	if revela.is_empty() and not perfil.novas.is_empty() and not fenda_fecha: abre_revela()
	if not revela.is_empty(): desenha_revela(vs)
	elif novo_rival_i >= 0 and novo_rival_t < 0.0: anuncia_rival()
	if fenda_fecha: botoes = [{"r": Rect2(Vector2.ZERO, vs), "f": func(): pass, "mudo": true}]      # já está indo para a partida

## Painel pintado: a face recebe a cor pedida e a moldura dourada vai por cima. Os cantos e os enfeites do meio de cada lado ficam
## no tamanho certo (`canto` pixels); só os trechos lisos entre eles esticam.
func painel_pintado(r: Rect2, cor: Color, canto := 40.0, so_aro := false) -> void:
	var fc := 0.13
	var fm := 0.06
	var nomes: Array[String] = ["ui/painel_face", "ui/painel_aro"]
	for q in range(1 if so_aro else 0, 2):      # so_aro: só a moldura, por cima de um desenho que já está lá
		var tp := _t(nomes[q])
		var tz := tp.get_size()
		var k := canto / (fc * tz.x)
		var cortes: Array[float] = [0.0, fc, 0.5 - fm, 0.5 + fm, 1.0 - fc, 1.0]
		var lx := maxf(1.0, (r.size.x - (2 * fc + 2 * fm) * tz.x * k) / 2)
		var ly := maxf(1.0, (r.size.y - (2 * fc + 2 * fm) * tz.y * k) / 2)
		var y := r.position.y
		for j in 5:
			var h: float = ly if j % 2 == 1 else (cortes[j + 1] - cortes[j]) * tz.y * k
			var x := r.position.x
			for i in 5:
				var w: float = lx if i % 2 == 1 else (cortes[i + 1] - cortes[i]) * tz.x * k
				draw_texture_rect_region(tp, Rect2(x, y, w + 0.5, h + 0.5), Rect2(cortes[i] * tz.x, cortes[j] * tz.y, (cortes[i + 1] - cortes[i]) * tz.x, (cortes[j + 1] - cortes[j]) * tz.y), cor if q == 0 else Color(1, 1, 1, cor.a))
				x += w
			y += h

## Peça pintada larga (botão, placa) esticada sem deformar os enfeites: as pontas e o miolo ficam na proporção da pintura e só
## os dois trechos lisos entre eles esticam. `ponta` é a fração da largura da pintura que cada ponta ocupa.
func peca_larga(tp: Texture2D, r: Rect2, ponta: float, mod := Color.WHITE) -> void:
	var tz := tp.get_size()
	var k := r.size.y / tz.y
	var miolo := 0.1
	var fixo := (ponta * 2 + miolo) * tz.x * k
	var liso := maxf(1.0, (r.size.x - fixo) / 2)
	var cortes: Array[float] = [0.0, ponta, 0.5 - miolo / 2, 0.5 + miolo / 2, 1.0 - ponta, 1.0]
	var x := r.position.x
	for q in 5:
		var w: float = liso if q % 2 == 1 else (cortes[q + 1] - cortes[q]) * tz.x * k
		draw_texture_rect_region(tp, Rect2(x, r.position.y, w + 0.5, r.size.y), Rect2(cortes[q] * tz.x, 0, (cortes[q + 1] - cortes[q]) * tz.x, tz.y), mod)
		x += w

## Placa de destaque do lobby: cantos chanfrados, moldura dourada dupla, fundo na cor pedida escurecendo para baixo, pedras nas
## pontas e uma luz que atravessa.
func placa_rica(r: Rect2, cor: Color, viva: bool) -> void:
	var ouro := Color("#ffd98a") if viva else Color(0.7, 0.7, 0.74)
	draw_colored_polygon(oct(r.grow(4).grow_individual(0, 0, 0, 3), 17), Color(0.02, 0.02, 0.05, 0.55))
	draw_colored_polygon(oct(r.grow(4), 17), Color("#08090c"))
	draw_colored_polygon(oct(r.grow(2), 16), ouro.darkened(0.25))
	draw_colored_polygon(oct(r.grow(-1), 15), Color(0.05, 0.04, 0.1))
	var dn := r.grow(-4)
	degrade(Rect2(dn.position.x + 10, dn.position.y, dn.size.x - 20, dn.size.y), Color(cor.darkened(0.45), 0.85), Color(cor.darkened(0.8), 0.85))
	degrade(Rect2(dn.position.x + 12, dn.position.y, dn.size.x - 24, dn.size.y * 0.4), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.0))
	var fio := oct(r.grow(-6), 12); fio.append(fio[0])
	draw_polyline(fio, Color(ouro, 0.55), 1.5, true)
	for s: float in [-1.0, 1.0]:      # uma pedra em cada ponta
		var cp := Vector2(r.get_center().x + s * (r.size.x / 2 - 1), r.get_center().y)
		if viva: brilho_menu(cp, 18, Color(cor.lightened(0.4), 0.6 + 0.25 * sin(tv * 2.6)))
		draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -11), cp + Vector2(8, 0), cp + Vector2(0, 11), cp + Vector2(-8, 0)]), Color("#08090c"))
		draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -8), cp + Vector2(5.5, 0), cp + Vector2(0, 8), cp + Vector2(-5.5, 0)]), cor.lightened(0.35) if viva else ouro)
	if viva: lustro(r.grow(-6), fmod(tv + 1.0, 5.0) / 1.0, 0.14, 110.0)

## Botão redondo dos cantos do lobby: disco com aro dourado, luz no alto, rótulo embaixo; devolve a escala (encolhe ao apertar).
func botao_redondo(c: Vector2, raio: float, cor: Color, f: Callable, rotulo: String, chama: bool) -> float:
	var r := Rect2(c - Vector2(raio, raio), Vector2(raio, raio) * 2)
	var s := mola_menu(r)
	if chama:
		raios_menu(c, raio * 1.7, Color(1, 0.9, 0.5, 0.3), tv * 0.4)
		brilho_menu(c, raio * 1.6, Color(cor.lightened(0.3), 0.4 + 0.15 * sin(tv * 3.0)))
	bola(c + Vector2(0, 5), raio * s + 5, Color(0.02, 0.02, 0.06, 0.5))
	var lm := raio * s * 2.62      # o medalhão pintado: aro dourado entalhado com pedras
	draw_texture_rect(_t("ui/medalha"), Rect2(c - Vector2(lm, lm) / 2, Vector2(lm, lm)), false)
	bola(c, raio * s * 0.86, Color(cor, 0.5))
	disco(c - Vector2(0, raio * 0.36) * s, raio * 0.6 * s, raio * 0.34 * s, Color(1, 1, 1, 0.12))
	var pl := Rect2(c.x - raio * 0.95, c.y + raio * 0.78, raio * 1.9, 24)
	caixa(pl, Color(0.04, 0.03, 0.09, 0.9), Color("#ffd98a", 0.8), 2, 12)
	escreve(rotulo, pl.get_center() + Vector2(0, -1), 16, Color("#fff6d8"), false)
	botoes.append({"r": r.grow_individual(8, 8, 8, 30), "f": f})
	return s

## Bolinha de aviso num canto de botão: um número ou um "!".
func aviso_redondo(c: Vector2, txt: String, cor := Color("#d8423e")) -> void:
	var w := maxf(22.0, fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 12)
	var s := 1.0 + 0.12 * maxf(0.0, sin(tv * 4.0))
	caixa(Rect2(c.x - w * s / 2, c.y - 11 * s, w * s, 22 * s), cor, Color.WHITE, 2, 11)
	escreve(txt, c + Vector2(0, -1), 15, Color.WHITE, false)

var bau_dia_t := -9.0            # quando o baú do dia foi aberto (as moedas sobem)
var bau_dia_abriu := true        # a tampa já saltou nesta abertura
const BAU_DIA_ABRE := 1.15       # o baú cai e chacoalha até aqui; então abre
const BAU_DIA_DUR := 3.6
func abre_bau_dia() -> void:
	if perfil.abre_bau_diario() > 0:
		bau_dia_t = tv
		bau_dia_abriu = false
		som.toca("chacoalha")
	else: som.toca("nega")

## Toque durante a abertura do baú do dia: antes de abrir, abre na hora; depois, fecha a cena.
func pula_bau_dia() -> void:
	var d := tv - bau_dia_t
	if d < BAU_DIA_ABRE: bau_dia_t = tv - BAU_DIA_ABRE
	elif d > BAU_DIA_ABRE + 0.5: bau_dia_t = minf(bau_dia_t, tv - BAU_DIA_DUR + 0.3)

## A abertura do baú do dia, por cima do lobby: a tela escurece, o baú cai do alto, chacoalha com a luz escapando pela tampa e
## abre num clarão, com uma coluna de luz, um anel que se espalha, uma fonte de moedas e o prêmio contando até o valor.
func desenha_bau_dia(vs: Vector2) -> void:
	var d := tv - bau_dia_t
	if d < 0.0 or d >= BAU_DIA_DUR: return
	botoes.clear()
	botoes.append({"r": Rect2(Vector2.ZERO, vs), "f": pula_bau_dia, "mudo": true})
	var some := clampf((BAU_DIA_DUR - d) / 0.3, 0, 1)
	var esc := clampf(d / 0.25, 0, 1) * some
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.01, 0.01, 0.05, 0.8 * esc))
	var tam := minf(vs.x * 0.62, 340.0)
	var c := Vector2(vs.x / 2, vs.y * 0.5)
	var pe := c + Vector2(0, 0.272 * tam)
	var boca := c + Vector2(0, -0.13 * tam)
	var cor_luz := Color(1, 0.84, 0.4)
	var k := tam / 512.0
	if d < BAU_DIA_ABRE:
		var cai := clampf(d / 0.32, 0, 1)
		var alto := (1.0 - cai * cai) * vs.y * 0.62
		var dq := d - 0.32
		var quica := exp(-8.0 * dq) * absf(sin(dq * 17.0)) * 46.0 if dq > 0.0 else 0.0
		var q := clampf((d - 0.45) / (BAU_DIA_ABRE - 0.45), 0, 1)
		var bate := pow(absf(sin(q * PI * 4.0)), 0.7) * (0.25 + 0.75 * q) if q > 0.0 else 0.0
		var xt := sin(tv * 58.0) * 6.0 * q
		if dq > 0.0 and dq < 0.3:      # poeira do tombo
			for sp: float in [-1.0, 1.0]: brilho_menu(pe + Vector2(sp * (40.0 + dq * 260.0), -6), 34.0 * (1.0 - dq / 0.3) + 10.0, Color(1, 1, 1, 0.28 * (1.0 - dq / 0.3)), 0.5)
		brilho_menu(boca, tam * (0.5 + 0.6 * q), Color(cor_luz, 0.4 * q * some))
		luz(boca + Vector2(xt, 0), tam * (0.6 + 0.7 * q), Color(1.0, 0.7, 0.25, 0.55 * q * (0.7 + 0.3 * bate)))
		luz_raios(boca + Vector2(xt, 0), tam * 1.5 * q, Color(1.0, 0.8, 0.4, (0.25 + 0.5 * bate) * q), tv * 0.6, 12, 0.045)
		for qf in 10:      # faíscas escapando pela fresta, mais a cada batida
			var uf := fposmod(tv * (1.4 + 0.3 * (qf % 3)) + qf * 0.37, 1.0)
			luz(boca + Vector2((fposmod(qf * 0.618, 1.0) - 0.5) * tam * 0.7 * (0.4 + uf), -uf * tam * 0.7 * q), 9.0 * (1.0 - uf) + 3.0, Color(1.0, 0.85, 0.45, q * (1.0 - uf)))
		elipse(pe, 0.38 * tam * (1.0 - alto / vs.y), 0.07 * tam * (1.0 - alto / vs.y), Color(0, 0, 0, 0.4 * esc))
		var base_b := Transform2D(0.0, Vector2(1.0 + 0.05 * bate, 1.0 - 0.07 * bate), 0.0, pe + Vector2(xt, -alto - quica))
		draw_set_transform_matrix(base_b)
		var txb := _t("ui/bau")
		draw_texture_rect_region(txb, Rect2(-tam / 2, -tam * 0.892 + BAU_TAMPA * k, tam, (512.0 - BAU_TAMPA) * k), Rect2(0, BAU_TAMPA, 512, 512.0 - BAU_TAMPA))
		var ergue := 34.0 * bate * k
		if ergue > 0.3: brilho_menu(Vector2(0, -tam * 0.892 + BAU_TAMPA * k - ergue * 0.5), tam * 0.42, Color(1, 0.95, 0.65, minf(1.0, ergue / 6.0)), 0.2)      # a luz de dentro escapa pela fresta
		draw_set_transform_matrix(base_b * Transform2D(sin(tv * 31.0) * 0.04 * bate, Vector2(0, -tam * 0.892 + BAU_TAMPA * k - ergue)))
		draw_texture_rect_region(txb, Rect2(-tam / 2, -BAU_TAMPA * k, tam, BAU_TAMPA * k), Rect2(0, 0, 512, BAU_TAMPA))
		draw_set_transform(Vector2.ZERO)
		if d > 0.5: escreve("Baú do dia", Vector2(vs.x / 2, c.y - tam * 0.95), 34, Color(Color("#fff1b0"), clampf((d - 0.5) / 0.2, 0, 1)), true, true)
		return
	var o := d - BAU_DIA_ABRE
	if not bau_dia_abriu:
		bau_dia_abriu = true
		som.toca("bau_abre"); som.toca("moeda")
		vibra("festa")
		estoura_menu(boca, "", cor_luz, 34, 820.0, 0.9)
	var sobe := minf(1.0, o / 0.25)
	# coluna de luz saindo da boca, raios finos girando nos dois sentidos e o clarão quente: tudo na camada que soma
	var larg_c := tam * (0.24 + 0.04 * sin(tv * 5.0))
	var alt_c := vs.y * 0.62 * sobe
	var ac := (0.3 + 0.08 * sin(tv * 7.0)) * some * (1.0 - 0.45 * minf(1.0, o / 0.8))
	luz_forma(PackedVector2Array([boca + Vector2(-larg_c, 0), boca + Vector2(larg_c, 0), boca + Vector2(larg_c * 2.3, -alt_c), boca + Vector2(-larg_c * 2.3, -alt_c)]), PackedColorArray([Color(1, 0.8, 0.4, ac), Color(1, 0.8, 0.4, ac), Color(1, 0.7, 0.3, 0.0), Color(1, 0.7, 0.3, 0.0)]))
	luz_forma(PackedVector2Array([boca + Vector2(-larg_c * 0.45, 0), boca + Vector2(larg_c * 0.45, 0), boca + Vector2(larg_c * 0.8, -alt_c * 0.8), boca + Vector2(-larg_c * 0.8, -alt_c * 0.8)]), PackedColorArray([Color(1, 1, 0.8, ac * 0.6), Color(1, 1, 0.8, ac * 0.6), Color(1, 0.9, 0.6, 0.0), Color(1, 0.9, 0.6, 0.0)]))
	var cresce := minf(1.0, 0.3 + o * 4.0)
	var quente := exp(-2.2 * o)
	raios_menu(boca, tam * 1.5 * cresce, Color(cor_luz, 0.16 * some), tv * 0.5)
	luz_raios(boca, tam * 2.3 * cresce, Color(1.0, 0.78, 0.35, (0.3 + 0.25 * quente) * some), tv * 0.35, 16, 0.05)
	luz_raios(boca, tam * 1.5 * cresce, Color(1.0, 0.95, 0.7, (0.2 + 0.25 * quente) * some), -tv * 0.55, 11, 0.035)
	luz(boca, tam * (1.0 + 0.6 * quente), Color(1.0, 0.72, 0.3, (0.28 + 0.6 * quente) * some))
	luz(boca, tam * 0.45, Color(1.0, 0.95, 0.75, (0.12 + 0.75 * quente + 0.05 * sin(tv * 9.0)) * some))
	luz(boca, tam * (1.9 + 1.2 * quente), Color(1.0, 0.9, 0.6, 0.9 * quente * some), 0.05)      # um risco de luz deitado, como o reflexo de uma lente
	for qf in 46:      # faíscas subindo da boca, cada uma com o seu rastro
		var df := 1.1 + 0.9 * fposmod(qf * 0.377, 1.0)
		var uf := fposmod((o + qf * 0.13) / df, 1.0)
		if o < qf * 0.02: continue
		var semf := fposmod(qf * 0.618034, 1.0)
		var xf := (semf - 0.5) * tam * (0.5 + 2.0 * uf) + sin(tv * 3.0 + qf) * 8.0
		var pf := boca + Vector2(xf, -uf * vs.y * (0.3 + 0.25 * semf))
		var af := sin(uf * PI) * some * (0.6 + 0.4 * sin(tv * 11.0 + qf * 2.3))
		luz(pf, 7.0 + 6.0 * semf, Color(1.0, 0.8 + 0.2 * semf, 0.4, af))
		luz(pf + Vector2(0, 12), 4.0, Color(1.0, 0.7, 0.3, af * 0.5), 2.2)
	for qa in 2:      # dois anéis que se espalham
		var oa := o - qa * 0.16
		if oa > 0.0 and oa < 0.7: draw_arc(boca, tam * (0.3 + oa * 2.6), 0, TAU, 56, Color(1, 0.95, 0.7, 1.0 - oa / 0.7), 7.0 * (1.0 - oa / 0.7) + 1.0, true)
	var pop := 0.26 * exp(-7.0 * o) * cos(19.0 * o)
	elipse(pe, 0.38 * tam, 0.07 * tam, Color(0, 0, 0, 0.4 * some))
	draw_set_transform_matrix(Transform2D(0.0, Vector2(1.0 - 0.5 * pop, 1.0 + pop), 0.0, pe))
	draw_texture_rect(_t("ui/bau_aberto"), Rect2(-tam / 2, -tam * 0.892, tam, tam), false, Color(1, 1, 1, some))
	draw_set_transform(Vector2.ZERO)
	# fonte de moedas: saem da boca em arco, caem e somem
	for qm in 34:
		var tm := o - qm * 0.035
		if tm <= 0.0 or tm > 1.5: continue
		var sem := fposmod(qm * 0.618034, 1.0)
		var vel := Vector2((sem - 0.5) * tam * 2.6, -tam * (2.3 + 1.2 * fposmod(qm * 0.377, 1.0)))
		var pm := boca + vel * tm + Vector2(0, tam * 3.4) * tm * tm
		var am := clampf((1.5 - tm) / 0.3, 0, 1) * some
		moeda_menu(pm, 9.0 + 6.0 * fposmod(qm * 0.23, 1.0), am, 1.0 + sem)
		var glint := maxf(0.0, sin(tv * 9.0 + qm * 2.1))      # a moeda rebrilha quando vira para a luz
		if glint > 0.7: luz(pm, 16.0 * glint, Color(1, 0.95, 0.7, am * (glint - 0.7) * 3.0))
	for qe in 12:      # estrelinhas piscando em volta
		var ae := qe * TAU / 12.0 + tv * 0.3
		var re := tam * (0.75 + 0.35 * fposmod(qe * 0.618, 1.0))
		var pe2 := boca + Vector2(cos(ae), sin(ae) * 0.8) * re
		var be := maxf(0.0, sin(tv * 4.0 + qe * 1.9)) * some * sobe
		draw_line(pe2 - Vector2(9, 0) * be, pe2 + Vector2(9, 0) * be, Color(1, 1, 0.85, be), 2.0)
		draw_line(pe2 - Vector2(0, 9) * be, pe2 + Vector2(0, 9) * be, Color(1, 1, 0.85, be), 2.0)
	if o < 0.2: draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 1, 0.9, 0.55 * (1.0 - o / 0.2)))      # o clarão da tampa
	var conta := clampf(o / 0.7, 0, 1)
	var ep := clampf(o / 0.18, 0, 1)
	escreve("Baú do dia", Vector2(vs.x / 2, c.y - tam * 0.95), 34, Color(Color("#fff1b0"), some), true, true)
	escreve_em("+%d" % roundi(perfil.BAU_DIARIO * (1.0 - pow(1.0 - conta, 2))), c + Vector2(0, tam * 0.62), 64, Color(Color("#ffe27a"), ep * some), (0.5 + 0.5 * ep + 0.5 * sin(ep * PI)) * (1.0 + 0.06 * sin(tv * 6.0)), true)
	moeda_menu(c + Vector2(-92, tam * 0.62), 18.0, ep * some)
	if o > 1.1: escreve("toque para continuar", Vector2(vs.x / 2, c.y + tam * 0.9), 18, Color(1, 1, 1, 0.6 * some * clampf((o - 1.1) / 0.3, 0, 1)), false)
	desenha_estouros_menu()

var missoes_abertas := false
var missoes_t := -9.0
func abre_missoes() -> void:
	missoes_abertas = true; missoes_t = tv; som.toca("clique")

## Painel das missões do dia, por cima do lobby: as três em cartões largos. Qualquer toque fecha.
func desenha_missoes(vs: Vector2, lista: Array) -> void:
	var a := clampf((tv - missoes_t) / 0.18, 0, 1)
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.01, 0.01, 0.04, 0.72 * a))
	var alt_c := 124.0
	var pn := Rect2(16, vs.y / 2 - (150 + lista.size() * (alt_c + 12)) / 2.0 + (1.0 - a) * 40.0, vs.x - 32, 150 + lista.size() * (alt_c + 12))
	painel_pintado(pn.grow(10), Color(0.08, 0.11, 0.2, 0.98))
	degrade(pn.grow(-6), Color(0.14, 0.3, 0.55, 0.5), Color(0.14, 0.3, 0.55, 0.0))
	verniz(pn, 22.0, Color("#8fdcff"))
	raios_menu(Vector2(vs.x / 2, pn.position.y + 44), 170, Color(0.5, 0.8, 1.0, 0.16), tv * 0.2)
	escreve("Missões de hoje", Vector2(vs.x / 2, pn.position.y + 44), 40, Color("#fff1d0"), true, true)
	if lista.all(func(m): return m.ok): escreve("Todas cumpridas! Novas em " + novas_missoes_em(), Vector2(vs.x / 2, pn.position.y + 84), 19, Color("#9dffb0"), false)
	else: escreve("+%d moedas cada · novas em %s" % [perfil.MISSAO_PREMIO, novas_missoes_em()], Vector2(vs.x / 2, pn.position.y + 84), 19, Color(0.89, 0.94, 0.9, 0.9), false)
	for i in lista.size(): cartao_missao(Rect2(pn.position.x + 16, pn.position.y + 106 + i * (alt_c + 12), pn.size.x - 32, alt_c), lista[i], i)
	escreve("toque para fechar", Vector2(vs.x / 2, pn.end.y - 20), 16, Color(1, 1, 1, 0.55), false)
	botoes = [{"r": Rect2(Vector2.ZERO, vs), "f": func(): missoes_abertas = false; som.toca("clique")}]

## Vai para a partida pela fenda. Com o baralho incompleto não há partida: comeca() leva direto para a tela de baralho.
func batalha() -> void:
	if perfil.baralho.size() != 8: comeca(); return
	if tela != "fim": solta_imagens()      # na revanche o painel do fim ainda desenha o vale: quem limpa é o prepara_imagens, com a fenda fechada
	pela_fenda(comeca)

## Solta da memória da placa a arte das cartas que não estão no seu baralho (a grade e as ligas já guardam cada carta pronta numa
## imagem pequena), as feras grandes que nem o seu time nem o rival do palco usam e o vale da partida que acabou. Se fizerem falta, voltam.
## Sem partida no meio é só uma troca de aba do lobby: o totem, o Coração e a fera de costas que o Guia mostra (1 MB) ficam, em vez de
## voltarem do disco a cada visita.
func solta_imagens() -> void:
	var fica: Array = perfil.baralho + [D.RIVAIS[rival_ver].baralho.filter(func(k): return not D.carta(k).feitico)[0]]
	var da_partida := p != null
	for k: String in tex.keys():
		if (k.begins_with("cartas/") or k.begins_with("feras/g/")) and not fica.has(k.get_file()): tex.erase(k)
		elif k.begins_with("feras/anim/") or k.begins_with("fundos/") or (da_partida and k.begins_with("estruturas/")): tex.erase(k)
	poses.clear()      # elas seguram as folhas de animação
	for k: String in tex.keys():
		if k.begins_with("ui/bau") or k.begins_with("efeitos/") or (da_partida and k.ends_with("_costas")): tex.erase(k)
	queue_redraw()      # o desenho guardado ainda aponta para as imagens soltas (veja prepara_imagens)
	if p != null and fenda_q > 0.5 and com_linhas:      # voltando para o lobby: as imagens dele abrem juntas, em vez de uma depois da outra
		_pede("palcos/" + D.RIVAIS[premio.get("liberou_i", -1) if premio.get("liberou_i", -1) >= 0 else rival_ver].tema); _pede("marca/logo")
		for k: String in fica:
			if not D.carta(k).feitico: _pede(arte_fera(k))

## Joga fora a imagem pronta de um lugar que não vai mais aparecer (a carta grande das festas ocupa mais de 1 MB).
func solta_lugar(lugar: String) -> void:
	if _lugares.has(lugar):
		_lugares[lugar].vp.queue_free()
		_lugares.erase(lugar)

## Missão do dia: nome, o que fazer, a barra que enche até onde a última partida levou e o selo quando está paga.
const MISSAO_ICONE := {"vitoria": "trofeu", "seguidas": "trofeu", "partidas": "trofeu", "intacto": "liga1", "totens": "ocaso", "dano": "ocaso", "coracao": "ocaso", "forte": "luar",
	"avalanche": "baralho", "cartas": "baralho", "todas": "baralho", "caras": "essencia", "feiticos": "essencia"}
func cartao_missao(r: Rect2, m: Dictionary, i: int) -> void:
	var meta: int = perfil.MISSOES[m.k]
	var nome: String = "missao " + m.k
	var andou := conta_menu(nome, float(m.prog), 0.7 + i * 0.25, 0.8)
	var feita: bool = m.ok and andou >= meta - 0.01
	var d: float = tv - contas_menu[nome].t0 - contas_menu[nome].dur * 0.9      # há quanto tempo a barra encheu
	var pop := exp(-6.0 * d) * sin(minf(d * 14.0, PI)) if feita and d > 0.0 and d < 1.2 else 0.0
	if pop > 0.01: r = r.grow(5.0 * pop)
	var verde := Color("#9dffb0")
	var cor_m: Color = D.COR[m.el] if m.get("el") != null else Color("#b77cff")
	# a placa pintada: a face de pedra recebe a cor da missão (verde quando cumprida) e a moldura dourada vai por cima
	var face := cor_m.darkened(0.6).lerp(Color(0.13, 0.4, 0.24), 0.8 if feita else 0.0).lerp(Color(0.5, 0.9, 0.6), pop)
	peca_larga(_t("ui/cartao_face"), r, 0.1, face)
	degrade(Rect2(r.position.x + 14, r.position.y + 12, r.size.x - 28, r.size.y * 0.4), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.0))
	peca_larga(_t("ui/cartao_aro"), r, 0.1, Color(0.8, 1.0, 0.8) if feita else Color.WHITE)
	if feita: lustro(r.grow(-10), fmod(tv - i * 0.3, 3.5) / 0.7, 0.14, 60.0)
	# o medalhão da missão, à esquerda: o elemento, o rosto do rival ou o desenho do que ela pede
	var md := r.size.y - 34.0
	var cm := Vector2(r.position.x + 30 + md / 2, r.get_center().y)
	draw_texture_rect(_t("ui/medalha"), Rect2(cm - Vector2(md, md) / 2, Vector2(md, md)), false)
	if m.get("el") != null: glifo(m.el, cm, md * 0.42, D.COR[m.el].lightened(0.3))
	elif m.has("rv"): rosto_fera(D.rival_de(m.rv).baralho.filter(func(k): return not D.carta(k).feitico)[0], cm, md * 0.5)
	elif m.k == "voa": rosto_fera("zunivolt", cm, md * 0.5)
	elif MISSAO_ICONE.has(m.k): icone(MISSAO_ICONE[m.k], cm, md * 0.52)
	if feita:      # o selo de cumprida, no canto do medalhão
		var cs := cm + Vector2(md, md) * 0.3
		bola(cs, 14, Color("#08090c")); bola(cs, 12, Color("#2fae62"))
		visto(cs, 0.85, Color.WHITE)
	var x0 := cm.x + md / 2 + 12
	var x1 := r.end.x - 38      # as pontas da moldura entram um pouco na placa
	# o prêmio, no canto de cima: a moeda e quanto vale
	var pr := Rect2(x1 - 78, r.position.y + 15, 86, 28)
	caixa_lisa(pr, Color(0.1, 0.32, 0.18, 0.9) if feita else Color(0, 0, 0, 0.42), 14)
	moeda_menu(Vector2(pr.position.x + 16, pr.get_center().y), 8.5)
	linha_txt(fonte, Vector2(pr.position.x + 30, pr.position.y + 21), "+%d" % perfil.MISSAO_PREMIO, 18, verde if feita else Color("#ffe9a8"))
	linha_txt(fonte, Vector2(x0, r.position.y + 36), perfil.nome_missao(m), 21, verde if feita else Color("#ffd54f"), pr.position.x - 8 - x0)
	var txt: String = perfil.texto_missao(m)
	var area := Vector2(x1 - x0, r.size.y - 88)
	var tam := letra_que_cabe(fonte_texto, txt, area, 19, 14)
	texto_quebrado(Vector2(x0, r.position.y + 44 + tam * 0.9), txt, area.x, tam, Color(1, 1, 1, 0.7 if feita else 0.95))
	var num: String = "Cumprida!" if feita else "%s/%s" % [Perfil.milhar(floori(andou + 0.01)), Perfil.milhar(meta)]
	var nw := fonte.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	linha_txt(fonte, Vector2(x1 - nw, r.end.y - 22), num, 17, verde if feita else Color(1, 1, 1, 0.9))
	barra_pintada(Rect2(x0, r.end.y - 37, x1 - x0 - nw - 10, 17), andou / meta, verde if feita else Color("#ffd54f"))

## Maior letra, de cima para baixo até o mínimo, com que o texto quebrado em linhas cabe na área. A conta fica guardada: só muda com o texto
## ou com a tela.
var _cabe := {}
func letra_que_cabe(f: Font, txt: String, area: Vector2, maior: int, menor: int) -> int:
	var k := [txt, area, maior, f == fonte]
	if _cabe.has(k): return _cabe[k]
	if _cabe.size() > 120: _cabe.clear()      # a janela mudou de tamanho muitas vezes
	var tam := maior
	while tam > menor and f.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, area.x, tam).y > area.y + 1.0: tam -= 1
	_cabe[k] = tam
	return tam

## Onde ficam os olhos na imagem de 256 px (medido pela diferença entre a imagem normal e a _pisca). A _pisca da Coralina saiu igual à
## normal: para ela a pálpebra é desenhada aqui. O Dentuço, o Faiscol e o Zangão não piscam mesmo.
const PALPEBRAS := {"coralina": [[Rect2(63, 93, 25, 32), Color("#f29dbb")], [Rect2(124, 100, 28, 32), Color("#fcabc9")]]}
const OLHOS := {"bolhinha": Rect2(85, 150, 52, 30), "bolhuda": Rect2(85, 148, 52, 30), "cascudo": Rect2(51, 147, 52, 18), "cinzalada": Rect2(79, 175, 57, 25),
	"cogulinhos": Rect2(86, 138, 50, 31), "cogumago": Rect2(100, 167, 35, 20), "colmeia": Rect2(91, 161, 42, 25), "espinheiro": Rect2(105, 142, 33, 16),
	"fagulhas": Rect2(95, 150, 40, 28), "fornalha": Rect2(95, 125, 43, 25), "javabrasa": Rect2(86, 118, 45, 21), "nevasco": Rect2(94, 127, 35, 14),
	"orvalha": Rect2(70, 104, 74, 41), "pedregao": Rect2(90, 109, 54, 32), "rolapedra": Rect2(78, 164, 53, 22), "zunivolt": Rect2(91, 140, 49, 27)}
var cutucada := {"k": "", "t": -9.0}       # a última fera tocada no lobby ("rival" para a do rival) e a hora
func cutuca_fera(quem: String, k: String) -> void:
	cutucada = {"k": quem, "t": tv}
	som.toca("pulo")
	som.toca("chama", D.carta(k).el)

## Pulinho de 0 a 1: agacha, estica na subida e amassa ao pousar. x: altura, y: largura do corpo, z: altura do corpo.
const PULO_T := [0.0, 0.11, 0.19, 0.46, 0.72, 0.80, 0.90, 1.0]
const PULO_Y := [0.0, -0.11, 0.09, 0.0, 0.07, -0.14, 0.03, 0.0]
func pulo_lobby(q: float) -> Vector3:
	var i := 1
	while i < 7 and q > PULO_T[i]: i += 1
	var e := lerpf(PULO_Y[i - 1], PULO_Y[i], smoothstep(PULO_T[i - 1], PULO_T[i], q))
	var ar := clampf((q - 0.17) / 0.57, 0.0, 1.0)
	return Vector3(4.0 * ar * (1.0 - ar), 1.0 - e * 0.8, 1.0 + e)

## Fera do lobby: respira, pisca e, de vez em quando, dá um pulinho; tocada (salto = a hora do toque), pula alto. pe é onde ela pisa
## e i faz cada uma ter o seu ritmo. As grandes pulam baixo e as que voam pairam.
## A imagem que o lobby usa para a fera: a pintada, recortada da carta, quando existe; senão a 3D grande.
func arte_fera(k: String) -> String:
	return ("feras/p/" if tem_pintada(k) else "feras/g/") + k

var _pintada := {}
func tem_pintada(k: String) -> bool:
	if not _pintada.has(k): _pintada[k] = ResourceLoader.exists("res://arte/feras/p/" + k + ".png")
	return _pintada[k]

func fera_lobby(k: String, pe: Vector2, alt: float, i: int, mod := Color.WHITE, salto := -9.0, pisca := true, forca := 1.0) -> void:
	var c := D.carta(k)
	var leve := clampf(1.3 - c.r, 0.5, 0.95)
	var resp := sin(tv * 2.3 + i * 1.7)
	var pq := Vector3(0, 1.0 - 0.012 * resp, 1.0 + 0.017 * resp)
	var gira := 0.0
	var u := (tv - salto) / 0.72
	if u < 1.0:
		pq = pulo_lobby(u)
		pq.x *= alt * 0.42 * leve * forca
		gira = sin(clampf((u - 0.17) / 0.57, 0, 1) * TAU) * 0.13 * forca * (1.0 if i % 2 == 0 else -1.0)
	elif c.voa:
		pq.x = alt * (0.07 + 0.035 * sin(tv * 2.7 + i * 1.3))
		gira = sin(tv * 1.9 + i) * 0.04
	else:
		var ciclo := 3.3 + 1.7 * fposmod(i * 0.618, 1.0)
		u = fposmod(tv + i * 1.37, ciclo) / 0.62
		if u < 1.0 and tv - salto > 2.2:      # logo depois de um toque ela descansa
			pq = pulo_lobby(u)
			pq.x *= alt * 0.13 * leve
	var perto := 1.0 - 0.35 * clampf(pq.x / (alt * 0.4), 0, 1)      # no alto, a sombra encolhe e clareia
	elipse(pe - Vector2(0, alt * 0.035), alt * 0.41 * perto, alt * 0.1 * perto, Color(0.02, 0.05, 0.05, 0.42 * perto * mod.a))
	draw_set_transform(pe - Vector2(0, pq.x), gira + (sin(tv * 1.4 + i * 2.0) * 0.022 if tem_pintada(k) else 0.0), Vector2(pq.y, pq.z))
	if tem_pintada(k):      # a fera recortada da arte da carta (arte/feras/p), em pé no mesmo lugar: balança de leve, com um clarão do elemento atrás
		var tp := _t("feras/p/" + k)
		var tz := tp.get_size()
		var kp := alt * 1.1 / maxf(tz.y, tz.x * 0.78)
		if mod.r > 0.5: brilho_menu(Vector2(0, -tz.y * kp * 0.5), tz.y * kp * 0.72, Color(D.COR[c.el].lightened(0.2), (0.2 + 0.07 * sin(tv * 2.0 + i)) * mod.a))
		draw_texture_rect(tp, Rect2(-tz.x * kp / 2, -tz.y * kp, tz.x * kp, tz.y * kp), false, mod)
		draw_set_transform(Vector2.ZERO)
		return
	var meio := Vector2(0, -alt * 0.48)
	rosto_fera("g/" + k, meio, alt, mod)
	# olhos fechados por um instante (às vezes duas vezes seguidas): só a faixa dos olhos troca, o resto da imagem fica nítido
	var f := tv * 0.29 + i * 0.618
	var z := fmod(f, 1.0)
	if pisca and (z > 0.962 or (z > 0.9 and z < 0.93 and int(f) % 3 == 0)):
		var usada: Rect2 = Medidas.USADA[k]
		var g: Rect2 = Medidas.USADA["g/" + k]
		var cabe := Vector2(alt * g.size.x / g.size.y, alt)
		if OLHOS.has(k):
			var o: Rect2 = OLHOS[k]
			draw_texture_rect_region(_t("feras/" + k + "_pisca"), Rect2(meio - cabe / 2 + (o.position - usada.position) / usada.size * cabe, o.size / usada.size * cabe), o, mod)
		for q: Array in PALPEBRAS.get(k, []):
			var co: Vector2 = meio - cabe / 2 + (q[0].get_center() - usada.position) / usada.size * cabe
			var ro: Vector2 = q[0].size / usada.size * cabe / 2
			disco(co, ro.x, ro.y, Color(q[1], mod.a))
			disco(co + Vector2(0, ro.y * 0.3), ro.x * 0.85, ro.y * 0.13, Color(0.2, 0.08, 0.13, mod.a))
	draw_set_transform(Vector2.ZERO)

## O nome da fera tocada, numa plaquinha em cima dela.
func placa_fera(k: String, topo: Vector2, d: float, vs: Vector2) -> void:
	if d > 1.9: return
	var c := D.carta(k)
	var cor: Color = D.COR[c.el]
	var w := fonte.get_string_size(c.nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 52
	var e := clampf(d / 0.2, 0, 1)
	var s := (0.5 + 0.5 * e + 0.2 * sin(e * PI)) * (1.0 - smoothstep(1.7, 1.9, d))
	var onde := Vector2(clampf(topo.x, w / 2 + 8, vs.x - w / 2 - 8), topo.y - 26 - 26 * sin(clampf(d / 0.72, 0, 1) * PI))
	draw_set_transform(onde, 0.0, Vector2(s, s))
	caixa_lisa(Rect2(-w / 2 - 2, -18, w + 4, 36), Color(cor, 0.95), 18)
	caixa_lisa(Rect2(-w / 2, -16, w, 32), Color(0.05, 0.07, 0.09, 0.96), 16)
	glifo(c.el, Vector2(-w / 2 + 19, 0), 18, cor)
	escreve(c.nome, Vector2(12, -1), 18, Color("#fff6d8"), false)
	draw_set_transform(Vector2.ZERO)

## Ar da arena no palco do lobby: vaga-lumes e folhas no vale, brasas no vulcão, bruma e esporos no pântano, neve no pico.
## Nada fica guardado: a posição de cada uma sai da hora e do número dela. frente: as que passam na frente da fera do rival.
## Primeiro todos os brilhos, depois todos os pontos: cada troca de imagem é um desenho a mais para a placa.
func clima_lobby(vs: Vector2, tema: String, a: float, frente: bool) -> void:
	var y0 := 92.0
	var h := vs.y * 0.74 - y0
	match tema:
		"vale":
			for ponto in 2: for i in 13:
				if (i % 3 == 0) != frente: continue
				var pos := Vector2(vs.x * fposmod(0.1 + i * 0.618, 1.0) + 46 * sin(tv * (0.35 + 0.05 * (i % 5)) + i * 2.1),
					y0 + h * (0.42 + 0.55 * fposmod(i * 0.377, 1.0)) + 30 * sin(tv * (0.5 + 0.07 * (i % 4)) + i))
				var br := pow(0.5 + 0.5 * sin(tv * (1.3 + 0.2 * (i % 3)) + i * 1.9), 2.0) * a
				if ponto == 0: brilho_menu(pos, 30, Color(0.92, 1.0, 0.4, 0.75 * br))
				else: bola(pos, 3.4, Color(1.0, 1.0, 0.82, br))
			for i in 7:      # folhas caindo de lado
				if (i % 2 == 0) != frente: continue
				var t := fposmod(tv * (0.05 + 0.012 * (i % 3)) + i * 0.37, 1.0)
				var pos := Vector2(vs.x * fposmod(0.25 + i * 0.618, 1.0) + 70 * sin(tv * 0.9 + i * 2.0) - 60 * t, y0 + h * t)
				draw_set_transform(pos, tv * (0.8 + 0.2 * (i % 3)) + i, Vector2(1.0, 0.25 + 0.35 * absf(sin(tv * 1.7 + i))))
				bola(Vector2.ZERO, 10.0, Color(Color("#b9e667") if i % 3 else Color("#f0c14e"), 0.95 * a * sin(t * PI)))
			draw_set_transform(Vector2.ZERO)
		"vulcao":
			for ponto in 2: for i in 24:
				if (i % 3 == 0) != frente: continue
				var t := fposmod(tv * (0.1 + 0.03 * (i % 4)) + i * 0.2718, 1.0)
				var pos := Vector2(vs.x * fposmod(i * 0.618, 1.0) + 26 * sin(tv * 1.6 + i * 2.3) * (0.4 + t), y0 + h * (1.0 - t * 0.92))
				var al := sin(t * PI) * (0.65 + 0.35 * sin(tv * 13 + i * 5)) * a
				if ponto == 0 and i % 2 == 0: brilho_menu(pos, 28, Color(1.0, 0.42, 0.12, 0.65 * al))
				elif ponto == 1: bola(pos, 2.4 + 0.8 * (i % 4), Color(Color("#ffe08a").lerp(Color("#ff5a2a"), t), al))
		"pantano":
			if not frente:
				for i in 5:      # bancos de bruma rasteira
					var w := 300.0 + 40 * i
					var x := lerpf(-w, vs.x + w, fposmod(tv * (0.016 + 0.004 * (i % 3)) + i * 0.27, 1.0))
					brilho_menu(Vector2(x, vs.y * (0.37 + 0.075 * i) + 8 * sin(tv * 0.5 + i)), w, Color(0.76, 0.93, 0.91, 0.5 * a), 0.24)
			for ponto in 2: for i in 15:
				if (i % 3 == 0) != frente: continue
				var t := fposmod(tv * (0.04 + 0.012 * (i % 4)) + i * 0.377, 1.0)
				var pos := Vector2(vs.x * fposmod(i * 0.618, 1.0) + 34 * sin(tv * 0.8 + i * 1.7), y0 + h * (1.0 - t * 0.8))
				var al := sin(t * PI) * a
				if ponto == 0: brilho_menu(pos, 24, Color(0.72, 1.0, 0.45, 0.6 * al))
				else: bola(pos, 2.8 + 0.8 * (i % 3), Color(0.88, 1.0, 0.68, 0.95 * al))
		"neve":
			for i in 34:
				if (i % 3 == 0) != frente: continue
				var t := fposmod(tv * (0.07 + 0.022 * (i % 4)) + i * 0.618, 1.0)
				var pos := Vector2(fposmod(vs.x * fposmod(i * 0.377, 1.0) + 34 * sin(tv * 0.8 + i) - 70 * t, vs.x), y0 + h * t)
				if frente: brilho_menu(pos, 12.0 + 3.0 * (i % 4), Color(1, 1, 1, (1.0 - 0.4 * t) * a))      # os flocos de perto passam desfocados
				else: bola(pos, 2.4 + 0.9 * (i % 4), Color(1, 1, 1, (1.0 - 0.4 * t) * a))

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
		var em_botao := botoes.any(func(b): return not b.has("fera") and b.r.has_point(ev.position))      # nas feras dá para tocar e também arrastar
		palco_t = tv if palco_r.has_point(ev.position) and not em_botao else -9.0
		palco_de = ev.position
	elif palco_t > -9.0:
		var d: Vector2 = ev.position - palco_de
		var rapido := tv - palco_t < 1.5 and not fenda_fecha      # já indo para a partida: o rival não troca mais
		palco_t = -9.0
		if rapido and absf(d.x) > 60 and absf(d.x) > absf(d.y):
			ve_rival(clampi(rival_ver + (1 if d.x < 0 else -1), 0, D.RIVAIS.size() - 1))

func liga_cor() -> Color:
	return Color(perfil.LIGAS[perfil.liga_de(perfil.trofeus)][2])

## Escudo da liga, com a pata no meio; a letra só diz qual é. base: o tamanho normal dele quando t está crescendo numa animação; a letra acompanha pela
## transformação (um tamanho de letra novo por quadro guardava 60 MB de folhas de letras na subida de liga).
func escudo(c: Vector2, t: float, cor: Color, letra: String, base := 0.0) -> void:
	var i: int = "BPOCL".find(letra) if letra != "" else perfil.liga_de(perfil.trofeus)
	var apagado := cor.s < 0.12 and cor.v < 0.45      # liga que ainda falta: o escudo dela em sombra
	icone("liga%d" % maxi(i, 0), c, 3.6 * t, Color(0.36, 0.4, 0.42, cor.a) if apagado else Color(1, 1, 1, cor.a))


## Barra do alto do lobby: escudo da liga, troféus rumo à próxima liga, moedas e a engrenagem dos ajustes (som, vibração, placar).
## Tocar na liga abre o caminho das ligas; tocar nas moedas abre a melhoria de cartas.
var topo_liga := -1              # a liga que o escudo do alto mostra: muda quando a barra enche na volta da partida
var topo_liga_t := -9.0
func desenha_topo(vs: Vector2) -> void:
	var y0 := rec_c
	draw_rect(Rect2(0, 0, vs.x, BARRA - 8), Color(0.03, 0.05, 0.14))      # por baixo da peça (e o recorte da câmera, acima dela)
	draw_rect(Rect2(0, BARRA - 2, vs.x, 7), Color(0, 0, 0, 0.3))
	peca_larga(_t("ui/barra_topo"), Rect2(-18, y0 - 8, vs.x + 36, 102), 0.13)      # a barra pintada: esmalte azul, moldura dourada e uma pedra embaixo, no meio
	lustro(Rect2(0, BARRA - 8, vs.x, 6), fmod(tv + 2.0, 4.0) / 1.2, 0.7, 120.0)
	# na volta da partida os troféus correm de onde estavam até agora
	var tr := conta_menu("trofeus", perfil.trofeus, 0.5, 1.1)
	var ct: Dictionary = contas_menu.trofeus
	var li: int = perfil.liga_de(roundi(tr))
	if li != topo_liga:
		if topo_liga >= 0 and li > topo_liga: topo_liga_t = tv
		topo_liga = li
	var liga: Array = perfil.LIGAS[li]
	var bw := vs.x * 0.36
	var lr := Rect2(8, y0 + 8, 84 + bw - 8, 72)
	if not toque and lr.has_point(mouse) and tela != "ligas":
		caixa(lr, Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.12), 1, 14, false)
	var dl := tv - topo_liga_t      # liga nova: o escudo salta com um clarão
	if dl < 1.2: brilho_menu(Vector2(46, y0 + 44), 78, Color(Color(liga[2]), 0.8 * (1.0 - dl / 1.2)))
	escudo(Vector2(46, y0 + 44), 24 * (1.0 + 0.45 * exp(-5.0 * dl) * cos(13.0 * dl)), Color(liga[2]), liga[1].left(1), 24.0)
	linha_txt(fonte, Vector2(84, y0 + 33), "Liga " + liga[1], 25, Color(liga[2]))
	var r := Rect2(84, y0 + 44, bw, 28)
	if li + 1 < perfil.LIGAS.size():
		var de: int = liga[0]
		var ate: int = perfil.LIGAS[li + 1][0]
		var q := clampf((tr - de) / (ate - de), 0, 1)
		barra_pintada(r.grow(2), maxf(q, 28.0 / r.size.x) if q > 0 else 0.0, Color(liga[2]))
		var dc: float = tv - ct.t0
		if dc > 0.0 and dc < ct.dur + 0.3: brilho_menu(Vector2(r.position.x + maxf(28, r.size.x * q), r.get_center().y), 26, Color(1, 1, 1, 0.75 * (1.0 - smoothstep(ct.dur, ct.dur + 0.3, dc))))      # a ponta da barra brilha enquanto anda
		escreve("%s / %s" % [Perfil.milhar(roundi(tr)), Perfil.milhar(ate)], r.get_center() + Vector2(11, -1), 18, Color.WHITE)
	else:
		barra_pintada(r.grow(2), 0.0, Color(liga[2]))
		escreve(Perfil.milhar(roundi(tr)) + " · liga máxima", r.get_center() + Vector2(13, -1), 18, Color.WHITE)
	taca(r.position + Vector2(18, 14), 0.9, Color.WHITE)
	quanto_mudou(ct, Vector2(r.end.x + 30, r.get_center().y), Color("#cfe6ec"))
	botoes.append({"r": lr, "f": vai_aba.bind("ligas")})
	var mr := Rect2(vs.x - 220, y0 + 22, 136, 44)
	pilula_moedas(mr, 0.5)
	quanto_mudou(contas_menu.moedas, Vector2(mr.get_center().x + 14, mr.end.y + 13), Color("#ffd54f"))
	var ya := maxf(0.0, y0 - 10)
	botoes.append({"r": Rect2(mr.position.x - 8, ya, mr.size.x + 8, BARRA - ya), "f": abre_melhora})      # a altura toda da barra responde ao dedo
	var sr := Rect2(vs.x - 72, y0 + 18, 60, 52)
	var sm := botao_vivo(sr, "", abre_ajustes, Color("#203432"))
	botoes.append({"r": Rect2(vs.x - 84, ya, 84, BARRA - ya), "f": abre_ajustes})
	engrenagem(sr.get_center() + Vector2(0, -3 if sm > 0.95 else 0), 15.0 * sm, Color.WHITE)
	# a tecla M troca o som sem abrir os ajustes: o nome do modo aparece um instante embaixo do botão (o desligado não faz barulho para avisar)
	var da := tv - audio_t
	if da < 1.4 and not ajustes:
		var a := clampf(minf(da * 10.0, (1.4 - da) * 5.0), 0, 1)
		var pr := Rect2(vs.x - 198, BARRA + 6, 186, 34)
		draw_colored_polygon(PackedVector2Array([Vector2(sr.get_center().x - 7, pr.position.y + 1), Vector2(sr.get_center().x, pr.position.y - 6), Vector2(sr.get_center().x + 7, pr.position.y + 1)]), Color(0.03, 0.06, 0.06, 0.95 * a))
		caixa(pr, Color(0.03, 0.06, 0.06, 0.95 * a), Color(1, 1, 1, 0.22 * a), 1, 17, false)
		escreve(nome_audio(), pr.get_center(), 18, Color(1, 1, 1, a), false)

## Engrenagem dos ajustes.
func engrenagem(c: Vector2, t: float, cor: Color) -> void:
	icone("engrenagem", c, 3.0 * t, cor)


# ---------- ajustes ----------
## Painel dos ajustes, por cima do lobby, das Ligas e do Como jogar: som, vibração (só no celular), o seu placar e a versão.
var ajustes := false
var ajustes_t := -9.0            # quando abriu
func abre_ajustes() -> void:
	ajustes = true
	ajustes_t = tv
	som.toca("clique")

func fecha_ajustes() -> void:
	ajustes = false
	som.toca("clique")

func desenha_ajustes(vs: Vector2) -> void:
	if not ajustes: return
	var e := passa_e_volta((tv - ajustes_t) / 0.22)
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.62 * minf(1.0, e)))
	var com_vibra := pode_vibrar()
	var alt := 624.0 + (136.0 if com_vibra else 0.0)
	var pn := Rect2(vs.x / 2 - 310, vs.y / 2 - alt / 2, 620, alt)
	base_menu = Transform2D(0.0, Vector2(e, e), 0.0, pn.get_center()) * Transform2D(0.0, -pn.get_center())      # cresce em volta do meio; o toque já vale no lugar final
	draw_set_transform_matrix(base_menu)
	botoes = [{"r": Rect2(Vector2.ZERO, vs), "f": fecha_ajustes}, {"r": pn, "f": func(): pass, "mudo": true}]      # tocar fora fecha
	painel_pintado(pn.grow(10), Color(0.1, 0.085, 0.19, 0.98))
	degrade(pn.grow(-6), Color(0.3, 0.16, 0.55, 0.45), Color(0.3, 0.16, 0.55, 0.0))
	verniz(pn, 22.0)
	raios_menu(Vector2(vs.x / 2, pn.position.y + 52), 150, Color(0.75, 0.5, 1.0, 0.16), tv * 0.2)
	escreve("Ajustes", Vector2(vs.x / 2, pn.position.y + 52), 46, Color("#fff1d0"), true, true)
	var y := pn.position.y + 104
	y = opcoes_ajuste("Som", ["Desligado", "Sem música", "Com música"], perfil.audio, poe_audio, pn, y)
	if com_vibra: y = opcoes_ajuste("Vibração", ["Desligada", "Ligada"], int(perfil.vibrar), func(i): poe_vibrar(i == 1), pn, y)
	y = opcoes_ajuste("Efeitos", ["Automático", "Leves"], int(perfil.leve), func(i): poe_leve(i == 1), pn, y)
	escreve("Leves: menos brilho e faíscas, para aparelho que engasga." if perfil.leve else "Automático: o jogo corta enfeites sozinho se ficar lento.", Vector2(vs.x / 2, y - 8), 17, Color(0.89, 0.94, 0.9, 0.7), false)
	y += 18
	draw_rect(Rect2(pn.position.x + 32, y + 6, pn.size.x - 64, 2), Color(1, 1, 1, 0.1))
	escreve("Suas partidas", Vector2(vs.x / 2, y + 34), 19, Color(0.89, 0.94, 0.9, 0.7), false)
	escreve("%s · %s · %s" % [plural(perfil.v, "vitória", "vitórias"), plural(perfil.d, "derrota", "derrotas"), plural(perfil.e, "empate", "empates")], Vector2(vs.x / 2, y + 64), 23, Color.WHITE, false)
	escreve(versao, Vector2(vs.x / 2, y + 96), 17, Color(1, 1, 1, 0.5), false)
	botao_vivo(Rect2(vs.x / 2 - 150, pn.end.y - 102, 300, 78), "Fechar", fecha_ajustes, Color("#2f8a5a"), 25)
	base_menu = Transform2D.IDENTITY
	draw_set_transform_matrix(base_menu)

## Uma linha dos ajustes: o nome e as escolhas lado a lado, a que vale acesa. Devolve a altura da próxima linha.
func opcoes_ajuste(nome: String, l: Array, vale: int, f: Callable, pn: Rect2, y: float) -> float:
	escreve(nome, Vector2(pn.get_center().x, y + 12), 22, Color("#ffd54f"), false)
	var w := (pn.size.x - 56 - (l.size() - 1) * 10) / l.size()
	for i in l.size():
		var r := Rect2(pn.position.x + 28 + i * (w + 10), y + 32, w, 78)
		botao_vivo(r, l[i], f.bind(i), Color("#2f8a5a") if i == vale else Color("#262338"), 21)
		if i == vale: contorno(r.grow(2), Color("#9dffb0", 0.9), 3, 16)
	return y + 136

## Pílula das moedas (barra do alto e tela de baralho): o número corre até o valor novo, aos pulinhos e tilintando quando sobe.
var tilim_t := -9.0
func pilula_moedas(mr: Rect2, espera: float) -> void:
	var v := roundi(conta_menu("moedas", perfil.moedas, espera, 0.9))
	var q: Dictionary = contas_menu.moedas
	var d: float = tv - q.t0
	var corre: bool = d > 0.0 and d < q.dur
	if corre and q.ate > q.de and tv - tilim_t > 0.11:
		tilim_t = tv
		som.toca("tilim%d" % clampi(1 + int(d / q.dur * 5.0), 1, 5))
	var pula: float = absf(sin(d * 24.0)) * (1.0 - d / q.dur) if corre else 0.0
	var s := mola_menu(mr) * (1.0 + 0.05 * pula)
	var m2 := Rect2(mr.get_center() - mr.size * s / 2, mr.size * s)
	peca_larga(_t("ui/capsula"), m2, 0.1, Color(1.35, 1.35, 1.35) if not toque and mr.has_point(mouse) else Color.WHITE)
	moeda_menu(m2.position + Vector2(23, mr.size.y / 2) * s, 12.5 * (1.0 + 0.3 * pula))
	escreve_em(Perfil.milhar(v), m2.position + Vector2(38 + (mr.size.x - 48) / 2, mr.size.y / 2) * s, 22 if v < 100000 else 19, Color("#fff3c4"), s)

## Barra de progresso pintada: a cápsula azul de aro dourado e, dentro, o enchimento na cor pedida com um brilho em cima.
func barra_pintada(r: Rect2, q: float, cor: Color) -> void:
	peca_larga(_t("ui/capsula"), r, 0.1)
	if q <= 0.0: return
	var d := r.grow(-maxf(2.0, r.size.y * 0.13))
	var w := maxf(d.size.y, d.size.x * minf(1.0, q))
	var raio := int(d.size.y / 2)
	caixa_lisa(Rect2(d.position, Vector2(w, d.size.y)), cor, raio)
	if w > d.size.y * 1.2 and d.size.y >= 8.0: caixa_lisa(Rect2(d.position + Vector2(d.size.y * 0.35, d.size.y * 0.16), Vector2(w - d.size.y * 0.7, d.size.y * 0.28)), Color(1, 1, 1, 0.32), raio)

## "+150" ou "-20" ao lado de um número que acabou de correr; sobe um pouco e some.
func quanto_mudou(q: Dictionary, c: Vector2, cor: Color) -> void:
	var d: float = tv - q.t0
	var muda := roundi(q.ate - q.de)
	if muda == 0 or d < 0.0 or d > 2.0: return
	var a := clampf(minf(d * 7.0, (2.0 - d) * 3.0), 0, 1)
	escreve(("+" if muda > 0 else "-") + Perfil.milhar(absi(muda)), c + Vector2(0, 6.0 * exp(-7.0 * d)), 17, Color(cor if muda > 0 else Color("#ff8a80"), a))

## Taça dos troféus: bojo, haste, base e duas alças (sem coroa); s = 1 dá uma taça de 23 × 19.
func taca(c: Vector2, s: float, cor: Color) -> void:
	icone("trofeu", c, 31.0 * s, Color(1, 1, 1, cor.a))


## A pílula das moedas leva direto para a melhoria de cartas.
func abre_melhora() -> void:
	abre_baralho()
	if not modo_melhora: alterna_melhora()

var ABAS := 104.0                # cresce com o recorte de baixo (veja mede_recorte)
var aba_x := -1.0                # onde está o destaque da aba ativa (desliza até a aba nova)
var aba_tela := ""               # a última tela que desenhou as abas
var aba_quadro := -9             # o quadro em que as abas foram desenhadas pela última vez
var troca_t := -9.0              # quando a tela mudou
var troca_cheia := false         # veio da partida ou do fim, ou uma das duas é a de baralho (que não tem barra nem abas): troca a tela inteira
var troca_lado := 0              # para que lado se foi (-1 esquerda, 1 direita, 0 vindo da partida)
const ORDEM_TELAS := ["baralho", "menu", "ligas", "guia"]
## Troca de tela dos menus: a nova já aparece, escura, e uma luz a varre a partir do lado para onde se foi, com a beirada macia; entre
## abas, a barra de cima e as abas ficam paradas. Vindo da partida, quem faz a passagem é a fenda; pelo voltar do Android, só clareia.
func varre_tela(vs: Vector2) -> void:
	var e := clampf((tv - troca_t) / 0.26, 0, 1)
	if e >= 1 or (troca_lado == 0 and fenda_q > 0.0): return
	var cor := Color(0.055, 0.09, 0.08)
	var area := Rect2(Vector2.ZERO, vs) if troca_cheia else Rect2(0, BARRA, vs.x, vs.y - ABAS - BARRA)
	if troca_lado == 0:
		draw_rect(area, Color(cor, (1.0 - e) * (1.0 - e))); return
	cor.a = 0.86 * (1.0 - 0.4 * e)
	var g := vs.x * 0.5
	var x := lerpf(-0.2 * vs.x, vs.x, 1.0 - pow(1.0 - e, 2.0))      # quanto da tela nova já clareou
	var limpo := Color(cor, 0.0)
	var b0 := vs.x - x if troca_lado > 0 else x            # a beirada, e de onde ela é toda coberta em diante
	var b1 := b0 - g * troca_lado
	draw_polygon(PackedVector2Array([Vector2(b0, area.position.y), Vector2(b1, area.position.y), Vector2(b1, area.end.y), Vector2(b0, area.end.y)]), PackedColorArray([limpo, cor, cor, limpo]))
	if troca_lado > 0 and b1 > 0: draw_rect(Rect2(0, area.position.y, b1, area.size.y), cor)
	elif troca_lado < 0 and b1 < vs.x: draw_rect(Rect2(b1, area.position.y, vs.x - b1, area.size.y), cor)

## Anota a tela que está sendo desenhada e percebe quando ela mudou.
func nota_tela() -> void:
	var quadro := Engine.get_process_frames()
	var fora := quadro - aba_quadro > 1
	if tela != aba_tela or fora:
		troca_t = tv
		troca_lado = 0 if fora or aba_tela == "" else signi(ORDEM_TELAS.find(tela) - ORDEM_TELAS.find(aba_tela))
		troca_cheia = fora or tela == "baralho" or aba_tela == "baralho"
		aba_tela = tela
		mola_presa = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if troca_cheia: aba_x = -1.0      # chegou de fora das abas: o destaque já começa no lugar
	aba_quadro = quadro

## Abas do lobby: Baralho, Lobby, Ligas e Como jogar. Desenhadas por último, também fazem a troca da tela que acabou de abrir.
func desenha_abas(vs: Vector2) -> void:
	nota_tela()
	var y0 := vs.y - ABAS
	degrade(Rect2(0, y0, vs.x, ABAS + 4), Color("#1d1638"), Color("#0a0714"))
	draw_rect(Rect2(0, y0, vs.x, 3), Color(liga_cor(), 0.85))
	draw_rect(Rect2(0, y0 + 3, vs.x, 1), Color(1, 1, 1, 0.25))
	lustro(Rect2(0, y0, vs.x, 3), fmod(tv, 4.0) / 1.2, 0.9, 120.0)
	var abas := [["Baralho", "baralho"], ["Lobby", "menu"], ["Ligas", "ligas"], ["Como jogar", "guia"]]
	var w := vs.x / abas.size()
	var ha := ABAS - rec_b      # a altura delas sem o recorte de baixo
	var alvo := 0.0
	for i in abas.size():
		if tela == abas[i][1]: alvo = i * w
	aba_x = alvo if aba_x < 0 else lerpf(aba_x, alvo, minf(1.0, get_process_delta_time() * 16.0))
	var ra := Rect2(aba_x + 6, y0 + 4, w - 12, ha - 12)
	draw_texture_rect(_t("ui/aba"), ra.grow_individual(5, 13, 5, 5), false)      # a aba aberta é uma peça pintada: esmalte roxo, moldura dourada e uma pedra no alto
	lustro(ra.grow(-8), fmod(tv + 2.0, 4.5) / 0.9, 0.16, 60.0)
	raios_menu(Vector2(ra.get_center().x, ra.position.y + 26), 52, Color(1.0, 0.92, 0.6, 0.3), tv * 0.5)
	for i in abas.size():
		var ativa: bool = tela == abas[i][1]
		var cel := Rect2(i * w, y0, w, ABAS)      # a aba inteira responde ao toque
		var r := Rect2(i * w + 6, y0 + (4 if ativa else 12), w - 12, ha - (12 if ativa else 22))
		var cor := Color("#fff6d8") if ativa else Color(0.8, 0.86, 0.84, 0.7)
		if not ativa and not toque and cel.has_point(mouse):
			caixa(r, Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.14), 1, 16, false)
			cor = cor.lightened(0.3)
		var c := Vector2(r.get_center().x, r.position.y + 30)
		var dt := tv - (baralho_ganhou if i == 0 and not ativa else troca_t)
		var salta := exp(-6.0 * dt) * sin(minf(dt * 16.0, TAU)) if (ativa or i == 0) and dt < 0.8 else 0.0      # a aba que abriu (ou a Baralho, quando ganha carta) dá um pulinho
		if ativa: brilho_menu(c - Vector2(0, 6), 44, Color(1.0, 0.9, 0.55, 0.3))
		var mexe := sin(tv * 2.6) * 2.5 if ativa else maxf(0.0, sin(tv * 1.1 - i * 1.4) - 0.92) * 40.0      # a ativa balança; as outras dão um pulinho de vez em quando
		icone_aba(abas[i][1], c - Vector2(0, 9.0 * maxf(0.0, salta) + (7.0 if ativa else 0.0) + mexe), Color.WHITE if ativa else Color(0.8, 0.84, 0.86, 0.92), (1.22 if ativa else 1.0) * mola_menu(cel) * (1.0 + 0.16 * salta))
		escreve(abas[i][0], Vector2(c.x, r.end.y - 18), 18, cor, false)
		if i == 0: selo_melhoria(c + Vector2(24, -14))
		var dest: String = abas[i][1]
		botoes.append({"r": cel, "f": vai_aba.bind(dest)})
	varre_tela(vs)
	if tela == "menu" and tv - sair_t < 2.0:      # apertou voltar no lobby: de novo em 2 segundos fecha o jogo
		var a := clampf(minf((tv - sair_t) * 10.0, (2.0 - tv + sair_t) * 5.0), 0, 1)
		var pr := Rect2(vs.x / 2 - 200, y0 - 74, 400, 54)
		caixa(pr, Color(0.03, 0.05, 0.08, 0.96 * a), Color(1, 1, 1, 0.3 * a), 2, 27)
		escreve("Aperte voltar de novo para sair", pr.get_center() + Vector2(0, -1), 21, Color(1, 1, 1, a), false)
	desenha_ajustes(vs)

## Selo verde na aba Baralho: quantas melhorias do seu baralho as suas moedas pagam agora, começando pelas mais baratas.
var selo_n := 0                  # quantas o selo mostrava
var selo_t := -9.0               # quando apareceu ou mudou (ele salta)
func selo_melhoria(c: Vector2) -> void:
	var n := 0
	var resta: int = perfil.moedas
	for nv in range(1, D.NIVEL_MAX):      # o preço só depende do nível: as de nível menor são as mais baratas
		for k in perfil.baralho:
			if perfil.nivel(k) == nv and resta >= perfil.custo_nivel(k):
				resta -= perfil.custo_nivel(k); n += 1
	if n != selo_n:
		if n > selo_n: selo_t = tv + 0.9
		selo_n = n
	if n == 0 or tv < selo_t: return
	var d := tv - selo_t
	var s := minf(1.0, d / 0.12) * (1.0 + 0.5 * exp(-6.0 * d) * cos(16.0 * d))
	var chama := maxf(0.0, sin(tv * 2.0) - 0.8) * 5.0      # chama a atenção de tempos em tempos
	c.y -= 4.0 * chama
	bola(c, 13.5 * s, Color("#0b1a12"))
	bola(c, 11.5 * s, Color("#2fae5e").lightened(0.15 * chama))
	escreve_em(str(n), c + Vector2(0, -1), 15, Color.WHITE, s, false, false)

func vai_aba(dest: String) -> void:
	match dest:
		"baralho": abre_baralho()
		"menu": vai_menu(); som.toca("clique")
		_: tela = dest; som.toca("clique")

func icone_aba(qual: String, c: Vector2, cor: Color, s: float) -> void:
	icone("liga%d" % perfil.liga_de(perfil.trofeus) if qual == "ligas" else qual, c, 54.0 * s, cor)


## Ligas: um mapa de subida. A escadaria do cenário leva do Bronze, embaixo, à Lenda, no templo; cada liga é um escudo pousado num
## degrau, com uma plaquinha de um lado e as cartas que ela libera do outro, e o seu marcador sobe a trilha conforme os troféus.
func desenha_ligas(vs: Vector2) -> void:
	var li: int = perfil.liga_de(perfil.trofeus)
	var n: int = perfil.LIGAS.size()
	fundo_vivo(vs, Color(perfil.LIGAS[li][2]), "ligas")
	desenha_topo(vs)
	faixa_titulo("Caminho das ligas", Vector2(vs.x / 2, BARRA + 29), 34, Color(perfil.LIGAS[li][2]).darkened(0.35))
	escreve("Vitória +30 troféus · empate +5 · derrota -20", Vector2(vs.x / 2, BARRA + 80), 19, Color(0.95, 0.97, 0.95), true)
	var abriu := tv - troca_t if aba_tela == tela else 0.0
	var topo_m := BARRA + 104.0
	var alto_m := (vs.y - ABAS - topo_m - 8) / n
	var centros := []
	centros.resize(n)
	for i in n:      # em zigue-zague, subindo
		centros[i] = Vector2(vs.x / 2 + (-1.0 if i % 2 == 0 else 1.0) * vs.x * 0.055, topo_m + (n - 1 - i + 0.5) * alto_m)
	# quanto do trecho até a próxima liga você já andou
	var andou := 0.0
	if li + 1 < n: andou = clampf(float(perfil.trofeus - perfil.LIGAS[li][0]) / (perfil.LIGAS[li + 1][0] - perfil.LIGAS[li][0]), 0, 1)
	var chega := 1.0 - pow(1.0 - clampf((abriu - 0.3) / 0.9, 0, 1), 3)      # o marcador sobe do escudo até o lugar dele quando a tela abre
	# ---- a trilha: curva suave de escudo a escudo; dourada onde você já passou, pontilhada no que falta
	var trilha := PackedVector2Array()
	var por_trecho := 14
	for i in n - 1:
		for q in por_trecho:
			var f := float(q) / por_trecho
			var s := smoothstep(0.0, 1.0, f)
			trilha.append(Vector2(lerpf(centros[i].x, centros[i + 1].x, s), lerpf(centros[i].y, centros[i + 1].y, f)))
	trilha.append(centros[n - 1])
	var feito := (li + andou * chega) * por_trecho      # até que ponto da trilha (em pedaços) vai o dourado
	draw_polyline(trilha, Color(0.05, 0.03, 0.1, 0.55), 15.0, true)
	for q in trilha.size() - 1:
		if q + 1 <= feito: draw_line(trilha[q], trilha[q + 1], Color("#ffd54f"), 7.0, true)
		elif q % 2 == 0: draw_line(trilha[q], trilha[q].lerp(trilha[q + 1], 0.7), Color(1, 1, 1, 0.5), 5.0, true)
	for q in 3:      # luzes correndo pelo trecho feito
		if feito < 1.0: break
		var s := fmod(tv * 5.0 + q * feito / 3.0, feito)
		var pl: Vector2 = trilha[int(s)].lerp(trilha[mini(int(s) + 1, trilha.size() - 1)], s - int(s))
		brilho_menu(pl, 16, Color(1, 0.95, 0.7, 0.9))
		bola(pl, 3.5, Color.WHITE)
	# ---- cada liga
	var lado_w := vs.x / 2 - 62.0      # largura de cada lado do escudo
	for i in n:
		var liga: Array = perfil.LIGAS[i]
		var c: Vector2 = centros[i]
		var atual: bool = i == li
		var feita: bool = i < li
		var cor := Color(liga[2])
		var entra := clampf((abriu - i * 0.09) / 0.35, 0, 1)
		var pula := 1.0 + 0.35 * exp(-6.0 * maxf(0.0, abriu - i * 0.09)) * cos(13.0 * maxf(0.0, abriu - i * 0.09)) if entra >= 1.0 else entra
		var placa_esq := i % 2 == 1      # a placa fica do lado para onde o escudo não pendeu
		# o pedestal de pedra e a luz no chão
		disco(c + Vector2(0, 34), 50 * pula, 15 * pula, Color(0.05, 0.03, 0.1, 0.55))
		disco(c + Vector2(0, 31), 44 * pula, 12 * pula, Color(cor.darkened(0.35), 0.9 if i <= li else 0.5))
		disco(c + Vector2(0, 29), 36 * pula, 8 * pula, Color(cor.lightened(0.25), 0.5 if i <= li else 0.2))
		if atual:
			raios_menu(c, 96, Color(cor.lightened(0.35), 0.4), tv * 0.35)
			brilho_menu(c, 92, Color(cor, 0.45 + 0.18 * sin(tv * 2.6)))
			for q in 6:      # faíscas subindo do pedestal
				var pf := fmod(tv * 0.5 + q * 0.167, 1.0)
				brilho_menu(c + Vector2(sin(q * 2.4 + tv) * 40.0, 30 - pf * 90.0), 7.0 * sin(pf * PI), Color(1, 0.95, 0.7, 0.9 * sin(pf * PI)))
		elif i <= li: brilho_menu(c, 62, Color(cor, 0.3 + 0.1 * sin(tv * 1.7 + i)))
		escudo(c + Vector2(0, sin(tv * 2.1 + i * 1.3) * (3.0 if atual else 1.6)), (38.0 if atual else 31.0) * pula, cor if i <= li else Color(0.34, 0.36, 0.4), liga[1].left(1))
		if i > li: icone("cadeado", c + Vector2(22, 20), 30.0)
		elif feita:
			bola(c + Vector2(24, 22), 12, Color("#08090c")); bola(c + Vector2(24, 22), 10, Color("#2fae5e"))
			visto(c + Vector2(24, 22), 0.9)
		if entra < 1.0: continue
		var a_placa := clampf((abriu - i * 0.09 - 0.3) / 0.25, 0, 1)
		# ---- a plaquinha: nome e, embaixo, uma informação por linha
		var linhas := []
		var claro := Color(0.93, 0.96, 0.93)
		if atual:
			linhas.append(["taca", "%s troféus" % Perfil.milhar(perfil.trofeus), Color.WHITE])
			linhas.append(["", "faltam %s para %s" % [Perfil.milhar(perfil.LIGAS[i + 1][0] - perfil.trofeus), perfil.LIGAS[i + 1][1]] if i + 1 < n else "a liga mais alta", claro])
		elif feita: linhas.append(["", "conquistada", Color("#9dffb0")])
		else:
			linhas.append(["taca", "%s troféus" % Perfil.milhar(liga[0]), claro])
			linhas.append(["moeda", "+%d ao chegar" % liga[3], Color("#ffd54f")])
		var ph := 44.0 + linhas.size() * 26.0 + (24.0 if atual and i + 1 < n else 0.0)
		var pr := Rect2(12.0 if placa_esq else vs.x - 12 - lado_w, c.y - ph / 2 + (1.0 - a_placa) * 14.0, lado_w, ph)
		caixa(pr, Color(cor.darkened(0.7 if i <= li else 0.8), 0.86 * a_placa), Color(cor if i <= li else cor.darkened(0.3), a_placa), 3 if atual else 2, 14)
		if a_placa >= 1.0:
			verniz(pr, 14.0, cor.lightened(0.3), false)
			if atual:
				contorno(pr.grow(3), Color(cor, 0.25 + 0.3 * (0.5 + 0.5 * sin(tv * 2.6))), 3, 16)
				lustro(pr.grow(-4), fmod(tv, 4.0) / 0.9, 0.14, 70.0)
			# a ponta que liga a placa ao escudo
			var px := pr.end.x if placa_esq else pr.position.x
			var sx := 1.0 if placa_esq else -1.0
			draw_colored_polygon(PackedVector2Array([Vector2(px - sx * 2, c.y - 9), Vector2(px + sx * 12, c.y), Vector2(px - sx * 2, c.y + 9)]), cor if i <= li else cor.darkened(0.3))
			var tx := pr.position.x + 14
			var ty := pr.position.y + 30
			linha_txt(fonte, Vector2(tx, ty), "Liga " + liga[1], 26, cor.lightened(0.25) if i <= li else Color(0.8, 0.83, 0.86), pr.size.x - 26)
			ty += 6
			for l: Array in linhas:
				ty += 26
				if l[0] == "taca": taca(Vector2(tx + 10, ty - 8), 0.8, l[2])
				elif l[0] == "moeda": moeda_menu(Vector2(tx + 10, ty - 8), 8.5)
				linha_txt(fonte, Vector2(tx + (26 if l[0] != "" else 0), ty), l[1], 20, l[2], pr.size.x - 26 - (26 if l[0] != "" else 0))
			if atual and i + 1 < n:
				var br := Rect2(tx, pr.end.y - 19, pr.size.x - 28, 10)
				caixa_lisa(br, Color(1, 1, 1, 0.18), 5)
				if andou * chega > 0.0:
					caixa_lisa(Rect2(br.position, Vector2(maxf(10.0, br.size.x * andou * chega), 10)), cor.lightened(0.2), 5)
					brilho_menu(Vector2(br.position.x + br.size.x * andou * chega, br.get_center().y), 14, Color(1, 1, 1, 0.5 + 0.3 * sin(tv * 4.0)))
		# ---- do outro lado, as feras que a liga libera, como cartas de verdade (no Bronze, duas das que já vêm no começo)
		var novas: Array = D.todas().filter(func(k): return int(D.carta(k).liga) == i) if i > 0 else ["fagulhas", "pedregao"]
		var ch := minf(alto_m - 34.0, 128.0)
		var cw := ch / 1.42
		var total := novas.size() * cw + (novas.size() - 1) * 8.0
		var x0 := (vs.x - 12 - lado_w + (lado_w - total) / 2) if placa_esq else (12 + (lado_w - total) / 2)
		for q in novas.size():
			var k: String = novas[q]
			var sobe := 1.0 - pow(1.0 - clampf((abriu - i * 0.09 - 0.35 - q * 0.08) / 0.3, 0, 1), 3)
			if sobe <= 0.0: continue
			var cr := Rect2(x0 + q * (cw + 8), c.y - ch / 2 - 10 + (1.0 - sobe) * 24.0 + sin(tv * 1.6 + i + q * 1.7) * (2.5 if i <= li else 0.0), cw, ch)
			if i <= li: brilho_menu(cr.get_center(), ch * 0.7, Color(cor, 0.22 + 0.08 * sin(tv * 2.2 + q)))
			carta_pronta("liga " + k, k, cr, i <= li, false, true, perfil.nivel(k) if perfil.liberada(k) else perfil.nivel_de_chegada(k))
			if i > li:
				draw_colored_polygon(oct(cr, cr.size.x * 0.07), Color(0.03, 0.04, 0.09, 0.45))
				icone("cadeado", cr.get_center() + Vector2(0, -7), 34.0)
			elif atual: lustro(cr.grow(-cw * 0.08), fmod(tv - q * 0.3, 3.6) / 0.6, 0.24, cw * 0.4)
			var tp := tipo_carta(D.carta(k))
			var tt := 16
			while tt > 14 and fonte.get_string_size(tp, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(tt * 1.12)).x > cw + 10: tt -= 1
			escreve(tp, Vector2(cr.get_center().x, cr.end.y + 12), tt, Color("#fff0c0", 1.0 if i <= li else 0.8), true)
	# ---- o seu marcador, na trilha: uma seta dourada que quica, com "Você"
	if abriu > 0.3:
		var s := minf(feito, trilha.size() - 1.001)
		var pm: Vector2 = trilha[int(s)].lerp(trilha[int(s) + 1], s - int(s)) if li + 1 < n else centros[n - 1]
		if li + 1 < n and andou > 0.12 and andou < 0.88:      # perto de um escudo, o marcador é o próprio escudo aceso
			var quica := absf(sin(tv * 3.2)) * 7.0
			brilho_menu(pm, 30, Color(1, 0.9, 0.5, 0.7))
			var pt := pm + Vector2(0, -14 - quica)
			draw_colored_polygon(PackedVector2Array([pt + Vector2(-11, -16), pt + Vector2(11, -16), pt + Vector2(0, 4)]), Color("#08090c"))
			draw_colored_polygon(PackedVector2Array([pt + Vector2(-8, -14), pt + Vector2(8, -14), pt + Vector2(0, 0)]), Color("#ffd54f"))
			escreve("Você", pt + Vector2(0, -30), 18, Color("#fff6d8"), true)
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

## Como jogar: uma regra por linha, cada uma com um desenho que se mexe, um título curto e no máximo três linhas de texto. A roda dos
## elementos ocupa uma linha mais alta. A página cabe inteira na tela: a altura das linhas e a letra saem do espaço que houver.
const REGRAS := [
	["coracao", "Derrube o Coração", "O Coração do rival caiu? Você vence na hora. Cada totem derrubado vale 1 ponto."],
	["carta", "Jogue as cartas", "Arraste a carta até o seu lado do vale. Ou {toque} na carta e depois no lugar."],
	["essencia", "Gaste a essência", "O número no canto da carta é o preço. A barra enche sozinha. Faltam até 2? Jogue assim mesmo: a carta espera na fila."],
	["roda", "Use a roda dos elementos", "Cada elemento bate 50% mais forte no seguinte. Com uma carta na mão, as setas em cima das feras do rival mostram:"],
	["mare", "Siga a maré", "O cristal do meio troca de elemento a cada 25\u00a0s. As cartas dele ganham uma seta: batem mais forte e as feras correm mais."],
	["totem", "Abra caminho", "Derrubou um totem? Agora você também chama feras daquele lado, depois da fenda."],
	["fim", "Aproveite o último minuto", "A essência enche em dobro e nasce uma ponte no meio. Se empatar, o próximo totem a cair decide."],
]
func desenha_regras(vs: Vector2) -> void:
	fundo_vivo(vs, Color("#4ab8e8"), "guia")
	desenha_topo(vs)
	faixa_titulo("Como jogar", Vector2(vs.x / 2, BARRA + 30), 34, Color("#2f7fc4"))
	var no_pc := not (toque or celular())
	var y := BARRA + 62.0
	var alto := (vs.y - ABAS - 6 - (28 if no_pc else 0) - y - (REGRAS.size() - 1) * 7) / (REGRAS.size() + 0.8)      # a linha da roda vale 1,8
	var abriu := tv - troca_t if aba_tela == tela else 0.0
	var tt := 30 if alto > 145.0 else (27 if alto > 112.0 else 24)      # o título de cada regra
	var pe_roda := 74.0 if alto > 145.0 else 66.0      # embaixo do texto da roda, o que cada seta quer dizer
	# uma letra só para a página: a maior com que o texto mais comprido ainda cabe na linha dele
	var larg_d := func(h: float, roda: bool) -> float: return minf(h - 14, 270.0) if roda else 178.0
	var tam := 27
	for rg: Array in REGRAS:
		var roda: bool = rg[0] == "roda"
		var h := alto * (1.8 if roda else 1.0)
		tam = mini(tam, letra_que_cabe(fonte_texto, rg[2].replace("{toque}", verbo().to_lower()), Vector2(vs.x - 24 - 7 - larg_d.call(h, roda) - 28, h - 26 - tt - (pe_roda if roda else 0.0)), 27, 15))
	for i in REGRAS.size():
		var rg: Array = REGRAS[i]
		var roda: bool = rg[0] == "roda"
		var h := alto * (1.8 if roda else 1.0)
		var chega := 1.0 - pow(1.0 - clampf((abriu - i * 0.035) / 0.28, 0, 1), 3)      # as linhas sobem uma atrás da outra ao abrir
		var r := Rect2(12, y + 36.0 * (1.0 - chega), vs.x - 24, h)
		y += h + 7
		var cor_r: Color = D.COR[ELS_FUNDO[(i + 1) % 5]]
		painel_pintado(r.grow(3), Color(cor_r.darkened(0.7), 0.94), 24.0)      # cada regra numa placa de moldura dourada, na cor de um elemento
		degrade(Rect2(r.position.x + 8, r.position.y + 6, r.size.x - 16, h * 0.35), Color(cor_r.lightened(0.2), 0.14), Color(cor_r, 0.0))
		lustro(r.grow(-6), fmod(tv - i * 0.35, 7.0) / 0.9, 0.09, 90.0)
		var q := Rect2(r.position + Vector2(9, 9), Vector2(larg_d.call(h, roda), h - 18))      # o quadro do desenho: uma janela para o vale, com a moldura por cima
		caixa_lisa(q.grow(-2), Color("#22463a"), 9)
		figura_regra(rg[0], q.grow(-2))
		painel_pintado(q.grow(2), Color.WHITE, 15.0, true)
		var cn := q.position + Vector2(5, 5)      # o número da regra, num medalhão no canto
		draw_texture_rect(_t("ui/medalha"), Rect2(cn - Vector2(19, 19), Vector2(38, 38)), false)
		escreve(str(i + 1), cn + Vector2(0, -1), 18, Color("#ffe9a8"))
		var x := q.end.x + 16
		var lw := r.end.x - x - 12
		var pe := pe_roda if roda else 0.0
		var ha := fonte_texto.get_multiline_string_size(rg[2].replace("{toque}", verbo().to_lower()), HORIZONTAL_ALIGNMENT_LEFT, lw, tam).y
		var yt := r.position.y + (h - (tt + 8 + ha + pe)) / 2      # título e texto juntos no meio da linha
		linha_txt(fonte, Vector2(x, yt + tt * 0.86), rg[1], tt, Color("#ffd54f"), lw)
		texto_quebrado(Vector2(x, yt + tt + 8 + tam * 0.86), rg[2].replace("{toque}", verbo().to_lower()), lw, tam, Color(0.93, 0.97, 0.94))
		if roda:
			var yl := yt + tt + 8 + ha + 8
			for k in 2:
				var cs := Vector2(x + 13, yl + 13 + k * (pe_roda - 8) / 2)
				var d := -1.0 if k == 0 else 1.0
				draw_colored_polygon(PackedVector2Array([cs + Vector2(0, d * 10), cs + Vector2(10, -d * 6), cs + Vector2(-10, -d * 6)]), Color("#7dff9a") if k == 0 else Color("#ff6b6b"))
				linha_txt(fonte, cs + Vector2(20, 7), "você bate mais forte nela" if k == 0 else "ela resiste ao seu golpe", tam - 1, Color("#b8ffc8") if k == 0 else Color("#ffb4ae"), lw - 30)
	if no_pc:   # as teclas do PC não aparecem em lugar nenhum durante a partida
		escreve("No PC: 1 a 4 escolhem a carta · 5 a 8 falam · P pausa · M som", Vector2(vs.x / 2, vs.y - ABAS - 18), 17, Color(0.89, 0.94, 0.9, 0.7), false)
	desenha_abas(vs)

## Pedaço visível u de uma imagem, em pé em cima de 'pe', com a altura pedida.
func peca_menu(k: String, u: Rect2, pe: Vector2, alt: float, mod := Color.WHITE) -> void:
	var s := alt / u.size.y
	draw_texture_rect_region(_t(k), Rect2(pe - Vector2(u.size.x * s / 2, alt), u.size * s), u, mod)

## O desenho de cada regra, com as peças da própria partida, num movimento curto que se repete. q é o quadro dele.
const DA_MARE := {"fogo": "fagulhas", "planta": "cogumago", "pedra": "cascudo", "eletrico": "zunivolt", "agua": "coralina"}
func figura_regra(qual: String, q: Rect2) -> void:
	var c := q.get_center()
	var h := q.size.y
	match qual:
		"coracao":      # a Javabrasa bate duas vezes: o Coração racha e cai
			var t := fposmod(tv, 3.8)
			var golpe := maxf(exp(-8.0 * (t - 1.0)) if t > 1.0 else 0.0, exp(-8.0 * (t - 1.8)) if t > 1.8 else 0.0)
			var pe := Vector2(c.x + 30, q.end.y - h * 0.09)
			if t > 1.8: raios_menu(pe - Vector2(0, h * 0.42), h * 0.5, Color(1, 0.86, 0.45, 0.55 * minf(1.0, (t - 1.8) * 4.0) * minf(1.0, (3.8 - t) * 4.0)), tv * 0.6)
			elipse(pe - Vector2(0, h * 0.06), h * 0.36, h * 0.11, Color(0, 0, 0, 0.28))
			var u := Rect2(68, 141, 120, 93) if t > 1.8 else Rect2(68, 86, 120, 148)
			peca_menu("estruturas/vale_coracao1" + ("_caido" if t > 1.8 else ("_rachado" if t > 1.0 else "")), u, pe + Vector2(sin(tv * 70.0) * 5.0 * golpe, 0), h * 0.82 * u.size.y / 148.0, Color(1 + golpe, 1 + golpe, 1 + golpe))
			var bote := maxf(0.0, sin(clampf((t - 0.75) / 0.4, 0, 1) * PI)) + maxf(0.0, sin(clampf((t - 1.55) / 0.4, 0, 1) * PI))
			var pq := pulo_lobby(clampf((t - 2.1) / 0.7, 0, 1)) if t > 2.1 else Vector3(0, 1, 1)
			var pf := Vector2(q.position.x + 38 + 24 * bote, q.end.y - h * 0.07 - 10.0 * bote - pq.x * h * 0.2)
			elipse(Vector2(pf.x, q.end.y - h * 0.09), h * 0.17, h * 0.05, Color(0, 0, 0, 0.3))
			peca_menu("feras/javabrasa_costas", Rect2(56, 61, 144, 177), pf, h * 0.5 * pq.z)
		"carta":      # o dedo leva a carta até o vale e a fera nasce
			var t := fposmod(tv, 3.0)
			var vai_c := smoothstep(0.35, 1.15, t)
			var de := Vector2(q.position.x + 42, q.end.y - h * 0.4)
			var ate := Vector2(q.end.x - 50, q.position.y + h * 0.5)
			draw_dashed_line(de, ate, Color(1, 1, 1, 0.35), 3.0, 8.0)
			elipse(ate + Vector2(0, h * 0.3), h * 0.26, h * 0.08, Color(D.COR.luar, 0.35))
			var nasce := clampf((t - 1.15) / 0.3, 0, 1)
			if nasce > 0.0:
				var pq := pulo_lobby(fposmod((t - 1.7) / 0.7, 1.0)) if t > 1.7 and t < 2.4 else Vector3(0, 1, 1)
				var some := clampf((3.0 - t) * 5.0, 0, 1)
				peca_menu("feras/coralina_costas", Rect2(33, 56, 190, 180), ate + Vector2(0, h * 0.34 - pq.x * h * 0.14), h * 0.56 * passa_e_volta(nasce) * pq.z, Color(1, 1, 1, some))
				if nasce < 1.0: draw_arc(ate + Vector2(0, h * 0.1), h * (0.2 + 0.25 * nasce), 0, TAU, 32, Color(D.COR.agua.lightened(0.4), 1.0 - nasce), 4.0, true)
			if t < 1.2 or t > 2.6:
				var hc := h * 0.74 * (1.0 - 0.55 * vai_c * float(t < 1.2)) * (1.0 if t < 1.2 else passa_e_volta((t - 2.6) / 0.3))
				var pc := de.lerp(ate, vai_c) if t < 1.2 else de
				carta_pronta("regra carta", "coralina", Rect2(pc - Vector2(hc / 1.42, hc) / 2, Vector2(hc / 1.42, hc)), true, false, false, 0, Vector2(h * 0.74 / 1.42, h * 0.74))
				if t < 1.2:
					bola(pc + Vector2(8, hc * 0.24), 12, Color(1, 1, 1, 0.35))
					bola(pc + Vector2(8, hc * 0.24), 8, Color(1, 1, 1, 0.85))
		"essencia":      # a carta acende quando a barra alcança o preço dela
			var v := 1.0 + 4.0 * minf(1.0, fposmod(tv, 3.4) / 2.7)
			var hc := h * 0.62
			var pc := Vector2(c.x, q.position.y + h * 0.04 + hc / 2 + 3)
			carta_pronta("regra preco", "cogumago", Rect2(pc - Vector2(hc / 1.42, hc) / 2, Vector2(hc / 1.42, hc)), v >= 4.0, false, false)
			var g := pc - Vector2(hc / 1.42, hc) / 2 + Vector2(10, 10)
			draw_arc(g, 17.0 + 2.0 * sin(tv * 6.0), 0, TAU, 32, Color("#ffe08a", 0.9), 3.0, true)      # o preço
			var bw := (q.size.x - 20) / 5.0
			for i in 5:
				var gomo := Rect2(q.position.x + 10 + i * bw + 2, q.end.y - h * 0.2 - 2, bw - 4, h * 0.17)
				caixa_lisa(gomo, Color("#2a2416"), 6)
				var cheio := clampf(v - i, 0.0, 1.0)
				if cheio > 0.12: caixa_lisa(Rect2(gomo.position, Vector2(gomo.size.x * cheio, gomo.size.y)), Color("#ffd873") if cheio >= 1.0 else Color("#9a7a35"), 6)
		"roda": roda_elementos(c + Vector2(0, h * 0.02), minf(q.size.x, h) * 0.335, minf(q.size.x, h) * 0.125)
		"mare":      # o cristal troca de elemento e a fera dele acende e dispara
			var i := int(tv / 2.4) % 5
			var t := fposmod(tv, 2.4) / 2.4
			var el: String = D.CICLO[i]
			var l := minf(h, q.size.x * 0.64)
			var cc := Vector2(q.position.x + l * 0.42, c.y)
			draw_arc(cc, l * 0.36, 0, TAU, 40, Color(0, 0, 0, 0.3), 5.0, true)
			if t > 0.02: draw_arc(cc, l * 0.36, -PI / 2, -PI / 2 + TAU * t, maxi(4, int(40 * t)), D.COR[D.CICLO[(i + 1) % 5]], 5.0, true)
			peca_menu("arena/cristal_mare", Rect2(62, 37, 132, 186), cc + Vector2(0, l * 0.27), l * 0.54, D.COR[el].lightened(0.1))
			var entra := clampf(t * 8.0, 0, 1)
			var pf := Vector2(q.end.x - l * 0.33 - 6, c.y + l * 0.36)
			h = l
			brilho_menu(pf - Vector2(0, h * 0.3), h * 0.5, Color(D.COR[el], 0.6 * entra))
			for k in 3: draw_line(Vector2(pf.x - h * 0.42 - 14.0 * fposmod(tv * 2.4 + k * 0.37, 1.0), pf.y - h * (0.14 + 0.18 * k)), Vector2(pf.x - h * 0.28, pf.y - h * (0.14 + 0.18 * k)), Color(1, 1, 1, 0.5), 3.0)
			var pq := pulo_lobby(fposmod(tv * 1.9, 1.0))
			rosto_fera(DA_MARE[el], pf - Vector2(0, h * 0.29 + pq.x * h * 0.07), h * 0.58 * pq.z * (0.6 + 0.4 * entra))
			selo_mare(Vector2(q.end.x - 18, q.position.y + 18), D.COR[el])
		"totem":      # o totem cai, a sombra do lado do rival abre e uma fera desce ali
			var t := fposmod(tv, 3.6)
			var abre := smoothstep(0.9, 1.3, t) * smoothstep(3.6, 3.3, t)
			caixa_lisa(Rect2(q.position, Vector2(q.size.x, h * 0.72)), Color(0.02, 0.02, 0.05, 0.5 * (1.0 - abre)), 11)
			draw_dashed_line(Vector2(q.position.x + 4, q.position.y + h * 0.72), Vector2(q.end.x - 4, q.position.y + h * 0.72), Color(D.COR.luar, 0.9), 2.5, 8.0)
			var pe := Vector2(q.position.x + 48, q.position.y + h * 0.66)
			elipse(pe - Vector2(0, 4), h * 0.24, h * 0.07, Color(0, 0, 0, 0.3))
			if t < 0.9 or t > 3.5: peca_menu("estruturas/vale_totem1", Rect2(84, 83, 88, 137), pe + Vector2(sin(tv * 60.0) * 3.0 * float(t > 0.5 and t < 1.0), 0), h * 0.6)
			else:
				peca_menu("estruturas/vale_totem1_caido", Rect2(83, 165, 89, 55), pe, h * 0.24)
				var p2 := clampf((t - 0.9) / 0.5, 0, 1)
				for k in 5: bola(pe + Vector2((k - 2) * 15.0 * (0.6 + p2), -h * 0.1 - 12.0 * p2 * (k % 2)), 9.0 * (1.0 - p2), Color(0.95, 0.92, 0.82, 0.7))
			var cai := clampf((t - 1.4) / 0.25, 0, 1)
			if cai > 0.0 and t < 3.5:
				var pf := Vector2(q.end.x - 52, q.position.y + h * 0.66)
				elipse(pf - Vector2(0, 3), h * 0.28 * cai, h * 0.08 * cai, Color(D.COR.luar, 0.5))
				var amassa := 0.18 * sin(clampf((t - 1.65) / 0.25, 0, 1) * PI)
				peca_menu("feras/cascudo_costas", Rect2(17, 41, 222, 195), pf - Vector2(0, (1.0 - cai * cai) * h * 0.4), h * 0.5 * (1.0 - amassa), Color(1, 1, 1, cai))
		"fim":      # a ponte de raízes cresce por cima da fenda e a essência entra em dobro
			var t := fposmod(tv, 3.6)
			draw_rect(Rect2(q.position.x, c.y - h * 0.2, q.size.x, h * 0.4), Color("#2f86b8"))
			for k in 3: draw_line(Vector2(q.position.x + 8 + 50 * k + 10 * sin(tv * 1.5 + k), c.y - h * 0.1 + h * 0.1 * k), Vector2(q.position.x + 34 + 50 * k + 10 * sin(tv * 1.5 + k), c.y - h * 0.1 + h * 0.1 * k), Color(1, 1, 1, 0.45), 3.0)
			var cresce := smoothstep(0.1, 0.9, t)
			var hp := h * 0.84
			var tz := Rect2(32, 13, 256, 333)
			var lp := hp * tz.size.x / tz.size.y
			if cresce > 0.02: draw_texture_rect_region(_t("arena/ponte_raizes"), Rect2(q.position.x + 14, c.y + hp / 2 - hp * cresce, lp, hp * cresce), Rect2(tz.position.x, tz.position.y, tz.size.x, tz.size.y * cresce))
			var xr := q.position.x + 14 + lp + (q.size.x - 14 - lp) / 2
			var s := maxi(0, 60 - int(t * 1.2))
			caixa_lisa(Rect2(xr - 34, c.y - 38, 68, 32), Color("#8fdcff"), 16)
			caixa_lisa(Rect2(xr - 32, c.y - 36, 64, 28), Color(0.02, 0.03, 0.04), 14)
			escreve("1:00" if s >= 60 else "0:%02d" % s, Vector2(xr, c.y - 23), 20, Color.WHITE, false, true)
			var bate := 1.0 + 0.1 * maxf(0.0, sin(tv * 5.0))
			draw_colored_polygon(hexa(Vector2(xr, c.y + 24), 22 * bate), Color("#8a5f1c"))
			draw_colored_polygon(hexa(Vector2(xr, c.y + 24), 18 * bate), Color("#e0a83a"))
			escreve_em("×2", Vector2(xr, c.y + 24), 21, Color.WHITE, bate)

## A roda dos elementos: cada um vence o seguinte. Um por vez ataca: o desenho dele corre pela seta e o outro leva o tranco.
func roda_elementos(cx: Vector2, raio: float, no: float) -> void:
	var pos := []
	for i in 5: pos.append(cx + Vector2.from_angle(-PI / 2 + i * TAU / 5) * raio)
	for i in 5:
		var a: Vector2 = pos[i]
		var b: Vector2 = pos[(i + 1) % 5]
		var d := (b - a).normalized()
		var p0 := a + d * (no + 4)
		var p1 := b - d * (no + 13)
		var cor: Color = D.COR[D.CICLO[i]]
		draw_line(p0, p1, Color(cor, 0.9), 5, true)
		draw_colored_polygon(PackedVector2Array([p1 + d * 11, p1 + d.orthogonal() * 8, p1 - d.orthogonal() * 8]), cor)
	var vez := int(tv / 1.3) % 5
	var fq := fmod(tv, 1.3) / 1.3
	for i in 5:
		var el: String = D.CICLO[i]
		var cor: Color = D.COR[el]
		var bate := exp(-7.0 * (fq - 0.5)) if i == (vez + 1) % 5 and fq > 0.5 else 0.0
		var c: Vector2 = pos[i] + (pos[(vez + 1) % 5] - pos[vez]).normalized() * 10.0 * bate * cos((fq - 0.5) * 60.0)
		if bate > 0.02: brilho_menu(c, no * 1.9, Color(D.COR[D.CICLO[vez]], 0.8 * bate))
		bola(c, no + 2, cor)
		bola(c, no - 1, Color("#182624").lerp(D.COR[D.CICLO[vez]], 0.5 * bate))
		glifo(el, c, no * 1.15, cor)
		escreve(D.EL[el], c + Vector2(0, -(no + 11) if el in ["planta", "agua"] else no + 10), 16, Color.WHITE)      # longe das setas
	if fq < 0.52:
		var corre: Vector2 = pos[vez].lerp(pos[(vez + 1) % 5], smoothstep(0.05, 0.5, fq))
		brilho_menu(corre, 26, Color(D.COR[D.CICLO[vez]], 0.7))
		glifo(D.CICLO[vez], corre, 26, D.COR[D.CICLO[vez]].lightened(0.45))

var chegou_carta := {}           # carta -> hora em que ela apareceu na grade, ou entrou e saiu do baralho (ela salta)
## Montar o baralho e melhorar cartas: grade com todas as cartas, as do baralho marcadas.
var lugar_b := {}      # onde cada carta da tela do baralho está agora (elas deslizam entre a bandeja e a coleção)
func desenha_baralho(vs: Vector2) -> void:
	fundo_vivo(vs, Color("#e0a63c") if modo_melhora else Color("#3ad6a0"), "melhora" if modo_melhora else "baralho")
	var y0 := rec_c
	faixa_titulo("Melhorar cartas" if modo_melhora else "Seu baralho", Vector2(vs.x / 2 - 40, y0 + 27), 30, Color("#b9801f") if modo_melhora else Color("#2f8a5a"))
	# as moedas no mesmo canto da barra do lobby; sem dinheiro para a melhoria, a pílula treme com a borda vermelha
	var dn := tv - falta_moeda_t
	var mr := Rect2(vs.x - 148 + sin(dn * 50.0) * 7.0 * maxf(0.0, 1.0 - dn / 0.35), y0 + 12, 136, 44)
	pilula_moedas(mr, 0.0)
	if dn < 0.6: contorno(mr.grow(3), Color("#ff6b5e", 1.0 - dn / 0.6), 3, 24)
	quanto_mudou(contas_menu.moedas, Vector2(mr.get_center().x + 14, mr.end.y + 13), Color("#ffd54f"))
	if not modo_melhora: botoes.append({"r": mr.grow(15), "f": alterna_melhora})
	var n: int = perfil.baralho.size()
	var media := 0.0
	for k in perfil.baralho: media += D.carta(k).custo
	media = media / n if n > 0 else 0.0
	var topo := "Preço em verde: suas moedas já pagam" if modo_melhora else "%d de 8 cartas · custo médio %s" % [n, str(snappedf(media, 0.1)).replace(".", ",")]
	escreve(topo, Vector2(vs.x / 2, y0 + 76), 19, Color(0.89, 0.94, 0.9, 0.95), false)
	# primeiro as cartas do baralho, na ordem em que entraram, numa bandeja; embaixo, a coleção (o resto)
	var todas: Array = perfil.baralho.duplicate()
	for k0: String in D.todas():
		if not perfil.baralho.has(k0): todas.append(k0)
	var pad := 10.0
	var sep := 40.0      # o vão entre a bandeja e a coleção, com o título dela
	# a grade com a maior carta que deixa, embaixo dela, 384 px para o aviso e a ficha e 170 para os botões
	var topo_g := y0 + 100
	var faixa_r := 52.0      # a faixa do resumo, embaixo das cartas da bandeja
	var area_h := vs.y - rec_b - topo_g - 170 - 384 - sep - faixa_r
	var fora: int = todas.size() - n
	var cols := 8
	var w := 0.0
	for q: int in [4, 8, 9, 10, 11, 12]:      # 4 ou 8 para a bandeja ficar com fileiras cheias
		var fileiras := ceilf(8.0 / q) + maxf(1.0, ceilf(fora / float(q)))
		var cabe := minf(minf((vs.x - pad * (q + 1)) / q, 150.0), (area_h / fileiras - pad) / 1.42)
		if cabe > w + 0.5:
			w = cabe; cols = q
	var h := w * 1.42
	var gx := (vs.x - (cols * w + (cols - 1) * pad)) / 2
	var fil_b := ceili(8.0 / cols)                           # fileiras da bandeja (sempre 8 lugares)
	var fil_c := maxi(1, ceili(fora / float(cols)))          # e da coleção
	var linhas := fil_b + fil_c
	var passo := h + pad + clampf(area_h / linhas - h - pad, 0.0, 16.0)      # a altura que sobrar vai primeiro para o vão entre as fileiras
	var topo_c := topo_g + fil_b * passo + sep - 8 + faixa_r
	# ---- a bandeja do baralho: madeira escura com debrum dourado, e os lugares vazios esperando carta
	var cb := mini(cols, 8)
	var bandeja := Rect2(gx - 8, topo_g - 8, cb * w + (cb - 1) * pad + 16, (fil_b - 1) * passo + h + 16 + faixa_r)
	var cor_b := Color("#e0a63c") if modo_melhora else Color("#ffd98a")
	caixa(bandeja, Color(0.16, 0.09, 0.05, 0.86), Color(cor_b, 0.9), 3, 16)
	verniz(bandeja, 16.0, cor_b)
	lustro(bandeja.grow(-4), fmod(tv, 6.0) / 1.2, 0.08, 120.0)
	for q in range(n, 8):
		var rv := Rect2(gx + (q % cols) * (w + pad), topo_g + (q / cols) * passo, w, h)
		var ov := oct(rv.grow(-3), w * 0.07); ov.append(ov[0])
		draw_colored_polygon(oct(rv.grow(-3), w * 0.07), Color(0, 0, 0, 0.3))
		draw_polyline(ov, Color(1, 0.9, 0.6, 0.35 + 0.25 * sin(tv * 3.0 + q)), 2.0, true)
		escreve("+", rv.get_center() + Vector2(0, -2), roundi(w * 0.42), Color(1, 0.9, 0.6, 0.5 + 0.3 * sin(tv * 3.0 + q)), false)
	# a faixa do resumo: custo médio à esquerda (ou quantas cartas faltam) e, à direita, quantas cartas de cada elemento
	var rs := Rect2(bandeja.position.x + 8, bandeja.end.y - faixa_r - 2, bandeja.size.x - 16, faixa_r - 6)
	caixa_lisa(rs, Color(0, 0, 0, 0.34), 12)
	contorno(rs, Color(cor_b, 0.3), 1, 12)
	var ym := rs.get_center().y
	if n < 8:
		linha_txt(fonte_titulo, Vector2(rs.position.x + 14, ym + 9), "Falta 1 carta" if n == 7 else "Faltam %d cartas" % (8 - n), 24, Color("#ffd54f", 0.75 + 0.25 * sin(tv * 4.0)))
	else:
		linha_txt(fonte, Vector2(rs.position.x + 14, ym + 7), "Custo médio", 20, Color(0.93, 0.95, 0.9, 0.9))
		var xm := rs.position.x + 30 + fonte.get_string_size("Custo médio", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		brilho_menu(Vector2(xm + 22, ym), 30, Color("#c77dff", 0.4 + 0.12 * sin(tv * 2.4)))
		linha_txt(fonte_titulo, Vector2(xm, ym + 11), str(snappedf(media, 0.1)).replace(".", ","), 30, Color("#f0d9ff"))
	var conta_el := {}
	for kb: String in perfil.baralho: conta_el[D.carta(kb).el] = int(conta_el.get(D.carta(kb).el, 0)) + 1
	var vao := minf(rs.size.x * 0.52 / 5.0, 58.0)
	for q in 5:
		var el_q: String = ELS_FUNDO[q]
		var ce := Vector2(rs.end.x - 30 - (4 - q) * vao, ym + sin(tv * 2.0 + q) * 1.5)
		var tem: int = conta_el.get(el_q, 0)
		bola(ce, 16, Color("#08090c")); bola(ce, 14, D.COR[el_q].darkened(0.5 if tem > 0 else 0.82))
		glifo(el_q, ce, 19, D.COR[el_q].lightened(0.3) if tem > 0 else Color(0.45, 0.45, 0.5))
		if tem > 0:
			bola(ce + Vector2(14, 11), 9, Color("#08090c"))
			escreve(str(tem), ce + Vector2(14, 10), 15, Color.WHITE, false)
	# o título da coleção, com um traço que some para a direita
	linha_txt(fonte_titulo, Vector2(gx + 2, topo_c - 9), "Coleção", 22, Color("#f6e9bd"))
	var lt := gx + 12 + fonte_titulo.get_string_size("Coleção", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	for q in 12: draw_rect(Rect2(lt + (vs.x - gx - lt) * q / 12.0, topo_c - 17, (vs.x - gx - lt) / 12.0 + 1, 2), Color(1, 0.9, 0.6, 0.6 * (1.0 - q / 12.0)))
	var desliza := minf(1.0, get_process_delta_time() * 13.0)
	for i in todas.size():
		var k: String = todas[i]
		var c := D.carta(k)
		var r := Rect2(gx + (i % cols) * (w + pad), topo_g + (i / cols) * passo, w, h)
		if i >= n: r = Rect2(gx + ((i - n) % cols) * (w + pad), topo_c + ((i - n) / cols) * passo, w, h)
		# a carta desliza até o lugar dela quando entra ou sai do baralho
		var onde: Vector2 = lugar_b.get(k, r.position)
		onde = onde.lerp(r.position, desliza) if onde.distance_to(r.position) < vs.y else r.position
		lugar_b[k] = onde
		var ra := Rect2(onde, r.size)
		var dentro: bool = perfil.baralho.has(k)
		var livre: bool = perfil.liberada(k)
		var nv: int = perfil.nivel(k)
		if festa_nv.get("k", "") == k:      # subiu de nível: a carta está no meio da tela e o lugar dela espera vazio
			festa_nv.r0 = r
			draw_colored_polygon(oct(r, r.size.x * 0.07), Color(0.0, 0.0, 0.0, 0.5))
			continue
		var sm := mola_menu(r) * (0.72 + 0.28 * (1.0 - pow(1.0 - clampf((tv - float(chegou_carta.get(k, tv))) / 0.16, 0, 1), 3)))
		var rm := Rect2(ra.get_center() - r.size * sm / 2 + Vector2(0, sin(tv * 1.7 + i * 0.9) * (2.2 if livre else 0.0)), r.size * sm)
		if dentro and livre and not modo_melhora: brilho_menu(rm.get_center(), r.size.y * 0.78, Color(1.0, 0.85, 0.45, 0.2 + 0.1 * sin(tv * 2.4 + i)), 1.0)
		carta_pronta("baralho " + k, k, rm, livre, dentro, true, nv, r.size)
		if not _lugares.has("baralho " + k): continue      # na primeira vez as cartas chegam duas por quadro, cada uma crescendo no lugar dela
		if not chegou_carta.has(k): chegou_carta[k] = tv
		# as 8 do baralho: contorno verde e selo de visto; as de fora ficam acesas também (só a trancada é apagada)
		if livre and not modo_melhora:
			if dentro:
				var o := oct(rm.grow(2.5), r.size.x * 0.07 + 1.5); o.append(o[0])
				draw_polyline(o, Color("#ffd98a"), 2.5, true)
				lustro(rm.grow(-r.size.x * 0.08), fmod(tv - i * 0.11, 4.2) / 0.6, 0.24, r.size.x * 0.4)      # uma luz corre pelas oito do baralho, uma atrás da outra
				var fk := sin(fmod(tv * 0.7 + i * 0.29, 1.0) * PI)      # e uma faísca pisca num canto de cada uma
				var fp := rm.position + rm.size * Vector2(0.2 + 0.6 * fmod(i * 0.37 + floorf(tv * 0.7 + i * 0.29) * 0.61, 1.0), 0.25 + 0.4 * fmod(i * 0.53 + floorf(tv * 0.7 + i * 0.29) * 0.37, 1.0))
				brilho_menu(fp, 12.0 * fk, Color(1, 1, 0.85, 0.9 * fk))
				draw_line(fp - Vector2(7 * fk, 0), fp + Vector2(7 * fk, 0), Color(1, 1, 1, fk), 1.5)
				draw_line(fp - Vector2(0, 7 * fk), fp + Vector2(0, 7 * fk), Color(1, 1, 1, fk), 1.5)
		if toque_k == k or (modo_melhora and foco_k == k):   # tocada uma vez com o dedo: brilho esperando o segundo toque; vendo os preços, a carta que está na ficha
			var realce := oct(rm.grow(6), r.size.x * 0.07 + 4.5); realce.append(realce[0])
			draw_polyline(realce, Color(1, 0.95, 0.7, 0.55 + 0.35 * sin(tv * 6)), 3.0, true)
		if not livre:
			draw_colored_polygon(oct(rm, r.size.x * 0.07), Color(0.03, 0.04, 0.09, 0.55))
			var cad := ra.get_center() + Vector2(0, -10)
			icone("cadeado", cad + Vector2(0, 1), 30.8)
			escreve("Liga " + perfil.LIGAS[int(c.liga)][1], cad + Vector2(0, 32), 15 if w < 120 else 17, Color("#ffd54f"))
		elif modo_melhora: etiqueta_preco(ra.get_center() + Vector2(0, 8), perfil.custo_nivel(k))
		if r.has_point(mouse) and not modo_melhora: foco_k = k      # vendo os preços a ficha tem o botão de comprar: ela só troca com clique, não com o ponteiro passando
		botoes.append({"r": r, "f": ficha_baralho.bind(k)})
	var y := topo_c + fil_c * passo + 2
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
	# a linha de explicação e, em amarelo, o aviso; se um deles quebrar em duas linhas, a ficha desce junto
	var desfaz: bool = not baralho_antes.is_empty() and not modo_melhora
	var lw := col_w - (176.0 if desfaz else 0.0)
	var linha := fonte_texto.get_multiline_string_size("A", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).y
	texto_quebrado(Vector2(col_x + 2, y + 19), info, lw, 20, Color(0.89, 0.94, 0.9, 0.95), 2)
	var y2 := y + minf(linha * 2, fonte_texto.get_multiline_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, lw, 20, 2).y)
	if aviso_b != "":
		texto_quebrado(Vector2(col_x + 2, y2 + 21), aviso_b, lw, 20, Color("#ffd54f"), 2)
		y2 += minf(linha * 2, fonte_texto.get_multiline_string_size(aviso_b, HORIZONTAL_ALIGNMENT_LEFT, lw, 20, 2).y)
	if desfaz:
		botao_vivo(Rect2(col_x + col_w - 164, y + 2, 164, 58), "Desfazer", desfaz_baralho, Color("#8a5a1c"))
		folga_toque(8)
		y2 = maxf(y2, y + 62)
	y2 = maxf(y2, y + linha) + 10
	var bw := (col_w - pad * 2) / 3
	var by := vs.y - rec_b - 170
	if foco_k != "":
		desenha_guia(Rect2(col_x, y2, col_w, minf(by - 10 - y2, 500.0)), foco_k)
	botao_vivo(Rect2(col_x, by, bw, 72), "Padrão", baralho_padrao, Color("#203432")); folga_toque(4)
	botao_vivo(Rect2(col_x + bw + pad, by, bw, 72), "Sortear", baralho_sorteado, Color("#203432")); folga_toque(4)
	botao_vivo(Rect2(col_x + (bw + pad) * 2, by, bw, 72), "Ver baralho" if modo_melhora else "Ver preços", alterna_melhora, Color("#5a4a1c")); folga_toque(4)      # "Melhorar" é só o botão da ficha, que gasta as moedas
	var pronto := "Pronto" if n == 8 else ("Falta 1 carta" if n == 7 else "Faltam %d cartas" % (8 - n))
	botao_vivo(Rect2(col_x, by + 84, col_w, 76), pronto, vai_menu if n == 8 else func(): som.toca("nega"), Color("#6a3fb0") if n == 8 else Color("#3a2f4a"), 25)
	folga_toque(4)
	if n == 8: lustro(Rect2(col_x, by + 84, col_w, 76).grow_individual(-14, -9, -14, -16), fmod(tv + 1.2, 3.6) / 0.7)
	if not festa_nv.is_empty(): desenha_festa_nv(vs)
	nota_tela()
	varre_tela(vs)

## Preço da melhoria em cima da carta: verde quando as moedas pagam, vermelho quando faltam, dourado quando já está no máximo.
func etiqueta_preco(c: Vector2, custo: int) -> void:
	if custo < 0:
		caixa_lisa(Rect2(c - Vector2(40, 15), Vector2(80, 30)), Color("#ffd54f"), 15)
		caixa_lisa(Rect2(c - Vector2(38, 13), Vector2(76, 26)), Color("#241c08"), 13)
		escreve("máximo", c + Vector2(0, -1), 16, Color("#ffe08a"), false)
		return
	var paga: bool = perfil.moedas >= custo
	var cor := Color("#5fe08a") if paga else Color("#ff8a80")
	var txt := Perfil.milhar(custo)
	var tw := fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var m := (tw + 44) / 2
	caixa_lisa(Rect2(c - Vector2(m, 17), Vector2(m * 2, 34)), cor if paga else cor.darkened(0.35), 17)
	# dá para pagar: a pílula inteira fica verde (só a letra verde-clara parecia branca); não dá: fundo escuro e letra vermelha
	caixa_lisa(Rect2(c - Vector2(m - 2, 15), Vector2(m * 2 - 4, 30)), Color("#14512f") if paga else Color(0.05, 0.06, 0.08), 15)
	moeda_menu(c + Vector2(-m + 17, 0), 9.0)
	linha_txt(fonte, c + Vector2(-m + 31, 7), txt, 21, Color("#eafff0") if paga else cor)

# ---------- subida de nível ----------
## A carta sai do lugar dela na grade, junta as moedas, estoura na luz do elemento e mostra o nível e os números novos correndo; nos
## níveis 3 e 5 (moldura dourada e nível máximo) a festa é maior. Um toque adianta até o estouro; outro devolve a carta.
var festa_nv := {}               # {k, de, ate, t0, fim: hora em que começou a sair (-1 = ainda não), luz: já estourou, r0: o lugar na grade}
var falta_moeda_t := -9.0        # quando faltou dinheiro para a melhoria (a pílula das moedas treme)
func abre_festa_nv(k: String) -> void:
	var nv: int = perfil.nivel(k)
	festa_nv = {"k": k, "de": nv - 1, "ate": nv, "t0": tv, "fim": -1.0, "luz": false, "r0": Rect2(mouse - Vector2(50, 71), Vector2(100, 142)), "linhas": numeros_do_nivel(k, nv - 1, nv)}
	som.toca("melhora_grande" if nv == 3 or nv >= D.NIVEL_MAX else "melhora")

func pula_festa_nv(estouro: float) -> void:
	if festa_nv.is_empty() or festa_nv.fim >= 0.0: return
	if tv - festa_nv.t0 < estouro: festa_nv.t0 = tv - estouro
	else: festa_nv.fim = tv

## O que cada nível muda na carta: [nome, valor antes, valor depois].
func numeros_do_nivel(k: String, de: int, ate: int) -> Array:
	var c := D.carta(k)
	var m0 := 1.0 + (de - 1) * D.NIVEL_GANHO
	var m1 := 1.0 + (ate - 1) * D.NIVEL_GANHO
	var l := []
	if c.hp > 0: l.append(["Vida", c.hp])
	if c.gera != "": l.append(["Vida do " + D.carta(c.gera).nome, D.carta(c.gera).hp])
	if c.gera != "": l.append(["Golpe do " + D.carta(c.gera).nome, D.carta(c.gera).dano])
	if c.dano > 0: l.append(["Dano" if c.feitico else "Golpe", c.dano])
	if c.cura > 0 or c.curaArea > 0: l.append(["Cura", c.cura + c.curaArea])
	return l.map(func(x): return [x[0], roundi(x[1] * m0), roundi(x[1] * m1)])

func desenha_festa_nv(vs: Vector2) -> void:
	var q := festa_nv
	var c := D.carta(q.k)
	var cor: Color = D.COR[c.el]
	var grande: bool = q.ate == 3 or q.ate >= D.NIVEL_MAX
	var te := 0.78 if grande else 0.46                # quando estoura
	var d: float = tv - q.t0
	if q.fim < 0.0 and d > te + (2.3 if grande else 1.45): q.fim = tv
	var sai := smoothstep(0.0, 0.2, tv - q.fim) if q.fim >= 0.0 else 0.0
	if sai >= 1.0:
		festa_nv = {}
		solta_lugar("subida")
		return
	var foi := (1.0 - pow(1.0 - clampf(d / 0.22, 0, 1), 3)) * (1.0 - sai)
	var h := clampf(vs.y * (0.33 if grande else 0.29), 180.0, 430.0)
	var meio := Vector2(vs.x / 2, vs.y * 0.39)
	var pos: Vector2 = q.r0.get_center().lerp(meio, foi)
	var alt := lerpf(q.r0.size.y, h, foi)
	var ds := d - te                                  # desde o estouro
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.015, 0.03, 0.04, 0.9 * foi))
	if not q.luz and ds >= 0.0:
		q.luz = true
		vibra("festa" if grande else "nivel")
		estoura_menu(meio, c.el, cor, 34 if grande else 24, h * (7.6 if grande else 6.4), 1.05)
		if grande:
			for i in 2: estoura_menu(meio + Vector2(-170 + 340 * i, -h * 0.3), "", Color("#ffd54f"), 18, 1100, 0.95, 0.24 + 0.18 * i)
	# antes: as moedas entram na carta, a luz se junta em volta e ela treme cada vez mais
	var junta := clampf((d - 0.16) / (te - 0.16), 0, 1)
	if ds < 0.0:
		brilho_menu(pos, alt * (0.55 + 0.35 * junta), Color(cor, 0.75 * junta * foi))
		luz(pos, alt * (0.7 + 0.4 * junta), Color(cor, 0.45 * junta * foi))
		luz_raios(pos, alt * 1.2 * junta, Color(cor.lightened(0.4), 0.4 * junta * foi), tv * 0.9, 12, 0.04)
		for i in 16:
			var p := fposmod(d * 2.6 + i * 0.618, 1.0)
			bola(pos + Vector2.from_angle(i * 2.39996) * (1.0 - p) * alt * 0.95, 1.5 + 3.0 * p, Color(cor.lightened(0.5), p * junta * foi))
		pos += Vector2(sin(tv * 71.0), cos(tv * 59.0)) * 5.0 * junta * junta
	else:
		var br := exp(-1.1 * ds) * (1.0 - sai)
		brilho_menu(pos, alt * (1.05 + 0.25 * br), Color(cor, 0.55 * (0.45 + 0.55 * br) * (1.0 - sai)))
		raios_menu(pos, alt * (1.25 if grande else 1.0) * minf(1.0, 0.4 + ds * 4.0), Color(cor.lightened(0.35), (0.26 if grande else 0.18) * (1.0 - sai)), tv * 0.45)
		if grande: raios_menu(pos, alt * 1.05 * minf(1.0, 0.4 + ds * 4.0), Color(Color("#ffe9a8"), 0.3 * (1.0 - sai)), -tv * 0.3)
		luz_festa(pos, alt * (0.78 if grande else 0.66), cor, 1.0 - sai, ds, 26 if grande else 18)
		for i in (2 if grande else 1):
			var w := clampf((ds - i * 0.13) / 0.5, 0, 1)
			if w > 0.0 and w < 1.0: draw_arc(pos, alt * (0.35 + 1.0 * (1.0 - pow(1.0 - w, 3))), 0, TAU, 80, Color(cor.lightened(0.6), 1.0 - w), 10.0 * (1.0 - w) + 1.0, true)
	desenha_estouros_menu()
	# a carta: encolhe juntando força e salta no estouro, já com a cara do nível novo
	var salta := 1.0 - 0.07 * junta if ds < 0.0 else 1.0 + 0.2 * exp(-6.5 * ds) * cos(17.0 * ds)
	var tam := Vector2(alt / 1.42, alt) * salta
	carta_pronta("subida", q.k, Rect2(pos - tam / 2, tam), true, false, true, q.de if ds < 0.0 else q.ate, Vector2(h / 1.42, h))
	if ds >= 0.0 and ds < 0.3: draw_colored_polygon(oct(Rect2(pos - tam / 2, tam), tam.x * 0.07), Color(1, 1, 1, pow(1.0 - ds / 0.3, 1.5)))
	if ds < 0.0:
		for i in 7:
			var p := clampf((d - 0.05 - i * 0.035) / (te - 0.3), 0, 1)
			if p <= 0.0 or p >= 1.0: continue
			var de := Vector2(vs.x - 124, rec_c + 34)
			moeda_menu(de.lerp(Vector2(vs.x * 0.86, vs.y * 0.3), p).lerp(Vector2(vs.x * 0.86, vs.y * 0.3).lerp(pos, p), p), 13.0 * (1.0 - 0.35 * p), 1.0, cos(tv * 11 + i))
	if grande and ds >= 0.0 and ds < 0.22: draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 1, 1, 0.45 * (1.0 - ds / 0.22)))
	# o selo do nível na beirada de baixo da carta: o número velho sobe e o novo entra saltando
	var a := foi
	var es := 1.0 + (0.45 * exp(-7.0 * ds) * cos(15.0 * ds) if ds >= 0.0 else 0.0)
	var cs := pos + Vector2(0, tam.y / 2 + 20)
	var ouro := Color("#ffd54f") if ds >= 0.0 else Color("#b9a878")
	base_menu = Transform2D(0.0, Vector2(es, es), 0.0, cs)
	draw_set_transform_matrix(base_menu)
	caixa_lisa(Rect2(-88, -26, 176, 52), Color(ouro, a), 26)
	caixa_lisa(Rect2(-85, -23, 170, 46), Color(Color("#17120a"), a), 23)
	escreve("Nível", Vector2(-22, -1), 27, Color(Color("#fff1d0"), a), false)
	var vira := smoothstep(0.0, 0.16, ds)
	if vira < 1.0: escreve_em(str(q.de), Vector2(46, -1 - 16 * vira), 27, Color(Color("#fff1d0"), a * (1.0 - vira)), 1.2, false, false)
	if vira > 0.0: escreve_em(str(q.ate), Vector2(46, -1 + 16 * (1.0 - vira)), 27, Color(ouro, a * vira), 1.2, false, false)
	base_menu = Transform2D.IDENTITY
	draw_set_transform_matrix(base_menu)
	# os números correndo do valor velho ao novo
	var y := meio.y + h / 2 + 84
	for i in q.linhas.size():
		var l: Array = q.linhas[i]
		var al := clampf((d - 0.12) * 6.0, 0, 1) * (1.0 - sai)
		var e := clampf((ds - 0.1 - i * 0.12) / 0.5, 0, 1)
		var x0 := vs.x / 2 - 200
		if i % 2 == 0: caixa_lisa(Rect2(x0, y - 21, 400, 42), Color(1, 1, 1, 0.08 * al), 12)
		linha_txt(fonte, Vector2(x0 + 18, y + 9), l[0], 26, Color(0.89, 0.94, 0.9, 0.9 * al), 200)
		var num := str(roundi(lerpf(l[1], l[2], 1.0 - pow(1.0 - e, 2))))
		linha_txt(fonte, Vector2(x0 + 212, y + 9), num, 26, Color(Color.WHITE.lerp(Color("#9dffb0"), minf(1.0, e * 3.0)), al), 90, HORIZONTAL_ALIGNMENT_RIGHT)
		var g := clampf((ds - 0.45 - i * 0.12) * 6.0, 0, 1)
		if g > 0.0: escreve_em("+%d" % (l[2] - l[1]), Vector2(x0 + 350, y), 23, Color(Color("#9dffb0"), g * (1.0 - sai)), 0.6 + 0.4 * g + 0.25 * sin(g * PI))
		y += 46
	if grande and ds > 0.12:
		var e2 := clampf((ds - 0.12) / 0.22, 0, 1)
		escreve_em("Nível máximo!" if q.ate >= D.NIVEL_MAX else "Moldura dourada!", Vector2(vs.x / 2, meio.y - h / 2 - 44), 40, Color(Color("#ffe9a8"), e2 * (1.0 - sai)), 0.7 + 0.4 * e2 + 0.2 * sin(e2 * PI), true)
	botoes = [{"r": Rect2(Vector2.ZERO, vs), "f": pula_festa_nv.bind(te)}]

var guia_k := ""                 # a carta da ficha e quando ela entrou
var guia_t := -9.0
## Ficha da carta: arte, papel, o que ela faz, os números do seu nível em quadrinhos e contra quem é forte. No celular, os botões de pôr no
## baralho e de melhorar ficam nela; no PC, onde o clique na carta já faz isso, a fera aparece no lugar deles.
func desenha_guia(r: Rect2, k: String) -> void:
	if r.size.y < 120: return
	if k != guia_k:
		guia_k = k; guia_t = tv
	var c := D.carta(k)
	var cor: Color = D.COR[c.el]
	var livre: bool = perfil.liberada(k)
	var nv: int = perfil.nivel(k) if livre else perfil.nivel_de_chegada(k)      # a trancada mostra o nível com que chega
	painel_pintado(r.grow(5), Color(cor.darkened(0.7), 0.97), 30.0)      # a moldura dourada dos painéis, com a face na cor do elemento
	degrade(Rect2(r.position.x + 10, r.position.y + 8, r.size.x - 20, r.size.y * 0.3), Color(cor.lightened(0.2), 0.16), Color(cor, 0.0))
	# a carta grande à esquerda, no meio da altura do painel
	var alt := minf(r.size.y - 24, 290.0)
	var lado := alt / 1.42
	var cc := r.position + Vector2(12 + lado / 2, r.size.y / 2)
	raios_menu(cc, alt * 0.62, Color(cor.lightened(0.3), 0.28), tv * 0.25)
	brilho_menu(cc, alt * 0.6, Color(cor, 0.3 + 0.1 * sin(tv * 2.2)))
	carta_pronta("ficha", k, Rect2(r.position + Vector2(12, (r.size.y - alt) / 2), Vector2(lado, alt)), true, false, true, nv)
	var x := r.position.x + lado + 28
	var lw := r.end.x - x - 14
	var y := r.position.y + 12
	var fundo := r.end.y - 10
	linha_txt(fonte_titulo, Vector2(x, y + 27), c.nome, 36, Color("#f6e9bd"), lw - 130)
	# o nível em cinco gemas
	for i in D.NIVEL_MAX:
		var g := Vector2(r.end.x - 24 - (D.NIVEL_MAX - 1 - i) * 21, y + 15)
		icone("moeda", g, 25.0, Color.WHITE if i < nv else Color(0.16, 0.18, 0.3, 0.85))      # a gema pintada; apagada, só a sombra dela
	y += 38
	var papel := "%s · %s · nível %d" % [D.EL[c.el], c.papel, nv]
	caixa_lisa(Rect2(x - 4, y - 3, minf(lw + 4, fonte.get_string_size(papel, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 42), 27), Color(cor.darkened(0.5), 0.85), 13)
	glifo(c.el, Vector2(x + 10, y + 10), 19, cor.lightened(0.2))
	linha_txt(fonte, Vector2(x + 25, y + 17), papel, 19, cor.lightened(0.55), lw - 30)
	y += 30
	# de baixo para cima: os botões (no celular), forte e fraca, os números; o que ela faz ocupa o que sobrar
	var com_botao := toque or celular() or (modo_melhora and tela == "baralho")      # vendo os preços o botão "Melhorar" existe também no PC: é o único lugar que gasta moedas
	if com_botao:
		fundo -= 62
		botoes_ficha(Rect2(x, fundo, lw, 62), k, livre)
		fundo -= 6
	if c.curaArea <= 0 and fundo - y > 128:      # a Seiva só cura: não é forte nem fraca
		fundo -= 26
		var fraco := ""
		for e in D.FORTE:
			if D.FORTE[e] == c.el: fraco = e
		var x2 := x
		for q: Array in [["Vence ", D.FORTE[c.el]], ["Perde para ", fraco]]:
			var w1 := fonte.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			caixa_lisa(Rect2(x2 - 6, fundo - 1, w1 + fonte.get_string_size(D.EL[q[1]], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 40, 27), Color(0, 0, 0, 0.3), 13)
			linha_txt(fonte, Vector2(x2, fundo + 19), q[0], 20, Color(0.89, 0.94, 0.9, 0.8))
			glifo(q[1], Vector2(x2 + w1 + 12, fundo + 12), 20, D.COR[q[1]])
			linha_txt(fonte, Vector2(x2 + w1 + 26, fundo + 19), D.EL[q[1]], 20, D.COR[q[1]])
			x2 = x + lw * 0.46
	var nums := numeros_ficha(k, nv)
	var hq := 50.0
	var filas := ceili(nums.size() / 3.0)
	while filas > 1 and fundo - y < filas * hq + 4: filas -= 1
	# sobra pequena demais para a fera (ela pede uns 100): os quadrinhos crescem e ocupam, em vez de ficar um vão entre o texto e os números
	var txt0: String = c.desc + (" Cada %s: vida 000, golpe 000." % D.carta(c.divide).nome if c.divide != "" else "")
	var vao: float = fundo - y - filas * hq - fonte_texto.get_multiline_string_size(txt0, HORIZONTAL_ALIGNMENT_LEFT, lw, 21).y - 14
	var mais := 0.0
	if vao > 4.0 and (vao < 100.0 or c.feitico or not livre): mais = minf(vao / filas, 26.0)
	hq += mais
	fundo -= filas * hq
	var lq := (lw - 12) / 3.0
	for i in mini(nums.size(), filas * 3):
		var q: Array = nums[i]
		var rq := Rect2(x + (i % 3) * (lq + 6), fundo + (i / 3) * hq, lq, hq - 5)
		quadro_pintado(rq)
		linha_txt(fonte_texto, rq.position + Vector2(9, 18 + mais * 0.3), q[0], 18, Color(0.89, 0.94, 0.9, 0.8), lq - 12)
		var sobe: bool = modo_melhora and livre and nv < D.NIVEL_MAX and q.size() > 2      # no modo de melhorar: o valor de agora e o do próximo nível
		var v: String = q[1] + (" › " + q[2] if sobe else "")
		var tam := 21 + roundi(mais * 0.2)
		# o desenho do número (coração, garras, ampulheta...) ao lado do valor, quando os dois cabem sem apertar a letra
		var li := 25.0 + mais * 0.3
		var com_icone: bool = fonte.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x <= lq - 18 - li
		var folga := (li + 4.0) if com_icone else 0.0
		while tam > 14 and fonte.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > lq - 14 - folga: tam -= 1
		if com_icone:
			var ni := 7
			for nome_i: String in ICONE_FICHA:
				if q[0].begins_with(nome_i): ni = ICONE_FICHA[nome_i]; break
			draw_texture_rect_region(_t("ui/icones_ficha"), Rect2(rq.position + Vector2(7, 32 + mais * 0.7 - li / 2), Vector2(li, li)), Rect2((ni % 4) * 96, (ni / 4) * 96, 96, 96))
		linha_txt(fonte, rq.position + Vector2(9 + folga, 39 + mais * 0.7), v, tam, Color("#9dffb0") if sobe else Color.WHITE)
	# o que ela faz (e o que solta ao cair), no espaço que sobrou
	var txt: String = c.desc
	if c.divide != "":
		var z := D.carta(c.divide)
		var m := 1.0 + (nv - 1) * D.NIVEL_GANHO
		txt += " Cada %s: vida %d, golpe %d." % [z.nome, roundi(z.hp * m), roundi(z.dano * m)]
	var area := Vector2(lw, fundo - y - 6)
	if area.y >= 22:
		var tam := letra_que_cabe(fonte_texto, txt, area, 21, 16)
		var h1 := fonte_texto.get_multiline_string_size("A", HORIZONTAL_ALIGNMENT_LEFT, -1, tam).y
		texto_quebrado(Vector2(x, y + 4 + tam * 0.86), txt, lw, tam, Color(0.89, 0.94, 0.9, 0.95), maxi(1, roundi(area.y / h1)))
		# no espaço vazio, a fera como ela é na partida; trocou de carta, a nova chega pulando
		var sobra := minf(area.y - fonte_texto.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, lw, tam).y - 40, 190.0)
		if not c.feitico and livre and sobra >= 70: fera_lobby(k, Vector2(r.end.x - 24 - sobra * 0.6, fundo - 8), sobra, 1, Color.WHITE, guia_t, true, 0.35)

## Qual desenho de arte/ui/icones_ficha.png vai com cada número da ficha, pelo começo do nome (o que não estiver aqui leva a estrela).
const ICONE_FICHA := {"Vida": 0, "Golpe": 1, "Dano": 1, "Um golpe": 2, "Dura": 2, "Prende": 2, "Atordoa": 2, "Solta": 2, "Alcance": 3, "Tamanho": 3,
	"Passo": 4, "Empurra": 4, "Acerta": 5, "Ele acerta": 5, "Pega": 5, "Cura": 6}
var _sb_quadro: StyleBoxTexture
## O quadrinho pintado (azul fundo com um fio dourado), esticado para o retângulo pedido.
func quadro_pintado(r: Rect2) -> void:
	if _sb_quadro == null:
		_sb_quadro = StyleBoxTexture.new()
		_sb_quadro.texture = _t("ui/quadro")
		_sb_quadro.set_texture_margin_all(14)
	draw_style_box(_sb_quadro, r)
## Os números da carta no nível nv: [nome, valor, valor no próximo nível (só nos que mudam)].
func numeros_ficha(k: String, nv: int) -> Array:
	var c := D.carta(k)
	var m0 := 1.0 + (nv - 1) * D.NIVEL_GANHO
	var m1 := 1.0 + nv * D.NIVEL_GANHO
	var par := func(nome: String, v: float, fim := "") -> Array: return [nome, Perfil.milhar(roundi(v * m0)) + fim, Perfil.milhar(roundi(v * m1))]
	var acerta := "só totens" if c.soEstr else ("chão e ar" if c.ar else "só chão")
	var l := []
	if c.feitico:
		l.append(par.call("Cura", c.curaArea) if c.curaArea > 0 else par.call("Dano", c.dano))
		l.append(["Tamanho", decimal_br(c.raio * 2) + " casas"])
		if c.raiz > 0: l.append(["Prende por", decimal_br(c.raiz) + " s"])
		elif c.atordoa > 0: l.append(["Atordoa por", decimal_br(c.atordoa) + " s"])
		elif c.empurra > 0: l.append(["Empurra", decimal_br(c.empurra) + " casas"])
		l.append(["Pega", "suas feras" if c.curaArea > 0 else ("só chão" if c.raiz > 0 else "chão e ar")])
		return l
	l.append(par.call("Vida de cada" if c.qtd > 1 else "Vida", c.hp, " ×%d" % int(c.qtd) if c.qtd > 1 else ""))
	if c.gera != "":
		var z := D.carta(c.gera)
		l.append(["Solta " + z.nome, "a cada %s s" % decimal_br(c.tGera)])
		l.append(["Dura", "%d s" % int(c.vida)])
		l.append(par.call("Vida dele", z.hp)); l.append(par.call("Golpe dele", z.dano))
		l.append(["Ele acerta", "chão e ar" if z.ar else "só chão"])
		return l
	l.append(par.call("Golpe", c.dano))
	if c.cura > 0: l.append([par.call("Cura por segundo", c.cura)[0], str(roundi(c.cura * m0)), str(roundi(c.cura * m1))])
	else: l.append(["Um golpe a cada", decimal_br(c.cad) + " s"])
	l.append(["Alcance", "corpo a corpo" if c.alc < 1 else decimal_br(c.alc) + " casas"])
	l.append(["Dura", "%d s" % int(c.vida)] if c.predio else ["Passo", passo_de(c)])
	l.append(["Acerta", acerta])
	return l

## Os botões da ficha (no celular; no PC, só vendo os preços): pôr ou tirar do baralho e melhorar pelo preço. Na carta trancada, onde ela se libera.
func botoes_ficha(r: Rect2, k: String, livre: bool) -> void:
	if not livre:
		var lg: Array = perfil.LIGAS[int(D.carta(k).liga)]
		caixa_lisa(r, Color(0, 0, 0, 0.35), 12)
		escreve("Chega na Liga %s, com %s troféus" % [lg[1], Perfil.milhar(lg[0])], r.get_center() + Vector2(0, -1), 19, Color("#ffd54f"), false)
		return
	var custo: int = perfil.custo_nivel(k)
	var r1 := Rect2(r.position, Vector2(r.size.x * 0.5 - 5, r.size.y))
	var r2 := Rect2(r.position + Vector2(r.size.x * 0.5 + 5, 0), r1.size)
	var dentro: bool = perfil.baralho.has(k)
	var cheio: bool = not dentro and perfil.baralho.size() >= 8
	if modo_melhora: r2 = r      # melhorando, a ficha só melhora: mexer no baralho fica para a outra vista
	elif cheio:      # não é botão: um aviso, como o da carta trancada
		caixa_lisa(r1, Color(0, 0, 0, 0.35), 12)
		escreve("Baralho cheio", r1.get_center() + Vector2(0, -12), 19, Color("#ffd54f"), false)
		escreve("tire uma carta", r1.get_center() + Vector2(0, 11), 17, Color(0.89, 0.94, 0.9, 0.85), false)
	else:
		botao_vivo(r1, "Tirar do baralho" if dentro else "Pôr no baralho", poe_ou_tira.bind(k), Color("#7a3636") if dentro else Color("#2f8a5a"), 20)
		folga_toque(6)
	if custo < 0:
		caixa_lisa(r2, Color("#ffd54f", 0.5), 12)
		caixa_lisa(r2.grow(-2), Color("#241c08"), 11)
		escreve("Nível máximo", r2.get_center() + Vector2(0, -1), 20, Color("#ffe08a"), false)
		return
	var paga: bool = perfil.moedas >= custo
	var s := botao_vivo(r2, "", compra_nivel.bind(k), Color("#8a6a1c") if paga else Color("#34383c"))
	folga_toque(6)
	var t1 := "Melhorar"
	var t2 := Perfil.milhar(custo)
	var w1 := fonte.get_string_size(t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var w2 := fonte.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var xb := r2.get_center().x - (w1 + 28 + w2) / 2
	var yb := r2.get_center().y - (3.0 if s > 0.95 else 0.0)
	escreve(t1, Vector2(xb + w1 / 2, yb), 20, Color.WHITE)
	moeda_menu(Vector2(xb + w1 + 17, yb), 9.5)
	escreve(t2, Vector2(xb + w1 + 28 + w2 / 2, yb), 20, Color("#fff3c4") if paga else Color("#ff9a90"))

var fim_tocou := 0            # linhas do painel do fim que já tocaram o seu som ao aparecer
var fim_dur := 2.0            # quando a última peça do painel acaba de chegar, contado da abertura: até lá, tocar fora dos botões mostra tudo
var fim_liga_t := -1.0        # quando o escudo da liga nova bate no meio do painel (-1: não subiu de liga)
var fim_liga_passo := 0       # 1: a barra encheu (o som da expectativa); 2: o escudo bateu (a fanfarra); 3: pousou na linha "Nova liga"
var fim_soma: Array = []      # prêmios com linha própria: entram na conta das moedas quando a linha aparece ([hora, quanto])
const FIM_ENTRA := 0.35       # entrada do painel
const FIM_LIGA_FICA := 1.75   # o escudo grande no meio do painel
const FIM_LIGA_VOO := 0.45    # e o voo dele até a linha

## A hora de cada linha do painel do fim, contada da abertura, e por último a do baú. O que aconteceu na partida passa depressa; cada prêmio
## tem a sua vez; e a subida de liga segura as linhas seguintes enquanto o escudo grande está no meio do painel.
func horas_do_fim(linhas: Array) -> PackedFloat32Array:
	var h := PackedFloat32Array()
	var t := 0.25
	fim_liga_t = -1.0
	fim_soma.clear()
	for l in linhas:
		match l[0]:
			"causa", "placar", "numeros": h.append(t); t += 0.12
			"moedas": t += 0.04; h.append(t); t += 0.3
			"trofeus": h.append(t); t += 0.3
			"liga":
				fim_liga_t = t + 0.5          # antes, a barra dos troféus enche até a ponta
				t = fim_liga_t + FIM_LIGA_FICA + FIM_LIGA_VOO
				h.append(t - 0.3)             # a linha já está no lugar quando o escudo pousa nela
				fim_soma.append([t, premio.get("liga_bonus", 0)])
				t += 0.3
			"rival": h.append(t); t += 0.35
			"novas": h.append(t); t += 0.5
			"missao": h.append(t); fim_soma.append([t, perfil.MISSAO_PREMIO]); t += 0.25
			"missoes": h.append(t); fim_soma.append([t, perfil.MISSAO_PREMIO * premio.get("cumpridas", []).size()]); t += 0.25
			_: h.append(t); t += 0.25
	h.append(t + 0.1)
	return h

## Painel do fim: entra subindo depois do final no vale, e as linhas (causa, placar, prêmios) aparecem uma a uma. O placar e a mão saem de
## cena e ele usa a tela inteira; se ainda assim não couber, os botões vão lado a lado, as missões viram uma linha e o baú encolhe.
## Quem aparece em cima do painel do fim: na vitória, as três feras que você mais chamou; na derrota, a do rival.
func festa_do_fim() -> Array:
	var v: int = p.fim.vencedor
	if v < 0: return []
	var l: Array = p.baralhos[v].filter(func(k): return not D.carta(k).feitico)
	l.sort_custom(func(a, b): return p.stats.uso[v].get(a, 0) > p.stats.uso[v].get(b, 0))
	return l.slice(0, 3 if v == 0 else 1)

func desenha_fim(vs: Vector2) -> void:
	botoes.clear()     # só valem os botões do painel: as cartas da mão e o II ficam por baixo do escuro
	var tf := tv - fim_t0                                          # tempo desde que o painel abriu
	var falta_ver: bool = tf < fim_dur or (not bau.is_empty() and bau.fase == "aberto" and tv - bau.t0 < 1.5)
	if tf > 0.6 and falta_ver: botoes.append({"r": Rect2(Vector2.ZERO, vs), "f": adianta_fim})      # tocar fora dos botões mostra tudo de uma vez
	var ent := 1.0 - pow(1.0 - clampf(tf / FIM_ENTRA, 0.0, 1.0), 3)     # entrada do painel
	var pronto := tf > 0.6        # folga: os últimos toques da partida não apertam nada sem querer
	# o vale escurece, e o placar e a mão somem atrás de duas faixas que se desmancham nele: o painel fica sozinho na tela
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.01, 0.01, 0.03, 0.66 * ent))
	var noite := Color(0.025, 0.022, 0.05, ent)
	draw_rect(Rect2(0, 0, vs.x, TOPO), noite)
	degrade(Rect2(0, TOPO, vs.x, 140), noite, Color(noite, 0.0))
	degrade(Rect2(0, vs.y - MAO - 220, vs.x, 220), Color(noite, 0.0), noite)
	draw_rect(Rect2(0, vs.y - MAO, vs.x, MAO), noite)
	var v: int = p.fim.vencedor
	if v == 0: fogos_vitoria(vs, tf)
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
	var top := (156.0 if v == 0 else 100.0) + rec_c      # na vitória, lugar para as feras que comemoram
	var lim := vs.y - rec_b - 16        # até onde o painel pode ir: a tela inteira, fora o recorte de baixo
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
			if not premio.novas.is_empty(): linhas.append(["novas", 152.0])
			if aperto >= 2 and cumpridas.size() >= 2: linhas.append(["missoes", 26.0])
			else:
				for m in cumpridas: linhas.append(["missao", 26.0, m])
		if conselho != "": linhas.append(["dica", dh + 14.0])
		alt = 66.0 + 4.0 + (154.0 if aperto < 1 else 88.0)
		if not bau.is_empty(): alt += 170.0 if aperto < 3 else 136.0
		for l in linhas: alt += l[1]
		if top + alt <= lim or aperto >= 3: break
		aperto += 1
	var horas := horas_do_fim(linhas)
	fim_dur = horas[linhas.size() if not bau.is_empty() else linhas.size() - 1] + 0.3
	# onde sobra tela, o painel inteiro cresce (até 1,3): a letra fica do tamanho de se ler no celular. Daqui para baixo as medidas são as
	# dele; quem põe na tela é a base_menu, e os botões são convertidos no fim
	var amplia := clampf(minf((lim - top) / alt, (vs.x - 24) / pw), 1.0, 1.3)
	var topo_t := maxf(top, lerpf(top, lim - alt * amplia, 0.55))      # no meio do espaço livre: em celular alto os botões descem para perto do polegar
	var acima_t := (topo_t - rec_c) / amplia      # o que há de tela em cima dele
	top = topo_t
	fim_alt = alt
	# ---- entrada: o painel sobe 60 px e cresce de 92% a 100% em volta do centro
	var painel := Rect2(cx - pw / 2, top, pw, alt)
	var meio := painel.get_center()
	var cresce := lerpf(0.92, 1.0, ent) * amplia
	base_menu = Transform2D(0.0, Vector2(cresce, cresce), 0.0, Vector2(meio.x, topo_t + alt * amplia / 2 + 60.0 * (1.0 - ent))) * Transform2D(0.0, -meio)
	draw_set_transform_matrix(base_menu)
	var mouse_t := mouse
	mouse = base_menu.affine_inverse() * mouse      # os botões do painel comparam o ponteiro nas medidas dele
	var toca_tudo := botoes.duplicate()
	botoes.clear()
	letra_x = amplia
	var y := top + 20             # altura do título
	if v == 0: raios_menu(Vector2(cx, y), vs.x * 0.72, Color(1, 0.85, 0.4, 0.2 * ent), tv * 0.4)
	# quem venceu aparece em cima da faixa: na vitória, as três feras que você mais chamou, pulando; na derrota, a do rival
	var festa := festa_do_fim()
	for i in range(festa.size() - 1, -1, -1):
		var ef := clampf((tf - 0.25 - i * 0.12) * 4.0, 0.0, 1.0)
		if ef <= 0.0: continue
		var alt_f: float = minf([158.0, 122.0, 122.0][i], acima_t - 14.0)      # painel alto: encolhe para a cabeça não sair da tela nem no pulo
		# na vitória elas comemoram pulando, uma depois da outra; na derrota, a do rival só respira
		var pq := pulo_lobby(fposmod(tv * 1.5 + i * 0.23, 1.0)) if v == 0 else Vector3(0, 1.0 - 0.012 * sin(tv * 2.3), 1.0 + 0.017 * sin(tv * 2.3))
		var pf := Vector2(cx + [0.0, -140.0, 140.0][i], y - 8 + 40.0 * (1.0 - ef) - pq.x * 15.0)
		draw_set_transform_matrix(base_menu * Transform2D(0.0, Vector2(pq.y, pq.z), 0.0, pf))
		if tem_pintada(festa[i]):      # as mesmas feras pintadas do lobby
			var tpf := _t("feras/p/" + festa[i])
			var tzf := tpf.get_size()
			var kf := alt_f * 1.1 / maxf(tzf.y, tzf.x * 0.78)
			draw_texture_rect(tpf, Rect2(-tzf.x * kf / 2, -tzf.y * kf, tzf.x * kf, tzf.y * kf), false, Color(1, 1, 1, ef))
		else: rosto_fera("g/" + festa[i], Vector2(0, -alt_f * 0.5), alt_f, Color(1, 1, 1, ef))
		draw_set_transform_matrix(base_menu)
	painel_pintado(painel.grow(3), Color(0.1, 0.085, 0.19, 0.98))
	caixa(painel.grow(-12), Color(0, 0, 0, 0), Color(cor, 0.35), 2, 12, false)
	# faixa do título, com pontas cortadas
	var fw := pw * 0.86; var fh := 66.0; var fx := cx - fw / 2; var fy := y - 34
	var escura := cor.darkened(0.55)
	for lado in [-1, 1]:
		var px: float = cx + lado * fw / 2
		draw_colored_polygon(PackedVector2Array([Vector2(px - lado * 30, fy + 12), Vector2(px + lado * 26, fy + 12), Vector2(px + lado * 12, fy + fh / 2 + 6), Vector2(px + lado * 26, fy + fh), Vector2(px - lado * 30, fy + fh)]), escura.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([Vector2(fx, fy), Vector2(fx + fw, fy), Vector2(fx + fw - 8, fy + fh - 10), Vector2(fx + 8, fy + fh - 10)]), escura)
	draw_rect(Rect2(fx + 6, fy + 4, fw - 12, 6), Color(1, 1, 1, 0.12))
	draw_polyline(PackedVector2Array([Vector2(fx, fy), Vector2(fx + fw, fy), Vector2(fx + fw - 8, fy + fh - 10), Vector2(fx + 8, fy + fh - 10), Vector2(fx, fy)]), cor, 2.0, true)
	escreve_em(titulo, Vector2(cx, y - 6), 40, cor.lightened(0.2), 1.35, true)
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
	var livre_y := cy                    # onde começa o espaço ainda vazio quando o escudo grande aparece
	for i in linhas.size():
		var l: Array = linhas[i]
		var t_l: float = horas[i]
		if tf >= t_l and fim_tocou <= i:
			fim_tocou = i + 1
			if l[0] in ["moedas", "missao", "missoes"]: som.toca("moeda")
			elif l[0] == "novas": som.toca("vira")
			elif l[0] != "liga": som.toca("clique")      # a subida de liga tem a fanfarra dela
		var ra := clampf((tf - t_l) / 0.15, 0.0, 1.0)
		var yy := cy + (1.0 - ra) * 10.0
		var lr := Rect2(cx - lw / 2, yy, lw, 34)          # caixa das linhas de prêmio
		if l[0] == "liga":
			liga_ic = Vector2(lr.position.x + 22, cy + 17)
			livre_y = cy
		if ra > 0.0:
			match l[0]:
				"causa": escreve(txt, Vector2(cx, yy + 16), 18, Color(0.9, 0.94, 0.9, ra))
				"placar":
					escreve("%d × %d" % [pt[0], pt[1]], Vector2(cx, yy + 20), 34, Color(1, 1, 1, ra), true, true)
					var eu := fonte.get_string_size("Você", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x      # de quem é cada lado do placar
					linha_txt(fonte, Vector2(cx - 58 - eu, yy + 27), "Você", 20, Color(D.COR.luar, 0.9 * ra))
					linha_txt(fonte, Vector2(cx + 58, yy + 27), p.rival.nome if p.rival != null else "Rival", 20, Color(D.COR.ocaso.lightened(0.25), 0.9 * ra))
				"numeros": escreve("%s · %s de dano em totens" % [plural(p.stats.cartas[0], "carta jogada", "cartas jogadas"), Perfil.milhar(roundi(p.stats.dano_estr[0]))], Vector2(cx, yy + 14), 15, Color(1, 1, 1, 0.7 * ra), false)
				"moedas": linha_moedas(lr, ra, tf - t_l)
				"trofeus": linha_trofeus(lr, ra, tf - t_l)
				"liga": linha_liga(lr, ra, tf)
				"rival": linha_rival(lr, ra, tf - t_l, novo)
				"novas":
					# as cartas liberadas chegam viradas: quem são, o lobby apresenta uma por uma
					var ks: Array = premio.novas
					escreve("%d cartas novas esperam você no lobby!" % ks.size() if ks.size() > 1 else "Uma carta nova espera você no lobby!", Vector2(cx, yy + 10), 18, Color(Color("#9dffb0"), ra))
					var cw := 68.0      # cabem na linha com folga: maiores, encostavam no texto da missão logo abaixo
					var ch := cw * 1.42
					var n: int = mini(ks.size(), 4)
					var x0 := cx - (n * cw + (n - 1) * 16) / 2
					for q in n:
						var e := clampf((tf - t_l - 0.1 - q * 0.15) * 3.0, 0.0, 1.0)
						if e <= 0.0: continue
						var sc := 0.6 + 0.4 * (1.0 - pow(1.0 - e, 3)) + 0.08 * sin(e * PI)
						var cc := Vector2(x0 + q * (cw + 16) + cw / 2, yy + 30 + ch / 2 + 3.0 * sin(tv * 2.6 + q))
						brilho_menu(cc, cw * 1.2 * sc, Color(D.COR[D.carta(ks[q]).el], (0.5 + 0.2 * sin(tv * 3.0 + q * 2.0)) * e))
						draw_set_transform_matrix(base_menu * Transform2D((q - (n - 1) / 2.0) * 0.07 + 0.02 * sin(tv * 2.1 + q), Vector2(sc, sc), 0.0, cc))
						carta_pronta("verso fim", "costas", Rect2(-cw / 2, -ch / 2, cw, ch), true, false, false)
						draw_set_transform_matrix(base_menu)
				"missao": escreve("Missão cumprida: " + l[2] + " (+%d)" % perfil.MISSAO_PREMIO, Vector2(cx, yy + 12), 16, Color(Color("#9dffb0"), ra))
				"missoes": escreve("%d missões cumpridas (+%d)" % [cumpridas.size(), cumpridas.size() * perfil.MISSAO_PREMIO], Vector2(cx, yy + 12), 16, Color(Color("#9dffb0"), ra))
				"dica":
					# conselho da derrota, quebrado dentro do painel
					texto_quebrado(Vector2(painel.position.x + 24, yy + 4 + fonte_texto.get_ascent(17)), conselho, pw - 48, 17, Color(0.89, 0.94, 0.9, 0.85 * ra), 3, HORIZONTAL_ALIGNMENT_CENTER)
		cy += l[1]
	cy += 4
	# ---- baú da vitória (as moedas dele já entraram; abrir mostra quanto era)
	var chama_bau: bool = not bau.is_empty() and bau.fase != "aberto"      # o baú por abrir é o que falta tocar: é ele quem chama, e não o botão
	if not bau.is_empty():
		var tam := 190.0 if aperto < 3 else 150.0
		var t_b: float = horas[linhas.size()]
		if tf >= t_b and fim_tocou <= linhas.size():
			fim_tocou = linhas.size() + 1; som.toca("pouso")
		var rb := clampf((tf - t_b) / 0.25, 0.0, 1.0)
		if rb > 0.0:
			# a imagem guarda em cima o lugar da tampa aberta: fechado, é ali que fica a chamada, apontando para ele
			var cb := Vector2(cx, cy + tam * 0.53 - (1.0 - rb) * 30.0)
			desenha_bau(cb, tam, rb)
			if pronto: botoes.append({"r": Rect2(cx - tam * 0.5, cb.y - tam * 0.5, tam, tam * 0.8), "f": abre_bau_clique})
			if bau.fase == "fechado":
				var yl := cb.y - tam * 0.4 + 3.0 * sin(tv * 5.0)
				var chamada := verbo() + " no baú"
				var wl := fonte.get_string_size(chamada, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 34
				var ouro := Color("#ffd54f")
				draw_colored_polygon(PackedVector2Array([Vector2(cx - 9, yl + 13), Vector2(cx + 9, yl + 13), Vector2(cx, yl + 24)]), Color(ouro, rb))
				caixa_lisa(Rect2(cx - wl / 2, yl - 15, wl, 30), Color(ouro, rb), 15)
				caixa_lisa(Rect2(cx - wl / 2 + 2, yl - 13, wl - 4, 26), Color(0.17, 0.12, 0.04, rb), 13)
				escreve(chamada, Vector2(cx, yl - 1), 17, Color(Color("#fff1c4"), rb), false)
		cy += 170.0 if aperto < 3 else 136.0
	# ---- botões: a revanche (ou já o rival novo) e o lobby. Com tudo mostrado e nada mais para abrir, o principal acende de leve
	var principal: String = ("Enfrentar " + D.RIVAIS[novo].nome) if novo >= 0 else "Jogar de novo"
	var r1 := Rect2(cx - 246, cy + 10, 236, 56) if aperto >= 1 else Rect2(cx - 130, cy + 10, 260, 56)
	var r2 := Rect2(cx + 10, cy + 10, 236, 56) if aperto >= 1 else Rect2(cx - 130, cy + 76, 260, 56)
	if pronto and not falta_ver and not chama_bau:
		var pisca := 0.5 + 0.5 * sin(tv * 3.2)
		contorno(r1.grow(3.0 + 3.0 * pisca), Color(Color("#d9b8ff"), 0.55 * (1.0 - pisca)), 3, 16)
	botao_fim(r1, principal, proxima_partida, Color("#6a3fb0"), pronto)
	botao_fim(r2, "Lobby", sai_do_fim, Color("#2a5a4c"), pronto)
	# ---- subida de liga: o escudo grande bate no meio do espaço que as linhas seguintes ainda não ocuparam
	if fim_liga_t >= 0.0: desenha_subida(Vector2(cx, (livre_y + cy) / 2), liga_ic, tf, cy - livre_y)
	if not bau.is_empty() and bau.fase == "aberto": moedas_do_bau_voando()
	desenha_estouros_menu()
	mouse = mouse_t
	for b in botoes: b.r = base_menu * b.r
	botoes = toca_tudo + botoes
	letra_x = 1.0
	base_menu = Transform2D.IDENTITY
	draw_set_transform_matrix(base_menu)
	if p.fim.vencedor == 0: confete_vitoria(vs, tf)
	if fenda_fecha: botoes = [{"r": Rect2(Vector2.ZERO, vs), "f": func(): pass, "mudo": true}]      # já está saindo: nada mais responde

## Fogos por trás do painel da vitória: sobem das beiradas da tela e abrem em flor, um a cada meio segundo, em cores que se revezam.
func fogos_vitoria(vs: Vector2, tf: float) -> void:
	var cores: Array[Color] = [Color("#ffd54f"), Color("#ff7a5a"), Color("#7ad7ff"), Color("#b77cff"), Color("#8be07a")]
	for q in 5:
		var ciclo := 2.5
		var n := floorf((tf - q * 0.5) / ciclo)
		if n < 0.0: continue
		var u := (tf - q * 0.5) - n * ciclo
		var sem := fposmod((n * 5.0 + q) * 0.618034, 1.0)
		var alvo := Vector2(vs.x * (0.1 + 0.8 * sem), vs.y * (0.035 + 0.1 * fposmod(sem * 7.3, 1.0)))      # na faixa livre acima do painel
		var cf: Color = cores[int(n * 3.0 + q) % cores.size()]
		if u < 0.45:      # o rastro subindo
			var su := u / 0.45
			var pr := Vector2(alvo.x + (0.5 - sem) * 60.0 * (1.0 - su), lerpf(vs.y * 0.6, alvo.y, 1.0 - pow(1.0 - su, 2)))
			luz(pr, 9.0, Color(1, 0.95, 0.8, 0.95))
			luz(pr + Vector2(0, 16), 5.0, Color(1, 0.8, 0.5, 0.6), 3.5)
			continue
		var ab := (u - 0.45) / 1.3
		if ab > 1.0: continue
		var abre := 1.0 - pow(1.0 - ab, 3)
		var raio := (56.0 + 44.0 * sem) * abre
		var af := 1.0 - ab * ab
		if ab < 0.2: luz(alvo, 130.0 * (1.0 - ab / 0.2) + 30.0, Color(1, 1, 0.9, 0.9 * (1.0 - ab / 0.2)))
		luz(alvo, raio * 1.5, Color(cf, 0.22 * af))      # o clarão colorido que a flor deixa no céu
		for g in 22:
			var ang := g * TAU / 22.0 + sem * 3.0
			for cam in 2:
				var rr := raio * (1.0 if cam == 0 else 0.58)
				var dirg := Vector2(cos(ang + cam * 0.17), sin(ang + cam * 0.17))
				var cai := Vector2(0, 46.0 * ab * ab)
				var pisca := 0.6 + 0.4 * sin(tv * 22.0 + g)
				for rastro in 3:      # cada faísca arrasta dois pontos mais fracos atrás dela
					luz(alvo + dirg * rr * (1.0 - rastro * 0.13) + cai, (6.0 - cam * 1.5) * (1.0 - rastro * 0.28), Color(cf.lightened(0.3 * cam), af * pisca * (1.0 - rastro * 0.36)))
	# luz dourada atrás das feras que comemoram, e brilhos piscando na faixa do título
	var ct := Vector2(vs.x / 2, vs.y * 0.1)
	var chega := clampf(tf / 0.6, 0, 1)
	luz(ct, vs.x * 0.7, Color(1.0, 0.75, 0.3, 0.26 * chega))
	luz_raios(ct, vs.x * 0.95 * chega, Color(1.0, 0.82, 0.4, 0.2 * chega), tv * 0.2, 16, 0.05)
	for qb in 9:
		var bb2 := maxf(0.0, sin(tv * 3.2 + qb * 2.4))
		var pb2 := Vector2(vs.x * (0.14 + 0.72 * fposmod(qb * 0.618034, 1.0)), vs.y * (0.115 + 0.05 * fposmod(qb * 0.377, 1.0)))
		luz(pb2, 22.0 * bb2, Color(1, 0.95, 0.7, bb2 * chega))
		luz(pb2, 46.0 * bb2, Color(1, 0.95, 0.7, 0.8 * bb2 * chega), 0.06)
		luz(pb2, 46.0 * bb2 * 0.06, Color(1, 0.95, 0.7, 0.8 * bb2 * chega), 16.0)

## Confete caindo por cima do painel da vitória: uma chuva forte nos primeiros segundos, depois só alguns papéis de vez em quando.
func confete_vitoria(vs: Vector2, tf: float) -> void:
	var cores: Array[Color] = [Color("#ffd54f"), Color("#ff7a5a"), Color("#7ad7ff"), Color("#b77cff"), Color("#8be07a"), Color("#ff8ad0")]
	var forte := clampf(1.0 - (tf - 2.5) / 2.0, 0.22, 1.0)
	for q in 70:
		if q > 70.0 * forte: break
		var sem := fposmod(q * 0.618034, 1.0)
		var dura := 2.2 + 1.6 * fposmod(q * 0.377, 1.0)
		var u := fposmod((tf + sem * dura) / dura, 1.0)
		if tf < sem * 0.9: continue      # entram aos poucos
		var x := vs.x * fposmod(sem * 13.7 + 0.11 * q, 1.0) + sin(tf * (1.3 + sem) + q) * 26.0
		var y := -20.0 + u * (vs.y + 40.0)
		var gira := tf * (3.0 + 4.0 * sem) + q
		var lc := 6.0 + 5.0 * fposmod(q * 0.23, 1.0)
		var eixo := Vector2(cos(gira), sin(gira)) * lc
		var vira := lc * 0.55 * cos(gira * 1.7 + q)
		if absf(vira) < 0.9: vira = 0.9      # de lado o papel ainda tem espessura (um polígono sem área não se desenha)
		var nrm := Vector2(-eixo.y, eixo.x).normalized() * vira      # o papel vira de lado: a largura some e volta
		var cc: Color = cores[q % cores.size()]
		draw_colored_polygon(PackedVector2Array([Vector2(x, y) - eixo - nrm, Vector2(x, y) + eixo - nrm, Vector2(x, y) + eixo + nrm, Vector2(x, y) - eixo + nrm]), Color(cc.lightened(0.25 * maxf(0.0, cos(gira * 1.7 + q))), 0.9 * minf(1.0, (1.0 - u) * 5.0)))

## Abre o painel do fim: a fanfarra pelo resultado e o baú da vitória.
func abre_fim() -> void:
	tela = "fim"
	final_t = 0.0
	fim_t0 = tv
	fim_tocou = 0
	fim_dur = 99.0      # o painel faz a conta no primeiro quadro
	fim_liga_t = -1.0
	fim_liga_passo = 0
	if premio.bau > 0:
		bau = {"fase": "fechado", "valor": premio.bau, "t0": 0.0}
		_t("ui/bau"); _t("ui/bau_aberto")      # carregadas agora, e não no quadro em que ele estoura
	var v: int = p.fim.vencedor
	som.toca("vitoria" if v == 0 else ("empate" if v < 0 else "derrota"))
	if v == 0:
		vibra("vitoria")
		get_tree().create_timer(0.24).timeout.connect(vibra.bind("vitoria_fim"))

## Tocar fora dos botões: as linhas que faltam aparecem de uma vez e as moedas do baú chegam na hora. A fanfarra da liga nova não se perde:
## se o escudo ainda não tinha aparecido, ela toca agora, com ele já pousado na linha.
func adianta_fim() -> void:
	if tv - fim_t0 < fim_dur:
		fim_t0 = tv - fim_dur
		fim_tocou = 99
		if fim_liga_t >= 0.0 and fim_liga_passo < 2:
			som.toca("liga"); vibra("nivel")
		fim_liga_passo = 3
	if not bau.is_empty() and bau.fase == "aberto": bau.t0 = minf(bau.t0, tv - 2.0)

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
	return "Toque" if toque or celular() else "Clique"

## Botão do painel do fim: antes da folga fica meio apagado e ainda não responde; o texto encolhe se não couber.
func botao_fim(r: Rect2, txt: String, f: Callable, cor: Color, pronto: bool) -> void:
	var s := mola_menu(r) if pronto else 1.0
	botao(Rect2(r.get_center() - r.size * s / 2, r.size * s), "", f, cor if pronto else Color(cor, 0.5))
	botoes[-1].r = r.grow(5)
	if not pronto: botoes.pop_back()
	var tam := 22
	while tam > 14 and fonte.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(tam * 1.12)).x > r.size.x - 28: tam -= 1
	escreve_em(txt, r.get_center() + Vector2(0, -3.0 if s > 0.95 else 0.0), tam, Color(1, 1, 1, 1.0 if pronto else 0.5), s)

## Linha das moedas: o número conta subindo e ganha as moedas do baú conforme elas chegam. À direita, quanto falta para a próxima
## melhoria do baralho, para toda moeda ter para onde ir; quando já dá para pagar, tocar na linha leva direto para lá.
var moedas_ic := Vector2.ZERO    # onde as moedas do baú pousam
func linha_moedas(lr: Rect2, a: float, t: float) -> void:
	var dourado := Color("#ffd54f")
	var caiu := bau_caiu()
	var pula := 0.0
	if not bau.is_empty() and bau.fase == "aberto" and caiu > 0:
		var d: float = tv - bau.t0 - _bau_pousa(caiu - 1)      # desde que a última moeda pousou
		pula = exp(-9.0 * d)
	# a liga nova e as missões cumpridas têm linha própria: o que elas pagam entra na conta quando a linha aparece, e a caixa salta
	var tf := tv - fim_t0
	var a_parte := 0
	var chegou := 0.0
	for q in fim_soma:
		a_parte += q[1]
		if tf >= q[0]:
			chegou += q[1] * minf(1.0, (tf - q[0]) / 0.25)
			pula = maxf(pula, exp(-9.0 * (tf - q[0])))
	caixa(lr, Color(1, 1, 1, 0.05 * a).lerp(Color(1, 0.84, 0.31, 0.3 * a), pula), Color(dourado, lerpf(0.25, 1.0, pula) * a), 1, 17, false)
	moedas_ic = lr.position + Vector2(22, 17)
	moeda_menu(moedas_ic, 10.0 * (1.0 + 0.4 * pula), a)
	# o total da partida: vitória, totens, subida de liga, missões cumpridas e o que já caiu do baú
	var do_bau: int = 0 if bau.is_empty() else roundi(float(bau.valor) * caiu / BAU_MOEDAS)
	var ganho: int = premio.moedas + premio.get("cumpridas", []).size() * perfil.MISSAO_PREMIO
	var contado := roundi((ganho - a_parte) * clampf((t - 0.05) / 0.5, 0.0, 1.0) + chegou)
	var agora: int = perfil.moedas - (0 if bau.is_empty() else bau.valor - do_bau) - (ganho - contado)
	var s1 := "+%d moedas" % (contado + do_bau) if ganho > 0 else "0 moedas"
	escreve_em(s1, Vector2(lr.position.x + 44 + fonte.get_string_size(s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x / 2, lr.get_center().y), 20, Color(dourado, a), 1.0 + 0.1 * pula, false, false)
	var preco := 0                  # a melhoria mais barata do baralho (0 = tudo no nível máximo)
	for k in perfil.baralho:
		var pk: int = perfil.custo_nivel(k)
		if pk > 0 and (preco == 0 or pk < preco): preco = pk
	if preco == 0:
		escreve("agora " + Perfil.milhar(agora), Vector2(lr.end.x - 64, lr.get_center().y), 16, Color(1, 1, 1, 0.7 * a), false)
		return
	var da := agora >= preco
	var verde := Color("#9dffb0")
	if da:      # já dá para pagar: um botão com cara de botão no lugar da barrinha (a linha inteira continua valendo o toque)
		var hm := minf(40.0, lr.size.y - 6)
		var pm := Rect2(lr.end.x - 5 - 200, lr.get_center().y - hm / 2, 200, hm)
		caixa(pm, Color(Color("#2f8a5a"), a), Color(verde, (0.65 + 0.35 * sin(tv * 5.0)) * a), 2, int(hm / 2), false)
		escreve("Melhorar carta ›", pm.get_center() + Vector2(0, -1), 19, Color(1, 1, 1, a))
	else:
		var br := Rect2(lr.end.x - 16 - 190, lr.get_center().y + 11, 190, 6)
		caixa_lisa(br, Color(1, 1, 1, 0.16 * a), 3)
		if agora > 0: caixa_lisa(Rect2(br.position, Vector2(maxf(6.0, br.size.x * minf(1.0, float(agora) / preco)), 6)), Color(dourado, a), 3)
		escreve("próxima melhoria %s/%s" % [Perfil.milhar(agora), Perfil.milhar(preco)], Vector2(br.get_center().x, lr.get_center().y - 5), 15, Color(1, 1, 1, 0.8 * a), false)
	if da and a >= 1.0 and tv - fim_t0 > 0.6: botoes.append({"r": lr.grow_individual(5, 26, 5, 5), "f": sai_para_melhora})

## A linha das moedas do painel do fim: sai como os outros dois botões, com a fanfarra da liga nova se o escudo ainda não bateu.
func sai_para_melhora() -> void:
	liga_na_saida()
	pela_fenda(melhora_do_fim)

## Do painel do fim direto para a melhoria de cartas.
func melhora_do_fim() -> void:
	vai_menu()
	abre_melhora()

## Linha dos troféus: quanto mudou de verdade e a barra rumo à próxima liga, enchendo de onde estava até agora.
func linha_trofeus(lr: Rect2, a: float, t: float) -> void:
	var cl := Color("#cfe6ec")
	caixa(lr, Color(1, 1, 1, 0.05 * a), Color(cl, 0.25 * a), 1, 17, false)
	taca(lr.position + Vector2(22, 17), 0.95, Color(cl, a))
	var tr: int = premio.trofeus
	var s1 := ("+%d troféus" % tr) if tr > 0 else ("%d troféus" % tr)
	var cor_t := Color("#ff8a80") if tr < 0 else cl       # perdeu troféus: o mesmo vermelho do aviso da desistência
	escreve(s1, Vector2(lr.position.x + 44 + fonte.get_string_size(s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x / 2, lr.get_center().y), 20, Color(cor_t, a), false)
	var agora_t: int = perfil.trofeus
	var antes: int = premio.get("trofeus_antes", agora_t - tr)
	var q := 1.0 - pow(1.0 - clampf((t - 0.1) / 0.6, 0.0, 1.0), 2)
	var conta := lerpf(antes, agora_t, q)
	var li: int = perfil.liga_de(roundi(conta))
	# quem sobe de liga vê a barra da liga velha encher até a ponta e ficar acesa, esperando; ela só vira a da liga nova quando o escudo
	# grande bate no painel
	var tf := tv - fim_t0
	var espera: bool = fim_liga_t >= 0.0 and tf < fim_liga_t
	if espera: li = mini(li, perfil.liga_de(antes))
	var lg: Array = perfil.LIGAS[li]
	var bw := lr.size.x * 0.38
	var br := Rect2(lr.end.x - 16 - bw, lr.get_center().y - 4, bw, 8)
	var enche := 1.0
	var s2 := Perfil.milhar(roundi(conta))
	if li + 1 < perfil.LIGAS.size():
		var de: int = lg[0]
		var ate: int = perfil.LIGAS[li + 1][0]
		enche = clampf((conta - de) / (ate - de), 0.0, 1.0)
		s2 = "%s/%s" % [Perfil.milhar(mini(roundi(conta), ate)), Perfil.milhar(ate)]
	caixa(br, Color(0, 0, 0, 0.45 * a), Color(1, 1, 1, 0.2 * a), 1, 4, false)
	if enche > 0.0:
		var cheia := Rect2(br.position, Vector2(maxf(8.0, br.size.x * enche), br.size.y))
		caixa(cheia, Color(Color(lg[2]), a), Color(0, 0, 0, 0), 0, 4, false)
		if espera and enche >= 1.0:
			var acesa := 0.5 + 0.5 * sin(tv * 16.0)
			caixa(cheia.grow(1.0 + acesa), Color(1, 1, 1, (0.35 + 0.4 * acesa) * a), Color(0, 0, 0, 0), 0, 5, false)
			brilho_menu(Vector2(br.end.x, br.get_center().y), 20.0 + 8.0 * acesa, Color(1, 1, 1, 0.8 * a))
		elif fim_liga_t >= 0.0 and tf < fim_liga_t + 0.5:      # virou a barra da liga nova: um clarão corre por ela
			caixa(br.grow(2.0), Color(1, 1, 1, (1.0 - (tf - fim_liga_t) / 0.5) * 0.8 * a), Color(0, 0, 0, 0), 0, 5, false)
	escreve(s2, Vector2(br.position.x - 8 - fonte.get_string_size(s2, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x / 2, lr.get_center().y), 14, Color(1, 1, 1, 0.65 * a), false)

## Linha da liga nova; o escudo grande da subida pousa no escudo dela.
func linha_liga(lr: Rect2, a: float, tf: float) -> void:
	var lg: Array = perfil.LIGAS[perfil.liga_max]
	var cl := Color(lg[2])
	var nome: String = lg[1]
	caixa(lr, Color(cl, 0.08 * a), Color(cl, 0.45 * a), 1, 17, false)
	var ic := lr.position + Vector2(22, 17)
	var dp := tf - (fim_liga_t + FIM_LIGA_FICA + FIM_LIGA_VOO)      # desde que o escudo grande pousou: abre um anel e o da linha assenta
	if dp >= 0.0:
		if dp < 0.4: draw_arc(ic, 12 + 45 * dp, 0, TAU, 28, Color(cl.lightened(0.3), (1.0 - dp / 0.4) * 0.9 * a), 3.0, true)
		escudo(ic, 11 * (1.0 + 0.35 * exp(-8.0 * dp) * cos(18.0 * dp)), Color(cl, a), nome.left(1))
	var s1 := "Nova liga: " + nome
	escreve(s1, Vector2(lr.position.x + 44 + fonte.get_string_size(s1, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x / 2, lr.get_center().y), 20, Color(cl.lightened(0.2), a), false)
	var s2 := "+%d moedas" % premio.get("liga_bonus", 0)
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

## Subida de liga: quando a barra dos troféus enche, o escudo da liga nova bate no meio do painel, no espaço das linhas que ainda não
## vieram, com raios, faíscas, a fanfarra e a vibração. Depois encolhe e voa para a linha "Nova liga", e só então o resto do painel continua.
## c: o meio do espaço livre; alvo: o escudo da linha; cabe: a altura livre (tudo nas medidas do painel).
func desenha_subida(c: Vector2, alvo: Vector2, tf: float, cabe := 300.0) -> void:
	var tm := tf - fim_liga_t
	if tm >= -0.55 and fim_liga_passo < 1:      # a barra dos troféus está chegando na ponta: uma escadinha de notas segura o fôlego
		fim_liga_passo = 1
		som.toca("sobe_liga")
	if tm < 0.0: return
	var lg: Array = perfil.LIGAS[perfil.liga_max]
	var cl := Color(lg[2])
	var nome: String = lg[1]
	var k := clampf(cabe / 300.0, 0.6, 1.0)       # painel apertado: tudo um pouco menor
	var ce := c + Vector2(0, -44.0 * k)           # o escudo fica em cima e o nome da liga embaixo dele
	if fim_liga_passo < 2:
		fim_liga_passo = 2
		som.toca("bate_escudo"); som.toca("liga")
		vibra("festa")
		estoura_menu(ce, "", cl.lightened(0.3), 28, 1000.0, 0.9, 0.14)
	var voo := clampf((tm - FIM_LIGA_FICA) / FIM_LIGA_VOO, 0.0, 1.0)
	if voo >= 1.0:
		if fim_liga_passo < 3:
			fim_liga_passo = 3
			som.toca("moeda")      # o prêmio da liga entra na conta
			vibra("carta")
		return
	var bate := clampf(tm / 0.16, 0.0, 1.0)       # chega grande, de longe, e bate no lugar
	var mola := 0.16 * exp(-7.0 * (tm - 0.16)) * cos(22.0 * (tm - 0.16)) if tm > 0.16 else 0.0
	var q := voo * voo * (3.0 - 2.0 * voo)
	var fica := 1.0 - q
	var pos := ce.lerp(alvo, q) + Vector2(-70.0 * sin(q * PI), 0)      # voa numa curva, por fora das linhas
	var t := lerpf(44.0 * k * (1.0 + 1.1 * pow(1.0 - bate, 2) + mola), 11.0, q)
	var abre := minf(1.0, 0.3 + maxf(0.0, tm - 0.12) * 4.0)
	if tm > 0.12:
		brilho_menu(ce, 200.0 * k, Color(cl, 0.5 * fica))
		raios_menu(ce, 235.0 * k * abre, Color(cl.lightened(0.25), 0.18 * fica), tv * 0.45)
		raios_menu(ce, 185.0 * k * abre, Color(Color("#fff1c4"), 0.16 * fica), -tv * 0.3)
		luz_festa(ce, 150.0 * k, cl, fica, tm - 0.14, 18)
		var w := clampf((tm - 0.14) / 0.5, 0.0, 1.0)      # a onda da batida
		if w < 1.0: draw_arc(ce, (70.0 + 170.0 * (1.0 - pow(1.0 - w, 3))) * k, 0, TAU, 64, Color(cl.lightened(0.5), 1.0 - w), 9.0 * (1.0 - w) + 1.0, true)
	escudo(pos, t, Color(cl, minf(1.0, bate * 1.6)), nome.left(1), 24.0)
	if tm > 0.14 and tm < 0.34: brilho_menu(ce, 170.0 * k, Color(1, 1, 1, 1.0 - (tm - 0.14) / 0.2))      # o clarão da batida
	# o nome da liga e o que ela dá
	var ta := clampf((tm - 0.24) * 6.0, 0.0, 1.0) * clampf(1.0 - voo * 3.0, 0.0, 1.0)
	if ta > 0.0:
		var n: int = premio.novas.size()
		var sub := "+%d moedas" % premio.get("liga_bonus", 0) + (" · %d cartas novas" % n if n > 1 else (" · 1 carta nova" if n == 1 else ""))
		escreve_em("Liga %s!" % nome, ce + Vector2(0, 118.0 * k), 40, Color(cl.lightened(0.2), ta), k * (1.0 + 0.25 * exp(-9.0 * (tm - 0.24))), true)
		escreve_em(sub, ce + Vector2(0, 160.0 * k), 19, Color(1, 1, 1, 0.92 * ta), k)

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

# ---------- carta nova ----------
## Apresentação das cartas que a liga liberou, na volta ao lobby: o verso chega, vira num estouro do elemento e mostra o nome e o que ela
## faz. Um toque vira na hora; outro manda a carta para a aba Baralho e chama a próxima. O que falta apresentar fica salvo no perfil.
var revela := {}                 # {k, i, n, t0: chegou, v0: virou (-1 = ainda não), s0: saindo (-1 = ainda não), som}
var baralho_ganhou := -9.0       # quando a carta nova chegou na aba Baralho (o ícone salta)
func abre_revela() -> void:
	aquece_revela()
	revela = {"k": perfil.novas[0], "i": 1, "n": perfil.novas.size(), "t0": tv + 0.3, "v0": -1.0, "s0": -1.0, "som": false}

## Carrega a arte da próxima carta a apresentar antes de ela aparecer, para a virada e o pulo da fera não engasgarem.
func aquece_revela() -> void:
	if perfil.novas.is_empty(): return
	_t("cartas/" + perfil.novas[0])
	if not D.carta(perfil.novas[0]).feitico: _t("feras/g/" + perfil.novas[0])

func vira_revela() -> void:
	revela.v0 = tv
	vibra("nivel")
	som.toca("revela")
	som.toca("chama", D.carta(revela.k).el)

func toca_revela() -> void:
	if revela.is_empty(): return
	if revela.v0 < 0.0:
		if tv > revela.t0 + 0.1: vira_revela()
	elif revela.s0 < 0.0 and tv - revela.v0 > 0.4:
		revela.s0 = tv
		som.toca("vira")

func desenha_revela(vs: Vector2) -> void:
	var q := revela
	var c := D.carta(q.k)
	var cor: Color = D.COR[c.el]
	var d: float = tv - q.t0
	if d >= 0.0 and not q.som:
		q.som = true; som.toca("vira")
	if q.v0 < 0.0 and d > 1.15: vira_revela()
	var dv: float = tv - q.v0 if q.v0 >= 0.0 else -1.0
	var sai := clampf((tv - q.s0) / 0.32, 0, 1) if q.s0 >= 0.0 else 0.0
	var ultima: bool = q.i == q.n
	var fundo := (clampf((d + 0.3) / 0.25, 0, 1) if q.i == 1 else 1.0) * (1.0 - (sai if ultima else 0.0))
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.015, 0.025, 0.045, 0.92 * fundo))
	botoes = [{"r": Rect2(Vector2.ZERO, vs), "f": toca_revela}]
	var h := clampf(vs.y * 0.34, 190.0, 450.0)
	var meio := Vector2(vs.x / 2, vs.y * 0.39)
	# o verso chega de baixo girando de leve e fica tremendo cada vez mais, com a luz do elemento escapando
	var chega := clampf(d / 0.4, 0, 1)
	var vem := 1.0 - pow(1.0 - chega, 3)
	var pos := meio + Vector2(0, (vs.y * 0.75) * (1.0 - vem) + 4.0 * sin(tv * 2.4))
	var gira := -0.35 * (1.0 - vem)
	var escala := 0.7 + 0.3 * vem + 0.07 * sin(chega * PI)
	var tensa := smoothstep(0.45, 1.15, d) if dv < 0.0 else 0.0
	pos.x += sin(tv * 64.0) * 4.0 * tensa * tensa
	# virada: a carta fica de perfil no meio do caminho e a frente aparece do outro lado
	var f := clampf(dv / 0.32, 0, 1) if dv >= 0.0 else 0.0
	var larga := maxf(0.02, absf(cos(f * PI)))
	escala *= 1.0 + 0.14 * sin(f * PI)
	var dl := dv - 0.16                               # desde o meio da virada
	if dl >= 0.0 and not q.has("luz"):
		q.luz = true
		estoura_menu(meio, c.el, cor, 34, h * 7.0, 1.1)
	var some := 1.0 - sai
	if sai > 0.0:      # a carta voa para a aba Baralho
		var aba := Vector2(vs.x / 8.0, vs.y - ABAS + 34)
		var e := sai * sai * (3.0 - 2.0 * sai)
		pos = meio.lerp(Vector2(vs.x * 0.7, vs.y * 0.62), e).lerp(Vector2(vs.x * 0.7, vs.y * 0.62).lerp(aba, e), e)
		escala *= lerpf(1.0, 0.12, e)
		gira = -0.5 * e
	if dv < 0.0:
		brilho_menu(pos, h * (0.75 + 0.2 * tensa), Color(cor, (0.25 + 0.5 * tensa) * vem))
		luz(pos, h * (0.8 + 0.3 * tensa), Color(cor, 0.4 * tensa * vem))
		luz_raios(pos, h * 1.2 * tensa, Color(cor.lightened(0.4), 0.45 * tensa * vem), tv * 0.9, 12, 0.04)
	else:
		var br := exp(-1.4 * maxf(dl, 0.0))
		brilho_menu(meio, h * (0.95 + 0.35 * br), Color(cor, (0.4 + 0.5 * br) * some))
		raios_menu(meio, h * 1.15 * clampf(0.3 + dl * 4.0, 0, 1), Color(cor.lightened(0.35), 0.2 * some), tv * 0.4)
		raios_menu(meio, h * 0.95 * clampf(0.3 + dl * 4.0, 0, 1), Color(Color("#fff1c4"), 0.2 * some), -tv * 0.28)
		luz_festa(meio, h * 0.72, cor, some, dl)
		var w := clampf(dl / 0.5, 0, 1)
		if w > 0.0 and w < 1.0: draw_arc(meio, h * (0.35 + 1.0 * (1.0 - pow(1.0 - w, 3))), 0, TAU, 80, Color(cor.lightened(0.6), 1.0 - w), 10.0 * (1.0 - w) + 1.0, true)
	desenha_estouros_menu()
	var tam := Vector2(h / 1.42, h)
	draw_set_transform(pos, gira, Vector2(escala * larga, escala))
	if dl < 0.0:
		carta_pronta("verso", "costas", Rect2(-tam / 2, tam), true, false, false)
		if d > 0.45: carta_pronta("nova", q.k, Rect2(Vector2(-9000, 0), tam), true, true)      # a frente já fica pronta, fora da tela
	else: carta_pronta("nova", q.k, Rect2(-tam / 2, tam), true, true)
	if dl >= 0.0 and dl < 0.35: draw_colored_polygon(oct(Rect2(-tam / 2, tam), tam.x * 0.07), Color(1, 1, 1, pow(1.0 - dl / 0.35, 1.5)))
	draw_set_transform(Vector2.ZERO)
	# em cima, o que é e de que liga; embaixo, o nome, o elemento com o papel e uma linha do que ela faz
	var topo := meio.y - h / 2
	var tit := "Feitiço novo!" if c.feitico else ("Construção nova!" if c.predio else "Fera nova!")
	var at := vem * some
	escreve_em(tit, Vector2(vs.x / 2, topo - 76), 40, Color(Color("#ffe9a8"), at), 1.2 + 0.15 * exp(-6.0 * maxf(dl, 0.0)) * float(dl >= 0.0), true)
	escreve("Liga %s%s" % [perfil.LIGAS[int(c.liga)][1], " · %d de %d" % [q.i, q.n] if q.n > 1 else ""], Vector2(vs.x / 2, topo - 34), 18, Color(Color(perfil.LIGAS[int(c.liga)][2]), at), false)
	if dl > 0.12:
		var y := meio.y + h / 2
		var a1 := clampf((dl - 0.12) * 6.0, 0, 1) * some
		var a2 := clampf((dl - 0.24) * 6.0, 0, 1) * some
		var a3 := clampf((dl - 0.36) * 6.0, 0, 1) * some
		escreve_em(c.nome, Vector2(vs.x / 2, y + 52 + 14.0 * (1.0 - a1)), 40, Color(Color("#fff6d8"), a1), 1.25, true)
		var linha: String = D.EL[c.el] + " · " + c.papel + " · custo %d · nível %d" % [int(c.custo), perfil.nivel(q.k)]
		var wl := fonte.get_string_size(linha, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		glifo(c.el, Vector2(vs.x / 2 - wl / 2 - 4, y + 101), 22, Color(cor, a2))
		escreve(linha, Vector2(vs.x / 2 + 14, y + 100), 20, Color(cor.lightened(0.2), a2), false)
		var lw := minf(vs.x - 90, 560.0)
		texto_quebrado(Vector2(vs.x / 2 - lw / 2, y + 142), c.desc, lw, 22, Color(0.92, 0.95, 0.93, a3), 3, HORIZONTAL_ALIGNMENT_CENTER)
		# a fera como ela aparece na partida, saltando de trás da carta
		if not c.feitico:
			var vai_b := clampf((dl - 0.2) / 0.5, 0, 1)
			if vai_b > 0.0:
				var alt_f := h * (0.52 if c.r < 0.6 else 0.62)
				fera_lobby(q.k, Vector2(lerpf(meio.x + 20, meio.x + tam.x / 2 + 70, 1.0 - pow(1.0 - vai_b, 2)), y + 30), alt_f, 2, Color(1, 1, 1, clampf(vai_b * 5.0, 0, 1) * some), q.v0 + 0.36)
	if dv > 0.9 and sai <= 0.0:
		var ac := clampf((dv - 0.9) * 3.0, 0, 1)
		caixa_lisa(Rect2(vs.x / 2 - 130, vs.y * 0.9 - 21, 260, 42), Color(0.1, 0.13, 0.2, 0.92 * ac), 21)
		escreve(verbo() + " para continuar", Vector2(vs.x / 2, vs.y * 0.9 - 1), 19, Color(1, 1, 1, ac * (0.7 + 0.3 * sin(tv * 4.0))), false)
	if sai >= 1.0:
		baralho_ganhou = tv
		perfil.novas.pop_front()
		perfil.salva()
		revela = {}
		if perfil.novas.is_empty():
			solta_lugar("verso"); solta_lugar("nova")
		aquece_revela()
		if not perfil.novas.is_empty(): revela = {"k": perfil.novas[0], "i": q.i + 1, "n": q.n, "t0": tv, "v0": -1.0, "s0": -1.0, "som": false}

## Baú da vitória. Fechado, dá um pulinho de tempos em tempos; tocado, a tampa bate cada vez mais forte com a luz escapando; aberto, salta
## num clarão e as moedas voam uma a uma até a linha das moedas. tam é o lado da imagem.
const BAU_MOEDAS := 12           # quantas moedas voam
const BAU_TAMPA := 222.0         # onde a tampa encosta na caixa, na imagem de 512
var bau_boca := Vector2.ZERO     # de onde as moedas saem
func desenha_bau(c: Vector2, tam := 190.0, a := 1.0) -> void:
	var s := tam / 190.0
	var d: float = tv - bau.t0
	var cheio: bool = bau.valor >= perfil.BAU_CHEIO
	var luz := Color(1, 0.84, 0.4)
	var pe := c + Vector2(0, 0.272 * tam)            # onde o baú pisa
	bau_boca = c + Vector2(0, -0.13 * tam)
	var pq := Vector3(0, 1, 1)
	if bau.fase == "aberto":
		if not bau.has("abriu"):
			bau.abriu = true
			som.toca("bau_abre")
			vibra("festa" if cheio else "nivel")
			estoura_menu(bau_boca, "", luz, 26 if cheio else 18, 620.0, 0.6)      # as faíscas ficam em volta dele, sem cobrir as linhas de cima
		var br := exp(-2.2 * d)
		var calma := lerpf(1.0, 0.45, smoothstep(1.5, 2.6, d))      # com as moedas na conta, a luz sossega: o baú já deu o que tinha
		brilho_menu(bau_boca, tam * (0.75 + 0.35 * br), Color(luz, (0.45 + 0.5 * br) * a * calma))
		raios_menu(bau_boca, tam * (0.95 if cheio else 0.78) * minf(1.0, 0.3 + d * 5.0), Color(luz, (0.55 if cheio else 0.4) * a * calma), tv * 0.5)
		var pop := 0.24 * exp(-7.0 * d) * cos(19.0 * d)      # salta para cima e assenta
		pq = Vector3(0, 1.0 - 0.5 * pop, 1.0 + pop)
		elipse(pe, 72 * s, 13 * s, Color(0, 0, 0, 0.35 * a))
		draw_set_transform_matrix(base_menu * Transform2D(0.0, Vector2(pq.y, pq.z), 0.0, pe))
		draw_texture_rect(_t("ui/bau_aberto"), Rect2(-tam / 2, -tam * 0.892, tam, tam), false, Color(1, 1, 1, a))
		draw_set_transform_matrix(base_menu)
		if d < 0.22: brilho_menu(bau_boca, tam * 0.9, Color(1, 1, 0.9, 1.0 - d / 0.22))
		var qv := exp(-2.5 * d)
		luz(bau_boca, tam * (0.8 + 0.5 * qv), Color(1.0, 0.72, 0.3, (0.3 + 0.5 * qv) * a * calma))
		luz_raios(bau_boca, tam * 1.5 * minf(1.0, 0.3 + d * 5.0), Color(1.0, 0.8, 0.4, 0.4 * a * calma), tv * 0.4, 14, 0.05)
		luz(bau_boca, tam * (1.2 + 1.0 * qv), Color(1.0, 0.9, 0.6, 0.8 * qv * a), 0.05)
		for qf in 16:      # faíscas subindo
			var uf := fposmod((d + qf * 0.19) / 1.3, 1.0)
			var semf := fposmod(qf * 0.618034, 1.0)
			luz(bau_boca + Vector2((semf - 0.5) * tam * (0.4 + 1.1 * uf), -uf * tam * 0.9), 5.0 + 4.0 * semf, Color(1.0, 0.85, 0.45, sin(uf * PI) * a * calma))
		for qa in 2:      # dois anéis de luz se espalham da boca
			var oa := d - qa * 0.14
			if oa > 0.0 and oa < 0.6: draw_arc(bau_boca, tam * (0.3 + oa * 1.9), 0, TAU, 48, Color(1, 0.95, 0.7, (1.0 - oa / 0.6) * a), 5.0 * (1.0 - oa / 0.6) + 1.0, true)
		for qe in 8:      # estrelinhas piscando em volta
			var ae := qe * TAU / 8.0 + tv * 0.3
			var pe2: Vector2 = bau_boca + Vector2(cos(ae), sin(ae) * 0.7) * tam * (0.62 + 0.2 * fposmod(qe * 0.618, 1.0))
			var be := maxf(0.0, sin(tv * 4.0 + qe * 1.9)) * a * calma * minf(1.0, d * 4.0)
			draw_line(pe2 - Vector2(7, 0) * be, pe2 + Vector2(7, 0) * be, Color(1, 1, 0.85, be), 2.0)
			draw_line(pe2 - Vector2(0, 7) * be, pe2 + Vector2(0, 7) * be, Color(1, 1, 0.85, be), 2.0)
		var e := clampf(d / 0.18, 0, 1)
		escreve_em("+%d" % bau.valor, c + Vector2(0, (14 - 14 * e) * s), 40, Color(Color("#fff1b0"), e), s * (0.45 + 0.45 * e + 0.45 * sin(e * PI)) * (1.2 if cheio else 1.0), true)
		if cheio: escreve_em("Baú cheio!", c + Vector2(0, 31 * s), 20, Color(Color("#fff1b0"), e), s * (0.5 + 0.5 * e))
		return
	var bate := 0.0                 # quanto a tampa levantou (0 a 1)
	var x := 0.0
	if bau.fase == "treme":
		var q := clampf(d / 0.7, 0, 1)
		bate = pow(absf(sin(q * PI * 4.0)), 0.7) * (0.25 + 0.75 * q)
		x = sin(tv * 58.0) * 4.0 * q * s
		pq = Vector3(0, 1.0 + 0.05 * bate, 1.0 - 0.07 * bate)
		brilho_menu(bau_boca, tam * (0.45 + 0.35 * q), Color(luz, 0.7 * q * a))
		raios_menu(bau_boca, tam * 0.7 * q, Color(luz, 0.35 * bate * a), tv * 0.8)
	else:
		var u := fposmod(tv, 2.1) / 0.62
		if u < 1.0:
			pq = pulo_lobby(u)
			bate = 0.35 * maxf(0.0, sin(clampf((u - 0.72) / 0.2, 0, 1) * PI))      # ao pousar, a tampa dá uma batidinha
	var h := pq.x * 15.0 * s
	elipse(pe, 72 * s * (1.0 - h / (60.0 * s)), 13 * s * (1.0 - h / (60.0 * s)), Color(0, 0, 0, 0.35 * a))
	draw_set_transform_matrix(base_menu * Transform2D(0.0, Vector2(pq.y, pq.z), 0.0, pe + Vector2(x, -h)))
	var k := tam / 512.0
	var tx := _t("ui/bau")
	var cor := Color(1, 1, 1, a)
	draw_texture_rect_region(tx, Rect2(-tam / 2, -tam * 0.892 + BAU_TAMPA * k, tam, (512.0 - BAU_TAMPA) * k), Rect2(0, BAU_TAMPA, 512, 512.0 - BAU_TAMPA), cor)
	var ergue := 26.0 * bate * k
	if ergue > 0.3: brilho_menu(Vector2(0, -tam * 0.892 + BAU_TAMPA * k - ergue * 0.5), tam * 0.42, Color(1, 0.95, 0.65, a * minf(1.0, ergue / 6.0)), 0.2)      # a luz de dentro escapa pela fresta
	var tomba := sin(tv * 31.0) * 0.035 * bate
	draw_set_transform_matrix(base_menu * Transform2D(0.0, Vector2(pq.y, pq.z), 0.0, pe + Vector2(x, -h)) * Transform2D(tomba, Vector2(0, -tam * 0.892 + BAU_TAMPA * k - ergue)))
	draw_texture_rect_region(tx, Rect2(-tam / 2, -BAU_TAMPA * k, tam, BAU_TAMPA * k), Rect2(0, 0, 512, BAU_TAMPA), cor)
	draw_set_transform_matrix(base_menu)

## Quando a moeda i do baú pousa na linha das moedas, contado da abertura.
func _bau_pousa(i: int) -> float:
	return 0.84 + i * 0.045

## Quantas moedas do baú já pousaram.
func bau_caiu() -> int:
	if bau.is_empty() or bau.fase != "aberto": return 0
	return clampi(floori((tv - bau.t0 - _bau_pousa(0)) / 0.045) + 1, 0, BAU_MOEDAS)

## As moedas saem da boca do baú num leque, param um instante no ar e correm para a linha das moedas, que tilinta a cada uma.
var bau_tocou := 0               # moedas que já tilintaram
func moedas_do_bau_voando() -> void:
	var d: float = tv - bau.t0
	var caiu := bau_caiu()
	if caiu < bau_tocou: bau_tocou = 0
	if caiu > bau_tocou:
		if caiu % 2 == 1 or caiu == BAU_MOEDAS: som.toca("tilim%d" % clampi(1 + caiu * 5 / BAU_MOEDAS, 1, 5))
		bau_tocou = caiu
	for i in range(caiu, BAU_MOEDAS):
		var t := d - i * 0.012
		if t <= 0.0: continue
		# leque largo e baixo: as moedas param no ar dos lados do baú, sem subir para cima das linhas (missões, cartas novas)
		var leque := -PI / 2 + (fposmod(i * 0.618, 1.0) - 0.5) * 2.7
		var sobe := 1.0 - pow(1.0 - clampf(t / 0.36, 0, 1), 3)
		var alto: Vector2 = bau_boca + Vector2(cos(leque) * 1.75, sin(leque) * 0.62) * (64.0 + 44.0 * fposmod(i * 0.377, 1.0)) * sobe
		var v := clampf((d - (_bau_pousa(i) - 0.4)) / 0.4, 0, 1)
		var e := v * v
		var meio := Vector2(lerpf(alto.x, moedas_ic.x, 0.2), lerpf(alto.y, moedas_ic.y, 0.55))
		moeda_menu(alto.lerp(meio, e).lerp(meio.lerp(moedas_ic, e), e), 13.0 - 3.0 * e, minf(1.0, t * 14.0), cos(tv * 10.0 + i * 1.3))
