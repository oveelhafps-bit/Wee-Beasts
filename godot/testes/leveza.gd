## A qualidade automática sozinha, sem abrir o jogo: Godot --headless --path godot -s res://testes/leveza.gd
extends SceneTree
const L := preload("res://jogo/leveza.gd")
var certos := 0; var errados := 0
var pico := 0      # o nível mais alto visto desde a última vez que foi zerado
func confere(nome: String, ok: bool) -> void:
	if ok: certos += 1
	else: errados += 1; print("ERRO: " + nome)
func roda(l, fps: float, seg: float) -> void:
	for i in int(fps * seg):
		l.mede(1.0 / fps); pico = maxi(pico, l.nivel)
## Ritmo que treme: os quadros alternam entre dois tempos (ms), como numa tela que perde a vez de desenhar
func treme(l, ms_a: float, ms_b: float, seg: float) -> void:
	var t := 0.0; var i := 0
	while t < seg:
		var dt := (ms_a if i % 2 == 0 else ms_b) / 1000.0
		l.mede(dt); pico = maxi(pico, l.nivel); t += dt; i += 1
## Briga num aparelho em que os enfeites pesam: o quadro (ms) depende do nível em que a qualidade está
func briga(l, ms: Array, seg: float) -> void:
	var t := 0.0
	while t < seg:
		var dt: float = ms[l.nivel] / 1000.0
		l.mede(dt); pico = maxi(pico, l.nivel); t += dt
## Uma partida inteira desse aparelho: vale calmo, briga, vale calmo. Devolve se ela começou tentando devolver um degrau.
func partida(l, ms: Array, seg_briga := 20.0) -> bool:
	l.nova_partida(); pico = l.nivel
	var tentou: bool = l.tentou
	roda(l, 60.0, 8.0); briga(l, ms, seg_briga); roda(l, 60.0, 8.0)
	return tentou
func _initialize() -> void:
	var l = L.new(); roda(l, 60.0, 30.0)
	confere("a 60 quadros não corta nada", l.nivel == 0)
	for i in 5: l.mede(0.2); roda(l, 60.0, 2.0)
	confere("engasgo isolado não corta", l.nivel == 0)
	for i in 6:      # imagens entrando: dez quadros ruins seguidos, um respiro, mais dez
		for q in 10: l.mede(0.08)
		roda(l, 60.0, 1.0)
	confere("uma leva de engasgos de carga não corta", l.nivel == 0)
	l.mede(0.0); l.mede(-1.0); l.mede(3.0)
	confere("quadro sem tempo ou absurdo (volta do segundo plano) é ignorado", l.nivel == 0 and l.media < 0.02)
	roda(l, 32.0, 4.2)
	confere("lento por uns segundos corta metade", l.nivel == 1)
	roda(l, 58.0, 20.0)
	confere("melhorou no primeiro degrau: fica nele", l.nivel == 1)
	l = L.new(); roda(l, 60.0, 2.0); briga(l, [40.0, 34.0, 29.0], 7.5)
	confere("continua lento: segundo degrau", l.nivel == 2)
	roda(l, 40.0, 20.0)
	confere("melhorou no segundo: fica nele", l.nivel == 2)
	briga(l, [40.0, 34.0, 29.0], 60.0); roda(l, 60.0, 30.0)
	confere("no meio da partida a qualidade não fica indo e voltando", l.nivel == 2)

	# aparelhos em que cortar não adianta: o quadro é o mesmo com o vale calmo e na briga
	for q in [[30.0, "travado em 30 (economia de bateria)"], [20.0, "lento por igual desde o primeiro quadro"]]:
		l = L.new(); pico = 0; l.nova_partida(); roda(l, q[0], 120.0)
		confere(q[1] + ": não corta nem para experimentar", pico == 0)
	l = L.new(); pico = 0; l.mede(0.008); treme(l, 28.0, 39.0, 60.0); treme(l, 16.7, 50.0, 60.0)
	confere("travado em 30 com o ritmo tremendo: não corta", pico == 0)
	l = L.new(); pico = 0; roda(l, 30.0, 20.0)
	for i in 8: l.mede(0.12); roda(l, 30.0, 1.5)
	confere("travado em 30 com engasgos: não corta", pico == 0)
	briga(l, [52.0, 44.0, 38.0], 4.5)
	confere("travado em 30 e a briga derruba para 19: aí corta", l.nivel == 1)
	l = L.new(); roda(l, 120.0, 20.0)
	confere("tela de 120 Hz folgada não corta", l.nivel == 0)
	roda(l, 40.0, 5.0)
	confere("tela de 120 Hz caindo para 40 corta", l.nivel == 1)
	l = L.new(); roda(l, 60.0, 10.0); treme(l, 16.7, 33.3, 5.0)
	confere("60 Hz perdendo a vez na briga (16 e 33 ms alternados) corta", l.nivel == 1)
	# a trava chega no meio da sessão: corta sem saber, vê que não adiantou, devolve tudo e não tenta mais
	l = L.new(); l.nova_partida(); roda(l, 60.0, 30.0); pico = 0; roda(l, 30.0, 12.0)
	confere("travou em 30 no meio: experimenta e devolve tudo", pico == 2 and l.nivel == 0)
	pico = 0; roda(l, 30.0, 120.0); l.nova_partida(); roda(l, 30.0, 180.0)
	confere("e não corta mais enquanto o ritmo for esse", pico == 0)
	briga(l, [55.0, 47.0, 40.0], 5.0)
	confere("mas corta se a briga pesar além da trava", l.nivel == 1)

	# o que foi cortado volta, um degrau por partida
	l = L.new(); partida(l, [36.0, 31.0, 27.0])
	confere("a briga pesada cortou os dois degraus", l.nivel == 2)
	partida(l, [18.0, 17.0, 16.7])
	confere("partida seguinte folgada: volta um degrau", l.nivel == 1)
	partida(l, [18.0, 17.0, 16.7])
	confere("e na outra volta tudo", l.nivel == 0 and l.falhas == 0)
	partida(l, [18.0, 17.0, 16.7])
	confere("com tudo de volta, segue igual", l.nivel == 0 and pico == 0)
	# quem precisa do corte: as tentativas de devolver rareiam (partidas 2, 4 e 8 de 12)
	l = L.new(); var tentativas := []
	for i in range(1, 13):
		if partida(l, [36.0, 31.0, 21.0], 12.0): tentativas.append(i)
	confere("quem precisa do corte quase não vê a qualidade voltar e sair", tentativas == [2, 4, 8])
	confere("e termina cortado", l.nivel == 2)
	# precisa só do primeiro degrau: fica nele e sonda o de cima de vez em quando
	l = L.new(); var niveis := []
	for i in 6:
		partida(l, [30.0, 20.0, 18.0]); niveis.append(l.nivel)
	confere("quem precisa de um degrau só fica nele", niveis == [1, 1, 1, 1, 1, 1])

	# travada de fora (testes, medições)
	l = L.new(); l.nivel = 1; l.desiste = true
	roda(l, 60.0, 5.0); roda(l, 20.0, 20.0); l.nova_partida(); roda(l, 60.0, 20.0)
	confere("travada de fora não mede nem muda", l.nivel == 1)
	# efeitos leves pedidos nos Ajustes: fica no degrau 2 com o aparelho rápido, e volta ao automático quando o jogador desliga
	l = L.new(); l.fixa(true)
	roda(l, 60.0, 20.0); l.nova_partida(); roda(l, 60.0, 20.0); l.nova_partida()
	confere("efeitos leves ficam no degrau 2", l.nivel == 2 and not l.tentou)
	l.fixa(false)
	confere("desligar os efeitos leves volta ao degrau 0", l.nivel == 0)
	pico = 0; roda(l, 60.0, 8.0); briga(l, [30.0, 20.0, 12.0], 20.0)
	confere("e o automático volta a cortar sozinho", pico > 0)
	print("leveza: %d certos, %d errados" % [certos, errados]); quit()
