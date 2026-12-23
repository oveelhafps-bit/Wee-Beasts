## Qualidade automática: corta os enfeites (brilho, partículas, onda de choque) quando o aparelho não dá conta e devolve quando dá.
## nivel 0 = tudo, 1 = metade, 2 = só o essencial. Quem enfeita pergunta por j.leveza.nivel; principal.gd chama mede() a cada quadro
## de partida valendo (sem pausa, contagem ou painel do fim) e nova_partida() quando uma partida começa.
##
## O que ela compara é a média do quadro na briga com a média do mesmo aparelho com o vale calmo (o piso):
##  - quadro lento mas igual ao do vale calmo (tela travada em 30 Hz, economia de bateria, navegador segurando o ritmo) não depende dos
##    enfeites: não corta nada, nem para experimentar;
##  - um engasgo sozinho (imagem que entra, volta da pausa ou da aba escondida, janela que muda de tamanho) entra na média com um teto e
##    não chega perto dos segundos de lentidão que um corte pede;
##  - se a trava chega no meio da sessão, ela corta sem saber; como o quadro nem se mexe com os cortes, devolve tudo e não tenta de novo;
##  - o que foi cortado volta um degrau no começo da partida seguinte, com o vale ainda vazio. Se a briga pedir o corte outra vez, a
##    tentativa seguinte demora o dobro de partidas (2, 4, 8): quem precisa do corte quase não vê a qualidade ir e voltar.
extends RefCounted
const LIMITE := 1.0 / 45.0      # média acima disto (menos de 45 quadros por segundo) é lento
const ESPERA := 3.0             # segundos de lentidão antes de cada corte
const TETO := 0.05              # o que um quadro sozinho pode pesar na média
const FOLGA := 1.2              # até 20% acima do piso é o ritmo do próprio aparelho, não o peso da briga
const PARADO := 1.06            # cortou e a média não saiu de uma faixa de 6%: o corte não fez diferença
var nivel := 0
var desiste := false            # travada de fora (testes e medições): nem mede nem muda de nível
var quadros := 0                # medidos nesta partida
var media := 0.0                # média móvel do quadro
var piso := 0.0                 # a menor média até aqui (sobe bem devagar): o quadro deste aparelho sem briga
var inutil := 0.0               # a média em que cortar já se mostrou inútil nesta sessão
var ruim := 0.0                 # segundos de lentidão juntados
var de := 0                     # o nível em que este aperto começou
var baixa := 0.0                # a menor e a maior média desde o primeiro corte deste aperto (0 = nenhum aperto em curso)
var alta := 0.0
var tentou := false             # esta partida começou devolvendo um degrau
var falhas := 0                 # devoluções seguidas que acabaram em novo corte
var faltam := 0                 # partidas que ainda esperam antes da próxima devolução

var fixo := false               # o jogador pediu efeitos leves nos Ajustes: fica no degrau 2 e não mede
func fixa(sim: bool) -> void:
	fixo = sim
	nivel = 2 if sim else 0
	ruim = 0.0; baixa = 0.0; tentou = false; falhas = 0; faltam = 0

func mede(dt: float) -> void:
	if fixo or desiste or dt <= 0.0 or dt > 0.25: return
	dt = minf(dt, TETO)
	quadros += 1
	media += (dt - media) * maxf(0.04, 1.0 / quadros)      # os primeiros quadros da partida valem por igual: nenhum sozinho define a média
	if quadros >= 25: piso = media if piso == 0.0 else minf(piso * (1.0 + dt * 0.0005), media)      # sobe 3% por minuto: aparelho que esquentou
	if baixa > 0.0:
		baixa = minf(baixa, media); alta = maxf(alta, media)
	# lento de verdade: abaixo de 45 quadros por segundo e acima do ritmo que este aparelho tem com o vale calmo
	if media > LIMITE and media >= maxf(piso, inutil) * FOLGA: ruim += dt
	else:
		ruim = maxf(0.0, ruim - dt * 2.0)
		if ruim == 0.0: baixa = 0.0      # o aperto passou
	if ruim < ESPERA: return
	ruim = 0.0
	if nivel < 2:
		if baixa == 0.0:
			baixa = media; alta = media; de = nivel
		nivel += 1
		if tentou:      # a devolução desta partida não aguentou: a próxima espera mais
			tentou = false
			falhas = mini(falhas + 1, 3)
			faltam = (1 << falhas) - 1
	elif baixa > 0.0 and alta < baixa * PARADO:      # cortou tudo e o quadro nem se mexeu: quem segura o ritmo é a tela, não os enfeites
		inutil = media; nivel = de; baixa = 0.0

## Partida nova: a média recomeça (a que ficou era a do fim da partida passada) e um degrau do que foi cortado volta para ser tentado.
func nova_partida() -> void:
	ruim = 0.0; quadros = 0; baixa = 0.0
	if desiste or fixo: return
	if tentou: falhas = 0      # a devolução da partida passada aguentou até o fim
	tentou = false
	if nivel == 0: return
	if faltam > 0:
		faltam -= 1; return
	nivel -= 1
	tentou = true
