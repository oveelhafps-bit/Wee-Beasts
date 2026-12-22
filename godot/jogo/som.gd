## Wee Beasts · sons e música feitos por conta, sem arquivos de áudio (os mesmos do protótipo).
## Na abertura cada som vira uma onda pronta na memória (AudioStreamWAV); tocar é só escolher um tocador livre.
extends Node

const TAXA := 22050
const TOM_EL := {"fogo": 392.0, "agua": 330.0, "planta": 294.0, "eletrico": 523.0, "pedra": 196.0}

var audio := 2                 # 2 = sons e música, 1 = só sons, 0 = mudo
var sons := {}                 # nome -> Array de AudioStreamWAV (variações)
var tocadores: Array = []
var musica: AudioStreamPlayer
var mus_calma: AudioStreamWAV
var mus_corrida: AudioStreamWAV
var corrida := false
var ult_golpe := 0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 12345
	for i in 10:
		var t := AudioStreamPlayer.new()
		add_child(t)
		tocadores.append(t)
	musica = AudioStreamPlayer.new()
	musica.volume_db = -6.0
	add_child(musica)
	_carrega_sons()

## Os sons e as músicas vêm prontos de som/ (gravados por testes/grava_sons.gd com o sintetizador daqui): fazer as músicas na
## abertura parava o celular por segundos.
func _carrega_sons() -> void:
	for f in ResourceLoader.list_directory("res://som"):
		var w: AudioStreamWAV = load("res://som/" + f)
		var nome := f.get_basename()
		if nome.begins_with("musica_"):
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_end = roundi(w.get_length() * w.mix_rate)
			if nome == "musica_calma": mus_calma = w
			else: mus_corrida = w
		else:
			nome = nome.left(nome.rfind("_"))      # golpe_2 -> golpe
			if not sons.has(nome): sons[nome] = []
			sons[nome].append(w)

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
## Sons que se repetem muito numa briga grande esperam um pouco (ms) antes de tocar de novo, para não tomarem os 10 tocadores.
const ESPERA := {"golpe": 70, "golpe_grande": 70, "morte": 60, "estalo": 60, "forte": 60, "tiro_totem": 60}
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
	var lista: Array = sons[nome]
	for t in tocadores:
		if not t.playing:
			t.stream = lista[rng.randi() % lista.size()]
			t.play()
			return

## Liga, troca ou desliga a música conforme o ajuste e a fase da partida; ela entra subindo de volume
## e, calada pelo fim da partida, some depressa em vez de cortar seco.
func ajusta_musica(rapida: bool, dt := 1.0 / 60.0) -> void:
	if audio != 2:
		if musica.playing: musica.stop()
		return
	if Time.get_ticks_msec() < cala_ate:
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
	musica.volume_db = move_toward(musica.volume_db, -6.0, 21.0 * dt)
