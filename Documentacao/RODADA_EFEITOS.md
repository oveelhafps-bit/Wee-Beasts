# Rodada de efeitos · guia para quem for ajudar

Jogo: Wee Beasts, em Godot 4.8 (`godot/`). O Junior quer **efeitos com mais qualidade**, com cara de jogo comercial.
Este guia serve para qualquer pessoa ou assistente continuar sem estragar o que já está no ar.

## Onde mexer
- `godot/jogo/brilho.gd` — camada de luz somada (mistura aditiva) por cima do vale: halos, aros, colunas e pontos de luz.
- `godot/jogo/principal.gd` — `le_eventos` (o que a partida conta), `efeitos` (partículas), `desenha_fx`, `desenha_tiros`,
  `desenha_parte`, `faisca`, `anel`, `treme`. Posições na tela: `w2s(x, y)`; feras e tiros sempre por `vis(o)`.
- `godot/arte/efeitos/` — peças prontas; `ferramentas/efeitos.py` e `godot/testes/faz_impacto.gd` geram.
- Não mexer em `godot/regras/` (as regras da partida) para fazer efeito.

## O que falta (em ordem)
1. Fumaça, fogo e água de verdade: partículas em quadros (folha de 8 a 16 quadros feita no Blender), no lugar das bolinhas.
2. Onda de choque que distorce o chão nos golpes pesados e na Trovoada (shader de tela com `hint_screen_texture`, só na arena).
3. Cor própria para cada fera especial: Fornalha cuspindo brasa, Zunivolt estalando, Orvalha pingando luz, Cogumago com esporos.
4. Feitiços com começo, meio e fim: aviso no chão → impacto → resto que some (chão molhado, queimado, raízes secando).
5. Queda do totem e do Coração com luz, poeira e estilhaços de melhor qualidade.

## Regras
- Nada de Pokémon nem Clash Royale (nomes, visual, personagens). As torres chamam-se **totens**. Tudo grátis, sem serviço pago.
- Textos em português. Celular primeiro: conferir em 540x960 e 432x960 e com `--rendering-method gl_compatibility`.
- Leve: briga de 30 feras abaixo de uns 4 ms por quadro no PC (hoje 2,6). Não criar textura, fonte nem StyleBox por quadro.
- Trabalhar num ramo separado (`git checkout -b efeitos`), nunca direto na `main`: cada envio para a `main` publica o site e o APK.

## Antes de juntar
```
Godot --headless --path godot --import
Godot --path godot -s res://testes/<nome>.gd -- <pasta> teste
```
Nomes: telas, lados, polimento, cliques, arrasta, lobby, toque (22 certos), celular (38), progresso (61), impacto (21),
resistencia (8). Todos com zero `SCRIPT ERROR`. O `teste` no fim é obrigatório: sem ele o progresso salvo do jogador é apagado.
Com tudo certo, o Claude (ou o Junior) revisa o ramo e junta na `main`.
