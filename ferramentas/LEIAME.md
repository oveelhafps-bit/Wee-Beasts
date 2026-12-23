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

## Artes das cartas, logo e ícone (21/12)

- **Cartas:** ilustração pintada gerada de graça com FLUX.1-schnell (Space do Hugging Face), usando o token do Junior guardado na variável de usuário `HF_TOKEN` (nunca no repositório). Molde: criatura original + cenário do elemento, "no text, no signature". A imagem 1024 é cortada nas bordas (some a assinatura falsa dos cantos) e reduzida a 512 em `godot/arte/cartas/<chave>.png`. A conta grátis gera umas 8 por dia.
- **Logo:** `godot --path godot -s res://testes/monta_logo.gd -- <saida.png>` (com janela, não headless) monta o nome com as feras atuais atrás.
- **Ícones:** `godot --headless --path godot -s res://testes/monta_icone.gd -- <arte.png> <x> <y> <lado>` recorta a arte e grava todos os `arte/marca/icone_*.png` e os do Android.

## Visual novo (21/12): cenários, feras, totens, cartas e efeitos
Tudo sai dos MESMOS modelos em Blender 5.3 (grátis, sem serviço de imagem). `<natureza>` = `assets/baixados/quaternius_natureza/glb` (CC0, fora do git).
1. **Feras** — `blender -b --factory-startup -P ferramentas/criaturas.py -- <saida>` gera as 60 imagens (frente, `_pisca` e `_costas`, 512 px, com rosto e pupila). Depois:
   - `Godot --headless --path godot -s res://testes/converte_artes.gd -- <saida> <pasta_estruturas> <pronto>` faz as de 256 px com contorno (`arte/feras`) e as dos totens;
   - `Godot --headless --path godot -s res://testes/feras_grandes.gd -- <saida> <pronto_g>` faz as de 512 px do lobby e do painel de fim (`arte/feras/g`).
2. **Arena (chão da partida)** — `blender -b --factory-startup -P ferramentas/render_arena.py -- <natureza> godot/arte/fundos/<tema>.png <tema> 48` (vale, vulcao, pantano, neve). Câmera inclinada 40°; a imagem cobre 28 × 34 casas (5 a mais de cada lado e 1 em cima e embaixo).
   **Animação das feras** — `blender -b --factory-startup -P ferramentas/animacoes.py -- <saida>` (uns 2 minutos para as 20) gera as folhas de `arte/feras/anim/` e o `jogo/quadros.gd`; fera nova precisa de uma função de pose `a_<chave>`. As peças dos golpes (`arte/efeitos/impacto.png`) vêm de `godot/testes/faz_impacto.gd`.
3. **Palco do lobby** — `blender -b --factory-startup -P ferramentas/render_palco.py -- <natureza> godot/arte/palcos/<tema>.png <tema>` (1080 × 1920).
4. **Totens e Corações** — `blender -b --factory-startup -P ferramentas/estruturas.py -- ferramentas/criaturas.py <pasta_estruturas>` (uma pedra por arena; inteiro, rachado, caído e de costas) e depois o `converte_artes.gd` do item 1.
5. **Cartas sem pintura** — `blender -b --factory-startup -P ferramentas/retrato_cena.py -- ferramentas/criaturas.py ferramentas/render_feiticos.py <natureza> <saida> [chaves]` (cena do elemento com pincelada; reduzir para 512).
6. **Pintura das cartas (gerador local)** — os roteiros estão em `ferramentas/pintura/` e rodam a partir de `C:\JogoArena\ia_local` (FLUX.1-schnell no stable-diffusion.cpp; os modelos, uns 10,5 GB, não ficam no repositório e `baixa_ia.sh` diz quais são). `bash ia_local/pinta_fila.sh [quantas=8] [semente] [pasta] ["chaves"]` lê `lista_cartas.txt` (`chave|elemento|descrição|feitico|cenário`); `Godot --headless -s ia_local/grade.gd -- saida.png <lado> img…` monta a folha de escolha; `previa.gd` mostra dentro da moldura da carta; `Godot --headless -s ia_local/instala.gd -- origem destino [x y lado]` recorta e grava em `godot/arte/cartas/<chave>.png` (512 px), e depois `Godot --headless --path godot --import`. O gerador às vezes escreve letras falsas ou põe moldura branca: descartar essas.
6. **Ponte de raízes, cristal, baú e feitiços** — `extras.py` e `efeitos.py` (o uso está na segunda linha de cada um); botão de nove pedaços em `godot/testes/faz_botao.gd`.

Depois de trocar imagens de feras, rodar `testes/medidas.gd`. No `.import`: mipmaps ligados em `arte/feras`, `arte/estruturas`, `arte/cartas`, `arte/efeitos`, `arte/arena`, `arte/marca/logo` e `arte/ui/bau*` (as peças pequenas serrilham sem isso) e desligados em `arte/fundos` e `arte/palcos` (carregam mais rápido); compressão com perdas em `arte/cartas` e `arte/feras/g` (0,9) e em `arte/fundos` e `arte/palcos` (0,85).

## Efeitos quadro a quadro
`folhas.py` faz a explosão, o respingo, as folhas, o choque, a poeira e a fumaça (12 quadros cada) e junta tudo em `godot/arte/efeitos/folhas.png`:

```
blender -b --factory-startup -P folhas.py -- criaturas.py extras.py <pasta dos quadros> <placa.png> [nome1,nome2]
```

Com nomes no fim, refaz só esses e reaproveita os quadros que já estão na pasta.

## Ícones
`icones.py` modela os ícones do menu e da luta (baralho, casa, livro, engrenagem, moeda, troféu, cadeado, essência, balão, escudos das ligas e cristais do placar) e junta tudo em `godot/arte/ui/icones.png`, 4 colunas de 96 pontos:

```
blender -b --factory-startup -P icones.py -- criaturas.py extras.py <pasta> <placa.png> [nome1,nome2]
```

No jogo, `icone(nome, centro, lado)` em `principal.gd` desenha um deles; a ordem está na tabela `ICONE`.
