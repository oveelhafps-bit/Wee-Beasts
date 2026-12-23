## Wee Beasts · sons e música feitos por conta, sem arquivos de áudio (os mesmos do protótipo).
## Os sons prontos (som/) entram na memória aos poucos depois da abertura; tocar é só escolher um tocador livre.
extends Node

const TAXA := 22050
const TOM_EL := {"fogo": 392.0, "agua": 330.0, "planta": 294.0, "eletrico": 523.0, "pedra": 196.0}

var audio := 2                 # 2 = sons e música, 1 = só sons, 0 = mudo
var sons := {}                 # nome -> Array de AudioStreamWAV (variações); vazia enquanto o som não foi aberto
var tocadores: Array = []
var _comecou: Array = []       # quando cada tocador começou o som de agora (ms)
var musica: AudioStreamPlayer
var mus_calma: AudioStreamWAV
var mus_corrida: AudioStreamWAV
var corrida := false
var ult_golpe := 0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 12345
	_monta_canais()
	for i in 12:
		var t := AudioStreamPlayer.new()
		t.bus = "Efeitos"
		add_child(t)
		tocadores.append(t); _comecou.append(0)
	musica = AudioStreamPlayer.new()
	musica.bus = "Musica"
	musica.volume_db = MUSICA_DB
	add_child(musica)
	_lista_sons()

# ---------- volume e canais ----------
## Os sons foram feitos baixinho: uma partida media -36 LUFS, e o celular está acostumado com uns -20. Os dois canais sobem tudo junto; no
## aplicativo e no PC um limitador segura os picos de uma briga cheia. No navegador os sons tocam direto, sem efeito no canal: lá sobe
## menos aqui, e quem limita (e completa o volume) é a página (web/casca.html).
const SOBE := 11.0
const SOBE_WEB := 7.0
const MUSICA_DB := -6.0
func _monta_canais() -> void:
	if AudioServer.get_bus_index("Efeitos") >= 0: return
	var web := OS.has_feature("web")
	for nome in ["Efeitos", "Musica"]:
		var i := AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(i, nome)
		AudioServer.set_bus_send(i, "Master")
		AudioServer.set_bus_volume_db(i, SOBE_WEB if web else SOBE)
	if not web:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, lim)

## Acertos de volume (dB) em cima do que está gravado: o estrondo do totem e a festa grande não passam da fanfarra, e os cliques e os avisos
## não somem embaixo da música.
const AJUSTE := {"queda": -3.0, "feitico": -4.0, "melhora_grande": -2.0, "melhora": -1.0, "clique": 4.0, "nega": 2.0, "aviso": 3.0, "fila": 2.0, "chacoalha": 3.0, "moeda": 2.0, "forte": 1.5}
## Quem abaixa a música enquanto passa, e por quantos ms.
const ABAIXA := {"fase_alta": 900, "fase_folego": 1100, "queda": 900, "acabou_bem": 1100, "acabou_mal": 1100, "vitoria": 900, "derrota": 1000, "empate": 900, "liga": 800, "melhora": 1100, "melhora_grande": 2300, "revela": 900, "bau_abre": 600, "aviso": 500, "vai": 400,
	"f_geiser": 450, "f_trovoada": 450, "f_enraizar": 450, "f_maremoto": 600, "f_seiva": 450}
## Os que não podem faltar: com todos os tocadores ocupados, tomam o lugar do som mais antigo.
const NAO_FALTA := ["fase_alta", "fase_folego", "queda", "acabou_bem", "acabou_mal", "vitoria", "derrota", "empate", "liga", "aviso", "vai", "tic", "melhora", "melhora_grande", "revela", "bau_abre"]

## Saiu do jogo (outro aplicativo, outra aba, tela apagada): cala tudo, e na volta continua de onde estava.
var _calado := false
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT: _cala(true)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_WM_WINDOW_FOCUS_IN: _cala(false)
func _cala(sim: bool) -> void:
	_calado = sim
	AudioServer.set_bus_mute(0, sim)
func _input(ev: InputEvent) -> void:      # o aviso de que voltou pode não chegar: um toque também serve
	if _calado and (ev is InputEventMouseButton or ev is InputEventScreenTouch): _cala(false)

# ---------- os arquivos ----------
## Os sons e as músicas vêm prontos de som/ (gravados por testes/grava_sons.gd com o sintetizador daqui): fazer as músicas na abertura parava
## o celular por segundos, e abrir os 120 arquivos de uma vez atrasava a primeira tela. A lista sai na hora; as músicas entram já, com a
## tela de carregamento ainda na frente, e os outros nos primeiros segundos do lobby (ou na hora, se alguém pedir antes).
var _arquivos := {}            # nome -> caminhos ainda não abertos
func _lista_sons() -> void:
	for f in ResourceLoader.list_directory("res://som"):
		var nome := f.get_basename()
		if not nome.begins_with("musica_"):
			nome = nome.left(nome.rfind("_"))      # golpe_2 -> golpe
			if not sons.has(nome): sons[nome] = []
		if not _arquivos.has(nome): _arquivos[nome] = []
		_arquivos[nome].append("res://som/" + f)
	_abre("musica_calma"); _abre("musica_corrida"); _abre("clique")

func _abre(nome: String) -> void:
	var web := OS.has_feature("web")
	for arq: String in _arquivos.get(nome, []):
		var w: AudioStreamWAV = load(arq)
		if w == null: continue
		if nome.begins_with("musica_"):
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_end = roundi(w.get_length() * w.mix_rate)
			if nome == "musica_calma": mus_calma = w
			else: mus_corrida = w
		else: sons[nome].append(w)
		if web: AudioServer.register_stream_as_sample(w)      # o navegador copia a onda inteira na primeira vez: melhor agora que no meio da briga
	_arquivos.erase(nome)

func _process(_dt: float) -> void:
	var ate := Time.get_ticks_usec() + 2500
	while not _arquivos.is_empty() and Time.get_ticks_usec() < ate: _abre(_arquivos.keys()[0])
	if _arquivos.is_empty(): set_process(false)

# ---------- sintetizador ----------
## Uma nota: oscilador com volume que sobe em 8 ms e some até o fim (curva exponencial), tom que pode deslizar.
func _nota(buf: PackedFloat32Array, freq: float, dur: float, tipo: String, vol: float, freq_fim := 0.0, atraso := 0.0) -> void:
	var ini := int(atraso * TAXA)
	var n := int((dur + 0.03) * TAXA)
	if buf.size() < ini + n:
		buf.resize(ini + n)
	var fase := 0.0
	for i in n:
		var t := float(i) / TAXA
		var f := freq
		if freq_fim > 0.0:
			f = freq * pow(freq_fim / freq, minf(t / dur, 1.0))
		fase += f / TAXA
		var ph := fmod(fase, 1.0)
		var s: float
		match tipo:
			"square": s = 1.0 if ph < 0.5 else -1.0
			"triangle": s = 4.0 * absf(ph - 0.5) - 1.0
			"sawtooth": s = 2.0 * ph - 1.0
			_: s = sin(TAU * ph)
		var g: float
		if t < 0.008:
			g = 0.0001 * pow(vol / 0.0001, t / 0.008)
		elif t < dur:
			g = vol * pow(0.0001 / vol, (t - 0.008) / maxf(dur - 0.008, 0.001))
		else:
			g = 0.0
		buf[ini + i] += s * g

## Sopro: chiado passado por um filtro de banda, que some aos poucos.
func _sopro(buf: PackedFloat32Array, dur: float, vol: float, freq: float, atraso := 0.0) -> void:
	var ini := int(atraso * TAXA)
	var n := int((dur + 0.05) * TAXA)
	if buf.size() < ini + n:
		buf.resize(ini + n)
	var w0 := TAU * minf(freq, TAXA * 0.45) / TAXA
	var alfa := sin(w0) / (2.0 * 0.8)
	var a0 := 1.0 + alfa
	var b0 := alfa / a0
	var a1 := -2.0 * cos(w0) / a0
	var a2 := (1.0 - alfa) / a0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in n:
		var t := float(i) / TAXA
		var x := rng.randf() * 2.0 - 1.0
		var y := b0 * x - b0 * x2 - a1 * y1 - a2 * y2
		x2 = x1; x1 = x; y2 = y1; y1 = y
		var g := vol * pow(0.0001 / vol, minf(t / dur, 1.0))
		buf[ini + i] += y * g

func _wav(buf: PackedFloat32Array, laco := false) -> AudioStreamWAV:
	var dados := PackedByteArray()
	dados.resize(buf.size() * 2)
	for i in buf.size():
		dados.encode_s16(i * 2, int(clampf(buf[i] * 1.6, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = TAXA
	w.stereo = false
	w.data = dados
	if laco:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = buf.size()
	return w

func _faz(nome: String, f: Callable, variacoes := 1) -> void:
	sons[nome] = []
	for v in variacoes:
		var b := PackedFloat32Array()
		f.call(b)
		sons[nome].append(_wav(b))

func _monta_sons() -> void:
	_faz("golpe", func(b): _nota(b, 170 + rng.randf() * 70, 0.06, "square", 0.03, 80); _sopro(b, 0.04, 0.03, 1800), 4)
	_faz("tiro", func(b): _nota(b, 620 + rng.randf() * 120, 0.07, "sine", 0.025, 380), 4)
	for el in TOM_EL:
		var f: float = TOM_EL[el]
		_faz("chama_" + el, func(b): _nota(b, f, 0.16, "triangle", 0.1, f * 1.5); _nota(b, f * 2, 0.12, "sine", 0.04, 0, 0.05))
		_faz("mare_" + el, func(b): _nota(b, f, 0.5, "sine", 0.07); _nota(b, f * 1.5, 0.6, "sine", 0.05, 0, 0.12))
	_faz("pouso", func(b): _sopro(b, 0.12, 0.09, 260); _nota(b, 110, 0.12, "sine", 0.1, 55))
	_faz("feitico", func(b): _nota(b, 880, 0.35, "sine", 0.08, 180); _sopro(b, 0.3, 0.05, 1200))
	_faz("estouro", func(b): _sopro(b, 0.35, 0.16, 500); _nota(b, 150, 0.3, "sine", 0.12, 50))
	_faz("raio", func(b): _sopro(b, 0.22, 0.18, 3200); _nota(b, 1200, 0.18, "sawtooth", 0.05, 90))
	_faz("cura", func(b): _nota(b, 660, 0.14, "sine", 0.025, 990))
	_faz("queda", func(b): _nota(b, 120, 0.7, "sawtooth", 0.12, 32); _nota(b, 70, 0.8, "sine", 0.2, 28); _sopro(b, 0.6, 0.2, 300))
	_faz("nega", func(b): _nota(b, 150, 0.12, "square", 0.05, 110))
	_faz("aviso", func(b): _nota(b, 196, 0.16, "triangle", 0.12, 165); _nota(b, 147, 0.24, "triangle", 0.12, 128, 0.15))      # o seu totem começou a apanhar
	_faz("clique", func(b): _nota(b, 520, 0.05, "triangle", 0.05, 700))
	_faz("tic", func(b): _nota(b, 880, 0.06, "square", 0.035))
	_faz("vai", func(b): _nota(b, 523, 0.14, "triangle", 0.1); _nota(b, 784, 0.3, "triangle", 0.1, 0, 0.1))
	_faz("moeda", func(b):
		for k in 5:
			_nota(b, 1320 + k * 90, 0.09, "triangle", 0.045, 0, k * 0.07)
			_nota(b, 1980 + k * 120, 0.06, "sine", 0.025, 0, k * 0.07 + 0.02))
	_faz("liga", func(b):
		var fs := [523.0, 659.0, 784.0, 1047.0]
		for k in 4:
			_nota(b, fs[k], 0.4, "triangle", 0.09, 0, k * 0.09)
			_nota(b, fs[k] * 2, 0.25, "sine", 0.03, 0, k * 0.09))
	_faz("vitoria", func(b):
		var fs := [392.0, 494.0, 587.0, 784.0]
		for i in 4: _nota(b, fs[i], 0.3, "triangle", 0.1, 0, i * 0.13))
	_faz("derrota", func(b):
		var fs := [392.0, 330.0, 262.0, 196.0]
		for i in 4: _nota(b, fs[i], 0.35, "triangle", 0.1, 0, i * 0.16))
	# sons da briga: fera caindo (pequena e grande), estouro de tiro em área, golpe pesado, acerto forte e tiro dos totens
	_faz("morte", func(b): _sopro(b, 0.14, 0.09, 1100); _nota(b, 520 + rng.randf() * 80, 0.13, "triangle", 0.05, 200), 3)
	_faz("morte_grande", func(b): _sopro(b, 0.3, 0.15, 420); _nota(b, 150, 0.32, "sine", 0.14, 48))
	_faz("estalo", func(b): _sopro(b, 0.1, 0.07, 900); _nota(b, 260, 0.09, "sine", 0.05, 110), 3)
	_faz("golpe_grande", func(b): _nota(b, 95, 0.12, "sine", 0.13, 45); _sopro(b, 0.08, 0.08, 700))
	_faz("forte", func(b): _nota(b, 1175, 0.07, "triangle", 0.035, 1568))
	_faz("tiro_totem", func(b): _nota(b, 880, 0.08, "triangle", 0.03, 520))

## Sons do fim da partida: o empate (nem fanfarra nem lamento) e o baú chacoalhando antes de abrir.
func _monta_sons_fim() -> void:
	_faz("empate", func(b):
		var fs := [392.0, 440.0, 392.0, 349.0]
		for i in 4: _nota(b, fs[i], 0.28, "triangle", 0.09, 0, i * 0.14))
	_faz("chacoalha", func(b):
		for k in 4:
			_nota(b, 150 - k * 10, 0.05, "square", 0.05, 100, k * 0.13)
			_sopro(b, 0.05, 0.06, 700, k * 0.13))

## Sons dos golpes, tiros, quedas, pousos e feitiços, um jeito para cada elemento. O número depois do nome é o volume, em dB, do
## trecho mais forte como o ouvido escuta: do miúdo (-41) ao feitiço (-31), sempre abaixo da fanfarra do fim da partida (-27 a -30).
func _monta_sons_impacto() -> void:
	# golpe comum: um baque curto com o elemento por cima
	_faz_em("bate_fogo", -37.0, func(b):
		_nota(b, 210 + rng.randf() * 40, 0.08, "triangle", 0.1, 95); _rajada(b, 0.12, 0.16, 1100, 380); _estalinhos(b, 3, 0.02, 0.1, 1800, 3000, 0.05), 3)
	_faz_em("bate_agua", -37.0, func(b):
		_nota(b, 170, 0.06, "sine", 0.1, 90); _nota(b, 360 + rng.randf() * 90, 0.06, "sine", 0.09, 760, 0.012); _rajada(b, 0.09, 0.1, 1700, 600), 3)
	_faz_em("bate_planta", -37.5, func(b):
		_nota(b, 250 + rng.randf() * 40, 0.05, "triangle", 0.1, 130); _rajada(b, 0.05, 0.14, 2600, 1500); _rajada(b, 0.07, 0.07, 3000, 1900, 0.01, 0.045), 3)
	_faz_em("bate_eletrico", -37.5, func(b):
		_nota(b, 1300 + rng.randf() * 300, 0.05, "sawtooth", 0.05, 260); _rajada(b, 0.04, 0.1, 4200, 2600); _nota(b, 1900, 0.03, "square", 0.025, 700, 0.045), 3)
	_faz_em("bate_pedra", -36.5, func(b):
		_nota(b, 230 + rng.randf() * 40, 0.06, "triangle", 0.13, 120); _nota(b, 470, 0.03, "triangle", 0.07, 330); _rajada(b, 0.02, 0.14, 2200, 1500); _estalinhos(b, 2, 0.05, 0.12, 700, 1200, 0.03), 3)
	_faz_em("bate_cristal", -39.0, func(b):
		_nota(b, 1660 + rng.randf() * 200, 0.07, "triangle", 0.05, 1400); _nota(b, 2640, 0.05, "sine", 0.025); _nota(b, 240, 0.04, "triangle", 0.05, 140), 2)
	# golpe pesado: soco grave, corpo no médio (o celular não toca o grave) e o entulho caindo depois
	_faz_em("pancada", -32.0, func(b):
		_nota(b, 150, 0.24, "sine", 0.24, 46); _nota(b, 300 + rng.randf() * 40, 0.12, "triangle", 0.18, 105); _rajada(b, 0.2, 0.26, 900, 220)
		_rajada(b, 0.03, 0.2, 2400, 1500); _estalinhos(b, 5, 0.09, 0.3, 500, 1100, 0.05), 2)
	# quem atira
	_faz_em("tiro_fogo", -38.5, func(b): _rajada(b, 0.14, 0.14, 420, 1500, 0.02); _nota(b, 230 + rng.randf() * 40, 0.09, "sine", 0.05, 430), 2)
	_faz_em("tiro_agua", -39.0, func(b): _nota(b, 290 + rng.randf() * 60, 0.08, "sine", 0.1, 640); _rajada(b, 0.05, 0.04, 1500, 900), 3)
	_faz_em("tiro_planta", -39.0, func(b): _rajada(b, 0.06, 0.12, 1900, 900); _nota(b, 340 + rng.randf() * 50, 0.05, "triangle", 0.05, 210), 2)
	_faz_em("tiro_eletrico", -40.0, func(b): _nota(b, 1700 + rng.randf() * 300, 0.06, "sawtooth", 0.05, 620); _rajada(b, 0.03, 0.05, 4500, 3000), 3)
	_faz_em("tiro_pedra", -39.0, func(b): _nota(b, 260, 0.06, "triangle", 0.1, 170); _rajada(b, 0.04, 0.06, 1200, 700), 1)
	# tiro em área e choque em cadeia
	_faz_em("estouro_fogo", -34.0, func(b):
		_nota(b, 170, 0.2, "sine", 0.18, 55); _nota(b, 290, 0.1, "triangle", 0.1, 120); _rajada(b, 0.3, 0.26, 900, 210); _estalinhos(b, 4, 0.08, 0.3, 1500, 2800, 0.04), 2)
	_faz_em("estouro_planta", -34.5, func(b):
		_nota(b, 300, 0.09, "sine", 0.14, 150); _rajada(b, 0.24, 0.2, 1300, 420, 0.012); _estalinhos(b, 4, 0.05, 0.22, 2200, 3400, 0.03), 2)
	_faz_em("choque", -34.5, func(b):
		for k in 3: _nota(b, 2300 - k * 420 + rng.randf() * 200, 0.05, "sawtooth", 0.06, 480, k * 0.05)
		_rajada(b, 0.16, 0.1, 5200, 2400), 2)
	# quem cai: o som do tamanho (morte, morte_grande) toca junto
	_faz_em("morre_fogo", -34.5, func(b): _rajada(b, 0.4, 0.2, 2800, 620, 0.01); _estalinhos(b, 5, 0.04, 0.32, 1400, 2600, 0.04); _nota(b, 330, 0.12, "sine", 0.06, 130), 2)
	_faz_em("morre_agua", -34.5, func(b):
		_rajada(b, 0.22, 0.18, 1000, 2100, 0.008)
		for k in 3: _nota(b, 380 + k * 130 + rng.randf() * 60, 0.07, "sine", 0.08, 800 + k * 160, 0.04 + k * 0.06), 2)
	_faz_em("morre_planta", -35.0, func(b):
		_nota(b, 340, 0.12, "triangle", 0.08, 170)
		for k in 5: _rajada(b, 0.06, 0.13, 2400 + rng.randf() * 1400, 1500, 0.008, k * 0.045), 2)
	_faz_em("morre_eletrico", -35.0, func(b):
		_nota(b, 1700, 0.24, "sawtooth", 0.06, 170); _rajada(b, 0.08, 0.12, 4800, 2200); _nota(b, 900, 0.05, "square", 0.025, 300, 0.16), 2)
	_faz_em("morre_pedra", -34.0, func(b):
		_rajada(b, 0.26, 0.18, 700, 260)
		for k in 6: _nota(b, 160 + rng.randf() * 220, 0.05, "triangle", 0.12, 90, 0.02 + k * 0.055 + rng.randf() * 0.02), 2)
	# chegadas
	_faz_em("pousinho", -40.0, func(b): _nota(b, 190 + rng.randf() * 30, 0.05, "triangle", 0.08, 110); _rajada(b, 0.09, 0.12, 700, 330), 2)
	_faz_em("baque", -31.5, func(b):      # fera grande caindo no chão
		_nota(b, 130, 0.3, "sine", 0.26, 40); _nota(b, 270, 0.13, "triangle", 0.2, 90); _rajada(b, 0.28, 0.28, 760, 190); _rajada(b, 0.02, 0.2, 1900, 1200)
		_estalinhos(b, 6, 0.1, 0.36, 420, 950, 0.05), 2)
	_faz_em("vento", -36.5, func(b): _rajada(b, 0.22, 0.14, 420, 1500, 0.12); _rajada(b, 0.28, 0.14, 1500, 480, 0.03, 0.18), 1)
	_faz_em("ergue", -32.5, func(b):
		for k in 7: _rajada(b, 0.12, 0.12 + 0.02 * k, 380, 240 + 30 * k, 0.02, k * 0.06); _nota(b, 95 + k * 14, 0.09, "triangle", 0.08, 80, k * 0.06)
		_nota(b, 240, 0.12, "triangle", 0.16, 90, 0.44); _rajada(b, 0.16, 0.2, 900, 260, 0.004, 0.44), 1)
	# feitiços: um som que é só dele no instante em que cai
	_faz_em("f_geiser", -31.0, func(b):
		_nota(b, 140, 0.2, "sine", 0.18, 60); _rajada(b, 0.5, 0.26, 420, 2600, 0.03)
		for k in 5: _nota(b, 340 + rng.randf() * 260, 0.07, "sine", 0.06, 900, 0.1 + k * 0.07), 1)
	_faz_em("f_trovoada", -31.0, func(b):
		_rajada(b, 0.05, 0.3, 5600, 3000); _rajada(b, 0.06, 0.26, 4600, 2000, 0.002, 0.1); _rajada(b, 0.5, 0.24, 1600, 200, 0.01, 0.05)
		_nota(b, 1500, 0.1, "sawtooth", 0.05, 110); _nota(b, 95, 0.5, "sine", 0.16, 40, 0.04), 1)
	_faz_em("f_enraizar", -31.5, func(b):
		_nota(b, 130, 0.18, "sine", 0.16, 60); _rajada(b, 0.18, 0.18, 800, 260)
		for k in 6: _nota(b, 210 + k * 26 + rng.randf() * 20, 0.06, "triangle", 0.12, 130 + k * 16, 0.05 + k * 0.052); _rajada(b, 0.03, 0.12, 1500 + k * 180, 900, 0.002, 0.05 + k * 0.052)
		_rajada(b, 0.2, 0.08, 3000, 1900, 0.03, 0.3), 1)
	_faz_em("f_maremoto", -31.0, func(b):
		_rajada(b, 0.34, 0.2, 260, 1500, 0.2); _rajada(b, 0.55, 0.28, 1700, 320, 0.03, 0.24); _nota(b, 110, 0.5, "sine", 0.18, 42, 0.18)
		for k in 4: _nota(b, 420 + rng.randf() * 200, 0.06, "sine", 0.04, 850, 0.4 + k * 0.08), 1)
	_faz_em("f_seiva", -32.0, func(b):
		var fs := [523.0, 659.0, 784.0, 1047.0, 1319.0]
		for k in 5: _nota(b, fs[k], 0.26, "triangle", 0.07, 0, k * 0.055); _nota(b, fs[k] * 2, 0.16, "sine", 0.03, 0, k * 0.055 + 0.02)
		_rajada(b, 0.4, 0.04, 2200, 3600, 0.12), 1)
	# lascas do totem
	_faz_em("pedrinhas", -41.0, func(b): _estalinhos(b, 4, 0.0, 0.11, 650, 1500, 0.09); _rajada(b, 0.03, 0.05, 1800, 1100), 3)

## O instante em que a partida acaba: um gongo e a luz de quem venceu correndo o vale, subindo se foi você e descendo se foi o rival.
## A fanfarra (ou o lamento) do painel vem 1,6 s depois; no fim por tempo, até ela, não se ouvia nada.
func _monta_sons_combate() -> void:
	_faz_em("acabou_bem", -31.0, func(b):
		_acorde(b, [392.0, 587.0, 784.0], 1.1, 0.07, 0.0); _nota(b, 1175, 0.7, "sine", 0.03, 0, 0.12); _nota(b, 98, 0.5, "sine", 0.14, 90)
		_rajada(b, 1.15, 0.16, 380, 3400, 0.55, 0.12), 1)
	_faz_em("acabou_mal", -31.5, func(b):
		_acorde(b, [196.0, 233.0, 294.0], 1.1, 0.09, 0.0); _nota(b, 392, 0.6, "sine", 0.03, 370, 0.1); _nota(b, 82, 0.6, "sine", 0.16, 60)
		_rajada(b, 1.15, 0.16, 2600, 260, 0.3, 0.12), 1)

## Sons dos efeitos: o totem que pega fogo, as chamas que crepitam nele e os fogos da vitória.
func _monta_sons_efeitos() -> void:
	_faz_em("pega_fogo", -32.0, func(b):
		_nota(b, 120, 0.35, "sine", 0.16, 60); _rajada(b, 0.75, 0.2, 420, 1900, 0.16); _rajada(b, 0.5, 0.1, 2600, 700, 0.02, 0.3); _estalinhos(b, 9, 0.1, 0.8, 1500, 3200, 0.06), 1)
	_faz_em("crepita", -42.0, func(b):
		_rajada(b, 0.9, 0.05, 700, 500, 0.25); _estalinhos(b, 8, 0.0, 0.85, 1200, 3400, 0.07), 3)
	# a virada da partida: na maré alta a água sobe (sopro que cresce e três notas subindo); no último fôlego, dois tambores e um sino grave
	_faz_em("fase_alta", -32.0, func(b):
		_rajada(b, 0.9, 0.14, 300, 2400, 0.5); _nota(b, 110, 0.5, "sine", 0.12, 165)
		_nota(b, 392, 0.22, "triangle", 0.07, 0, 0.25); _nota(b, 523, 0.22, "triangle", 0.07, 0, 0.42); _nota(b, 784, 0.55, "triangle", 0.08, 0, 0.59); _nota(b, 1568, 0.4, "sine", 0.025, 0, 0.62), 1)
	_faz_em("fase_folego", -31.5, func(b):
		_nota(b, 92, 0.28, "sine", 0.2, 55); _rajada(b, 0.12, 0.12, 900, 250); _nota(b, 92, 0.34, "sine", 0.22, 50, 0.3); _rajada(b, 0.14, 0.14, 900, 220, 0.003, 0.3)
		_acorde(b, [220.0, 277.0, 330.0], 1.0, 0.06, 0.58); _nota(b, 880, 0.8, "sine", 0.03, 0, 0.6), 1)
	# o casco aparando um tiro: toque seco e oco, sem brilho
	_faz_em("casco", -37.0, func(b):
		_nota(b, 240 + rng.randf() * 40, 0.07, "triangle", 0.14, 150); _nota(b, 520, 0.04, "sine", 0.05, 380); _rajada(b, 0.04, 0.08, 1400, 600), 2)
	_faz_em("rojao", -35.5, func(b):
		_nota(b, 150 + rng.randf() * 40, 0.16, "sine", 0.16, 62); _rajada(b, 0.1, 0.2, 2600, 700); _rajada(b, 0.55, 0.07, 3800, 1800, 0.02, 0.07); _estalinhos(b, 7, 0.1, 0.5, 2200, 4200, 0.035), 2)

## Como _faz, mas acerta o volume pelo ouvido: tira o grave (o celular não toca), mede o trecho de 50 ms mais forte e leva ele a 'nivel' dB,
## sem deixar o pico passar do estrondo de um totem caindo.
func _faz_em(nome: String, nivel: float, f: Callable, variacoes := 1) -> void:
	sons[nome] = []
	for v in variacoes:
		var b := PackedFloat32Array()
		f.call(b)
		var a := exp(-TAU * 500.0 / TAXA)
		var y := 0.0
		var x1 := 0.0
		var soma := 0.0
		var forte := 0.0
		var pico := 0.0
		var jan := int(0.05 * TAXA)
		var q := PackedFloat32Array()
		q.resize(b.size())
		for i in b.size():
			y = a * (y + b[i] - x1); x1 = b[i]
			q[i] = y * y
			soma += q[i] - (q[i - jan] if i >= jan else 0.0)
			forte = maxf(forte, soma / jan)
			pico = maxf(pico, absf(b[i]))
		var g := minf(db_to_linear(nivel) / (sqrt(forte) * 1.6), 0.48 / (pico * 1.6))
		for i in b.size(): b[i] *= g
		sons[nome].append(_wav(b))

## Chiado com o filtro deslizando de f0 a f1; o volume sobe em 'sobe' segundos e cai até o fim: vento, água, fogo e terra.
func _rajada(buf: PackedFloat32Array, dur: float, vol: float, f0: float, f1: float, sobe := 0.003, atraso := 0.0) -> void:
	var ini := int(atraso * TAXA)
	var n := int(dur * TAXA)
	if buf.size() < ini + n: buf.resize(ini + n)
	var grave := 0.0
	var meio := 0.0
	for i in n:
		var t := float(i) / TAXA
		var k := t / dur
		var w := 2.0 * sin(PI * minf(f0 * pow(f1 / f0, k), 6500.0) / (TAXA * 2.0))
		var x := rng.randf() * 2.0 - 1.0
		for r in 2:      # duas voltas por amostra: o filtro não desafina perto do agudo
			grave += w * meio
			meio += w * (x - grave - 0.9 * meio)
		buf[ini + i] += meio * vol * minf(t / sobe, 1.0) * pow(1.0 - k, 1.7)

## Estalinhos soltos (brasa, folha seca, pedrinha caindo): n cliques curtos entre os tempos de e ate, cada um numa altura.
func _estalinhos(buf: PackedFloat32Array, n: int, de: float, ate: float, f0: float, f1: float, vol: float) -> void:
	for k in n:
		var f := rng.randf_range(f0, f1)
		_nota(buf, f, 0.018, "triangle", vol * rng.randf_range(0.5, 1.0), f * 0.7, rng.randf_range(de, ate))

## Sons do sistema da partida: a carta que fica esperando na fila e a carta do rival chegando no começo.
func _monta_sons_sistema() -> void:
	_faz("fila", func(b): _nota(b, 440, 0.09, "triangle", 0.06, 520); _nota(b, 660, 0.14, "sine", 0.045, 0, 0.08))
	_faz("chega", func(b):
		_sopro(b, 0.3, 0.07, 900)
		_nota(b, 90, 0.26, "sine", 0.13, 48, 0.24)
		_sopro(b, 0.12, 0.06, 320, 0.24))

## Sons do progresso: as moedas contando (tilim1 a 5, cada vez mais agudas), o baú abrindo, a carta que sobe de nível (o acorde cai junto
## com o estouro de luz: 0,46 s, ou 0,78 s na festa grande), a carta nova virando, o pulo das feras do lobby e a fenda se encaixando.
func _monta_sons_progresso() -> void:
	for k in 5:
		var f: float = 1319.0 * pow(2.0, [0, 2, 4, 7, 9][k] / 12.0)
		_faz("tilim%d" % (k + 1), func(b): _nota(b, f, 0.11, "triangle", 0.05); _nota(b, f * 2, 0.07, "sine", 0.025, 0, 0.012))
	_faz("bau_abre", func(b):
		_sopro(b, 0.3, 0.16, 700); _nota(b, 140, 0.24, "sine", 0.16, 52)
		var fs := [784.0, 988.0, 1175.0, 1568.0, 1976.0]
		for i in 5: _nota(b, fs[i], 0.34, "triangle", 0.06, 0, 0.05 + i * 0.045)
		_sopro(b, 0.45, 0.035, 5200, 0.08))
	_faz("melhora", func(b):
		for i in 5: _nota(b, 330.0 * pow(2.0, [0, 3, 5, 7, 10][i] / 12.0), 0.1, "triangle", 0.03 + 0.012 * i, 0, i * 0.085)
		_acorde(b, [523.0, 659.0, 784.0, 1047.0], 0.55, 0.054, 0.46)
		_nota(b, 120, 0.2, "sine", 0.14, 50, 0.46); _sopro(b, 0.4, 0.045, 4200, 0.46))
	_faz("melhora_grande", func(b):
		for i in 8: _nota(b, 262.0 * pow(2.0, [0, 2, 4, 5, 7, 9, 11, 12][i] / 12.0), 0.11, "triangle", 0.03 + 0.009 * i, 0, i * 0.09)
		_sopro(b, 0.7, 0.03, 1600)
		_acorde(b, [523.0, 659.0, 784.0, 1047.0], 0.5, 0.05, 0.78)
		_acorde(b, [587.0, 740.0, 880.0, 1175.0], 0.28, 0.045, 1.08)
		_acorde(b, [784.0, 988.0, 1175.0, 1568.0], 1.0, 0.052, 1.3)
		_nota(b, 100, 0.4, "sine", 0.2, 40, 0.78); _nota(b, 196, 0.6, "triangle", 0.09, 0, 1.3); _sopro(b, 0.6, 0.06, 3800, 0.78))
	_faz("vira", func(b): _sopro(b, 0.18, 0.1, 1500); _nota(b, 230, 0.15, "sine", 0.05, 480))
	_faz("revela", func(b):
		_acorde(b, [392.0, 523.0, 659.0, 784.0, 1047.0], 0.7, 0.05, 0.14)
		_nota(b, 1568, 0.5, "sine", 0.03, 0, 0.36); _nota(b, 2093, 0.5, "sine", 0.025, 0, 0.44)
		_nota(b, 110, 0.25, "sine", 0.14, 48, 0.14); _sopro(b, 0.45, 0.05, 3600, 0.14))
	_faz("pulo", func(b): _nota(b, 250, 0.14, "sine", 0.1, 620); _nota(b, 500, 0.09, "triangle", 0.025, 1100, 0.02))
	_faz("fenda", func(b):
		_sopro(b, 0.18, 0.05, 420)
		_nota(b, 92, 0.3, "sine", 0.17, 38, 0.16); _sopro(b, 0.24, 0.14, 330, 0.16); _nota(b, 587, 0.45, "sine", 0.03, 0, 0.18); _nota(b, 880, 0.45, "sine", 0.02, 0, 0.22))

## Sons das telas de prêmio (grupo das telas): a subida de liga no painel do fim. A escadinha toca enquanto a barra dos troféus chega na ponta,
## e a batida quando o escudo da liga nova bate no meio do painel, junto com a fanfarra.
func _monta_sons_telas() -> void:
	_faz("sobe_liga", func(b):
		for i in 7: _nota(b, 330.0 * pow(2.0, [0, 3, 7, 12, 15, 19, 24][i] / 12.0), 0.09, "triangle", 0.018 + 0.007 * i, 0, i * 0.07)
		_nota(b, 196, 0.5, "sine", 0.03, 392))
	_faz("bate_escudo", func(b):
		_nota(b, 130, 0.26, "sine", 0.2, 46); _sopro(b, 0.12, 0.12, 900)
		_nota(b, 1175, 0.5, "triangle", 0.045, 0, 0.01); _nota(b, 1760, 0.4, "sine", 0.03, 0, 0.02); _sopro(b, 0.3, 0.03, 5200, 0.02))

## Acorde arpejado bem junto, como um sininho.
func _acorde(b: PackedFloat32Array, fs: Array, dur: float, vol: float, atraso: float) -> void:
	for i in fs.size():
		_nota(b, fs[i], dur, "triangle", vol, 0, atraso + i * 0.028)
		_nota(b, fs[i] * 2, dur * 0.6, "sine", vol * 0.35, 0, atraso + i * 0.028)

var cala_ate := 0              # até quando (ms) a música fica calada no fim da partida
## Cala a música por um tempo (o estrondo do Coração e a fanfarra tocam sozinhos); depois ela volta subindo devagar.
func silencia(seg: float) -> void:
	cala_ate = Time.get_ticks_msec() + int(seg * 1000)

## Música: o mesmo laço curto do protótipo, em ré menor; mais rápido e com chimbal na maré alta.
func _monta_musica(rapida: bool) -> AudioStreamWAV:
	var raizes := [146.83, 130.81, 98.0, 110.0]
	var acordes := [[0, 3, 7, 12], [0, 4, 7, 12], [0, 3, 7, 12], [0, 3, 7, 10]]
	var arpejo := [0, 2, 1, 2, 3, 2, 1, 2]
	var canto = [null, null, 12, null, null, 15, null, 14, null, null, 12, null, 10, null, null, null,
		null, null, 7, null, 10, null, 12, null, null, 15, null, 14, null, 12, null, null]
	var dur := 60.0 / (116.0 if rapida else 92.0) / 2.0
	var b := PackedFloat32Array()
	var total := int(32 * dur * TAXA)
	for i in 32:
		var compasso := (i / 8) % 4
		var s := i % 8
		var at := i * dur
		var raiz: float = raizes[compasso]
		var ac: Array = acordes[compasso]
		_nota(b, raiz * 2 * pow(2.0, ac[arpejo[s]] / 12.0), dur * 1.6, "sine", 0.09, 0, at)
		if s == 0 or s == 4:
			_nota(b, raiz, dur * 3.2, "triangle", 0.13, 0, at)
		if canto[i] != null:
			_nota(b, 293.66 * pow(2.0, canto[i] / 12.0), dur * 2.4, "triangle", 0.06, 0, at)
		if rapida and s % 2 == 1:
			_sopro(b, 0.04, 0.04, 5000, at)
	# o que passou do fim do laço volta para o começo, para emendar sem estalo
	for i in range(total, b.size()):
		b[i - total] += b[i]
	b.resize(total)
	# filtro passa-baixa suave, como o do protótipo
	var a := 1.0 - exp(-TAU * 2400.0 / TAXA)
	var y := 0.0
	for i in b.size():
		y += a * (b[i] - y)
		b[i] = y * 0.5
	return _wav(b, true)

# ---------- uso ----------
## Sons que se repetem muito numa briga grande esperam um pouco (ms) antes de tocar de novo, para não tomarem os tocadores.
const ESPERA := {"casco": 120, "golpe": 70, "golpe_grande": 70, "morte": 60, "estalo": 60, "forte": 90, "tiro_totem": 90, "cura": 160, "tiro": 60,
	"bate_fogo": 85, "bate_agua": 85, "bate_planta": 85, "bate_eletrico": 85, "bate_pedra": 85, "bate_cristal": 110, "pancada": 110, "pedrinhas": 140,
	"tiro_fogo": 90, "tiro_agua": 90, "tiro_planta": 90, "tiro_eletrico": 90, "tiro_pedra": 90, "estouro_fogo": 110, "estouro_planta": 110, "choque": 120,
	"morre_fogo": 90, "morre_agua": 90, "morre_planta": 90, "morre_eletrico": 90, "morre_pedra": 90, "pousinho": 80, "baque": 120, "vento": 150, "ergue": 200, "crepita": 850, "rojao": 120}
var ult_toque := {}          # nome -> quando tocou pela última vez
func toca(nome: String, el := "") -> void:
	if audio == 0:
		return
	if ESPERA.has(nome):
		var agora := Time.get_ticks_msec()
		if agora - int(ult_toque.get(nome, -100000)) < int(ESPERA[nome]): return
		ult_toque[nome] = agora
	if nome == "chama" or nome == "mare":
		nome += "_" + (el if TOM_EL.has(el) else "agua")
	if not sons.has(nome):
		return
	if sons[nome].is_empty(): _abre(nome)
	var lista: Array = sons[nome]
	var qual := _tocador(nome)
	if lista.is_empty() or qual < 0: return
	var t: AudioStreamPlayer = tocadores[qual]
	t.stream = lista[rng.randi() % lista.size()]
	t.volume_db = AJUSTE.get(nome, 0.0)
	t.pitch_scale = rng.randf_range(0.95, 1.05) if ESPERA.has(nome) else 1.0      # os que se repetem mudam um tiquinho de tom
	t.play()
	_comecou[qual] = Time.get_ticks_msec()
	if ABAIXA.has(nome): abaixa_ate = maxi(abaixa_ate, _comecou[qual] + int(ABAIXA[nome]))

## Um tocador livre; sem nenhum, os sons que não podem faltar ficam com o que começou há mais tempo. -1: ninguém.
func _tocador(nome: String) -> int:
	var velho := 0
	for i in tocadores.size():
		if not tocadores[i].playing: return i
		if _comecou[i] < _comecou[velho]: velho = i
	return velho if nome in NAO_FALTA else -1

## Liga, troca ou desliga a música conforme o ajuste e a fase da partida; ela entra subindo de volume, abaixa na pausa e quando passa um
## som importante e, calada pelo fim da partida, some depressa em vez de cortar seco.
var abaixa_ate := 0
func ajusta_musica(rapida: bool, dt := 1.0 / 60.0, pausada := false) -> void:
	if audio != 2:
		if musica.playing: musica.stop()
		return
	var agora := Time.get_ticks_msec()
	if agora < cala_ate:
		if musica.playing:
			musica.volume_db = move_toward(musica.volume_db, -40.0, 120.0 * dt)
			if musica.volume_db <= -40.0: musica.stop()
		return
	var alvo := mus_corrida if rapida else mus_calma
	if alvo == null: return
	if musica.stream != alvo or not musica.playing:
		musica.stream = alvo
		musica.volume_db = -30.0
		musica.play()
	var quer := MUSICA_DB - (9.0 if pausada else (5.0 if agora < abaixa_ate else 0.0))
	if musica.volume_db != quer: musica.volume_db = move_toward(musica.volume_db, quer, (60.0 if musica.volume_db > quer else 21.0) * dt)
