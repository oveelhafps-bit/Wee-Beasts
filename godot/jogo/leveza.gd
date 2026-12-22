## Qualidade automática: se a luta passa 3 segundos abaixo de uns 45 quadros por segundo, corta enfeites, em dois degraus.
## Se nem assim melhora (celular em economia de bateria trava em 30), devolve tudo: o peso não era dos efeitos.
extends RefCounted
const LIMITE := 1.0 / 45.0
const ESPERA := 3.0
var nivel := 0                 # 0 tudo, 1 metade dos enfeites, 2 só o que conta a luta
var media := 1.0 / 60.0        # duração média de um quadro, em segundos
var antes := 0.0               # a média de antes do primeiro corte
var ruim := 0.0
var desiste := false

func mede(dt: float) -> void:
	if desiste or dt > 0.25: return      # engasgo isolado (carregando, voltando de outro aplicativo) não conta
	media = lerpf(media, dt, 0.04)
	ruim = ruim + dt if media > LIMITE else maxf(0.0, ruim - dt * 2.0)
	if ruim < ESPERA: return
	ruim = 0.0
	if nivel < 2:
		if nivel == 0: antes = media
		nivel += 1
	elif media > antes * 0.88: nivel = 0; desiste = true
