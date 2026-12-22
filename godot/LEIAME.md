# Wee Beasts · versão Godot 4.8

Porte do protótipo do navegador (`../prototipo`) para o Godot 4.8 (grátis, licença MIT), para gerar PC, Android e navegador.

## Abrir
- Para jogar: dê dois cliques em `C:\JogoArena\Jogar Wee Beasts (Godot).bat`.
- Para editar: abra `C:\Godot\Godot_v4.8-stable_win64.exe` e importe `C:\JogoArena\godot\project.godot`.

## Pastas
- `regras/` — a partida inteira, sem nada de tela: `dados.gd` (cartas, rivais), `rng.gd` (sorteio com semente igual ao do navegador), `partida.gd` (simulação e o rival do computador).
- `jogo/` — a tela: `principal.gd` (lobby, vale, mão de cartas, efeitos e fim de partida), `som.gd`, `perfil.gd` (progresso salvo), `brilho.gd` (luz somada por cima do vale), `onda.gd` (onda de choque), `aura.gd` (efeito de cada fera, totem em chamas, fogos) e `leveza.gd` (qualidade automática, veja abaixo).
- `arte/` — imagens exportadas do protótipo (feras, cartas, totens, Corações, fundos das 4 arenas). Para refazer, abra o protótipo e rode o exportador descrito no GDD.
- `web/` — tela de carregamento do navegador (`casca.html`, usada pela exportação Web), a arte dela e da prévia do link, e o que cuida das versões no navegador (`servico_extra.js` e `monta_servico.mjs`, veja abaixo); a pasta tem `.gdignore`, o Godot não importa nada dali. A arte vem de `testes/monta_abertura.gd`, que também gera a abertura do app (`arte/marca/abertura.png`).
- `som/` — sons e músicas gravados por `testes/grava_sons.gd` com o sintetizador de `jogo/som.gd` (fazer as notas na abertura travava o celular). Mexeu numa nota ou criou um som, rode o gravador e importe.
- `jogo/medidas.gd` — parte visível de cada imagem de fera, gerada por `testes/medidas.gd`; mudou a imagem de uma fera, rode de novo (sem isso a fera sai do tamanho errado).
- `jogo/quadros.gd` e `arte/feras/anim/` — animação das feras, geradas por `ferramentas/animacoes.py`; fera nova sem folha aparece com a imagem parada.
- `testes/` — `compara.gd` (200 partidas do computador contra ele mesmo; a referência é `compara_referencia.txt`), `foto.gd` e `telas.gd` (fotos), `cliques.gd` e `arrasta.gd` (jogadas pelo mouse e pelo dedo), `polimento.gd` (contagem, balões, partículas e guia). `toque.gd` (dedos e fila de cartas), `progresso.gd` (missões, níveis, baú e saves antigos), `impacto.gd` (golpes, mortes e números), `economia.gd` (quanto tempo leva para melhorar o baralho), `defesa.gd` (a fera defende a casa), `leveza.gd` (qualidade automática), `celular.gd`, `lobby.gd` e `lados.gd` (formatos de tela), `resistencia.gd` (toques sorteados em todas as telas, uma partida dirigida pelos caminhos novos, saves velhos e estragados; `segundos=` e `semente=` mudam a rodada). Rode com `-- teste` no fim para não mexer no progresso salvo. Em `testes/web/` ficam os testes da página e do service worker, que rodam com o node (`node testes/web/casca.test.mjs` e `node testes/web/servico.test.mjs`).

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

## Qualidade automática (`jogo/leveza.gd`)
Mede o tempo de cada quadro da briga (`_process` em `principal.gd`; pausa, contagem, fim de partida e quadros de mais de um quarto de segundo ficam de fora) e compara com o ritmo que o aparelho tem com o vale calmo. Corta um degrau de enfeites depois de 3 segundos seguidos abaixo de 45 quadros por segundo **e** 20% mais lentos que esse ritmo: tela travada em 30 ou 60, aparelho que é lento em tudo ou um engasgo isolado não cortam nada. Se cortar não mudou o ritmo, devolve e não tenta de novo. O que foi cortado volta um degrau no começo da partida seguinte; se precisar cortar de novo, a tentativa seguinte espera 2, 4 e 8 partidas. Enfeite novo lê `leveza.nivel` (0 tudo, 1 menos partículas e luzes, 2 o mínimo).

## Navegador: como uma versão nova chega
- A construção automática roda `web/monta_servico.mjs`, que põe `web/servico_extra.js` em volta do service worker do Godot e grava nele a soma (SHA-256) de cada arquivo da versão. No fim, `monta_servico.mjs --confere` para a construção se alguém mexeu num arquivo depois de a soma dele ser gravada (essa versão nunca terminaria de instalar).
- No aparelho do jogador a versão nova é baixada inteira por trás, com a anterior ainda no ar. Arquivo que não bate com a soma é recusado; se algo falhar, a anterior continua valendo (com ou sem internet) e a tentativa seguinte continua de onde parou. O motor, que quase nunca muda, é herdado em vez de baixado.
- Quem escolhe a hora da troca é a página (`atualiza()` em `casca.html`): ao abrir, antes do primeiro toque, ou com o jogo no lobby e parado há um minuto ou escondido há dez segundos. O jogo avisa a página quando está no lobby (`_avisa_pagina` em `principal.gd`). No meio da partida, nunca.
- Depende de a hospedagem entregar os arquivos sem mexer neles (o GitHub Pages entrega). Um serviço que reescreva o HTML faria a soma falhar e a versão nova nunca entraria.
- Os testes (`testes/web/`) rodam aqui com uma reconstituição do service worker do Godot; na construção rodam com o arquivo de verdade, e se não passarem a versão sai com o service worker do Godot puro e um aviso.
