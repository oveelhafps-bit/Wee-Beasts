## Onda de choque: entorta o que já está desenhado no vale, num anel que abre (raio, gêiser, golpe pesado, totem e Coração que
## caem). Só aparece enquanto há onda, porque ler a tela de volta custa no celular; no máximo 4 ao mesmo tempo.
extends ColorRect
const VIDA := 0.55
const CODIGO := """
shader_type canvas_item;
uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 ondas[4];      // x, y, raio e força (0 = parada), em pontos do jogo
uniform float faixa = 40.0;
varying vec2 pos;
void vertex() { pos = VERTEX; }
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE / max(abs(dFdx(pos.x)), 0.0001);
	vec2 des = vec2(0.0);
	float brilho = 0.0;
	for (int i = 0; i < 4; i++) {
		if (ondas[i].w <= 0.0) continue;
		vec2 d = (pos - ondas[i].xy) * vec2(1.0, 1.35);
		float r = max(length(d), 0.001);
		float q = (r - ondas[i].z) / faixa;
		float s = exp(-q * q * 3.0);
		des += d / r * s * ondas[i].w;
		brilho += s * ondas[i].w * 0.006;
	}
	if (dot(des, des) < 0.01) discard;
	COLOR = vec4(texture(tela, SCREEN_UV - des * px).rgb + brilho, 1.0);
}
"""
var j                       # o jogo (principal.gd)
var ondas: Array = []       # {x, y, forca, alcance, t}
var aquece := 0             # quadros em que aparece sem onda nenhuma: o celular prepara o desenho na contagem, e não na primeira pancada
var partida = null
# no celular só os momentos grandes entortam o chão (Trovoada, totem e Coração): ler a tela de volta a cada golpe pesado custaria caro
var celular := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new(); m.shader.code = CODIGO
	material = m

func solta(x: float, y: float, forca: float, alcance: float) -> void:
	if j.leveza.nivel == 2 or ((celular or j.leveza.nivel == 1) and forca < 12.0): return
	if ondas.size() >= 4: ondas.pop_front()
	ondas.append({"x": x, "y": y, "forca": forca, "alcance": alcance, "t": 0.0})

func _process(dt: float) -> void:
	var ligada: bool = j != null and j.p != null and j.tela == "partida"
	if not ligada:
		ondas.clear(); visible = false; return
	if j.p != partida: partida = j.p; aquece = 3; ondas.clear()
	if j.pausa: visible = false; return
	for q in j.fx:
		if q.has("ondeou"): continue      # cada efeito solta a onda dele uma vez só
		q.ondeou = true
		match q.tipo:
			"feitico":
				var f: float = {"trovoada": 15.0, "geiser": 9.0, "maremoto": 9.0}.get(q.chave, 0.0)
				if f > 0.0: solta(q.x, q.y, f, q.raio * 2.4)
			"desaba":
				if q.y > -50.0: solta(q.x, q.y - 0.8, 15.0, 6.5)
			"clarao":
				for s in j.p.estr:
					if s.tipo == "coracao" and not s.vivo: solta(s.x, s.y - 1.0, 24.0, 14.0)
	for o in ondas: o.t += dt
	ondas = ondas.filter(func(o): return o.t < VIDA)
	aquece = maxi(aquece - 1, 0)
	visible = not ondas.is_empty() or aquece > 0
	if not visible: return
	var vs: Vector2 = j.get_viewport_rect().size
	position = Vector2(0, j.TOPO); size = Vector2(vs.x, vs.y - j.TOPO - j.MAO)
	var u: Array[Vector4] = []
	for i in 4:
		if i >= ondas.size(): u.append(Vector4.ZERO); continue
		var o: Dictionary = ondas[i]
		var k: float = o.t / VIDA
		var c: Vector2 = j.w2s(o.x, o.y) - position
		u.append(Vector4(c.x, c.y, (0.2 + (o.alcance - 0.2) * (1.0 - pow(1.0 - k, 2.0))) * j.esc, o.forca * (1.0 - k) * j.esc / 40.0))
	material.set_shader_parameter("ondas", u)
	material.set_shader_parameter("faixa", 1.0 * j.esc)
