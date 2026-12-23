# Documento do jogo — arena de feras (nome a escolher)

Versão 0.1 · 20/12/2026 · acompanha o protótipo em `prototipo/index.html`

## 1. O jogo em uma frase

Duelo de 3 minutos em que cada jogador chama feras elementais para atravessar um vale rachado e derrubar o Coração do rival.

É um jogo de arena com cartas em tempo real, para PC e celular. O gênero é conhecido; o nome, as feras, a arena, o visual e os sons são nossos. Nenhum personagem, arte ou nome vem de outro jogo ou franquia.

## 2. Nomes propostos

Fiz uma busca rápida na internet por cada nome. Ela mostra se já existe um jogo conhecido com o nome, mas não é uma checagem de marca registrada. Antes de publicar em loja, é preciso conferir no INPI e nas lojas.

| Nome | Ideia | O que a busca achou |
|---|---|---|
| **Feras da Fenda** | A fenda no meio da arena vira a marca do jogo. Curto e sonoro. | Nenhum jogo com esse nome. |
| **Pactos Selvagens** | O guardião faz um pacto com cada fera. Em inglês vira "Wild Pacts". | Nenhum jogo com esse nome. |
| **Wildcrest** | Para já nascer com nome em inglês. "Crest" é brasão. | Nenhum jogo com esse nome. Existe "Wildfrost", parecido no som. |
| **Totem Bravo** | Curto e forte, fácil de virar logotipo. | Não busquei ainda. |
| **Brasa & Raiz** | Dois elementos; soa como título de fábula. | Não busquei ainda. |
| Vale dos Totens | O cenário como nome. | Evitar: parece com "Vale Totems", um minijogo do Old School RuneScape. |
| Elementara | Nome de marca que serve em qualquer idioma. | Evitar: parece com "Elementra" e "Elementallis", que estão na Steam. |

Minha recomendação é **Feras da Fenda**. O protótipo usa esse nome como provisório.

Evitei de propósito nomes terminados em "-mon". Esse final lembra outras franquias e chama problema.

As criaturas, como grupo, se chamam **feras**. Quem joga é um **guardião**.

## 3. Regras da partida

- A arena é um vale em pé. O seu lado fica embaixo e o do rival em cima. No meio há uma fenda com duas pontes de pedra.
- Cada lado tem dois **totens** e um **Coração**. Todos atiram em quem chega perto.
- Você tem 4 cartas na mão e vê qual é a próxima. O baralho tem 8 cartas e gira sem parar.
- Cada carta gasta **essência**. Ela começa em 5, enche 1 ponto a cada 2,5 segundos e para em 10.
- Feras entram só no seu lado; soltar a carta no campo do rival faz a fera nascer no ponto permitido mais perto dali. Feitiços caem em qualquer lugar.
- Do próprio lado da fenda a fera defende a casa: vê um invasor a até 9 casas (no ataque são 5,2), e quem só ataca totens e Coração também defende se o invasor chega a 6,5.
- Derrubar um totem do rival libera aquele flanco para você chamar feras mais à frente.
- A partida dura 3 minutos. Derrubar o Coração vence na hora. No fim do tempo, vence quem derrubou mais.
- Empate no tempo leva ao **último fôlego**: 1 minuto em que a primeira queda decide.

## 4. O que é só deste jogo

**Roda dos elementos.** Cinco elementos em roda: Fogo → Planta → Pedra → Elétrico → Água → Fogo. Cada um causa 50% mais dano no seguinte e 25% menos no anterior.

**Maré.** A cada 25 segundos o cristal do meio troca de elemento, e o jogo mostra qual vem depois. As feras do elemento da vez andam 25% mais rápido e causam 20% mais dano. Isso muda a melhor jogada várias vezes por partida.

**Maré alta.** No último minuto a essência enche em dobro e nasce uma ponte de raízes no centro, com caminho direto para o Coração.

## 5. As oito cartas do protótipo

| Carta | Elemento | Custo | Papel | Vida | Dano | Observação |
|---|---|---|---|---|---|---|
| Fagulhas | Fogo | 2 | Enxame veloz | 95 cada | 42 | Três faíscas. Não acertam quem voa. |
| Javabrasa | Fogo | 4 | Investida | 820 | 150 | Javali de brasa. Só ataca totens e Coração. |
| Coralina | Água | 3 | Atiradora | 330 | 88 | Atira de longe e acerta quem voa. |
| Gêiser | Água | 3 | Feitiço em área | — | 300 | Causa 35% do dano em totens. |
| Cogumago | Planta | 4 | Dano em área | 390 | 105 | Esporos que estouram em grupo. Só no chão. |
| Enraizar | Planta | 2 | Feitiço de prisão | — | 85 | Segura por 2,6 s quem anda pelo chão. |
| Zunivolt | Elétrico | 3 | Voador | 250 | 52 | Passa por cima da fenda. Ataque rápido. |
| Pedregão | Pedra | 6 | Tanque | 2500 | 170 | Lento. Só ataca totens e Coração. |

Totem: 1500 de vida. Coração: 2600 de vida.

Esses números são um ponto de partida. Eles ainda não foram ajustados com partidas de verdade.

Ideia para depois: cada fera evolui e muda de aparência, na carta e na arena.

## 6. Plataformas e motor

- **PC e Android primeiro.** iPhone depende de um Mac e da conta de desenvolvedor da Apple (US$ 99 por ano).
- **Motor:** Unreal, em projeto separado nesta pasta. A Unity é a alternativa se a meta for celular fraco.
- **Online:** fica para depois. Precisa de servidor, que custa dinheiro. Até lá, o jogo é contra o computador.

## 7. Padrão de qualidade

Acabamento alto num jogo pequeno: poucas cartas e uma arena, com cada fera bem modelada, animada e com efeitos e sons próprios.

O visual pretendido é estilizado, de desenho animado 3D caprichado. Roda liso no celular e fica bonito com a câmera fixa de cima.

## 8. Etapas

1. **Protótipo no navegador** — feito. Serve para ver se a partida é divertida.
2. **Ajuste das regras** com as suas partidas: o que está forte, fraco ou sem graça.
3. **Uma fera em qualidade final:** modelo, esqueleto, animações, efeitos e som. Ela define o padrão das outras.
4. **Projeto na Unreal:** arena, as oito cartas, rival controlado pelo computador.
5. **Versão para Android** e teste em celular de verdade.
6. **Mais cartas, evoluções e progressão.** Online só depois disso.

## 9. Decisões em aberto

- Nome do jogo.
- Estilo visual das feras: fofas, ferozes ou um meio-termo.
- Motor: confirmar a Unreal.


## Atualização de 21/12/2026: versão 0.2, nome Wee Beasts

- **Nome escolhido pelo Junior: Wee Beasts.** Busca na web não achou jogo com o título exato; o mais próximo é "Wee Beasties", protótipo gratuito no itch.io. Não é checagem de marca registrada.
- **12 cartas** (as 8 anteriores mais Orvalha, Espinheiro, Trovoada e Cascudo); o jogador monta um baralho de 8.
- **PC primeiro:** teclas 1 a 4, clique, botão direito ou Esc para cancelar, Espaço, M e F; painel de detalhes da carta.
- **Números atuais:** totem com 1150 de vida e 40 de dano; Coração com 2100 e 50.
- **Teste de equilíbrio (40 partidas do computador contra ele mesmo):** 1,18 totem caído por partida, 9 decididas só pela vida restante, cartas entre 42% e 57% de vitória.
- Protótipo em vários arquivos: `prototipo/index.html`, `css/estilo.css`, `js/`.


## Atualização de 21/12/2026: versão 0.3

- **17 cartas:** entraram Cinzalada (voador pesado), Bolhuda (divide em duas Bolhinhas), Seiva (feitiço de cura), Colmeia (construção que solta Zangões) e Rolapedra (golpe em área).
- **4 rivais em sequência**, cada um com baralho fixo, jeito de jogar e arena: Mossa (Fácil, Vale do Anoitecer), Fagul (Normal, Encosta de Brasa), Dona Bruma (Normal, Brejo da Bruma), Rei Cascalho (Difícil, Pico Gelado). Vencer um libera o seguinte.
- **Visual:** terreno, totens e Corações redesenhados; três feras com imagem de modelo do Meshy (Cascudo, Javabrasa, Coralina); as outras com volume e contorno; golpes animados e feitiços com efeito próprio.
- **Equilíbrio (60 partidas do computador contra ele mesmo):** 1,3 totem caído por partida; cartas entre 36% e 59% de vitória (Cinzalada foi ajustada depois da medição e não foi medida de novo).
- **Pendente:** ajuste com o jogador humano, sons, 9 feras em 3D, níveis e baús, tela inicial, celular, dois jogadores, engine.


## Atualização de 21/12/2026: versão 0.4, dois jogadores

- **Partida a dois** em `js/rede.js`: os dois navegadores rodam a mesma partida com a mesma semente e trocam só as jogadas (turnos de 3 passos, jogada marcada 2 turnos à frente, resumo do estado conferido a cada turno). Quem entra na sala vê o vale espelhado.
- **Ligação direta (WebRTC), sem servidor e sem custo:** quem cria a sala manda um código de convite e recebe um código de resposta. Só o endereço público de descoberta do Google (STUN) é usado. Redes que bloqueiam ligação direta não conectam.
- **Botão de teste** "Duas abas neste PC".
- **Testado** só com as duas telas no mesmo computador: partida inteira igual nas duas, revanche e saída de um jogador. Falta testar entre dois computadores pela internet.
- **Para depois:** sala com código curto precisa de um servidor pequeno; reconexão; partida ranqueada exigiria servidor que confere as jogadas.


## Atualização de 21/12/2026: versão 0.5, visual

- Feras 38% maiores no campo (só a imagem), brilho nas partes claras da cena, raios de luz no vale, barra de vida com borda, cartas com arte maior e reflexo, faixa com as feras na tela inicial.


## Atualização de 21/12/2026: versão 0.6, visual

- Feras desenhadas com olhos grandes e brilhantes, sorriso, bochechas, braços e pés (blocos ANTES e DEPOIS em `js/desenho.js`).
- Telas: painéis com moldura, botões em relevo, placar e essência em placas, rivais com retrato, fim de partida com cor de vitória ou derrota.


## Atualização de 21/12/2026: versão 0.7, animações

- Feras: andam com pulo e inclinação, achatam e clareiam ao apanhar, sobem girando e somem ao cair; voadoras balançam.
- Tiros com forma por elemento (chama, gota, folha, raio, pedra, orbe das torres). Torres recuam ao atirar.
- Vale: sombras de nuvem passando e partículas por arena (folhas, brasas, esporos, neve).


## Atualização de 21/12/2026: versão 0.8, efeitos

- Partículas com forma por elemento (chama, gota, folha, raio, lasca), fumaça e poeira nos pés.
- Efeitos novos em `S.fx`: corte do golpe, coluna de luz ao invocar, onda na troca de maré, onda dupla na queda de torre; raios e papel picado no fim da partida.


## Atualização de 21/12/2026: versão 0.9, polimento

- Pico Gelado mais escuro e com menos brilho (estava estourando de branco). Nome do rival numa linha só. Botões de jogar com amigo na barra fixa da tela inicial.
- Desenho de um quadro com 16 feras e efeitos: cerca de 3 ms neste PC.


## Atualização de 21/12/2026: versão 1.0, moedas, níveis e celular

- **Moedas:** 40 pela vitória, 20 pelo empate, 15 pela derrota, mais 10 por totem ou Coração derrubado. Também valem na partida a dois.
- **Níveis das cartas:** 1 a 5; cada nível dá +8% de vida, dano e cura. Custo 60, 120, 240, 480 moedas. Botão "Melhorar cartas" na tela de baralho. Valem só contra o computador; contra amigo todas jogam no nível 1. Dona Bruma e Rei Cascalho jogam no nível 2.
- **Celular:** placar numa linha, mão e essência mais compactas, tela inicial rolando inteira, respeito ao entalhe da tela. Testado só no tamanho de celular do navegador do PC.


## Atualização de 21/12/2026: versão 1.1, missões, baú e reações

- **Missões do dia:** três sorteadas pela data entre cinco tipos (jogar cartas, derrubar estruturas, vencer, dano em totens, cartas de um elemento); 50 moedas cada; progresso somado entre partidas.
- **Baú na vitória:** animação de abrir com moedas voando; dá 20 a 60 moedas extras.
- **Reações:** quatro frases (Boa jogada!, Uau!, Haha!, Grrr!) em balão perto do Coração; vão para o amigo na partida a dois; o computador responde às vezes e comenta quando um totem cai.


## Atualização de 21/12/2026: versão 1.2, nome, troféus e estrelas

- **Nome no jogo:** campo na janela da sala; o amigo vê o nome no placar e no aviso de jogada. Até 14 letras, sem símbolos que virem código.
- **Troféus e ligas:** +30 vitória, +5 empate, -20 derrota (contra o computador e contra amigo). Ligas Bronze 0, Prata 300, Ouro 700, Cristal 1200, Lenda 2000; cada liga nova dá 100 moedas uma vez. Selo da liga na tela inicial.
- **Estrelas por nível:** cartas na mão e no baralho mostram uma estrela por nível acima do 1; nível 3-4 com borda dourada fina, nível 5 com borda dourada brilhante. Na partida a dois não aparecem (todas jogam no nível 1).


## Atualização de 21/12/2026: versão 1.3, feras por liga e equilíbrio

- **Feras novas, liberadas por liga:** Faiscol (Prata; elétrico, custo 4, atiradora cujo choque pula para até 2 inimigos com 50% do dano), Fornalha (Ouro; fogo, custo 4, construção de 30 s que cospe brasas em área no chão), Maremoto (Cristal; água, feitiço custo 4, dano 260 e empurra feras de chão 2,4 para trás). Trancadas aparecem cinzas com o nome da liga; o fim da partida avisa quando uma é liberada.
- A primeira Faiscol lembrava demais um personagem famoso (amarela, orelha de ponta preta, bochecha vermelha, rabo de raio) e foi redesenhada: azul-ardósia, antenas com lâmpadas, rabo de mola.
- **Equilíbrio** (400 partidas do computador contra ele mesmo): Bolhuda hp 640 dano 64; Cascudo hp 820; Colmeia solta Zangão a cada 4 s; Trovoada dano 125 raio 2,0; Fagulhas hp 110; Espinheiro hp 820 dano 66; Zunivolt hp 275. Todas as 20 cartas ficaram entre 41% e 58% de vitória.
- **Equilíbrio de 22/12** (1.500 partidas, baralhos sorteados): Fagulhas hp 122; Enraizar dano 145 e prisão de 3,0 s; Trovoada dano 138 e atordoa 1,4 s; Seiva cura 360; Fornalha hp 880, dano 78, um tiro a cada 1,15 s, alcance 5,4, área 1,0 e 34 s; Espinheiro hp 780 e dano 62; Cascudo hp 700; Cogumago dano 84; Coralina hp 295; Zunivolt hp 262. As 23 cartas ficaram entre 46% e 56%; a medida oscila uns 2 pontos de uma rodada para outra. A escada de rivais não mudou de forma que se meça (80 partidas por rival).
- **Rodada de crítica de 23/12** (cinco críticos, verificadores e revisores): fera de perto não trava mais na boca da ponte nem encara a inimiga de outra ponte; o Maremoto só atravessa a fenda pela faixa de uma ponte; raiz passa em construção sem ataque; choque em cadeia não sai de alvo caído. Rivais: a Mossa junta essência e ataca (modo "investe", com prazo de 15 s e sem largar a defesa quando há perigo), as aberturas variam com a semente e o Enraizar do Fagul pede alvo que valha. Escada medida com 120 partidas por rival, computador no Normal com o baralho padrão — cartas no nível 1: Mossa 83%, Fagul 70%, Dona Bruma 78%, Rei Cascalho 9%; no nível 2: 97%, 93%, 96%, 41%. Ritmo de essência: Mossa 0,90, Fagul 0,96, Bruma 1,00. Tela: faixa de aviso recolhe para uma tira, barra do totem translúcida sobre fera sua, dano na cor do lado, plaquinha no nome da carta do rival, "Casco!", janela larga com margens de cenário (project.godot em expand), compra de nível só por botão com preço, segundo dedo funciona. Custo conhecido: em grupo, a última fera às vezes contorna a ponte e demora até 7 s a mais.


## Atualização de 21/12/2026: versão 1.4, revisão da tela

- Textos que sobem do vale (nome da carta jogada, dano, Forte!) não encavalam mais: se já há um ali, o novo nasce um degrau acima.
- Fim da partida limpa os textos e o aviso grande, para a palavra Vitória/Derrota não dividir a tela com "Maré de ...".
- Sons novos: moedas (baú, missão cumprida, melhorar carta) e subida de liga; tocam também fora da partida.
- Selo da tela inicial estava preso em 1.2; agora segue a versão.


## Atualização de 21/12/2026: versão 1.5, o jogo no centro

- Pedido do Junior: menus melhores e o foco no jogo.
- Partida no PC: a coluna do guia saiu (fica no botão Guia); o vale usa a altura toda. A partir de 1280 px de largura, placar à esquerda e mão à direita do vale; a partir de 1600 px, letra e painéis maiores.
- Celular: contra o computador somem a fileira de reações e o aviso de jogada (as reações voltam contra amigo); vale 13% maior.
- Tela inicial: o texto de regras virou o botão Como jogar; em telas grandes a janela fica mais larga.
- Arrastar carta: uma miniatura acompanha o mouse ou o dedo até entrar no vale; no toque a fera fica 1,6 acima da ponta do dedo para não ficar escondida.

## Versão Godot (21/12)
- Projeto em `C:\JogoArena\godot`, Godot 4.8 (grátis). Atalho: `C:\JogoArena\Jogar Wee Beasts (Godot).bat`.
- Regras passadas para GDScript e conferidas: 200 de 200 partidas do computador contra ele mesmo saem idênticas às do navegador (mesmo vencedor, motivo, passo final, vida das construções e cartas jogadas).
- A arte é a mesma do protótipo, exportada em PNG pelo próprio navegador (70 imagens: 17 feras e 2 fichas com quadro de piscar, 20 cartas, totens e Corações nos dois lados em 3 estados, 4 fundos).
- Já funciona: menu com os 4 rivais e suas arenas, partida contra o computador, cartas com clique ou teclas 1 a 4, arrastar carta, área onde dá para colocar, mira dos feitiços, essência, maré, maré alta, último fôlego, efeitos de golpe, tiro, feitiço, queda de totem e tremor, pausa e fim de partida.
- Ainda falta no Godot: sons e música, moedas, níveis, missões, baús, troféus e ligas, montar baralho, guia das feras, reações, partida a dois e as versões de PC, Android e navegador.
- 21/12, segunda leva no Godot:
  - **Sons e música:** os mesmos do protótipo, feitos por conta na abertura do jogo (26 sons e 2 músicas, a calma e a da maré alta). Botão de áudio no menu e na pausa, tecla M.
  - **Progresso salvo** em `user://perfil.json`: moedas, níveis (1 a 5), troféus e ligas (+100 moedas e fera nova ao subir), missões do dia (mesmo sorteio do navegador), rivais liberados um a um, vitórias e derrotas. Os testes gravam em `perfil_teste.json`.
  - **Tela de baralho:** pôr e tirar cartas, Padrão, Sortear, Melhorar (com o preço em moedas), cartas trancadas por liga, avisos de baralho sem voador, sem fera de totem ou caro.
  - **Fim de partida:** moedas, troféus, liga nova, missões cumpridas, rival liberado e o baú da vitória (20 a 60 moedas).
  - **Polimento:** carta que segue o ponteiro ao arrastar; com o dedo, a fera nasce 1,6 casa acima do dedo (com linha guia); painéis e botões de cantos redondos com sombra; rosto de cada rival no menu; placar sem textos encavalados.
  - **Fontes do protótipo no Godot** (Grenze Gotisch e Alegreya Sans, licença OFL, grátis), com as letras em posição inteira para não abrir buracos nas palavras na tela encolhida.
- 21/12, terceira leva no Godot (do protótipo): contagem 3-2-1 com "Vai!" antes da partida (não dá para jogar carta durante ela); reações em balão (botão "!" no placar ou teclas 5 a 8; o rival responde às vezes); faíscas com a forma do elemento (chama, gota, folha, raio, lasca) e poeira nos pés de quem anda; guia da carta na tela de baralho (passe o mouse numa carta: papel, números do seu nível, forte e fraca contra).
- 21/12, celular: jogo no GitHub (repositório Wee-Beasts), construído sozinho a cada envio: navegador em oveelhafps-bit.github.io/Wee-Beasts e APK na versão "ultima-versao". Botão voltar do Android pausa ou volta ao menu; pausa sozinho ao sair do app; vibração nos impactos fortes; dicas da primeira partida e um conselho na derrota (como no protótipo); número da versão no rodapé do menu.
- 21/12, marca: logo "Wee Beasts" (Grenze Gotisch dourada com contorno escuro, Javabrasa, Cogumago, Zunivolt e Coralina espiando, faixa "Arena de feras e cartas") no menu e no README; ícone do app com a Javabrasa sobre o vale verde e a fenda, moldura dourada; ícone adaptativo do Android e ícones do site.
- 21/12, lobby: o menu virou lobby. Barra do alto com escudo da liga, troféus rumo à próxima liga, moedas e som; logo; palco com o rival do outro lado da fenda (setas trocam de rival, os trancados aparecem em sombra) e as feras do seu baralho passeando; botão "Batalhar!" pulsando; missões do dia em três cartões; abas embaixo: Baralho, Lobby, Ligas (caminho de Bronze a Lenda com as feras que cada liga libera) e Como jogar (roda dos elementos e regras). Na partida: a carta brilha quando a essência dela fica pronta e o celular vibra de leve ao jogar.
- 21/12, arte nova das feras: todas as feras passaram a usar os monstros 3D do pacote Ultimate Monsters (Quaternius, CC0), renderizados no Blender com as cores de cada elemento, contorno escuro e piscada. Logo e ícone refeitos com elas. Entraram 3 feras novas (Cogulinhos, planta, Liga Prata; Dentuço, pedra, Liga Ouro; Nevasco, água, Liga Lenda), somando 20 feras. Outras 25 já têm nome, elemento, ideia de papel e imagem pronta em `reserva/` (lista em `reserva/elenco.json`).

## Atualização de 22/12/2026: regras, efeitos e navegador (versão Godot)

O jogo de verdade é a versão Godot (`godot/`); as seções 1 a 9 acima são o registro do protótipo, e os números das cartas valem os de `godot/regras/dados.gd`.

- **Regras** (seção 3 já corrigida): essência a cada 2,5 s (era 2,8); a fera defende a própria casa (`DEFESA` 9,0 e `DEFESA_PERTO` 6,5 em `dados.gd`, teste `testes/defesa.gd`); a carta solta no campo do rival nasce no ponto mais perto (`partida.lugar_perto`).
- **Efeitos:** camada de luz somada (`jogo/brilho.gd`), efeitos quadro a quadro feitos no Blender (`arte/efeitos/folhas.png`), onda de choque que entorta o chão (`jogo/onda.gd`), efeito próprio de cada fera, rastro dos tiros, totem ferido soltando fumaça e pegando fogo, fogos na vitória (`jogo/aura.gd`). Guia em `Documentacao/RODADA_EFEITOS.md`.
- **Qualidade automática** (`jogo/leveza.gd`): compara a briga com o ritmo que o próprio aparelho tem com o vale calmo. Só corta enfeites (dois degraus) se a briga fica abaixo de 45 quadros por segundo e 20% mais lenta que esse ritmo; tela travada em 30 ou em 60 não corta nada; o que foi cortado volta um degrau no começo da partida seguinte.
- **Navegador:** uma versão nova chega sem fechar a página. Ela é baixada inteira e conferida por trás e entra quando o jogador não perde nada com isso (ao abrir, ou com o jogo parado no lobby); nunca no meio da partida. Sem internet o jogo instalado abre do mesmo jeito. Detalhes em `godot/LEIAME.md`.
