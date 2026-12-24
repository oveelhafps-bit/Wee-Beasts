## Fotos da luz que soma dentro da partida: tiros de uma partida andando, feitiços, golpe pesado, estouro e queda de totem e de Coração.
## Uso: Godot --path . -s res://testes/luzes.gd -- pasta_de_saida teste
extends SceneTree

const D := preload("res://regras/dados.gd")
var n := 0
var j
var saida := "user://"
var tiro := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: saida = args[0]
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)

func foto(nome: String) -> void:
	root.get_texture().get_image().save_png(saida.path_join(nome + ".png"))

func peca(tipo: String, lado: int) -> Dictionary:
	for s in j.p.estr:
		if s.tipo == tipo and s.lado == lado: return s
	return {}

func _process(_dt: float) -> bool:
	n += 1
	if n == 21:
		j.som.audio = 0
		j.comeca(); j.contagem = 0.0; j.vai = 0.0
		j.p.demo = true
		for i in 30 * 75:
			j.p.passo(D.PASSO)
			j.le_eventos()
		j.aviso = {}
		j.textos.clear(); j.parts.clear(); j.fx.clear(); j.clar.clear()
	if n > 40 and n < 90 and not tiro and j.p.projs.size() > 0:
		tiro = true; n = 86; foto("z_tiros")
	if n == 90:
		j.imp_magia({"el": "eletrico", "raio": 2.5, "chave": "trovoada", "x": 5.0, "y": 21.0, "lado": 0})
		j.imp_magia({"el": "agua", "raio": 2.2, "chave": "geiser", "x": 13.0, "y": 23.0, "lado": 0})
		j.imp_estouro({"x": 9.0, "y": 11.0, "r": 1.6, "el": "fogo", "lado": 0})
	if n == 93: foto("z_feiticos")
	if n == 97: foto("z_feiticos2")
	if n == 130:
		j.p.eventos = [{"tipo": "queda", "alvo": peca("totem", 1)}]
		j.le_eventos()
		j.imp_magia({"el": "planta", "raio": 2.2, "chave": "seiva", "x": 12.0, "y": 24.0, "lado": 0})
	if n == 133: foto("z_totem")
	if n == 142: foto("z_totem2")
	if n == 180:
		j.p.eventos = [{"tipo": "queda", "alvo": peca("coracao", 1)}]
		j.le_eventos()
	if n == 184: foto("z_coracao")
	if n == 200: foto("z_coracao2")
	return n >= 201
