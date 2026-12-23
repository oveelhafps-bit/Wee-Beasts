# Rodada de efeitos · guia para quem for ajudar

Jogo: Wee Beasts, em Godot 4.8 (`godot/`). O Junior quer **efeitos com mais qualidade**, com cara de jogo comercial.
Este guia serve para qualquer pessoa ou assistente continuar sem estragar o que já está no ar.

## Onde mexer
- `godot/jogo/brilho.gd` — camada de luz somada (mistura aditiva) por cima do vale: halos, aros, colunas e pontos de luz.
- `godot/jogo/principal.gd` — `le_eventos` (o que a partida conta), `efeitos` (partículas), `desenha_fx`, `desenha_tiros`,
  `desenha_parte`, `faisca`, `anel`, `treme`. Posições na tela: `w2s(x, y)`; feras e tiros sempre por `vis(o)`.
- `godot/jogo/onda.gd` — onda de choque que entorta o chão (no celular, só em Trovoada, totem e Coração).
- `godot/jogo/aura.gd` — o efeito próprio de cada fera, rastro dos tiros, totem em chamas e fogos da vitória (tabelas no alto do arquivo).
- `godot/jogo/leveza.gd` — qualidade automática: se a briga fica lenta em relação ao ritmo do próprio aparelho, ele perde enfeites em dois
  degraus (e ganha um de volta na partida seguinte). Efeito novo deve respeitar `leveza.nivel` (0 tudo, 1 menos, 2 o mínimo).
- `imp_folha(nome, x, y, largura, duração, cor, embaixo)` em `principal.gd` — toca um efeito quadro a quadro do Blender
  (`fogo`, `agua`, `planta`, `eletrico`, `poeira`, `fumaca`), feito por `ferramentas/folhas.py`.
- `godot/arte/efeitos/` — peças prontas; `ferramentas/efeitos.py` e `godot/testes/faz_impacto.gd` geram.
- Não mexer em `godot/regras/` (as regras da partida) para fazer efeito.

## O que falta (em ordem)
1. (feito em 22/12) Explosão, água, folhas, choque, poeira e fumaça quadro a quadro, do Blender.
2. (feito em 22/12) Onda de choque que distorce o chão.
3. (feito em 22/12) Efeito próprio para cada fera especial.
4. (feito em 22/12) Feitiços com resto no chão, incluindo as raízes secando e o chão molhado da onda (cor própria no vulcão e na neve).
5. (feito em 22/12) Queda do totem e do Coração com luz e poeira; totem machucado solta fumaça e pega fogo.
6. (feito em 22/12) Virada de fase no vale: maré alta (borda azul, onda no cristal, respingos na fenda) e último fôlego (borda laranja que pulsa, anel em cada totem).

## Regras
- Nada de Pokémon nem Clash Royale (nomes, visual, personagens). As torres chamam-se **totens**. Tudo grátis, sem serviço pago.
- Textos em português. Celular primeiro: conferir em 540x960 e 432x960 e com `--rendering-method gl_compatibility`.
- Leve: briga de 30 feras abaixo de uns 4 ms por quadro no PC (em 22/12: de 2,9 a 3,1 nas quatro arenas, com `gl_compatibility` em 432x960;
  no degrau 2 da qualidade automática, uns 9% a menos). Não criar textura, fonte nem StyleBox por quadro.
- Trabalhar num ramo separado (`git checkout -b efeitos`), nunca direto na `main`: cada envio para a `main` publica o site e o APK.

## Antes de juntar
```
Godot --headless --path godot --import
Godot --path godot -s res://testes/<nome>.gd -- <pasta> teste
```
Nomes: telas, lados, polimento, cliques, arrasta, lobby, toque (22 certos), celular (38), progresso (61), impacto (21),
resistencia (20). Sem janela (`--headless`): defesa (22) e leveza (28). Todos com zero `SCRIPT ERROR`. O `teste` no fim é obrigatório: sem ele o progresso salvo do jogador é apagado.
Com tudo certo, o Claude (ou o Junior) revisa o ramo e junta na `main`.
