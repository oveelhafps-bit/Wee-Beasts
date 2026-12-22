## Grava em som/ os sons e as músicas que som.gd sintetiza, para o jogo só carregar (rodar de novo se mexer nas notas).
extends SceneTree
func _init() -> void:
	var s = load("res://jogo/som.gd").new()
	s.rng.seed = 12345
	s._monta_sons(); s._monta_sons_fim()
	s._monta_sons_sistema()
	s._monta_sons_progresso()
	s.mus_calma = s._monta_musica(false)
	s.mus_corrida = s._monta_musica(true)
	s._monta_sons_impacto()      # depois das músicas: o sorteio delas não muda e os sons antigos saem iguais
	s._monta_sons_combate()
	s._monta_sons_efeitos()
	s._monta_sons_telas()
	# nomes no fim (-- pega_fogo crepita): grava só esses; sem nomes refaz todos, e os antigos saem um pouco diferentes do que está no ar
	var so := OS.get_cmdline_user_args()
	for nome in s.sons:
		if not so.is_empty() and not nome in so: continue
		for i in s.sons[nome].size(): s.sons[nome][i].save_to_wav("res://som/%s_%d.wav" % [nome, i])
	if so.is_empty():
		s.mus_calma.save_to_wav("res://som/musica_calma.wav")
		s.mus_corrida.save_to_wav("res://som/musica_corrida.wav")
	print("LINHA|gravei ", s.sons.size(), " sons e 2 músicas; quadros da calma ", s.mus_calma.data.size() / 2, " corrida ", s.mus_corrida.data.size() / 2)
	s.free()
	quit()
