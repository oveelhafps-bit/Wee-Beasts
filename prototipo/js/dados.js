'use strict';
/* Wee Beasts · dados: medidas do vale, elementos, cartas, dificuldades e preferências.
   Os arquivos de js/ são scripts comuns carregados em ordem pelo index.html e dividem os mesmos nomes. */

const VERSAO = '1.5';
// Distância sempre pela mesma conta, para a partida a dois dar o mesmo resultado em qualquer navegador.
Math.hypot = (a, b) => Math.sqrt(a * a + b * b);
const W = 18, H = 32;                 // tamanho do vale em casas
const FY0 = 15, FY1 = 17;             // a fenda ocupa as linhas entre FY0 e FY1
const VISAO = 5.2;                    // até onde uma fera enxerga inimigos
const PASSO = 1 / 30;                 // passo fixo da simulação
const T_PARTIDA = 180, T_ALTA = 60, T_FOLEGO = 60, T_MARE = 25;
const ESS_MAX = 10, ESS_INICIO = 5, ESS_TEMPO = 2.8;
const PONTES = [{ x: 3.5, w: 2 }, { x: 14.5, w: 2 }, { x: 9, w: 2, central: true }];

// As mesmas cores estão em css/estilo.css; mude nos dois lugares.
const COR = { fogo: '#ff7043', agua: '#45b9ff', planta: '#86d65a', eletrico: '#ffe04d', pedra: '#c2a377', luar: '#f6e9bd', ocaso: '#b77cff', nevoa: '#e4efe6' };
const FD = '"Grenze Gotisch","Palatino Linotype",Georgia,serif';
const FT = '"Alegreya Sans","Segoe UI",system-ui,sans-serif';
const LADO_COR = [COR.luar, COR.ocaso];
const EL = { fogo: 'Fogo', planta: 'Planta', pedra: 'Pedra', eletrico: 'Elétrico', agua: 'Água' };
const CICLO = ['fogo', 'planta', 'pedra', 'eletrico', 'agua'];   // cada um vence o seguinte
const FORTE = {}, FRACO = {};
CICLO.forEach((e, i) => { FORTE[e] = CICLO[(i + 1) % CICLO.length]; FRACO[CICLO[(i + 1) % CICLO.length]] = e; });

// Um desenho por elemento (caixa de 24 × 24), para o elemento não depender só da cor.
const GLIFO = {
  fogo: 'M12 2c3 4 6 6.5 6 11a6 6 0 0 1-12 0c0-2 1-3.5 2-4.5 0 2 1 3 2 3 0-3 0-6 2-9.5z',
  agua: 'M12 2c4 5.5 6.5 8.5 6.5 12a6.5 6.5 0 0 1-13 0c0-3.5 2.5-6.5 6.5-12z',
  planta: 'M4 21c0-10 5-16 16-17 0 10-5 16-13 16l-1 1z',
  eletrico: 'M13 2 5 14h5l-1 8 8-12h-5l1-8z',
  pedra: 'M12 2l8 5v10l-8 5-8-5V7z'
};

/* Cartas. Medidas: vida, dano por golpe, cad = segundos entre golpes, alc = alcance em casas,
   vel = casas por segundo, r = raio do corpo. */
const CARTAS = {
  fagulhas: { nome: 'Fagulhas', el: 'fogo', custo: 2, qtd: 3, hp: 110, dano: 42, cad: 0.9, alc: 0.25, vel: 1.7, r: 0.34,
    papel: 'Enxame veloz', desc: 'Três faíscas que correm e mordem. Caem com pouco.' },
  javabrasa: { nome: 'Javabrasa', el: 'fogo', custo: 4, qtd: 1, hp: 820, dano: 150, cad: 1.5, alc: 0.3, vel: 1.9, r: 0.55, soEstr: true,
    papel: 'Investida', desc: 'Ignora as feras e corre direto para os totens.' },
  coralina: { nome: 'Coralina', el: 'agua', custo: 3, qtd: 1, hp: 330, dano: 88, cad: 1.1, alc: 5, vel: 1.0, r: 0.42, ar: true, proj: true,
    papel: 'Atiradora', desc: 'Cospe orbes de água de longe. Acerta quem voa.' },
  geiser: { nome: 'Gêiser', el: 'agua', custo: 3, feitico: true, qtd: 1, raio: 2.4, dano: 300,
    papel: 'Feitiço em área', desc: 'Jorro que fere tudo no círculo. Fraco contra totens.' },
  orvalha: { nome: 'Orvalha', el: 'agua', custo: 3, qtd: 1, hp: 300, dano: 34, cad: 1.0, alc: 4, vel: 1.0, r: 0.4, ar: true, proj: true, cura: 34, raioCura: 2.6,
    papel: 'Curandeira', desc: 'Cura as feras amigas em volta a cada segundo. Bate fraco.' },
  cogumago: { nome: 'Cogumago', el: 'planta', custo: 4, qtd: 1, hp: 390, dano: 105, cad: 1.6, alc: 4.5, vel: 0.95, r: 0.45, proj: true, area: 1.4,
    papel: 'Dano em área', desc: 'Lança esporos que estouram em grupo. Só atinge o chão.' },
  enraizar: { nome: 'Enraizar', el: 'planta', custo: 2, feitico: true, qtd: 1, raio: 2.7, dano: 85, raiz: 2.6,
    papel: 'Feitiço de prisão', desc: 'Raízes seguram no lugar quem anda pelo chão.' },
  espinheiro: { nome: 'Espinheiro', el: 'planta', custo: 4, qtd: 1, hp: 820, dano: 66, cad: 0.9, alc: 5.5, vel: 0, r: 0.7, ar: true, proj: true, predio: true, vida: 32,
    papel: 'Construção', desc: 'Fica plantado e atira espinhos por 32 segundos. Atrai quem só ataca totens.' },
  zunivolt: { nome: 'Zunivolt', el: 'eletrico', custo: 3, qtd: 1, hp: 275, dano: 52, cad: 0.65, alc: 2.2, vel: 1.6, r: 0.4, voa: true, ar: true, proj: true,
    papel: 'Voador', desc: 'Voa por cima da fenda e dá choques rápidos.' },
  trovoada: { nome: 'Trovoada', el: 'eletrico', custo: 2, feitico: true, qtd: 1, raio: 2.0, dano: 125, atordoa: 1.3,
    papel: 'Feitiço de choque', desc: 'Raio que fere e atordoa por um instante, no chão e no ar.' },
  pedregao: { nome: 'Pedregão', el: 'pedra', custo: 6, qtd: 1, hp: 2500, dano: 170, cad: 2.2, alc: 0.3, vel: 0.7, r: 0.8, soEstr: true,
    papel: 'Tanque', desc: 'Anda devagar, aguenta muito e só quer derrubar totens.' },
  cascudo: { nome: 'Cascudo', el: 'pedra', custo: 3, qtd: 1, hp: 820, dano: 78, cad: 1.2, alc: 0.3, vel: 1.05, r: 0.5, casco: 0.35,
    papel: 'Escudeiro', desc: 'Casco grosso: sofre 35% menos dano de tiros. Bom para segurar a frente.' },
  cinzalada: { nome: 'Cinzalada', el: 'fogo', custo: 5, qtd: 1, hp: 600, dano: 86, cad: 1.55, alc: 2.6, vel: 1.05, r: 0.6, voa: true, ar: true, proj: true, area: 1.0,
    papel: 'Voador pesado', desc: 'Ave de brasa que voa devagar e cospe fogo em área.' },
  bolhuda: { nome: 'Bolhuda', el: 'agua', custo: 4, qtd: 1, hp: 640, dano: 64, cad: 1.3, alc: 0.3, vel: 1.0, r: 0.55, divide: 'bolhinha',
    papel: 'Divide ao cair', desc: 'Quando cai, vira duas Bolhinhas que continuam a briga.' },
  seiva: { nome: 'Seiva', el: 'planta', custo: 3, feitico: true, qtd: 1, raio: 2.6, dano: 0, curaArea: 300,
    papel: 'Feitiço de cura', desc: 'Cura na hora todas as suas feras dentro do círculo.' },
  colmeia: { nome: 'Colmeia', el: 'eletrico', custo: 5, qtd: 1, hp: 620, dano: 0, cad: 1, alc: 0, vel: 0, r: 0.7, predio: true, vida: 26, gera: 'zangao', tGera: 4,
    papel: 'Construção que cria feras', desc: 'Fica plantada e solta um Zangão a cada 4 segundos, por 26 segundos.' },
  rolapedra: { nome: 'Rolapedra', el: 'pedra', custo: 4, qtd: 1, hp: 560, dano: 105, cad: 1.4, alc: 0.3, vel: 1.9, r: 0.5, areaCorpo: 1.2,
    papel: 'Rolo veloz', desc: 'Rola rápido e o golpe acerta todos em volta do alvo, no chão.' },
  // liberadas ao chegar numa liga (o número é a posição em LIGAS)
  faiscol: { nome: 'Faiscol', el: 'eletrico', custo: 4, qtd: 1, liga: 1, hp: 400, dano: 62, cad: 1.35, alc: 3.4, vel: 1.15, r: 0.45, ar: true, proj: true, encadeia: 2,
    papel: 'Choque em cadeia', desc: 'Bichinho de antenas: o choque pula para até 2 inimigos perto do alvo.' },
  fornalha: { nome: 'Fornalha', el: 'fogo', custo: 4, qtd: 1, liga: 2, hp: 820, dano: 70, cad: 1.4, alc: 5.2, vel: 0, r: 0.65, predio: true, vida: 30, proj: true, area: 0.8,
    papel: 'Construção que atira', desc: 'Forno de pedra que cospe brasas em área nas feras de chão, por 30 segundos.' },
  maremoto: { nome: 'Maremoto', el: 'agua', custo: 4, feitico: true, qtd: 1, liga: 3, raio: 2.8, dano: 260, empurra: 2.4,
    papel: 'Feitiço que empurra', desc: 'Onda que fere e empurra as feras de chão para trás.' },
  // feras que só nascem de outras cartas; não entram no baralho
  bolhinha: { nome: 'Bolhinha', el: 'agua', custo: 1, qtd: 1, hp: 200, dano: 38, cad: 1.0, alc: 0.25, vel: 1.3, r: 0.32, ficha: true },
  zangao: { nome: 'Zangão', el: 'eletrico', custo: 1, qtd: 1, hp: 100, dano: 32, cad: 0.8, alc: 0.4, vel: 1.9, r: 0.26, voa: true, ar: true, ficha: true }
};
const TODAS = Object.keys(CARTAS).filter(k => !CARTAS[k].ficha);
const BARALHO_PADRAO = ['fagulhas', 'javabrasa', 'coralina', 'geiser', 'cogumago', 'enraizar', 'zunivolt', 'pedregao'];
const DIFS = {
  facil: { nome: 'Fácil', regen: 0.75, passo: 1.5, erro: 0.35 },
  normal: { nome: 'Normal', regen: 1, passo: 0.85, erro: 0.1 },
  dificil: { nome: 'Difícil', regen: 1.15, passo: 0.45, erro: 0 }
};

/* Rivais: cada um tem nome, jeito de jogar, baralho fixo e a sua arena. Vencer um libera o seguinte.
   pressa: quanto menor, mais cedo ele ataca. */
const RIVAIS = [
  { id: 'mossa', nome: 'Mossa', titulo: 'a Guardiã', dif: 'facil', tema: 'vale', pressa: 1.5, fala: 'Defende com calma e espera você errar.',
    baralho: ['cascudo', 'espinheiro', 'coralina', 'orvalha', 'pedregao', 'enraizar', 'fagulhas', 'seiva'] },
  { id: 'fagul', nome: 'Fagul', titulo: 'o Afobado', dif: 'normal', tema: 'vulcao', pressa: -1, fala: 'Ataca sem parar com feras baratas e rápidas.',
    baralho: ['fagulhas', 'javabrasa', 'zunivolt', 'rolapedra', 'bolhuda', 'trovoada', 'enraizar', 'cogumago'] },
  { id: 'bruma', nome: 'Dona Bruma', titulo: 'a Feiticeira', nivel: 2, dif: 'normal', tema: 'pantano', pressa: 0.5, fala: 'Guarda essência para os feitiços e pune feras juntas.',
    baralho: ['geiser', 'trovoada', 'enraizar', 'seiva', 'cogumago', 'bolhuda', 'javabrasa', 'coralina'] },
  { id: 'cascalho', nome: 'Rei Cascalho', titulo: 'o Pesado', nivel: 2, dif: 'dificil', tema: 'neve', pressa: 0, fala: 'Monta ataques grandes com tanque, cura e construções.',
    baralho: ['pedregao', 'orvalha', 'colmeia', 'cinzalada', 'cascudo', 'geiser', 'zunivolt', 'espinheiro'] }
];
const TEMAS = {
  vale: { nome: 'Vale do Anoitecer', chao: ['#2b4a52', '#2f5a4a', '#3a6a46', '#4b7a3e'], mancha: 'rgba(170,220,120,.13)', capim: ['rgba(150,214,120,.42)', 'rgba(18,44,34,.4)'], nevoa: '#5adcc8', moita: ['#254f3a', '#34704a'], copa: ['#1f4634', '#2c6142', '#3f8554'], trilha: 'rgba(176,150,104,.34)' },
  vulcao: { nome: 'Encosta de Brasa', chao: ['#3a2a2e', '#4a3230', '#5a3a2c', '#6a4428'], mancha: 'rgba(255,150,80,.12)', capim: ['rgba(230,150,90,.4)', 'rgba(30,14,12,.45)'], nevoa: '#ff7a3c', moita: ['#4a2a26', '#7a3c2a'], copa: ['#3a2022', '#5a2e28', '#8a4a30'], trilha: 'rgba(90,80,80,.4)' },
  pantano: { nome: 'Brejo da Bruma', chao: ['#27383a', '#2c4640', '#34503a', '#445c34'], mancha: 'rgba(190,200,110,.12)', capim: ['rgba(170,190,100,.42)', 'rgba(14,30,28,.45)'], nevoa: '#b77cff', moita: ['#23403a', '#3a5c40'], copa: ['#1c3430', '#2c4a3a', '#4a6a44'], trilha: 'rgba(120,110,90,.36)' },
  neve: { nome: 'Pico Gelado', chao: ['#557a92', '#6890a4', '#7ea6b4', '#95bcc2'], mancha: 'rgba(255,255,255,.2)', capim: ['rgba(255,255,255,.6)', 'rgba(70,110,140,.35)'], nevoa: '#8fdcff', moita: ['#6f97a8', '#cfe6ec'], copa: ['#3f6a6a', '#5f8f8a', '#e6f3f3'], trilha: 'rgba(110,120,140,.38)' }
};
let temaAtual = 'vale';
function rivalDe(id) { return RIVAIS.find(r => r.id === id) || RIVAIS[0]; }
function rivalLiberado(i) { return i === 0 || !!prefs.venceu[RIVAIS[i - 1].id]; }

/* ---------- Textos de ficha ---------- */
function alvosDe(c) {
  if (c.curaArea) return 'Suas feras, no círculo';
  if (c.gera) return 'Não ataca';
  if (c.feitico) return c.raiz ? 'Quem anda pelo chão, no círculo' : 'Tudo no círculo, chão e ar';
  if (c.soEstr) return 'Só totens, Coração e construções';
  return c.ar ? 'Chão e ar' : 'Só chão';
}
function velDe(c) {
  if (c.feitico) return '—';
  if (c.predio) return 'Não anda';
  return c.vel < 0.85 ? 'Lenta' : (c.vel < 1.3 ? 'Média' : (c.vel < 1.8 ? 'Rápida' : 'Muito rápida'));
}
function alcDe(c) {
  if (c.feitico) return 'Círculo de ' + String(c.raio).replace('.', ',') + ' casas';
  if (c.gera) return '—';
  return c.alc < 1 ? 'Corpo a corpo' : String(c.alc).replace('.', ',') + ' casas';
}

/* ---------- Utilidades ---------- */
const $ = id => document.getElementById(id);
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const calmo = matchMedia('(prefers-reduced-motion: reduce)').matches;
// Sorteio com semente: a mesma semente repete a mesma partida.
function criaRng(semente) {
  let a = semente >>> 0;
  return () => {
    a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
function embaralha(a, rng) { for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(rng() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; }
function sorteiaEl(exceto, rng) { let e; do { e = CICLO[Math.floor(rng() * CICLO.length)]; } while (e === exceto); return e; }
function relogio(seg) { const s = Math.max(0, Math.ceil(seg)); return Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0'); }

/* ---------- Baralhos ---------- */
function baralhoValido(b) { return Array.isArray(b) && b.length === 8 && new Set(b).size === 8 && b.every(k => CARTAS[k]); }
// Baralho do rival: 8 de 12, com pelo menos uma carta que derruba totens, uma que acerta o ar, um feitiço e três baratas.
function baralhoRival(rng, lista) {
  for (let t = 0; t < 60; t++) {
    const b = embaralha((lista || TODAS).slice(), rng).slice(0, 8), cs = b.map(k => CARTAS[k]);
    if (cs.some(c => c.soEstr) && cs.some(c => c.ar && !c.feitico && !c.predio) && cs.some(c => c.feitico) && cs.filter(c => c.custo <= 3 && !c.feitico).length >= 3) return b;
  }
  return BARALHO_PADRAO.slice();
}

/* ---------- Preferências (ficam só neste navegador) ---------- */
// audio: 2 = sons e música, 1 = só sons, 0 = mudo.
const prefs = { rival: 'mossa', venceu: {}, dif: 'normal', audio: 2, tremor: true, v: 0, d: 0, e: 0, seq: 0, tutor: false, baralho: BARALHO_PADRAO.slice(), moedas: 0, niveis: {}, missoes: null, nome: '', trofeus: 0, ligaMax: 0 };
// Nome que o jogador escolhe: só letras e espaços simples, sem nada que vire código na página.
function limpaNome(s) { return String(s || '').replace(/[<>&"'`\\]/g, '').replace(/\s+/g, ' ').trim().slice(0, 14); }
/* Troféus: +30 pela vitória, +5 pelo empate, -20 pela derrota. Cada liga nova dá 100 moedas, uma vez só. */
const LIGAS = [[0, 'Bronze', '#c98a52'], [300, 'Prata', '#cfd8dc'], [700, 'Ouro', '#ffd54f'], [1200, 'Cristal', '#8fdcff'], [2000, 'Lenda', '#c9a0ff']];
function cartaLiberada(k) { return !CARTAS[k].liga || prefs.ligaMax >= CARTAS[k].liga; }
function ligaDe(t) { let i = 0; LIGAS.forEach((l, j) => { if (t >= l[0]) i = j; }); return i; }
const REACOES = ['Boa jogada!', 'Uau!', 'Haha!', 'Grrr!'];
/* Missões do dia: três sorteadas pela data, progresso somado partida a partida, 50 moedas cada. */
const MISSAO_PREMIO = 50;
const MISSOES = {
  cartas: { meta: 20, txt: () => 'Jogue 20 cartas', conta: () => S.stats.cartas[EU] },
  totens: { meta: 3, txt: () => 'Derrube 3 totens ou Corações', conta: () => pontos()[EU] },
  vitoria: { meta: 2, txt: () => 'Vença 2 partidas', conta: () => (S.fim.vencedor === EU ? 1 : 0) },
  dano: { meta: 4000, txt: () => 'Cause 4000 de dano em totens', conta: () => Math.round(S.stats.danoEstr[EU]) },
  el: { meta: 8, txt: m => 'Jogue 8 cartas de ' + EL[m.el], conta: m => Object.entries(S.stats.uso[EU]).reduce((s, [k, n]) => s + (CARTAS[k] && CARTAS[k].el === m.el ? n : 0), 0) }
};
function hoje() { const d = new Date(); return d.getFullYear() + '-' + (d.getMonth() + 1) + '-' + d.getDate(); }
function missoesDoDia() {
  const dia = hoje();
  if (prefs.missoes && prefs.missoes.dia === dia) return prefs.missoes.lista;
  let h = 7; for (const c of dia) h = (h * 31 + c.charCodeAt(0)) >>> 0;
  const rng = criaRng(h), tipos = embaralha(Object.keys(MISSOES), rng).slice(0, 3);
  prefs.missoes = { dia, lista: tipos.map(k => ({ k, el: k === 'el' ? CICLO[Math.floor(rng() * CICLO.length)] : null, prog: 0, ok: false })) };
  return prefs.missoes.lista;
}
/* Níveis das cartas: cada nível acima do 1 dá 8% a mais de vida, dano e cura. Só valem contra o computador;
   na partida a dois todas as cartas jogam no nível 1, para ser justo. */
const NIVEL_MAX = 5, NIVEL_GANHO = 0.08, NIVEL_CUSTO = [0, 0, 60, 120, 240, 480];
const FILHA_DE = { bolhinha: 'bolhuda', zangao: 'colmeia' };
function nivelDe(k) { return clamp(Math.floor(prefs.niveis[k]) || 1, 1, NIVEL_MAX); }
function custoNivel(k) { const n = nivelDe(k); return n >= NIVEL_MAX ? null : NIVEL_CUSTO[n + 1]; }
function lePrefs(salvo) {
  if (!salvo || typeof salvo !== 'object') return;
  for (const k of Object.keys(prefs)) if (k in salvo) prefs[k] = salvo[k];
  if ('som' in salvo && !('audio' in salvo)) prefs.audio = salvo.som ? 2 : 0;      // formato da versão 0.1
  if (!prefs.venceu || typeof prefs.venceu !== 'object') prefs.venceu = {};
  if (!prefs.niveis || typeof prefs.niveis !== 'object') prefs.niveis = {};
  prefs.moedas = Math.max(0, Math.floor(prefs.moedas) || 0);
  prefs.trofeus = Math.max(0, Math.floor(prefs.trofeus) || 0);
  prefs.ligaMax = clamp(Math.floor(prefs.ligaMax) || 0, 0, LIGAS.length - 1);
  prefs.nome = limpaNome(prefs.nome);
  if (!prefs.missoes || typeof prefs.missoes !== 'object' || !Array.isArray(prefs.missoes.lista) || !prefs.missoes.lista.every(m => m && MISSOES[m.k])) prefs.missoes = null;
  const ir = RIVAIS.findIndex(r => r.id === prefs.rival);
  if (ir < 0 || !rivalLiberado(ir)) prefs.rival = RIVAIS[0].id;
  prefs.dif = rivalDe(prefs.rival).dif;
  if (![0, 1, 2].includes(prefs.audio)) prefs.audio = 2;
  if (!Array.isArray(prefs.baralho)) prefs.baralho = BARALHO_PADRAO.slice();
  prefs.baralho = prefs.baralho.filter((k, i, a) => CARTAS[k] && !CARTAS[k].ficha && cartaLiberada(k) && a.indexOf(k) === i).slice(0, 8);
}
try { lePrefs(JSON.parse(localStorage.getItem('feras-fenda-prefs') || '{}')); } catch (err) { /* sem armazenamento */ }
function salvaPrefs() { try { localStorage.setItem('feras-fenda-prefs', JSON.stringify(prefs)); } catch (err) { /* segue sem salvar */ } }
