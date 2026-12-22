# Wee Beasts · versão Godot 4.8

Porte do protótipo do navegador (`../prototipo`) para o Godot 4.8 (grátis, licença MIT), para gerar PC, Android e navegador.

## Abrir
- Para jogar: dê dois cliques em `C:\JogoArena\Jogar Wee Beasts (Godot).bat`.
- Para editar: abra `C:\Godot\Godot_v4.8-stable_win64.exe` e importe `C:\JogoArena\godot\project.godot`.

## Pastas
- `regras/` — a partida inteira, sem nada de tela: `dados.gd` (cartas, rivais), `rng.gd` (sorteio com semente igual ao do navegador), `partida.gd` (simulação e o rival do computador).
- `jogo/` — a tela: menu dos rivais, vale, mão de cartas, efeitos e fim de partida.
- `arte/` — imagens exportadas do protótipo (feras, cartas, totens, Corações, fundos das 4 arenas). Para refazer, abra o protótipo e rode o exportador descrito no GDD.
- `web/` — tela de carregamento do navegador (`casca.html`, usada pela exportação Web) e a arte dela e da prévia do link; a pasta tem `.gdignore`, o Godot não importa nada dali. A arte vem de `testes/monta_abertura.gd`, que também gera a abertura do app (`arte/marca/abertura.png`).
- `som/` — sons e músicas gravados por `testes/grava_sons.gd` com o sintetizador de `jogo/som.gd` (fazer as notas na abertura travava o celular). Mexeu numa nota ou criou um som, rode o gravador e importe.
- `jogo/medidas.gd` — parte visível de cada imagem de fera, gerada por `testes/medidas.gd`; mudou a imagem de uma fera, rode de novo (sem isso a fera sai do tamanho errado).
- `jogo/quadros.gd` e `arte/feras/anim/` — animação das feras, geradas por `ferramentas/animacoes.py`; fera nova sem folha aparece com a imagem parada.
- `testes/` — `compara.gd` (200 partidas do computador contra ele mesmo; a referência é `compara_referencia.txt`), `foto.gd` e `telas.gd` (fotos), `cliques.gd` e `arrasta.gd` (jogadas pelo mouse e pelo dedo), `polimento.gd` (contagem, balões, partículas e guia). `toque.gd` (dedos e fila de cartas), `progresso.gd` (missões, níveis, baú e saves antigos), `impacto.gd` (golpes, mortes e números), `economia.gd` (quanto tempo leva para melhorar o baralho). Rode com `-- teste` no fim para não mexer no progresso salvo.

## Regra de ouro (atualizada em 21/12)
O Godot é a versão de referência. O protótipo do navegador (`../prototipo`) ficou congelado como registro:
desde que o Godot ganhou cartas novas (23 contra 20) e o ajuste de equilíbrio de 21/12, os dois não dão mais
o mesmo resultado, e não precisam dar. PC, celular e navegador rodam todos este mesmo código; para as partidas
continuarem iguais em todos eles (e para a futura partida a dois):
- nada de `Vector2` nas regras (ele guarda 32 bits); use números soltos ou `{x, y}`;
- quem nasce no meio de um passo também é atualizado nele (laço por índice);
- todo sorteio da partida usa o `rng` dela (`regras/rng.gd`);
- mexeu nas regras ou nas cartas, rode a comparação e confira contra a referência; se a mudança foi de propósito,
  grave a lista nova como referência:

```
C:\Godot\Godot_v4.8-stable_win64_console.exe --headless --path . -s res://testes/compara.gd -- 200 > gd.txt
```
A referência está em `testes/compara_referencia.txt` (200 partidas do computador contra ele mesmo, sem a linha do tempo).

## Fontes
`fontes/` tem as mesmas do protótipo, baixadas do repositório oficial do Google Fonts (github.com/google/fonts) em 21/12:
Grenze Gotisch (títulos, relógio e placar) e Alegreya Sans normal, negrito e extranegrito (o resto).
As duas são grátis pela licença SIL Open Font License; os textos dela estão em `fontes/OFL_*.txt` e precisam ir junto com o jogo.
