# Wee Beasts · versão Godot 4.8

Porte do protótipo do navegador (`../prototipo`) para o Godot 4.8 (grátis, licença MIT), para gerar PC, Android e navegador.

## Abrir
- Para jogar: dê dois cliques em `C:\JogoArena\Jogar Wee Beasts (Godot).bat`.
- Para editar: abra `C:\Godot\Godot_v4.8-stable_win64.exe` e importe `C:\JogoArena\godot\project.godot`.

## Pastas
- `regras/` — a partida inteira, sem nada de tela: `dados.gd` (cartas, rivais), `rng.gd` (sorteio com semente igual ao do navegador), `partida.gd` (simulação e o rival do computador).
- `jogo/` — a tela: menu dos rivais, vale, mão de cartas, efeitos e fim de partida.
- `arte/` — imagens exportadas do protótipo (feras, cartas, totens, Corações, fundos das 4 arenas). Para refazer, abra o protótipo e rode o exportador descrito no GDD.
- `testes/` — `compara.gd` e `compara.js` (mesmas partidas no Godot e no navegador), `foto.gd` e `telas.gd` (fotos), `cliques.gd` e `arrasta.gd` (jogadas pelo mouse e pelo dedo), `polimento.gd` (contagem, balões, partículas e guia). Rode com `-- teste` no fim para não mexer no progresso salvo.

## Regra de ouro
As regras dos dois lados precisam dar o mesmo resultado, bit a bit, enquanto as duas versões existirem
(partida a dois entre navegador e Godot, e os testes de equilíbrio). Por isso:
- nada de `Vector2` nas regras (no Godot ele guarda 32 bits); use números soltos ou `{x, y}`;
- quem nasce no meio de um passo também é atualizado nele (laço por índice);
- mudou uma regra no protótipo, mude aqui e rode a comparação:

```
node testes/compara.js 200 > js.txt
C:\Godot\Godot_v4.8-stable_win64_console.exe --headless --path . -s res://testes/compara.gd -- 200 > gd.txt
```
As duas listas precisam sair iguais (menos a linha do tempo).

## Fontes
`fontes/` tem as mesmas do protótipo, baixadas do repositório oficial do Google Fonts (github.com/google/fonts) em 21/12:
Grenze Gotisch (títulos, relógio e placar) e Alegreya Sans normal, negrito e extranegrito (o resto).
As duas são grátis pela licença SIL Open Font License; os textos dela estão em `fontes/OFL_*.txt` e precisam ir junto com o jogo.
