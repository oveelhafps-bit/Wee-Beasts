## A qualidade automática sozinha, sem abrir o jogo: Godot --headless --path godot -s res://testes/leveza.gd
extends SceneTree
const L := preload("res://jogo/leveza.gd")
var certos := 0; var errados := 0
func confere(nome: String, ok: bool) -> void:
	if ok: certos += 1
	else: errados += 1; print("ERRO: " + nome)
func roda(l, fps: float, seg: float) -> void:
	for i in int(fps * seg): l.mede(1.0 / fps)
func _initialize() -> void:
	var l = L.new(); roda(l, 60.0, 30.0)
	confere("a 60 quadros não corta nada", l.nivel == 0)
	for i in 5: l.mede(0.2); roda(l, 60.0, 2.0)
	confere("engasgo isolado não corta", l.nivel == 0)
	roda(l, 32.0, 4.2)
	confere("lento por uns segundos corta metade", l.nivel == 1)
	roda(l, 58.0, 20.0)
	confere("melhorou no primeiro degrau: fica nele", l.nivel == 1)
	l = L.new(); roda(l, 25.0, 7.5)
	confere("continua lento: segundo degrau", l.nivel == 2)
	roda(l, 40.0, 20.0)
	confere("melhorou no segundo: fica nele", l.nivel == 2 and not l.desiste)
	l = L.new(); roda(l, 30.0, 14.0)
	confere("travado em 30 (economia de bateria): devolve tudo", l.nivel == 0 and l.desiste)
	print("leveza: %d certos, %d errados" % [certos, errados]); quit()
