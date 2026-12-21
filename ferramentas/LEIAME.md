# Ferramentas das feras

As feras vêm do pacote **Ultimate Monsters**, de Quaternius (CC0), baixado do Poly Pizza para `assets/baixados/quaternius_monstros/glb` (essa pasta não vai para o git).

1. `render_feras.py` (Blender 5.2): renderiza cada fera do `reserva/elenco.json` em 512 px, de frente, com cores do elemento, pupilas redondas e a versão de olhos fechados (`_pisca`).
   `blender -b --factory-startup -P ferramentas/render_feras.py -- <pasta_glb> reserva/elenco.json <pasta_saida> [chave1,chave2]`
2. `godot/testes/converte_feras.gd`: transforma os renders na imagem do jogo (256 px, contorno escuro, mesmo enquadramento das antigas) e na carta (192 px). As que têm `"jogo": true` vão para `godot/arte`; as outras para `reserva/`.
   `Godot --headless --path godot -s res://testes/converte_feras.gd -- <pasta_saida> reserva/elenco.json reserva`

Para pôr uma fera da reserva no jogo: copie `reserva/<k>.png`, `<k>_pisca.png` para `godot/arte/feras/` e `<k>_carta.png` como `godot/arte/cartas/<k>.png`, cadastre a carta em `godot/regras/dados.gd` e marque `"jogo": true` no elenco.

## Criaturas atuais (21/12)
`criaturas.py` (Blender 5.2) modela as 20 criaturas do jogo com formas simples e sombreado de desenho; gera frente, `_pisca` e `_costas` em 512 px:
`blender -b --factory-startup -P ferramentas/criaturas.py -- <saida> [chave1,chave2]`
Retrato das cartas (perspectiva, de perto): `VISTAS=retrato blender ... -- <pasta_retratos>`; depois `converte_feras.gd` (feras do jogo) e `cartas.gd` com essa pasta.
