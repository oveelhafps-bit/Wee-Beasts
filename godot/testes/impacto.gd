## Confere o impacto dos golpes sem olhar a tela: a pausa de pose (congela), o empurrão, quando o número aparece e como soma, as marcas
## no chão e a limpeza das listas. Os valores esperados saem dos próprios acontecimentos: mudar as cartas não quebra o teste.
## Uso: Godot --path . -s res://testes/impacto.gd -- pasta teste
extends SceneTree
const D := preload("res://regras/dados.gd")
var j
var n := 0
var certos := 0
var errados := 0

func _initialize() -> void:
	j = load("res://jogo/principal.tscn").instantiate()
	root.add_child(j)

func confere(nome: String, ok: bool, extra = "") -> void:
	if ok: certos += 1
	else: errados += 1
	print("%s: %s %s" % ["ok " if ok else "ERRO", nome, extra])

func limpa() -> void:
	j.p.unid.clear(); j.p.projs.clear(); j.p.eventos.clear()
	for l in [j.textos, j.parts, j.fx, j.congela, j.golpes, j.recuo, j.imp_tranco, j.imp_num, j.forte_cd]: l.clear()
	j.trauma = 0.0

func fera(k: String, lado: int, x: float, y: float) -> Dictionary:
	var u: Dictionary = j.p.cria_unid(k, lado, x, y)
	u.nasce = 0.0; u.pousou = true
	j.p.unid.append(u)
	return u

## Um golpe de verdade, pela partida; devolve o dano que o alvo levou.
func bate(u: Dictionary, a: Dictionary) -> float:
	u.alvo = a
	j.p._atacar(u, a)
	var v := 0.0
	for e in j.p.eventos:
		if e.tipo == "dano" and e.alvo.id == a.id: v += e.valor
	j.le_eventos()
	return v

func numeros() -> Array:
	return j.textos.filter(func(q): return q.has("num") and q.s != "Forte!").map(func(q): return q.s)

func racha() -> bool:
	return not j.fx.is_empty() and j.fx[0].has("marcas") and j.fx[0].marcas.any(func(m): return m.s.begins_with("rachadura"))

func _process(_dt: float) -> bool:
	n += 1
	if n == 5:
		j.perfil.tutor = true; j.som.audio = 0; j.perfil.audio = 0
		j.perfil.baralho = D.BARALHO_PADRAO.duplicate(); j.perfil.niveis = {}
		j.comeca(); j.contagem = 0.0; j.vai = 0.0
		j.set_process(false)          # quem anda o relógio daqui em diante é o teste
		j.p.mare.atual = "fogo"; j.tv = 100.0
	if n != 6: return n > 6
	# golpe leve, de elemento neutro, numa fera grande
	limpa()
	var u := fera("dentuco", 0, 9, 22)
	var a := fera("nevasco", 1, 9, 21)
	bate(u, a)
	confere("golpe leve não congela ninguém", j.congela.is_empty())
	confere("golpes guarda a hora de quem bateu", is_equal_approx(j.golpes.get(u.id, -1.0), j.tv))
	confere("golpe miúdo não mostra número nem racha o chão", numeros().is_empty() and not racha())
	j.efeitos(0.04)
	var fraco: float = j.recuo.get(a.id, Vector2.ZERO).length()
	for i in 12: j.efeitos(0.03)
	confere("o empurrão volta ao lugar e sai da lista", fraco > 0.0 and not j.recuo.has(a.id) and j.imp_tranco.is_empty())
	# golpe forte: planta em pedra
	limpa()
	u = fera("cogulinhos", 0, 9, 22); a = fera("dentuco", 1, 9, 21)
	var v := bate(u, a)
	confere("forte congela o alvo 0,07 s e quem bateu 0,05 s", is_equal_approx(j.congela.get(a.id, 0.0) - j.tv, 0.07) and is_equal_approx(j.congela.get(u.id, 0.0) - j.tv, 0.05))
	confere("forte mostra o número na hora", numeros() == ["-%d" % roundi(v)], numeros())
	j.efeitos(0.04)
	confere("golpe maior empurra mais", j.recuo.get(a.id, Vector2.ZERO).length() > fraco)
	j.tv += 0.2; v += bate(u, a)
	confere("golpes dentro de 0,4 s somam num número só", numeros() == ["-%d" % roundi(v)], numeros())
	j.tv += 0.5; bate(u, a)
	confere("depois disso nasce outro número", numeros().size() == 2, numeros())
	# golpe pesado
	limpa()
	u = fera("nevasco", 0, 9, 22); a = fera("cascudo", 1, 9, 21)
	var vizinho := fera("coralina", 1, 9.8, 21.1)
	bate(u, a)
	confere("pesado congela o alvo, o vizinho e quem bateu", j.congela.has(a.id) and j.congela.has(vizinho.id) and j.congela.has(u.id))
	confere("pesado racha o chão", racha())
	for i in 8: bate(u, a)
	confere("vários pesados juntos não viram terremoto", j.trauma <= 0.41, j.trauma)
	limpa()
	u = fera("pedregao", 0, 3.5, 8.3)
	bate(u, j.p.estr[3])
	confere("pesado num totem também para a pose de quem bateu", j.congela.has(u.id) and not j.congela.has(j.p.estr[3].id))
	# o tiro sem elemento de um totem, no mesmo passo e no mesmo lugar de uma pancada, não é parte dela
	limpa()
	u = fera("cascudo", 0, 9, 22); a = fera("nevasco", 1, 9, 21)
	u.alvo = a; j.p._atacar(u, a)
	j.p.causa_dano(u, 40.0, "", 1, {"proj": true, "ox": 9.0, "oy": 22.0})
	j.le_eventos()
	confere("tiro de totem ao lado de uma pancada não se mistura com ela", j.imp_golpe.is_empty() and not j.congela.has(u.id))
	# curas
	limpa()
	a = fera("cascudo", 0, 9, 21)
	a.hp = a.hpMax * 0.4; j.le_eventos()
	var passo: float = a.hpMax * 0.06
	for i in 2:
		a.hp += passo; j.p._ev("cura", {"alvo": a}); j.le_eventos(); j.tv += 1.0
	confere("cura miúda fica calada", numeros().is_empty())
	a.hp += passo; j.p._ev("cura", {"alvo": a}); j.le_eventos()
	confere("e aparece somada quando passa de 15% da vida", numeros() == ["+%d" % roundi(passo * 3)], numeros())
	# feitiço: cada fera pega acende e mostra o número
	limpa()
	a = fera("cascudo", 1, 9, 21); vizinho = fera("nevasco", 1, 10, 21.5)
	j.p.feit.append({"chave": "geiser", "lado": 0, "x": 9.0, "y": 21.0, "t": 0.0})
	j.p.passo(D.PASSO); j.le_eventos()
	confere("feitiço acende e numera cada fera pega", j.fx.filter(func(q): return q.tipo == "luz").size() == 2 and numeros().size() == 2, numeros())
	# marcas: fora da água, encolhidas na ponte
	limpa()
	j.imp_marca("rachadura1", 9.0, 16.0, 2.0, 3.0, 1.0)
	confere("a água da fenda não racha", not racha())
	j.imp_marca("rachadura1", D.PONTES[0].x, 16.0, 2.0, 3.0, 1.0)
	confere("na ponte a marca cabe na largura dela", racha() and j.fx[0].marcas[0].w1 <= D.PONTES[0].w)
	# uma partida inteira do computador contra ele mesmo: as listas não crescem sem parar
	j.comeca(); j.contagem = 0.0; j.vai = 0.0; j.p.demo = true
	confere("partida nova começa limpa", j.fx.is_empty() and j.parts.is_empty() and j.textos.is_empty())
	var maior := 0
	var g := 0
	while j.p.fim == null and g < 30 * 260:
		j.p.passo(D.PASSO); j.le_eventos(); j.efeitos(D.PASSO); j.tv += D.PASSO; g += 1
		maior = maxi(maior, j.parts.size() + j.fx.size() + j.textos.size())
	j.p.unid.clear()      # quem ficou de pé continua soltando a faísca da maré
	for e in j.p.estr: e.hp = e.hpMax      # e totem machucado continua soltando fumaça
	for i in 300: j.efeitos(D.PASSO)      # 10 s: a raiz do Enraizar lançado no último instante prende 3 s e ainda deixa o resto dela no chão por 4
	confere("a partida acaba com as listas vazias", j.parts.is_empty() and j.fx.is_empty() and j.textos.is_empty() and j.recuo.is_empty(), "(no auge: %d peças)" % maior)
	print("impacto: %d certos, %d errados" % [certos, errados])
	return true
