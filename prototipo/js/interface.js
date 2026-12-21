'use strict';
/* Wee Beasts · interface: mão, placar, montagem do baralho, telas, entradas e o laço principal. */

const TOQUE = matchMedia('(hover: none)').matches;
let sel = null;          // carta escolhida na mão (0 a 3)
let arr = null;          // arrasto de carta em andamento
let ponteiro = null;     // onde o mouse está no vale, em casas
let sobreI = null;       // posição da carta que está sob o mouse
const cache = {};

function gl(el) { return '<svg class="gl" viewBox="0 0 24 24" style="--el:' + COR[el] + '" aria-hidden="true"><path d="' + GLIFO[el] + '"/></svg>'; }

/* ---------- Mão e ficha da carta ---------- */
function renderMao() {
  const m = S.maos[0], cx = $('mao');
  while (cx.children.length < 4) { const b = document.createElement('button'); b.type = 'button'; b.dataset.i = cx.children.length; cx.appendChild(b); }
  m.mao.forEach((chave, i) => {
    const b = cx.children[i];
    if (b.dataset.k === chave) return;                // só redesenha a carta que mudou
    const c = CARTAS[chave];
    const nv = S.rede ? 1 : nivelDe(chave);
    b.dataset.k = chave; b.dataset.nv = nv; b.className = 'carta cara'; b.style.setProperty('--el', COR[c.el]);
    b.setAttribute('aria-label', c.nome + ', ' + EL[c.el] + ', custa ' + c.custo + ' de essência. ' + c.desc);
    b.innerHTML = '<canvas class="arte" width="128" height="128"></canvas><span class="custo">' + c.custo + '</span><span class="nome">' + c.nome + '</span><span class="papel">' + gl(c.el) + ' ' + EL[c.el] + ' · ' + c.papel + '</span><span class="tecla">' + (i + 1) + '</span>' + (nv > 1 ? '<span class="estrelas" aria-label="nível ' + nv + '">' + '★'.repeat(nv - 1) + '</span>' : '');
    pintaArte(b.querySelector('canvas'), chave);
  });
  pintaArte($('proxArte'), m.prox); $('proxNome').textContent = CARTAS[m.prox].nome;
  pintaFoco();
}
function fichaHTML(k) {
  const c = CARTAS[k];
  const nv = S && S.rede ? 1 : nivelDe(k);
  let s = '<h3>' + c.nome + (nv > 1 ? ' · nível ' + nv : '') + '</h3><div class="linha">' + gl(c.el) + '<span>' + EL[c.el] + '</span><span>·</span><span>' + c.papel + '</span><span>·</span><span>custa ' + c.custo + '</span></div><p>' + c.desc + '</p><dl>';
  const linha = (a, b) => { s += '<dt>' + a + '</dt><dd>' + b + '</dd>'; };
  if (!c.feitico) linha('Vida', c.hp + (c.qtd > 1 ? ' cada, ' + c.qtd + ' feras' : ''));
  linha(c.curaArea ? 'Cura' : 'Dano', c.curaArea ? String(c.curaArea) : c.gera ? 'Não ataca' : c.feitico ? String(c.dano) : c.dano + ' a cada ' + String(c.cad).replace('.', ',') + ' s');
  linha('Alcance', alcDe(c));
  if (!c.feitico) linha('Velocidade', velDe(c));
  linha('Atinge', alvosDe(c));
  linha('Forte contra', gl(FORTE[c.el]) + ' ' + EL[FORTE[c.el]]);
  linha('Fraco contra', gl(FRACO[c.el]) + ' ' + EL[FRACO[c.el]]);
  return s + '</dl>';
}
function pintaFoco() {
  const jogando = S && !S.demo;
  const k = jogando && sobreI != null ? S.maos[0].mao[sobreI] : (jogando && sel != null ? S.maos[0].mao[sel] : null);
  if (cache.foco === k) return;
  cache.foco = k;
  const f = $('foco');
  if (!k) { f.style.removeProperty('--el'); f.innerHTML = '<p class="vazio">Passe o mouse numa carta para ver os detalhes.</p>'; return; }
  f.style.setProperty('--el', COR[CARTAS[k].el]); f.innerHTML = fichaHTML(k);
}

/* ---------- Placar: só mexe na página quando o valor muda ---------- */
function poe(id, valor) { if (cache[id] === valor) return; cache[id] = valor; $(id).textContent = valor; }
function hud() {
  const aDois = !!S.rede; if (cache.aDois !== aDois) { cache.aDois = aDois; $('jogo').classList.toggle('a-dois', aDois); }
  const p = pontos();
  poe('ptsVoce', String(p[0])); poe('ptsRival', String(p[1]));
  poe('tempo', relogio(S.resta));
  poe('nomeRival', S.rede ? (R.nomeDele || 'Amigo') : (S.rival ? S.rival.nome : 'Rival'));
  const cls = (S.fase === 'partida' ? '' : 'alta') + (!S.demo && !S.fim && S.resta <= 10 ? ' fim' : '');
  if (cache.tempoCls !== cls) { cache.tempoCls = cls; $('tempo').className = cls.trim(); }
  if (cache.mare !== S.mare.atual) { cache.mare = S.mare.atual; $('mareChip').innerHTML = gl(S.mare.atual) + EL[S.mare.atual]; $('mare').style.setProperty('--el', COR[S.mare.atual]); }
  poe('mareProx', EL[S.mare.prox]);
  $('mareBarra').style.transform = 'scaleX(' + clamp(S.mare.t / T_MARE, 0, 1).toFixed(3) + ')';
  const e = S.ess[0];
  poe('essNum', String(Math.floor(e)));
  const segs = $('segs').children;
  for (let i = 0; i < 10; i++) { const w = Math.round(clamp(e - i, 0, 1) * 100) + '%'; if (segs[i].firstChild.style.width !== w) segs[i].firstChild.style.width = w; }
  const cartas = $('mao').children;
  for (let i = 0; i < cartas.length; i++) {
    cartas[i].classList.toggle('cara', S.demo || e < CARTAS[S.maos[0].mao[i]].custo);
    cartas[i].classList.toggle('sel', sel === i && !S.demo);
  }
  const feed = S.feed && !S.demo ? S.feed.chave : '';
  if (cache.feed !== feed) { cache.feed = feed; $('feed').innerHTML = feed ? (S.rede ? (R.nomeDele || 'Amigo') : (S.rival ? S.rival.nome : 'Rival')) + ' jogou <b>' + CARTAS[feed].nome + '</b>' : ''; }
  const mirando = sel != null && !S.demo && !S.fim;
  if (cache.mirando !== mirando) { cache.mirando = mirando; cv.classList.toggle('mirando', mirando); }
}

/* ---------- Guia ---------- */
function rodaSVG(id) {
  const R = 70, cx = 100, cy = 102;
  const pts = CICLO.map((e, i) => { const a = -Math.PI / 2 + i * 2 * Math.PI / 5; return { e, x: cx + R * Math.cos(a), y: cy + R * Math.sin(a) }; });
  let s = '<svg viewBox="0 0 200 204" class="roda" role="img" aria-label="Roda dos elementos: Fogo vence Planta, Planta vence Pedra, Pedra vence Elétrico, Elétrico vence Água, Água vence Fogo">';
  s += '<defs><marker id="' + id + '" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto"><path d="M0 0L10 5L0 10z" fill="currentColor"/></marker></defs>';
  pts.forEach((p, i) => { const q = pts[(i + 1) % 5], dx = q.x - p.x, dy = q.y - p.y, L = Math.hypot(dx, dy), ux = dx / L, uy = dy / L; s += '<line x1="' + (p.x + ux * 28).toFixed(1) + '" y1="' + (p.y + uy * 28).toFixed(1) + '" x2="' + (q.x - ux * 30).toFixed(1) + '" y2="' + (q.y - uy * 30).toFixed(1) + '" stroke="currentColor" stroke-width="2.4" marker-end="url(#' + id + ')" opacity=".6"/>'; });
  pts.forEach(p => { s += '<circle cx="' + p.x.toFixed(1) + '" cy="' + p.y.toFixed(1) + '" r="25" fill="' + COR[p.e] + '"/><text x="' + p.x.toFixed(1) + '" y="' + (p.y + 4).toFixed(1) + '" text-anchor="middle" font-size="11.5" font-weight="800" fill="#10201d" font-family="Alegreya Sans, Segoe UI, sans-serif">' + EL[p.e] + '</text>'; });
  return s + '</svg>';
}
function guiaHTML(id) {
  let s = '<h2 class="guia-t">Roda dos elementos</h2>' + rodaSVG(id) +
    '<p>Cada elemento bate 50% mais forte no seguinte da roda e apanha do anterior. Com uma carta escolhida, uma seta para cima marca os rivais em que ela bate forte e uma seta para baixo os que resistem.</p>' +
    '<h2 class="guia-t">Maré</h2><p>A cada 25 segundos o cristal do meio troca de elemento. As feras daquele elemento andam 25% mais rápido e batem 20% mais forte.</p>' +
    '<h2 class="guia-t">Totem caído</h2><p>Derrubar um totem abre aquele flanco: você passa a chamar feras do outro lado da fenda.</p>' +
    '<h2 class="guia-t">Último minuto</h2><p>A essência enche em dobro e nasce uma ponte de raízes no centro, direto para o Coração.</p>' +
    '<h2 class="guia-t">As cartas</h2><ul class="lista">';
  for (const k of TODAS) { const c = CARTAS[k]; s += '<li style="--el:' + COR[c.el] + '"><span class="gema">' + c.custo + '</span><span><b>' + c.nome + '</b> · ' + gl(c.el) + ' ' + EL[c.el] + ' · ' + c.papel + '<small>' + c.desc + '</small></span></li>'; }
  return s + '</ul>';
}

/* ---------- Montagem do baralho ---------- */
function renderMonta() {
  const cx = $('monta');
  cx.innerHTML = '';
  for (const k of TODAS) {
    const c = CARTAS[k], b = document.createElement('button');
    b.type = 'button'; b.className = 'ficha'; b.dataset.k = k; b.style.setProperty('--el', COR[c.el]);
    b.innerHTML = '<canvas width="120" height="120"></canvas><span class="custo">' + c.custo + '</span><span class="nivel"></span><span class="tranca"></span><span class="nome">' + c.nome + '</span>';
    cx.appendChild(b);
    pintaArte(b.querySelector('canvas'), k);
  }
  pintaMonta();
}
function pintaMonta() {
  const b = prefs.baralho, n = b.length;
  for (const f of $('monta').children) {
    const dentro = b.includes(f.dataset.k), c = CARTAS[f.dataset.k];
    f.dataset.nv = nivelDe(f.dataset.k);
    const tranc = !cartaLiberada(f.dataset.k); f.classList.toggle('trancada', tranc); f.querySelector('.tranca').textContent = tranc ? '🔒 ' + LIGAS[c.liga][1] : '';
    f.setAttribute('aria-pressed', String(dentro));
    const nv = nivelDe(f.dataset.k), custo = custoNivel(f.dataset.k), sp = f.querySelector('.nivel');
    sp.textContent = modoMelhora ? (custo == null ? 'máx' : '◆ ' + custo) : (nv > 1 ? 'Nv ' + nv : '');
    f.classList.toggle('pode', modoMelhora && custo != null && prefs.moedas >= custo);
    f.classList.toggle('naopode', modoMelhora && (custo == null || prefs.moedas < custo));
    f.setAttribute('aria-label', c.nome + ', ' + EL[c.el] + ', custa ' + c.custo + (dentro ? ', no baralho' : ', fora do baralho'));
  }
  const media = n ? b.reduce((s, k) => s + CARTAS[k].custo, 0) / n : 0;
  $('montaConta').textContent = n + ' de 8 cartas' + (n ? ' · custo médio ' + media.toFixed(1).replace('.', ',') : '');
  const cs = b.map(k => CARTAS[k]);
  let aviso = '';
  if (n === 8) {
    if (!cs.some(c => c.ar)) aviso = 'Nenhuma carta sua acerta quem voa.';
    else if (!cs.some(c => c.soEstr)) aviso = 'Falta uma fera que vá direto nos totens, como a Javabrasa ou o Pedregão.';
    else if (media > 3.9) aviso = 'Baralho caro: você vai jogar poucas cartas por minuto.';
  }
  $('montaAviso').textContent = modoMelhora ? '' : aviso;
  $('moedas').textContent = '◆ ' + prefs.moedas + ' moedas';
  $('btMelhorar').textContent = modoMelhora ? 'Voltar ao baralho' : 'Melhorar cartas';
  $('btMelhorar').setAttribute('aria-pressed', String(modoMelhora));
  const bt = $('btComecar');
  bt.disabled = n !== 8;
  bt.textContent = n === 8 ? 'Começar partida' : (n === 7 ? 'Falta 1 carta' : 'Faltam ' + (8 - n) + ' cartas');
}
let modoMelhora = false;
function melhora(k) {
  const c = CARTAS[k], custo = custoNivel(k);
  if (custo == null) { $('montaInfo').textContent = c.nome + ' já está no nível máximo.'; return; }
  if (prefs.moedas < custo) { $('montaInfo').textContent = 'Faltam ' + (custo - prefs.moedas) + ' moedas para melhorar ' + c.nome + '. Jogue partidas para ganhar mais.'; som('nega'); return; }
  prefs.moedas -= custo; prefs.niveis[k] = nivelDe(k) + 1; salvaPrefs(); som('moeda');
  pintaMonta(); infoMonta(k);
}
function infoMonta(k) {
  const c = CARTAS[k];
  if (modoMelhora) { const nv = nivelDe(k), custo = custoNivel(k); $('montaInfo').innerHTML = '<b>' + c.nome + '</b> · nível ' + nv + ' (' + (nv > 1 ? '+' + Math.round((nv - 1) * NIVEL_GANHO * 100) + '% de vida e dano' : 'sem bônus') + '). ' + (custo == null ? 'Nível máximo.' : 'Clique para subir ao nível ' + (nv + 1) + ' por ' + custo + ' moedas.'); return; }
  $('montaInfo').innerHTML = '<b>' + c.nome + '</b> · ' + gl(c.el) + ' ' + EL[c.el] + ' · ' + c.papel + ' · custa ' + c.custo + '. ' + c.desc;
}
function trocaNoBaralho(k) {
  if (!cartaLiberada(k)) { $('montaInfo').textContent = CARTAS[k].nome + ' se libera ao chegar na Liga ' + LIGAS[CARTAS[k].liga][1] + ' (' + LIGAS[CARTAS[k].liga][0] + ' troféus).'; som('nega'); return; }
  const i = prefs.baralho.indexOf(k);
  if (i >= 0) prefs.baralho.splice(i, 1);
  else if (prefs.baralho.length >= 8) { $('montaInfo').textContent = 'O baralho já tem 8 cartas. Tire uma para trocar.'; return; }
  else prefs.baralho.push(k);
  infoMonta(k); salvaPrefs(); pintaMonta();
}

$('apelido').addEventListener('input', e => { prefs.nome = limpaNome(e.target.value); salvaPrefs(); });

/* ---------- Missões do dia ---------- */
function renderMissoes() {
  const l = missoesDoDia();
  $('missoes').innerHTML = '<span class="rot">Missões de hoje · ' + MISSAO_PREMIO + ' moedas cada</span>' + l.map(m => {
    const M = MISSOES[m.k];
    return '<div class="missao' + (m.ok ? ' ok' : '') + '"><span>' + (m.ok ? '✓ ' : '') + M.txt(m) + '</span><b>' + m.prog + '/' + M.meta + '</b><i style="--p:' + (m.prog / M.meta).toFixed(3) + '"></i></div>';
  }).join('');
}

/* ---------- Reações durante a partida ---------- */
let tReacao = 0;
function reage(i) {
  if (!S || S.demo || S.fim || S.contagem > 0 || performance.now() < tReacao) return;
  tReacao = performance.now() + 1500;
  balao(0, REACOES[i]);
  if (S.rede) redeEnvia({ t: 'r', i });
  else if (Math.random() < 0.5) { const essa = S; setTimeout(() => { if (S === essa && !S.fim) balao(1, REACOES[Math.floor(Math.random() * REACOES.length)]); }, 900); }
}
$('reacoes').addEventListener('click', e => { const b = e.target.closest('button'); if (b) reage(Number(b.dataset.i)); });

/* ---------- Baú da vitória ---------- */
let bau = null;
function pintaBau() {
  const c = $('bau'), g = c.getContext('2d'), w = c.width, h = c.height, agora = performance.now() / 1000, d = bau.t0 ? agora - bau.t0 : 0;
  let treme = 0, abre = 0;
  if (bau.fase === 'treme') {
    treme = Math.sin(d * 55) * 5 * Math.min(1, d * 2.5);
    if (d > 0.75) {
      bau.fase = 'aberto'; bau.t0 = agora; prefs.moedas += bau.bonus; salvaPrefs(); som('moeda');
      $('btBau').hidden = true; $('fimMoedas').textContent += ' Baú: +' + bau.bonus + ' moedas.';
    }
  }
  if (bau.fase === 'aberto') abre = Math.min(1, d * 4);
  const pula = bau.fase === 'fechado' ? Math.abs(Math.sin(agora * 2.6)) * -6 : 0;
  const cx = w / 2 + treme, cy = h * 0.68 + pula, bw = 120, bh = 60, topo = cy - bh / 2;
  g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, w, h);
  const luz = g.createRadialGradient(cx, topo, 4, cx, topo, 120);
  luz.addColorStop(0, 'rgba(255,224,77,' + (0.22 + 0.55 * abre) + ')'); luz.addColorStop(1, 'rgba(255,224,77,0)');
  g.fillStyle = luz; g.fillRect(0, 0, w, h);
  if (abre > 0) {
    g.save(); g.translate(cx, topo); g.rotate(agora * 0.6); g.fillStyle = 'rgba(255,240,180,' + 0.22 * abre + ')';
    for (let i = 0; i < 12; i++) { g.rotate(0.5236); g.beginPath(); g.moveTo(0, 0); g.lineTo(-10, -140); g.lineTo(10, -140); g.closePath(); g.fill(); }
    g.restore();
  }
  g.fillStyle = 'rgba(0,0,0,.35)'; g.beginPath(); g.ellipse(w / 2, h * 0.68 + bh / 2 + 6, bw * 0.55, 9, 0, 0, 6.3); g.fill();
  if (abre > 0) { g.fillStyle = '#ffe9a0'; g.beginPath(); g.ellipse(cx, topo, bw / 2 - 4, 9 * abre, 0, 0, 6.3); g.fill(); }
  g.fillStyle = '#7a4a26'; g.beginPath(); g.roundRect(cx - bw / 2, topo, bw, bh, 6); g.fill();
  g.fillStyle = '#5e3719'; for (const y of [0.33, 0.66]) g.fillRect(cx - bw / 2 + 4, topo + bh * y, bw - 8, 3);
  g.fillStyle = '#f2c14e'; for (const x of [-bw / 2 + 12, bw / 2 - 22]) g.fillRect(cx + x, topo, 10, bh);
  g.fillStyle = '#c9952c'; for (const x of [-bw / 2 + 12, bw / 2 - 22]) g.fillRect(cx + x + 7, topo, 3, bh);
  if (bau.fase !== 'aberto') { g.fillStyle = '#f2c14e'; g.beginPath(); g.roundRect(cx - 10, topo - 6, 20, 24, 4); g.fill(); g.fillStyle = '#3a2410'; g.beginPath(); g.arc(cx, topo + 4, 3.5, 0, 6.3); g.fill(); g.fillRect(cx - 1.5, topo + 4, 3, 8); }
  g.save(); g.translate(cx, topo - abre * 26); g.scale(1, 1 - abre * 0.55);
  g.fillStyle = '#8a5530'; g.beginPath(); g.ellipse(0, 0, bw / 2 + 4, 30, 0, Math.PI, 0); g.closePath(); g.fill();
  g.fillStyle = 'rgba(255,255,255,.14)'; g.beginPath(); g.ellipse(-18, -18, 26, 7, -0.2, 0, 6.3); g.fill();
  g.fillStyle = '#f2c14e'; for (const x of [-bw / 2 + 12, bw / 2 - 22]) g.fillRect(x, -28, 10, 28);
  g.fillRect(-bw / 2 - 4, -4, bw + 8, 6);
  g.restore();
  if (bau.fase === 'aberto') for (let i = 0; i < 16; i++) {
    const tt = d - i * 0.04; if (tt <= 0 || tt > 1.6) continue;
    const x = cx + Math.sin(i * 2.3) * (25 + i * 4) * Math.min(1, tt * 2), y = topo - 150 * tt + 170 * tt * tt, gira = Math.abs(Math.cos(tt * 12 + i));
    g.fillStyle = '#ffd94a'; g.strokeStyle = '#b8860b'; g.lineWidth = 2;
    g.beginPath(); g.ellipse(x, y, 8 * gira + 1.5, 8, 0, 0, 6.3); g.fill(); g.stroke();
  }
  if (bau.fase === 'aberto' && d > 0.3) {
    g.globalAlpha = Math.min(1, (d - 0.3) * 3); g.fillStyle = '#ffe04d'; g.strokeStyle = 'rgba(6,14,15,.85)'; g.lineWidth = 5; g.lineJoin = 'round';
    g.font = '900 30px ' + FD; g.textAlign = 'center'; g.textBaseline = 'middle';
    g.strokeText('+' + bau.bonus, cx, 26); g.fillText('+' + bau.bonus, cx, 26); g.globalAlpha = 1;
  }
}
$('btBau').addEventListener('click', () => { if (bau && bau.fase === 'fechado') { bau.fase = 'treme'; bau.t0 = performance.now() / 1000; som('clique'); } });

/* ---------- Escolha do rival ---------- */
function renderRivais() {
  const cx = $('rivais');
  for (const l of [...cx.querySelectorAll('label')]) l.remove();
  RIVAIS.forEach((r, i) => {
    const livre = rivalLiberado(i), l = document.createElement('label');
    l.innerHTML = '<input type="radio" name="rival" value="' + r.id + '"' + (livre ? '' : ' disabled') + (prefs.rival === r.id ? ' checked' : '') + '><span><canvas width="72" height="72" aria-hidden="true"></canvas>' + r.nome + (prefs.venceu[r.id] ? ' ✓' : '') + '</span>';
    pintaArte(l.querySelector('canvas'), r.baralho[0]);
    l.querySelector('input').addEventListener('change', () => { prefs.rival = r.id; prefs.dif = r.dif; salvaPrefs(); infoRival(); });
    cx.appendChild(l);
  });
  infoRival();
}
function infoRival() {
  const r = rivalDe(prefs.rival), i = RIVAIS.indexOf(r), prox = RIVAIS.find((x, j) => !rivalLiberado(j));
  $('rivalInfo').innerHTML = '<b>' + r.nome + ', ' + r.titulo + '</b> · ' + DIFS[r.dif].nome + ' · ' + TEMAS[r.tema].nome + '. ' + r.fala + (prox ? ' Vença os anteriores para liberar ' + prox.nome + '.' : '');
}

/* ---------- Telas: uma pilha. Só a de cima recebe cliques e teclas, e a partida para enquanto houver alguma aberta. ---------- */
const VEUS = ['veuInicio', 'veuFim', 'veuPausa', 'veuGuia', 'veuSala'];
const pilha = [];
function topo() { return pilha.length ? pilha[pilha.length - 1].id : null; }
function atualizaPilha() {
  const t = topo();
  for (const id of VEUS) { const v = $(id); v.hidden = !pilha.some(p => p.id === id); v.inert = id !== t; }
  $('jogo').inert = pilha.length > 0;
  if (S && !S.demo && !S.fim) S.pausa = pilha.length > 0;
}
function abre(id, foco) {
  if (pilha.some(p => p.id === id)) return;
  pilha.push({ id, foco, volta: document.activeElement });
  atualizaPilha();
  $(foco).focus();
}
function fecha() {
  const p = pilha.pop();
  if (!p) return;
  atualizaPilha();
  if (pilha.length) $(pilha[pilha.length - 1].foco).focus();
  else if (p.volta && p.volta.focus && document.body.contains(p.volta)) p.volta.focus();
}
function fechaTudo() { pilha.length = 0; atualizaPilha(); }

function historico() {
  const l = LIGAS[ligaDe(prefs.trofeus)];
  $('liga').textContent = '▲ ' + prefs.trofeus + ' · Liga ' + l[1]; $('liga').style.setProperty('--liga', l[2]);
  const n = prefs.v + prefs.d + prefs.e;
  $('historico').textContent = n ? prefs.v + ' vitórias · ' + prefs.d + ' derrotas' + (prefs.e ? ' · ' + prefs.e + ' empates' : '') : '';
}
function comeca() {
  if (!baralhoValido(prefs.baralho)) return;
  redeFecha();
  ligaSom(); fechaTudo();
  novaPartida();
  som('tic');
  if (document.activeElement && document.activeElement.blur) document.activeElement.blur();
}
function abreInicio() {
  redeFecha();
  fechaTudo(); historico(); pintaMonta(); renderRivais(); renderMissoes();
  novaPartida({ demo: true });
  abre('veuInicio', prefs.baralho.length === 8 ? 'btComecar' : 'btPadrao');
}
function pausa(liga) {
  if (!S || S.demo || S.fim) return;
  $('pausaTitulo').textContent = S.rede ? 'A partida a dois não pausa' : 'Partida em pausa';
  $('btRecomecar').hidden = !!S.rede;
  if (liga) abre('veuPausa', 'btVoltar'); else if (topo() === 'veuPausa') fecha();
}
function dicaFim(v) {
  const st = S.stats, meu = S.baralhos[0].map(k => CARTAS[k]), dele = S.baralhos[1].map(k => CARTAS[k]);
  if (v === 0) {
    if (prefs.seq >= 2) return 'Sequência de ' + prefs.seq + ' vitórias.' + (prefs.dif !== 'dificil' ? ' Que tal subir a dificuldade?' : '');
    if (S.liberou) return 'Você liberou um rival novo: ' + S.liberou.nome + ', ' + S.liberou.titulo + '.';
    return prefs.dif === 'dificil' ? 'Você venceu o rival mais forte.' : 'Tente o próximo rival.';
  }
  if (st.cartas[0] < st.cartas[1] * 0.75) return 'O rival jogou ' + st.cartas[1] + ' cartas e você ' + st.cartas[0] + '. Essência parada no 10 é essência perdida.';
  if (dele.some(c => c.voa || c.gera) && !meu.some(c => c.ar)) return 'O rival tinha voadores e seu baralho não acerta o ar. Leve a Coralina, a Orvalha, o Zunivolt ou o Espinheiro.';
  if (st.danoEstr[0] < 400) return 'Quase nenhum dano chegou aos totens. Ponha um tanque na frente e uma atiradora atrás.';
  return 'Olhe a maré no placar: a fera do elemento da vez anda e bate mais.';
}
function mostraFim() {
  const f = S.fim, p = pontos();
  const fora = { saiu: 'O outro jogador saiu ou a ligação caiu.', dessinc: 'As duas telas ficaram diferentes e a partida foi encerrada. Avise quem fez o jogo.' }[f.motivo];
  $('btDeNovo').textContent = S.rede && !R.ligado ? 'Jogar contra o computador' : 'Jogar de novo';
  $('veuFim').dataset.res = fora || f.vencedor < 0 ? 'empate' : (f.vencedor === 0 ? 'vitoria' : 'derrota');
  $('fimTitulo').textContent = fora ? 'Partida encerrada' : f.vencedor === 0 ? 'Vitória' : (f.vencedor === 1 ? 'Derrota' : 'Empate');
  const textos = {
    coracao: ['Você derrubou o Coração do rival.', 'O rival derrubou o seu Coração.'],
    tempo: ['O tempo acabou e você derrubou mais totens.', 'O tempo acabou e o rival derrubou mais totens.'],
    folego: ['Você derrubou um totem no último fôlego.', 'O rival derrubou um totem no último fôlego.'],
    vida: ['Ninguém caiu no último fôlego, mas seus totens ficaram mais inteiros.', 'Ninguém caiu no último fôlego, mas os totens do rival ficaram mais inteiros.']
  };
  $('fimTexto').textContent = fora ? fora : f.vencedor < 0 ? 'Os dois lados terminaram iguais.' : textos[f.motivo][f.vencedor];
  $('fimPlacar').textContent = p[0] + ' × ' + p[1];
  $('fimTempo').textContent = relogio(S.t);
  $('fimCartas').textContent = String(S.stats.cartas[0]);
  $('fimDano').textContent = String(Math.round(S.stats.danoEstr[0]));
  $('fimDica').textContent = S.rede ? '' : dicaFim(f.vencedor);
  $('fimMoedas').textContent = (S.ganhou ? '◆ Você ganhou ' + S.ganhou + ' moedas. Agora tem ' + prefs.moedas + '.' : '') + (S.cumpridas && S.cumpridas.length ? ' Missão cumprida: ' + S.cumpridas.join(', ') + ' (+' + MISSAO_PREMIO * S.cumpridas.length + ').' : '');
  $('fimTrofeus').textContent = fora || S.trofeus == null ? '' : '▲ ' + (S.trofeus >= 0 ? '+' : '') + S.trofeus + ' troféus · ' + prefs.trofeus + ' no total · Liga ' + LIGAS[ligaDe(prefs.trofeus)][1] + (S.subiu ? '. Você subiu para a Liga ' + S.subiu + '! (+100 moedas)' : '') + (S.novas && S.novas.length ? ' Fera nova liberada: ' + S.novas.join(', ') + '!' : '');
  $('fimTrofeus').classList.toggle('subiu', !!S.subiu);
  if (S.subiu) setTimeout(() => som('liga'), 900); else if (S.cumpridas && S.cumpridas.length) setTimeout(() => som('moeda'), 900);
  bau = !fora && f.vencedor === 0 ? { fase: 'fechado', bonus: 20 + Math.floor(Math.random() * 41), t0: 0 } : null;
  $('bauBox').hidden = !bau; $('btBau').hidden = false;
  sel = null; pintaFoco();
  abre('veuFim', 'btDeNovo');
}

/* ---------- Áudio e tela cheia ---------- */
function pintaSom() {
  const n = prefs.audio, longo = ['Mudo', 'Só sons', 'Som e música'][n];
  $('btSom').innerHTML = '<span class="longo">' + longo + '</span><span class="curto" aria-hidden="true">' + ['Mudo', 'Sons', 'Som'][n] + '</span>';
  $('btSom').setAttribute('aria-label', 'Áudio: ' + longo + '. Clique para mudar.');
}
function trocaAudio() { prefs.audio = (prefs.audio + 2) % 3; salvaPrefs(); pintaSom(); ligaSom(); aplicaAudio(); }
function telaCheia() {
  try {
    if (document.fullscreenElement) document.exitFullscreen();
    else { const r = document.documentElement.requestFullscreen(); if (r && r.catch) r.catch(() => {}); }
  } catch (err) { /* o navegador não deixou */ }
}

/* ---------- Entradas ---------- */
function emJogo() { return !!S && !S.demo && !S.fim && !S.pausa; }
// No toque o dedo tapa o ponto: ao arrastar, a fera fica um pouco acima da ponta do dedo.
function mundo(e, arrastando) { const r = cv.getBoundingClientRect(); const x = (e.clientX - r.left) / r.width * W, y = (e.clientY - r.top) / r.height * H - (arrastando && e.pointerType === 'touch' ? 1.6 : 0); return { x, y, dentro: x >= 0 && x <= W && y >= 0 && y <= H }; }
function escolhe(i) {
  if (!emJogo()) return;
  if (sel !== i && i != null) som('clique');
  sel = i;
  if (i != null) dica('escolheu');
  pintaFoco();
}
function tentaJogar(i, x, y) {
  if (!emJogo() || i == null || S.contagem > 0) return false;
  const chave = S.maos[0].mao[i], c = CARTAS[chave];
  if (S.ess[0] < c.custo) {
    texto(x, y - 0.8, 'Falta essência', '#ff9a9a'); som('nega');
    const e = $('ess'); e.classList.remove('falta'); void e.offsetWidth; e.classList.add('falta');
    return false;
  }
  if (!podeColocar(0, chave, x, y)) { texto(x, y - 0.8, y < FY1 + 0.4 ? 'Só no seu lado' : 'Aqui não cabe', '#ff9a9a'); som('nega'); return false; }
  if (S.rede) redePede(i, chave, x, y); else jogaCarta(0, i, x, y);
  sel = null; pintaFoco();
  return true;
}
$('mao').addEventListener('pointerdown', e => {
  const b = e.target.closest('.carta');
  if (!b || !emJogo() || e.button > 0) return;
  e.preventDefault();
  arr = { id: e.pointerId, x0: e.clientX, y0: e.clientY, moveu: false, antes: sel };
  escolhe(Number(b.dataset.i));
});
addEventListener('pointermove', e => {
  if (!arr || e.pointerId !== arr.id) return;
  if (Math.hypot(e.clientX - arr.x0, e.clientY - arr.y0) > 10) arr.moveu = true;
  if (arr.moveu) { const m = mundo(e, true); ponteiro = m.dentro ? m : null; mostraFantasma(e, !m.dentro); }
});
addEventListener('pointerup', e => {
  if (!arr || e.pointerId !== arr.id) return;
  const a = arr; arr = null;
  mostraFantasma(null);
  if (a.moveu) { const m = mundo(e, true); if (TOQUE) ponteiro = null; if (m.dentro) tentaJogar(sel, m.x, m.y); }
  else if (a.antes === sel) { sel = null; pintaFoco(); }          // clicar de novo na mesma carta solta ela
});
addEventListener('pointercancel', () => { arr = null; mostraFantasma(null); });
// Carta que acompanha o dedo ou o mouse enquanto é arrastada, até entrar no vale (lá aparece a própria fera).
function mostraFantasma(e, ver) {
  const f = $('fantasma');
  if (!e || !ver || sel == null) { f.hidden = true; return; }
  const k = S.maos[0].mao[sel];
  if (f.dataset.k !== k) { f.dataset.k = k; pintaArte(f.querySelector('canvas'), k); f.style.setProperty('--el', COR[CARTAS[k].el]); }
  f.hidden = false; f.style.transform = 'translate(' + (e.clientX - 40) + 'px,' + (e.clientY - 90) + 'px)';
}
$('mao').addEventListener('pointerover', e => { const b = e.target.closest('.carta'); if (b && e.pointerType === 'mouse') { sobreI = Number(b.dataset.i); pintaFoco(); } });
$('mao').addEventListener('pointerout', e => { const b = e.target.closest('.carta'); if (b && !b.contains(e.relatedTarget)) { sobreI = null; pintaFoco(); } });
cv.addEventListener('pointermove', e => { if (!arr) ponteiro = mundo(e); });
cv.addEventListener('pointerleave', () => { if (!arr) ponteiro = null; });
cv.addEventListener('pointerdown', e => {
  if (e.button > 0 || sel == null || arr || !emJogo()) return;
  e.preventDefault();
  const m = mundo(e); ponteiro = m;
  tentaJogar(sel, m.x, m.y);
});
$('jogo').addEventListener('contextmenu', e => { e.preventDefault(); if (sel != null) { sel = null; pintaFoco(); } });
addEventListener('keydown', e => {
  if (e.ctrlKey || e.altKey || e.metaKey || !S) return;
  if (e.target && e.target.closest && e.target.closest('input, textarea')) return;      // digitando um nome ou código
  const k = e.key;
  if (k === 'Escape') {
    if (pilha.length) { if (topo() === 'veuGuia' || topo() === 'veuPausa') fecha(); return; }
    if (sel != null) { sel = null; pintaFoco(); } else pausa(true);
    return;
  }
  if (k === 'm' || k === 'M') { trocaAudio(); return; }
  if (k === 'f' || k === 'F') { telaCheia(); return; }
  if (pilha.length) { if ((k === 'p' || k === 'P') && topo() === 'veuPausa') fecha(); return; }
  if (!emJogo()) return;
  if (k >= '1' && k <= '4') { const i = Number(k) - 1; if (sel === i) { sel = null; pintaFoco(); } else escolhe(i); }
  else if (k === ' ' || k === 'p' || k === 'P') { e.preventDefault(); pausa(true); }
});
$('monta').addEventListener('click', e => { const b = e.target.closest('.ficha'); if (b) { if (modoMelhora) melhora(b.dataset.k); else trocaNoBaralho(b.dataset.k); } });
$('btMelhorar').addEventListener('click', () => { modoMelhora = !modoMelhora; pintaMonta(); $('montaInfo').textContent = modoMelhora ? 'Clique numa carta para subir o nível dela. Os níveis valem contra o computador; contra um amigo todas jogam no nível 1.' : 'Clique numa carta para colocar ou tirar do baralho.'; });
$('monta').addEventListener('pointerover', e => { const b = e.target.closest('.ficha'); if (b) infoMonta(b.dataset.k); });
$('monta').addEventListener('focusin', e => { const b = e.target.closest('.ficha'); if (b) infoMonta(b.dataset.k); });
$('btPadrao').addEventListener('click', () => { prefs.baralho = BARALHO_PADRAO.slice(); salvaPrefs(); pintaMonta(); });
$('btSortear').addEventListener('click', () => { prefs.baralho = baralhoRival(Math.random, TODAS.filter(cartaLiberada)); salvaPrefs(); pintaMonta(); });
$('btComecar').addEventListener('click', comeca);
$('btDeNovo').addEventListener('click', () => { if (S && S.rede && R.ligado) redeDeNovo(); else comeca(); });
$('btRecomecar').addEventListener('click', comeca);
$('btTrocar').addEventListener('click', abreInicio);
$('btSair').addEventListener('click', abreInicio);
$('btPausa').addEventListener('click', () => pausa(true));
$('btVoltar').addEventListener('click', () => pausa(false));
$('btSom').addEventListener('click', trocaAudio);
$('btTela').addEventListener('click', telaCheia);
$('btGuia').addEventListener('click', () => abre('veuGuia', 'btFecharGuia'));
$('btComoJogar').addEventListener('click', () => abre('veuGuia', 'btFecharGuia'));
$('btFecharGuia').addEventListener('click', fecha);
$('opTremor').addEventListener('change', e => { prefs.tremor = e.target.checked; salvaPrefs(); });
document.addEventListener('visibilitychange', () => { if (document.hidden && !(S && S.rede)) pausa(true); });

/* ---------- Laço principal ---------- */
let ult = performance.now(), acum = 0;
function quadro(agora) {
  const dt = Math.min(0.1, Math.max(0, (agora - ult) / 1000)); ult = agora;
  if (!S.pausa || S.rede) {
    if (S.contagem > 0) {
      const antes = Math.ceil(S.contagem);
      S.contagem -= dt;
      if (S.contagem <= 0) { S.contagem = 0; S.vai = 0.7; som('vai'); dica('inicio'); }
      else if (Math.ceil(S.contagem) !== antes) som('tic');
    } else if (S.rede) { if (!S.fim) redeAnda(dt); }
    else if (!S.fim) {
      acum += dt * (S.pare > 0 ? 0.05 : 1);        // golpe grande: o tempo quase para por um instante
      while (acum >= PASSO) { passo(PASSO); acum -= PASSO; if (S.fim) break; }
    }
    efeitos(dt);
  }
  desenha(agora / 1000); hud();
  if (bau && topo() === 'veuFim') pintaBau();
  requestAnimationFrame(quadro);
}

/* ---------- Partida ---------- */
function inicia(salvo) {
  lePrefs(salvo);
  for (let i = 0; i < 10; i++) { const s = document.createElement('span'); s.appendChild(document.createElement('i')); $('segs').appendChild(s); }
  $('guia').innerHTML = guiaHTML('setaA');
  $('guiaCorpo').innerHTML = guiaHTML('setaB');
  renderRivais();
  $('opTremor').checked = !!prefs.tremor;
  if (!document.fullscreenEnabled) $('btTela').style.display = 'none';
  pintaSom(); historico(); renderMonta(); pintaHeroi(); renderMissoes();
  REACOES.forEach((r, i) => { const b = document.createElement('button'); b.type = 'button'; b.textContent = r; b.dataset.i = i; $('reacoes').appendChild(b); });
  novaPartida({ demo: true });
  pilha.push({ id: 'veuInicio', foco: 'btComecar', volta: null });
  atualizaPilha();
  ajusta();
  new ResizeObserver(ajusta).observe($('palco'));
  requestAnimationFrame(quadro);
}
// Para testes: ver o estado, adiantar o relógio e rodar partidas inteiras pelo console.
window.wee = {
  estado: () => S, prefs, rede: R, jogar: tentaJogar, escolhe, simula, comeca,
  avanca(seg) { S.contagem = 0; for (let i = 0; i < seg / PASSO && !S.fim; i++) passo(PASSO); return S.fim; }
};
const quente = window.claude && window.claude.hot;
if (quente && quente.snapshot) quente.snapshot(() => prefs);
if (quente && quente.ready) quente.ready(inicia); else inicia((quente && quente.data) || null);
