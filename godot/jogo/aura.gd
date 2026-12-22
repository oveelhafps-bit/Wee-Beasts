## O efeito próprio de cada fera especial enquanto ela está viva: as brasas da Fornalha, os estalos do Zunivolt, a luz que pinga da
## Orvalha, os esporos do Cogumago, a neve do Nevasco... É só enfeite: nasce na tela e não mexe nas regras.
extends RefCounted
const MUITO := 1.7      # quantos a mais e quanto maiores que na tabela: no celular, do tamanho certo no papel, eles sumiam na grama
const BRASA := Color("#ffb347")
const ESPORO := Color("#e4fa9a")
const BOLHA := Color("#d4f5ff")
# forma, quantos por segundo, lado (em raios), altura (em meios corpos), vx, vy, vida, tamanho, peso, cor, luz, só andando
const JEITO := {
	"fornalha": [["brasa", 5.0, 0.5, 2.0, 0.5, -1.8, 0.85, 0.1, 0.0, BRASA, 0.5, false], ["fumo", 1.2, 0.2, 2.1, 0.15, -0.9, 1.0, 0.26, 0.0, Color(0.4, 0.36, 0.38, 0.7), 0.0, false]],
	"fagulhas": [["brasa", 1.3, 0.8, 1.6, 0.2, -1.2, 0.6, 0.07, 0.0, BRASA, 0.4, false]],
	"javabrasa": [["brasa", 5.0, 0.9, 0.2, 0.5, -1.0, 0.6, 0.09, 0.0, BRASA, 0.45, true]],
	"cinzalada": [["brasa", 2.5, 1.0, 1.0, 0.3, 0.5, 0.8, 0.08, 0.0, BRASA, 0.4, false], ["fumo", 1.6, 0.6, 0.9, 0.2, 0.25, 0.8, 0.2, 0.0, Color(0.5, 0.46, 0.48, 0.55), 0.0, false]],
	"coralina": [["bolha", 1.6, 0.9, 1.2, 0.2, -0.7, 1.0, 0.06, 0.0, BOLHA, 0.25, false]],
	"orvalha": [["gota", 2.6, 0.9, 1.3, 0.1, 0.1, 0.8, 0.09, 4.0, Color("#9fe8ff"), 0.8, false], ["bolha", 1.2, 1.0, 1.0, 0.1, -0.6, 1.1, 0.045, 0.0, Color("#eafcff"), 0.7, false]],
	"bolhuda": [["bolha", 1.8, 1.0, 1.0, 0.25, -0.6, 1.0, 0.07, 0.0, BOLHA, 0.2, false]],
	"nevasco": [["bolha", 4.0, 1.2, 1.7, 0.25, 0.7, 1.3, 0.05, 0.0, Color.WHITE, 0.3, false], ["fumo", 1.0, 0.9, 0.1, 0.35, -0.1, 1.0, 0.24, 0.0, Color(0.88, 0.97, 1.0, 0.5), 0.0, false]],
	"cogumago": [["bolha", 3.0, 1.1, 1.7, 0.25, -0.35, 1.4, 0.055, 0.0, ESPORO, 0.35, false]],
	"cogulinhos": [["bolha", 0.9, 1.0, 1.6, 0.2, -0.35, 1.1, 0.045, 0.0, ESPORO, 0.25, false]],
	"espinheiro": [["folha", 0.9, 0.9, 1.8, 0.4, 0.3, 1.2, 0.13, 0.6, Color.WHITE, 0.0, false]],
	"zunivolt": [["estalo", 1.9, 0.0, 1.0, 0.0, 0.0, 0.16, 0.62, 0.0, Color.WHITE, 0.0, false]],
	"faiscol": [["estalo", 1.0, 0.0, 1.0, 0.0, 0.0, 0.16, 0.6, 0.0, Color.WHITE, 0.0, false]],
	"colmeia": [["estalo", 0.7, 0.0, 1.2, 0.0, 0.0, 0.16, 0.7, 0.0, Color.WHITE, 0.0, false], ["bolha", 2.2, 1.0, 1.4, 0.4, -0.3, 0.9, 0.05, 0.0, Color("#ffe27a"), 0.4, false]],
	"pedregao": [["lasca", 2.0, 0.8, 1.2, 0.3, 0.2, 0.8, 0.08, 9.0, Color("#aebfae"), 0.0, true]]}
## Luz do corpo: cor, raio em casas, força, altura (em meios corpos) e o ritmo em que ela respira ou pisca.
const LUZ := {"fornalha": [Color(1.0, 0.5, 0.15), 1.7, 0.36, 1.0, 3.0], "zunivolt": [Color(1.0, 0.9, 0.4), 1.2, 0.24, 1.0, 14.0], "orvalha": [Color(0.5, 0.9, 1.0), 1.3, 0.3, 1.1, 2.2],
	"fagulhas": [Color(1.0, 0.6, 0.2), 0.8, 0.2, 1.2, 7.0], "javabrasa": [Color(1.0, 0.5, 0.2), 1.1, 0.14, 1.0, 5.0], "cinzalada": [Color(1.0, 0.55, 0.25), 1.3, 0.18, 1.0, 4.0],
	"faiscol": [Color(1.0, 0.9, 0.4), 1.1, 0.18, 1.0, 11.0], "nevasco": [Color(0.6, 0.9, 1.0), 1.9, 0.14, 1.0, 1.6], "cogumago": [Color(0.8, 1.0, 0.5), 1.1, 0.13, 1.5, 2.0], "colmeia": [Color(1.0, 0.85, 0.35), 1.4, 0.2, 1.1, 5.0]}

## Com o vale cheio (mais de 16 feras) sai pela metade; a briga vem antes do enfeite.
static func solta(j, u: Dictionary, dt: float) -> void:
	if not JEITO.has(u.chave) or not u.vivo or u.nasce > 0: return
	var cheio := 0.5 if j.p.unid.size() > 16 else 1.0
	var o: Vector2 = j.vis(u)
	var anda: bool = u.tMov >= 0 and j.p.t - u.tMov < 0.1
	for q in JEITO[u.chave]:
		if randf() >= dt * q[1] * MUITO * cheio or j.parts.size() > 200 or (q[11] and not anda): continue
		var alto: float = j.imp_meio(u) * q[3]
		if q[0] == "estalo":
			j.fx.append({"tipo": "estalo", "x": o.x, "y": o.y - alto, "r": q[7] * 1.35, "n": 3, "sem": randi() % 1000, "t": q[6], "max": q[6]})
			continue
		var lado := randf_range(-1.0, 1.0)
		j.parts.append({"x": o.x + lado * q[2] * u.r, "y": o.y - alto * randf_range(0.8, 1.1), "vx": (lado + randf_range(-1.0, 1.0)) * q[4], "vy": q[5] * randf_range(0.7, 1.2),
			"t": q[6], "max": q[6], "cor": q[9], "r": q[7] * MUITO * randf_range(0.7, 1.25), "f": q[0], "g": randf() * TAU, "gi": 1.5, "p": q[8], "at": 0.0, "ch": o.y + 0.1 if q[8] > 0.0 else INF, "luz": q[10]})

## Totem ou Coração machucado: abaixo de 60% da vida solta fumaça; abaixo de 30% pega fogo. Dá para ver de longe quem está para cair.
## Sai dos lados e para na altura do cristal, para não tapar a barra de vida.
static func ferido(j, s: Dictionary, dt: float) -> void:
	if not s.vivo: return
	var f: float = s.hp / maxf(s.get("hpMax", s.hp), 1.0)
	if f >= 0.6: return
	var larg := 0.75 if s.tipo == "totem" else 1.1
	var lado := larg * randf_range(0.55, 1.0) * (1.0 if randf() < 0.5 else -1.0)
	if randf() < dt * (1.7 if f >= 0.3 else 2.6):
		var c := 0.55 if f >= 0.3 else 0.36
		var q: Dictionary = j.imp_folha("fumaca", s.x + lado, s.y - randf_range(0.5, 1.0), randf_range(1.0, 1.5), 1.0, Color(c, c * 0.95, c * 1.02, 0.85))
		q.voa = 0.8
	if f < 0.3 and j.parts.size() < 220:
		for forma in ["chama", "chama", "brasa"]:
			if randf() < dt * 6.0:
				j.parts.append({"x": s.x + randf_range(-larg, larg), "y": s.y - randf_range(0.2, 1.3), "vx": 0.0, "vy": randf_range(-1.6, -0.8), "t": 0.6, "max": 0.6, "cor": BRASA,
					"r": 0.17 if forma == "chama" else 0.13, "f": forma, "g": randf() * TAU, "gi": 0.0, "p": 0.0, "at": 0.0, "ch": INF, "luz": 0.5})
