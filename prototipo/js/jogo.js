'use strict';
/* Wee Beasts · regras e simulação da partida.
   A partida anda em passos fixos (PASSO) e usa um sorteio com semente (S.rng), então a mesma semente repete a mesma partida.
   Efeitos de imagem e som saem daqui por retorno(), tremor() e som(), e nunca mudam a simulação. */

const T_NASCE = 0.7, T_FEITICO = 0.55;
let S = null;          // partida atual
let EU = 0;            // meu lado de verdade: 0, ou 1 para quem entrou na sala de um amigo
// Altura acima de um ponto, para textos: quem entrou na sala vê o vale espelhado.
function acima(y, d) { return S.rede && EU ? y + d : y - d; }

function novaMao(b) { const e = embaralha(b.slice(), S.rng); return { mao: e.slice(0, 4), prox: e[4], fila: e.slice(5) }; }
function criaEstr(lado, tipo, x, y) {
  const t = tipo === 'totem';
  return { id: S.id++, estr: true, lado, tipo, x, y, r: t ? 0.95 : 1.25, hp: t ? 1150 : 2100, hpMax: t ? 1150 : 2100,
    dano: t ? 40 : 50, cad: t ? 0.8 : 1.0, alc: 6.5, cd: 0, alvo: null, vivo: true, flash: 0, treme: 0, atord: 0, tTxt: 0, acum: 0 };
}
// Quanto o nível da carta aumenta vida, dano e cura naquele lado.
function nvMult(lado, chave) { const n = S.nv[lado]; return 1 + NIVEL_GANHO * ((typeof n === 'number' ? n : (n[FILHA_DE[chave] || chave] || 1)) - 1); }
function criaUnid(chave, lado, x, y) {
  const c = CARTAS[chave], mN = nvMult(lado, chave), vida = Math.round(c.hp * mN);
  return { id: S.id++, chave, lado, x, y, py: y, r: c.r, hp: vida, hpMax: vida, el: c.el,
    voa: !!c.voa, ar: !!c.ar, soEstr: !!c.soEstr, predio: !!c.predio, vida: c.vida || 0, casco: c.casco || 0,
    cura: (c.cura || 0) * mN, raioCura: c.raioCura || 0, tCura: 1,
    dano: c.dano * mN, cad: c.cad, alc: c.alc, vel: c.vel, proj: !!c.proj, area: c.area || 0,
    cd: 0.25, nasce: T_NASCE, pousou: false, raiz: 0, atord: 0, alvo: null, tAlvo: 0,
    anda: 0, golpe: 0, flash: 0, tForte: 0, rx: 0, ry: 0, dx: 0, dy: lado ? 1 : -1, vivo: true };
}
/* o: { demo, quieto, semente, baralhos: [seu, rival], difs: [d0, d1] } */
function novaPartida(o) {
  o = o || {};
  const semente = o.semente != null ? o.semente : (Math.random() * 4294967296) >>> 0;
  EU = o.rede ? o.eu : 0;
  S = { demo: !!o.demo, quieto: !!o.quieto, rede: !!o.rede, semente, rng: criaRng(semente),
    t: 0, resta: T_PARTIDA, fase: 'partida', fim: null, pausa: false, id: 1,
    contagem: o.demo || o.quieto ? 0 : 3, vai: 0, pare: 0, flash: 0, ultTic: 99,
    estr: [], unid: [], projs: [], parts: [], textos: [], feit: [], aneis: [], fx: [], baloes: [null, null], rival: null,
    ess: [ESS_INICIO, ESS_INICIO], maos: null, baralhos: null,
    mare: { atual: null, prox: null, t: T_MARE }, ponte: 0, aviso: null, feed: null, dicas: {},
    nv: [1, 1], ias: null, stats: { cartas: [0, 0], danoEstr: [0, 0], uso: [{}, {}] } };
  const b0 = o.baralhos ? o.baralhos[0] : (o.demo ? baralhoRival(S.rng) : prefs.baralho.slice());
  const rival = !o.demo && !o.baralhos ? rivalDe(prefs.rival) : null;
  S.rival = rival;
  if (rival) { const meus = {}; for (const k of TODAS) meus[k] = nivelDe(k); S.nv = [meus, rival.nivel || 1]; }
  const b1 = o.baralhos ? o.baralhos[1] : (rival ? rival.baralho.slice() : baralhoRival(S.rng));
  S.baralhos = [b0, b1]; S.maos = [novaMao(b0), novaMao(b1)];
  const d = o.difs || [DIFS.normal, rival ? DIFS[rival.dif] : DIFS.normal];
  S.ias = [{ t: 1.5, limiar: 6, pressa: 0, dif: d[0] }, { t: 2.2, limiar: 6 + (rival ? rival.pressa : 0), pressa: rival ? rival.pressa : 0, dif: d[1] }];
  S.mare.atual = sorteiaEl(null, S.rng); S.mare.prox = sorteiaEl(S.mare.atual, S.rng);
  for (const lado of [0, 1]) {
    const yT = lado === 0 ? 25.5 : 6.5, yC = lado === 0 ? 29 : 3;
    S.estr.push(criaEstr(lado, 'totem', 3.5, yT), criaEstr(lado, 'totem', 14.5, yT), criaEstr(lado, 'coracao', 9, yC));
  }
  if (!S.quieto) { sel = null; arr = null; renderMao(); const tm = rival ? rival.tema : 'vale'; if (tm !== temaAtual) { temaAtual = tm; pintaFundo(); } }
}

/* ---------- Avisos e dicas da primeira partida ---------- */
function avisa(titulo, sub, dur) { if (S.quieto) return; const d = dur || 2.6; S.aviso = { titulo, sub: sub || '', t: d, max: d }; }
function dica(chave, a, b) {
  if (S.demo || S.quieto || prefs.tutor || S.dicas[chave]) return;
  S.dicas[chave] = true;
  const v = TOQUE ? 'Toque' : 'Clique';
  if (chave === 'inicio') avisa('Escolha uma carta', TOQUE ? 'Toque numa carta da sua mão' : 'Clique nela ou aperte de 1 a 4', 7);
  else if (chave === 'escolheu') avisa('Agora o lugar', v + ' no seu lado do vale, a parte de baixo', 7);
  else if (chave === 'jogou') avisa('A essência enche sozinha', 'Guarde um pouco para se defender', 4);
  else if (chave === 'mare') avisa('Maré de ' + EL[a], 'Feras de ' + EL[a] + ' ficam mais rápidas e fortes', 4);
  else if (chave === 'forte') avisa(EL[a] + ' bate forte em ' + EL[b], 'É a roda dos elementos, no guia', 4);
}

function pontos() { const p = [0, 0]; for (const s of S.estr) if (!s.vivo) p[1 - s.lado]++; return p; }
function vidaTotal() { const v = [0, 0]; for (const s of S.estr) if (s.vivo) v[s.lado] += s.hp / s.hpMax; return v; }
function pontesAtivas() { return PONTES.filter(p => !p.central || S.ponte >= 1); }
function regiao(y) { return y < FY0 ? 0 : (y > FY1 ? 2 : 1); }
function todos() { return S.unid.concat(S.estr); }

/* ---------- Colocar cartas ---------- */
function podeColocar(lado, chave, x, y) {
  if (x < 0.4 || x > W - 0.4 || y < 0.4 || y > H - 0.4) return false;
  const c = CARTAS[chave];
  if (c.feitico) return true;
  for (const s of S.estr) if (s.vivo && Math.hypot(s.x - x, s.y - y) < s.r + c.r * 0.6 + 0.2) return false;
  if (c.predio) for (const u of S.unid) if (u.predio && u.vivo && Math.hypot(u.x - x, u.y - y) < u.r + c.r) return false;
  const yy = lado === 0 ? y : H - y;                 // na visão de quem joga, o próprio lado fica embaixo
  if (yy >= FY1 + 0.4) return true;
  const totem = S.estr.find(s => s.lado !== lado && s.tipo === 'totem' && (s.x < W / 2) === (x < W / 2));
  return !!totem && !totem.vivo && yy <= FY0 - 0.4 && yy >= 9;   // totem caído abre aquele flanco
}
// Cada carta fica sempre em um lugar só: mão, próxima ou fila.
function gira(lado, i) { const m = S.maos[lado]; const usada = m.mao[i]; m.mao[i] = m.prox; m.prox = m.fila.shift(); m.fila.push(usada); }
function jogaCarta(lado, i, x, y) {
  const chave = S.maos[lado].mao[i], c = CARTAS[chave];
  S.ess[lado] -= c.custo;
  S.stats.cartas[lado]++; S.stats.uso[lado][chave] = (S.stats.uso[lado][chave] || 0) + 1;
  if (c.feitico) { S.feit.push({ chave, lado, x, y, t: c.curaArea ? 0.2 : T_FEITICO }); som('feitico'); }
  else {
    const pos = c.qtd === 3 ? [[0, -0.5], [-0.55, 0.4], [0.55, 0.4]] : [[0, 0]];
    for (const [ox, oy] of pos) S.unid.push(criaUnid(chave, lado, clamp(x + ox, 0.5, W - 0.5), clamp(y + oy, 0.5, H - 0.5)));
    som('chama', c.el);
    if (!S.quieto) S.fx.push({ tipo: 'invoca', x, y, cor: COR[c.el], t: 0.7, max: 0.7 });
  }
  anel(x, y, 0.2, 1.3, COR[c.el], 0.35);
  gira(lado, i);
  if (S.quieto || S.demo) return;
  if (lado === EU) { if (S.rede) S.refazMao = true; else renderMao(); dica('jogou'); }
  else { S.feed = { chave, t: 4 }; texto(x, acima(y, 1.3), c.nome, COR.ocaso, 0.6); }
}

/* ---------- Efeitos ---------- */
// Balão de fala perto do Coração (só imagem; nunca entra na simulação).
function balao(lado, txt) { if (!S || S.quieto || S.demo) return; S.baloes[lado] = { txt, t: 2.4 }; som('clique'); }
// Cada cor de elemento solta partículas com a sua forma.
const FORMA = { [COR.fogo]: 'chama', [COR.agua]: 'gota', [COR.planta]: 'folha', [COR.eletrico]: 'raio', [COR.pedra]: 'lasca', '#93a195': 'lasca', '#d9d2b0': 'fumo' };
function fumo(x, y, n) {
  if (S.quieto) return;
  for (let i = 0; i < n; i++) S.parts.push({ x: x + (Math.random() - 0.5) * 0.9, y: y + (Math.random() - 0.5) * 0.3, vx: (Math.random() - 0.5) * 1.3, vy: -0.3 - Math.random() * 0.6, t: 0.5 + Math.random() * 0.4, max: 0.9, cor: '#cfd6cc', r: 0.16 + Math.random() * 0.14, leve: true, f: 'fumo' });
}
function anel(x, y, r0, r1, cor, dur) { if (!S.quieto) S.aneis.push({ x, y, r0, r1, cor, t: dur, max: dur }); }
// Texto que sobe do vale. Se já houver outro ali perto, este nasce um degrau acima, para não encavalar.
function texto(x, y, s, cor, tam) {
  if (S.quieto) return;
  for (let n = 0; n < 5; n++) { if (!S.textos.some(o => Math.abs(o.x - x) < (o.s.length + s.length) * 0.17 && Math.abs(o.y - y) < 0.62)) break; y = acima(y, 0.62); }
  S.textos.push({ x, y, s, cor, t: 0.9, tam: tam || 0.62 });
}
function faisca(x, y, cor, n, forca) {
  if (S.quieto) return;
  if (calmo) n = Math.ceil(n / 3);
  const fm = FORMA[cor];
  for (let i = 0; i < n; i++) {
    const a = Math.random() * 6.283, v = (0.4 + Math.random()) * forca;
    S.parts.push({ x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - forca * 0.4, t: 0.4 + Math.random() * 0.4, max: 0.8, cor, r: 0.06 + Math.random() * 0.1, f: fm, g: Math.random() * 6.3, leve: fm === 'chama' });
  }
}
function fiapo(x, y, cor) { if (!S.quieto) S.parts.push({ x, y, vx: (Math.random() - 0.5) * 0.4, vy: -1.5, t: 0.8, max: 0.8, cor, r: 0.13, leve: true, f: cor === '#9dffb0' ? 'mais' : 'brilho' }); }
/* Retorno em três tamanhos, para o jogo todo ficar proporcional:
   1 = pequeno (golpe comum), 2 = médio (pouso pesado, feitiço, fera grande caindo), 3 = grande (totem ou Coração no chão). */
function retorno(nivel, x, y, cor) {
  if (S.quieto) return;
  if (nivel === 1) { faisca(x, y, cor, 3, 1.2); return; }
  if (nivel === 2) { faisca(x, y, cor, 10, 2.4); anel(x, y, 0.2, 1.4, cor, 0.35); tremor(0.3); return; }
  faisca(x, y, cor, 30, 4.2); anel(x, y, 0.5, 4.2, cor, 0.7); tremor(0.9);
  if (!S.demo) { S.pare = Math.max(S.pare, 0.12); if (prefs.tremor && !calmo) S.flash = 0.28; }
}
/* o: { proj: veio de tiro, ox e oy: de onde veio o golpe } */
function causaDano(e, dano, el, ladoAtk, o) {
  if (!e.vivo) return;
  let m = 1, forte = false;
  if (el && e.el) { if (FORTE[el] === e.el) { m = 1.5; forte = true; } else if (FORTE[e.el] === el) m = 0.75; }
  if (el && el === S.mare.atual) m *= 1.2;
  if (o && o.proj && e.casco) m *= 1 - e.casco;
  const d = dano * m;
  if (e.estr) {
    S.stats.danoEstr[ladoAtk] += Math.min(d, e.hp);
    e.treme = 0.18; e.acum += d;
    if (e.tTxt <= 0) { texto(e.x + (Math.random() - 0.5), acima(e.y, 3.1), '-' + Math.round(e.acum), '#ffffff', 0.55); e.acum = 0; e.tTxt = 0.5; }
  } else if (o && o.ox != null && !e.predio) {
    const dx = e.x - o.ox, dy = e.y - o.oy, L = Math.hypot(dx, dy) || 1;      // recuo só na imagem
    e.rx = clamp(e.rx + dx / L * 0.13, -0.25, 0.25); e.ry = clamp(e.ry + dy / L * 0.13, -0.25, 0.25);
  }
  e.hp -= d; e.flash = 0.12;
  if (forte && !(e.tForte > 0)) { texto(e.x, acima(e.y, e.r + 0.7), 'Forte!', COR[el]); e.tForte = 1; if (ladoAtk === EU) dica('forte', el, e.el); }
  if (e.hp <= 0) mata(e, ladoAtk);
}
function mata(e, ladoAtk) {
  e.vivo = false; e.hp = 0;
  if (!e.estr) {
    if (!S.quieto) S.fx.push({ tipo: 'morte', chave: e.chave, x: e.x, y: e.y, r: e.r, voa: e.voa, predio: e.predio, id: e.id, t: 0.55, max: 0.55 });
    retorno(e.hpMax >= 800 ? 2 : 1, e.x, e.y, COR[e.el]); fumo(e.x, e.y + e.r * 0.3, e.hpMax >= 800 ? 7 : 4); fiapo(e.x, e.y - e.r, COR[e.el]); fiapo(e.x, e.y - e.r, '#ffffff');
    const filha = CARTAS[e.chave].divide;
    if (filha) for (const k of [-1, 1]) { const n = criaUnid(filha, e.lado, clamp(e.x + k * 0.45, 0.5, W - 0.5), e.y); n.nasce = 0.3; n.pousou = true; S.unid.push(n); }
    return;
  }
  retorno(3, e.x, e.y, LADO_COR[e.lado]); faisca(e.x, e.y, '#93a195', 18, 3); fumo(e.x, e.y, 16); som('queda');
  if (!S.quieto) S.fx.push({ tipo: 'onda', x: e.x, y: e.y, t: 0.8, max: 0.8 });
  if (e.tipo === 'coracao') { encerra(1 - e.lado, 'coracao'); return; }
  if (S.fase === 'folego') { encerra(1 - e.lado, 'folego'); return; }
  if (S.demo) return;
  if (e.lado !== EU) avisa('Totem do rival caiu', 'Agora você pode chamar feras naquele flanco', 3.2);
  else avisa('Você perdeu um totem', 'O rival ganhou espaço no seu flanco', 3.2);
  if (!S.rede && Math.random() < 0.75) balao(1, e.lado === 1 ? 'Grrr!' : 'Haha!');
}
function encerra(vencedor, motivo) {
  if (S.fim) return;
  S.fim = { vencedor, motivo };
  if (S.quieto) return;
  S.textos = []; S.aviso = null;
  const essa = S;
  if (S.demo) { setTimeout(() => { if (S === essa) novaPartida({ demo: true }); }, 2600); return; }
  if (vencedor === EU) { prefs.v++; prefs.seq = Math.max(0, prefs.seq) + 1; if (S.rival && !prefs.venceu[S.rival.id]) { prefs.venceu[S.rival.id] = true; S.liberou = RIVAIS[RIVAIS.indexOf(S.rival) + 1] || null; } }
  else if (vencedor === 1 - EU) { prefs.d++; prefs.seq = 0; }
  else prefs.e++;
  // moedas: 40 pela vitória, 20 pelo empate, 15 pela derrota, e 10 por totem ou Coração derrubado
  S.ganhou = (vencedor === EU ? 40 : (vencedor < 0 ? 20 : 15)) + 10 * pontos()[EU];
  S.trofeus = vencedor === EU ? 30 : (vencedor < 0 ? 5 : -20);
  prefs.trofeus = Math.max(0, prefs.trofeus + S.trofeus);
  const liga = ligaDe(prefs.trofeus);
  S.subiu = liga > prefs.ligaMax ? LIGAS[liga][1] : null;
  S.novas = [];
  if (S.subiu) { S.novas = TODAS.filter(k => CARTAS[k].liga && CARTAS[k].liga > prefs.ligaMax && CARTAS[k].liga <= liga).map(k => CARTAS[k].nome); prefs.ligaMax = liga; S.ganhou += 100; }
  prefs.moedas += S.ganhou;
  S.cumpridas = [];
  for (const m of missoesDoDia()) {
    const M = MISSOES[m.k];
    if (!M || m.ok) continue;
    m.prog = Math.min(M.meta, m.prog + Math.max(0, M.conta(m) || 0));
    if (m.prog >= M.meta) { m.ok = true; prefs.moedas += MISSAO_PREMIO; S.cumpridas.push(M.txt(m)); }
  }
  prefs.tutor = true;
  salvaPrefs();
  som(vencedor === EU ? 'vitoria' : 'derrota');
  setTimeout(() => { if (S === essa) mostraFim(); }, 1500);
}

/* ---------- Escolha de alvo e caminho ---------- */
function escolheAlvo(u) {
  let m = null, md = 1e9;
  if (!u.soEstr) {
    const visao = Math.max(VISAO, u.alc + 0.4);
    for (const e of S.unid) {
      if (e.lado === u.lado || !e.vivo || (e.voa && !u.ar)) continue;
      const d = Math.hypot(e.x - u.x, e.y - u.y);
      if (d < visao && d < md) { md = d; m = e; }
    }
    if (m) return m;
  } else {
    for (const e of S.unid) {                       // construções contam como alvo para quem só ataca totens
      if (e.lado === u.lado || !e.vivo || !e.predio) continue;
      const d = Math.hypot(e.x - u.x, e.y - u.y);
      if (d < md) { md = d; m = e; }
    }
  }
  for (const e of S.estr) {
    if (e.lado === u.lado || !e.vivo) continue;
    const d = Math.hypot(e.x - u.x, e.y - u.y);
    if (d < md) { md = d; m = e; }
  }
  return m;
}
function destino(u, a) {
  if (u.voa) return a;
  const ru = regiao(u.y), ra = regiao(a.y);
  if (ru === ra) return a;
  const ps = pontesAtivas();
  if (ru === 1) {                                   // já está em cima de uma ponte: segue reto até o outro lado
    let p = ps[0];
    for (const q of ps) if (Math.abs(q.x - u.x) < Math.abs(p.x - u.x)) p = q;
    const m = Math.max(0.05, p.w / 2 - u.r * 0.6);
    return { x: clamp(u.x, p.x - m, p.x + m), y: ra === 0 ? FY0 - 0.3 : FY1 + 0.3 };
  }
  const yPerto = ru === 2 ? FY1 + 0.3 : FY0 - 0.3, yLonge = ru === 2 ? FY0 - 0.3 : FY1 + 0.3;
  let melhor = ps[0], custo = 1e9;
  for (const p of ps) {
    const c = Math.hypot(p.x - u.x, yPerto - u.y) + Math.hypot(a.x - p.x, a.y - yLonge);
    if (c < custo) { custo = c; melhor = p; }
  }
  if (Math.hypot(melhor.x - u.x, yPerto - u.y) < 0.4) return { x: melhor.x, y: yLonge };
  return { x: melhor.x, y: yPerto };
}
function prende(u) {
  u.x = clamp(u.x, u.r, W - u.r); u.y = clamp(u.y, u.r, H - u.r);
  if (!u.voa && u.y > FY0 && u.y < FY1) {
    let p = null;
    for (const q of pontesAtivas()) if (Math.abs(u.x - q.x) <= q.w / 2 + 0.15) { p = q; break; }
    if (p) { const m = Math.max(0.05, p.w / 2 - u.r * 0.6); u.x = clamp(u.x, p.x - m, p.x + m); }
    else u.y = u.py <= FY0 ? FY0 : (u.py >= FY1 ? FY1 : (u.y < (FY0 + FY1) / 2 ? FY0 : FY1));
  }
  u.py = u.y;
}

/* ---------- Simulação ---------- */
function atacar(u, a) {
  u.golpe = 0.18;
  if (u.proj) {
    anel(u.x, u.y, 0.1, 0.6, COR[u.el], 0.16);
    S.projs.push({ x: u.x, y: u.y, x0: u.x, y0: u.y, e0: u.voa ? 0.7 : 0, alvo: a, ax: a.x, ay: a.y, vel: 9, dano: u.dano, el: u.el, lado: u.lado, area: u.area, soChao: !u.ar, enc: CARTAS[u.chave].encadeia || 0 });
    som('tiro');
  } else {
    if (!S.quieto) S.fx.push({ tipo: 'corte', x: a.x, y: a.y, ux: u.dx, uy: u.dy || 0.001, cor: COR[u.el], gr: u.r >= 0.7, t: 0.22, max: 0.22 });
    const raio = CARTAS[u.chave].areaCorpo;
    if (raio) {
      for (const e of todos()) if (e !== a && e.lado !== u.lado && e.vivo && !e.voa && Math.hypot(e.x - a.x, e.y - a.y) <= raio + e.r * 0.5) causaDano(e, u.dano, u.el, u.lado, { ox: u.x, oy: u.y });
      anel(a.x, a.y, 0.2, raio, COR[u.el], 0.3);
    }
    causaDano(a, u.dano, u.el, u.lado, { ox: u.x, oy: u.y }); retorno(1, a.x, a.y - a.r * 0.4, COR[u.el]); som('golpe');
    if (u.r >= 0.7) { anel(a.x, a.y, 0.2, 1.3, '#d9d2b0', 0.3); tremor(0.14); fumo(a.x, a.y + 0.3, 3); }         // golpe de fera grande pesa
  }
}
function curaEmVolta(u) {
  let curou = false;
  for (const e of S.unid) {
    if (e.lado !== u.lado || !e.vivo || e.predio || e.hp >= e.hpMax) continue;
    if (Math.hypot(e.x - u.x, e.y - u.y) > u.raioCura) continue;
    e.hp = Math.min(e.hpMax, e.hp + u.cura); curou = true;
    fiapo(e.x, e.y - e.r, '#9dffb0');
  }
  if (curou) som('cura');
}
function pouso(u) {
  if (S.quieto) return;
  if (u.r >= 0.7) { retorno(2, u.x, u.y + u.r * 0.5, '#d9d2b0'); som('pouso'); }
  else { anel(u.x, u.y + u.r * 0.6, 0.1, u.r * 2, 'rgba(217,210,176,.8)', 0.25); faisca(u.x, u.y + u.r * 0.6, '#d9d2b0', 3, 0.9); }
}
function atualizaUnid(u, dt) {
  if (u.flash > 0) u.flash -= dt;
  if (u.golpe > 0) u.golpe -= dt;
  if (u.tForte > 0) u.tForte -= dt;
  if (u.rx || u.ry) { const k = Math.exp(-dt * 16); u.rx *= k; u.ry *= k; if (Math.abs(u.rx) + Math.abs(u.ry) < 0.004) u.rx = u.ry = 0; }
  if (u.nasce > 0) {
    u.nasce -= dt;
    if (!u.voa && !u.predio && !u.pousou && 1 - u.nasce / T_NASCE >= 0.55) { u.pousou = true; pouso(u); }
    return;
  }
  if (u.predio) { u.hp -= u.hpMax / u.vida * dt; if (u.hp <= 0) { mata(u, 1 - u.lado); return; } }
  if (u.atord > 0) { u.atord -= dt; return; }
  const cu = CARTAS[u.chave];
  if (cu.gera) {
    u.tG = (u.tG == null ? cu.tGera * 0.5 : u.tG) - dt;
    if (u.tG <= 0) { u.tG = cu.tGera; const n = criaUnid(cu.gera, u.lado, u.x, u.y + (u.lado ? 0.9 : -0.9)); n.nasce = 0.3; S.unid.push(n); anel(u.x, u.y, 0.2, 1, COR[u.el], 0.3); }
  }
  if (u.dano <= 0) return;
  if (u.raiz > 0) u.raiz -= dt;
  if (u.cd > 0) u.cd -= dt;
  if (u.cura) { u.tCura -= dt; if (u.tCura <= 0) { u.tCura = 1; curaEmVolta(u); } }
  u.tAlvo -= dt;
  if (u.tAlvo <= 0 || !u.alvo || !u.alvo.vivo) { u.alvo = escolheAlvo(u); u.tAlvo = 0.3; }
  const a = u.alvo;
  if (!a) return;
  const d = Math.hypot(a.x - u.x, a.y - u.y) - a.r - u.r;
  if (d <= u.alc) { if (u.cd <= 0) { atacar(u, a); u.cd = u.cad; } return; }
  if (u.raiz > 0 || u.predio) return;
  const w = destino(u, a), dx = w.x - u.x, dy = w.y - u.y, L = Math.hypot(dx, dy);
  if (L > 1e-3) {
    const v = u.vel * (u.el === S.mare.atual ? 1.25 : 1) * dt, p = Math.min(1, v / L);
    u.x += dx * p; u.y += dy * p; u.dx = dx / L; u.dy = dy / L; u.anda += v; u.tMov = S.t;
  }
}
function atualizaEstr(s, dt) {
  if (s.flash > 0) s.flash -= dt;
  if (s.treme > 0) s.treme -= dt;
  if (s.tTxt > 0) s.tTxt -= dt;
  if (!s.vivo) return;
  if (s.atord > 0) { s.atord -= dt; return; }
  if (s.cd > 0) s.cd -= dt;
  let a = s.alvo;
  if (!a || !a.vivo || Math.hypot(a.x - s.x, a.y - s.y) - a.r > s.alc) {
    a = null; let md = 1e9;
    for (const e of S.unid) {
      if (e.lado === s.lado || !e.vivo) continue;
      const d = Math.hypot(e.x - s.x, e.y - s.y) - e.r;
      if (d <= s.alc && d < md) { md = d; a = e; }
    }
    s.alvo = a;
  }
  if (a && s.cd <= 0) {
    S.projs.push({ x: s.x, y: s.y - 1.2, x0: s.x, y0: s.y - 1.2, e0: 0, alvo: a, ax: a.x, ay: a.y, vel: 11, dano: s.dano, el: null, lado: s.lado, area: 0 });
    s.cd = s.cad;
  }
}
function atualizaProjs(dt) {
  for (const p of S.projs) {
    const a = p.alvo;
    if (a && a.vivo) { p.ax = a.x; p.ay = a.y; }
    const dx = p.ax - p.x, dy = p.ay - p.y, L = Math.hypot(dx, dy), v = p.vel * dt;
    if (L > v) { p.x += dx / L * v; p.y += dy / L * v; continue; }
    p.morto = true;
    const cor = p.el ? COR[p.el] : LADO_COR[p.lado], o = { proj: true, ox: p.x0, oy: p.y0 };
    if (p.area > 0) {
      for (const e of todos()) {
        if (e.lado === p.lado || !e.vivo || (e.voa && p.soChao)) continue;
        if (Math.hypot(e.x - p.ax, e.y - p.ay) <= p.area + e.r * 0.5) causaDano(e, p.dano, p.el, p.lado, o);
      }
      anel(p.ax, p.ay, 0.2, p.area, cor, 0.3); faisca(p.ax, p.ay, cor, 6, 1.6);
    } else {
      if (a && a.vivo) causaDano(a, p.dano, p.el, p.lado, o);
      faisca(p.ax, p.ay, cor, 2, 1);
      if (p.enc && a) {                         // choque em cadeia: pula para os mais perto do alvo
        let de = a; const ja = [a];
        for (let n = 0; n < p.enc; n++) {
          let pr = null, md = 2.2;
          for (const e of todos()) { if (e.lado === p.lado || !e.vivo || ja.includes(e)) continue; const d = Math.hypot(e.x - de.x, e.y - de.y); if (d < md) { md = d; pr = e; } }
          if (!pr) break;
          causaDano(pr, p.dano * 0.5, p.el, p.lado, o); ja.push(pr);
          if (!S.quieto) S.fx.push({ tipo: 'elo', x: de.x, y: de.y, x2: pr.x, y2: pr.y, t: 0.25, max: 0.25 });
          de = pr;
        }
      }
    }
  }
  S.projs = S.projs.filter(p => !p.morto);
}
function aplicaFeitico(f) {
  const c = CARTAS[f.chave], cor = COR[c.el], o = { ox: f.x, oy: f.y }, mN = nvMult(f.lado, f.chave);
  if (!S.quieto) S.fx.push({ tipo: f.chave, x: f.x, y: f.y, raio: c.raio, id: S.id++, t: f.chave === 'enraizar' ? 1.2 : 0.8, max: f.chave === 'enraizar' ? 1.2 : 0.8 });
  if (c.curaArea) {
    for (const e of S.unid) if (e.lado === f.lado && e.vivo && !e.predio && Math.hypot(e.x - f.x, e.y - f.y) <= c.raio + e.r * 0.5) { e.hp = Math.min(e.hpMax, e.hp + c.curaArea * mN); fiapo(e.x, e.y - e.r, '#9dffb0'); }
    anel(f.x, f.y, 0.3, c.raio, '#9dffb0', 0.5); som('cura');
    return;
  }
  for (const e of todos()) {
    if (e.lado === f.lado || !e.vivo) continue;
    if (Math.hypot(e.x - f.x, e.y - f.y) > c.raio + e.r * 0.5) continue;
    if (c.raiz) {
      if (e.estr) causaDano(e, mN * c.dano * 0.3, c.el, f.lado);
      else if (!e.voa) { e.raiz = c.raiz; causaDano(e, mN * c.dano, c.el, f.lado); }
    } else if (c.empurra) {
      causaDano(e, e.estr ? mN * c.dano * 0.35 : mN * c.dano, c.el, f.lado, o);
      if (!e.estr && !e.voa && !e.predio) { e.py = e.y; e.y += (e.lado === 0 ? 1 : -1) * c.empurra; prende(e); e.alvo = null; e.tAlvo = 0; }
    } else if (c.atordoa) {
      e.atord = e.estr ? c.atordoa * 0.5 : c.atordoa;
      causaDano(e, e.estr ? mN * c.dano * 0.35 : mN * c.dano, c.el, f.lado, o);
    } else causaDano(e, e.estr ? mN * c.dano * 0.35 : mN * c.dano, c.el, f.lado, o);
  }
  retorno(2, f.x, f.y, cor); anel(f.x, f.y, 0.3, c.raio, cor, 0.45); faisca(f.x, f.y, cor, 14, 3.2);
  if (f.chave === 'geiser') { faisca(f.x, f.y, '#e8f7ff', 12, 4.2); som('estouro'); }
  else if (f.chave === 'trovoada') { faisca(f.x, f.y, '#ffffff', 10, 4.5); som('raio'); }
  else if (f.chave === 'maremoto') { faisca(f.x, f.y, '#e8f7ff', 16, 4); tremor(0.25); som('estouro'); }
  else som('estouro');
}
function separa() {
  const us = S.unid;
  for (let i = 0; i < us.length; i++) {
    const a = us[i];
    for (let j = i + 1; j < us.length; j++) {
      const b = us[j];
      if (a.voa !== b.voa || (a.predio && b.predio)) continue;
      const dx = b.x - a.x, dy = b.y - a.y, d = Math.hypot(dx, dy), min = a.r + b.r;
      if (d >= min) continue;
      const nx = d > 1e-4 ? dx / d : 1, ny = d > 1e-4 ? dy / d : 0;
      const ma = a.predio ? 1e6 : a.r * a.r, mb = b.predio ? 1e6 : b.r * b.r, emp = (min - d) * 0.6;
      a.x -= nx * emp * mb / (ma + mb); a.y -= ny * emp * mb / (ma + mb);
      b.x += nx * emp * ma / (ma + mb); b.y += ny * emp * ma / (ma + mb);
    }
    if (a.voa || a.predio) continue;
    for (const s of S.estr) {
      if (!s.vivo) continue;
      const dx = a.x - s.x, dy = a.y - s.y, d = Math.hypot(dx, dy), min = a.r + s.r * 0.9;
      if (d < min && d > 1e-4) { a.x = s.x + dx / d * min; a.y = s.y + dy / d * min; }
    }
  }
}
function passo(dt) {
  S.t += dt; S.resta -= dt;
  if (S.fase === 'partida' && S.resta <= T_ALTA) {
    S.fase = 'alta';
    if (!S.demo) avisa('Maré alta', 'Essência em dobro e ponte de raízes no meio', 3.4);
  }
  if (S.fase !== 'partida') S.ponte = Math.min(1, S.ponte + dt / 3);
  if (S.resta <= 0) {
    if (S.fase !== 'folego') {
      const p = pontos();
      if (p[0] !== p[1]) { encerra(p[0] > p[1] ? 0 : 1, 'tempo'); return; }
      S.fase = 'folego'; S.resta = T_FOLEGO; S.ultTic = 99;
      if (!S.demo) avisa('Último fôlego', 'Quem derrubar um totem primeiro vence', 3.4);
    } else {
      const v = vidaTotal();
      encerra(Math.abs(v[0] - v[1]) < 0.01 ? -1 : (v[0] > v[1] ? 0 : 1), 'vida'); return;
    }
  }
  const seg = Math.ceil(S.resta);
  if (seg <= 10 && seg > 0 && seg !== S.ultTic) { S.ultTic = seg; som('tic'); }
  const ganho = dt / ESS_TEMPO * (S.fase === 'partida' ? 1 : 2);
  S.ess[0] = Math.min(ESS_MAX, S.ess[0] + ganho * (S.demo ? S.ias[0].dif.regen : 1));
  S.ess[1] = Math.min(ESS_MAX, S.ess[1] + ganho * S.ias[1].dif.regen);
  S.mare.t -= dt;
  if (S.mare.t <= 0) {
    S.mare.atual = S.mare.prox; S.mare.prox = sorteiaEl(S.mare.atual, S.rng); S.mare.t = T_MARE;
    anel(9, 16, 0.3, 5, COR[S.mare.atual], 0.9);
    if (!S.quieto) S.fx.push({ tipo: 'mare', x: 9, y: 16, cor: COR[S.mare.atual], t: 1.1, max: 1.1 });
    if (!S.demo) { texto(9, 14.2, 'Maré de ' + EL[S.mare.atual], COR[S.mare.atual], 0.8); som('mare', S.mare.atual); dica('mare', S.mare.atual); }
  }
  if (!S.rede) iaPensa(1, dt);
  if (S.demo) iaPensa(0, dt);
  for (const f of S.feit) { f.t -= dt; if (f.t <= 0) { aplicaFeitico(f); f.feito = true; } }
  S.feit = S.feit.filter(f => !f.feito);
  for (const u of S.unid) if (u.vivo) atualizaUnid(u, dt);
  for (const s of S.estr) atualizaEstr(s, dt);
  atualizaProjs(dt);
  separa();
  for (const u of S.unid) if (!u.predio) prende(u);
  S.unid = S.unid.filter(u => u.vivo);
}
// Efeitos andam no tempo real, para o tremor e os avisos não congelarem junto com a partida.
function efeitos(dt) {
  for (const k of [0, 1]) { const b = S.baloes[k]; if (b) { b.t -= dt; if (b.t <= 0) S.baloes[k] = null; } }
  // poeira nos pés de quem anda
  if (!calmo && !S.quieto) for (const u of S.unid) if (!u.voa && !u.predio && u.tMov != null && S.t - u.tMov < 0.1 && Math.random() < dt * (u.r >= 0.7 ? 5 : 2.2)) S.parts.push({ x: u.x - u.dx * 0.2, y: u.y + u.r * 0.7, vx: -u.dx * 0.4, vy: -0.25, t: 0.4, max: 0.4, cor: '#d9d2b0', r: 0.07 + u.r * 0.12, leve: true, f: 'fumo' });
  for (const p of S.parts) { p.t -= dt; p.x += p.vx * dt; p.y += p.vy * dt; if (!p.leve) p.vy += 4 * dt; else if (p.f === 'chama') p.vy -= 3 * dt; }
  S.parts = S.parts.filter(p => p.t > 0);
  for (const t of S.textos) { t.t -= dt; t.y -= dt * 0.9; }
  S.textos = S.textos.filter(t => t.t > 0);
  for (const f of S.fx) f.t -= dt;
  S.fx = S.fx.filter(f => f.t > 0);
  for (const a of S.aneis) a.t -= dt;
  S.aneis = S.aneis.filter(a => a.t > 0);
  if (S.aviso) { S.aviso.t -= dt; if (S.aviso.t <= 0) S.aviso = null; }
  if (S.feed) { S.feed.t -= dt; if (S.feed.t <= 0) S.feed = null; }
  if (S.pare > 0) S.pare = Math.max(0, S.pare - dt);
  if (S.flash > 0) S.flash = Math.max(0, S.flash - dt * 1.6);
  if (S.vai > 0) S.vai = Math.max(0, S.vai - dt);
  cam.t += dt * 30;
  if (cam.trauma > 0) cam.trauma = Math.max(0, cam.trauma - dt * 1.6);
}

/* ---------- Bancada de testes: partidas inteiras do computador contra ele mesmo, sem desenhar ---------- */
function simula(n, semente) {
  const guardada = S, r = criaRng(semente || 1);
  const res = { partidas: n, motivos: {}, quedas: 0, duracao: 0, empates: 0, zonasErradas: 0, travadas: 0, cartas: {} };
  for (const k of TODAS) res.cartas[k] = { jogos: 0, vitorias: 0, usos: 0 };
  for (let i = 0; i < n; i++) {
    novaPartida({ demo: true, quieto: true, semente: Math.floor(r() * 4294967296) });
    let guarda = 0;
    while (!S.fim && guarda++ < 30 * 400) passo(PASSO);
    for (const lado of [0, 1]) {
      const m = S.maos[lado], z = m.mao.concat([m.prox], m.fila);
      if (z.length !== 8 || new Set(z).size !== 8 || !z.every(k => S.baralhos[lado].includes(k))) res.zonasErradas++;
    }
    if (!S.fim) res.travadas++;
    const f = S.fim || { vencedor: -1, motivo: 'travou' }, p = pontos();
    res.quedas += p[0] + p[1]; res.duracao += S.t;
    res.motivos[f.motivo] = (res.motivos[f.motivo] || 0) + 1;
    if (f.vencedor < 0) res.empates++;
    for (const lado of [0, 1]) for (const k of S.baralhos[lado]) { const c = res.cartas[k]; c.jogos++; if (f.vencedor === lado) c.vitorias++; c.usos += S.stats.uso[lado][k] || 0; }
  }
  res.quedas = +(res.quedas / n).toFixed(2); res.duracao = Math.round(res.duracao / n);
  for (const k of TODAS) { const c = res.cartas[k]; c.taxa = c.jogos ? Math.round(c.vitorias / c.jogos * 100) : 0; }
  S = guardada;
  return res;
}
