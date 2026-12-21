'use strict';
/* Wee Beasts · dois jogadores.
   Os dois navegadores rodam a mesma partida, com a mesma semente, e trocam só as jogadas (nunca o estado).
   A partida anda em turnos de TURNO passos; cada jogada é marcada para ATRASO turnos à frente, e um turno só roda
   quando as jogadas dos dois lados para ele já chegaram. De tempos em tempos os dois comparam um resumo do estado.
   Quem cria a sala é o lado 0. Quem entra é o lado 1 e vê o vale espelhado, para também jogar na parte de baixo.
   Tudo o que chega do outro jogador é conferido antes de usar. */

const TURNO = 3, ATRASO = 2;
const GELO = { iceServers: [{ urls: 'stun:stun.l.google.com:19302' }] };
const R = { canal: null, pc: null, bc: null, par: null, anfitriao: false, ligado: false, n: 0, baralhoDele: null,
  tick: 0, pend: [], meus: {}, deles: {}, hMeu: {}, hDele: {}, espera: 0, deNovo: [false, false] };

function redeLimpa() { R.tick = 0; R.pend = []; R.meus = {}; R.deles = {}; R.hMeu = {}; R.hDele = {}; R.espera = 0; R.deNovo = [false, false]; }

/* ---------- Visão de quem entrou na sala ---------- */
// Troca os lados e vira o vale de cima para baixo. Aplicar duas vezes devolve tudo ao que era.
function espelha() {
  for (const e of S.estr) { e.y = H - e.y; e.lado = 1 - e.lado; }
  for (const u of S.unid) { u.y = H - u.y; u.py = H - u.py; u.dy = -u.dy; u.ry = -u.ry; u.lado = 1 - u.lado; }
  for (const p of S.projs) { p.y = H - p.y; p.y0 = H - p.y0; p.ay = H - p.ay; p.lado = 1 - p.lado; }
  for (const f of S.feit) { f.y = H - f.y; f.lado = 1 - f.lado; }
  for (const k of ['parts', 'textos', 'aneis', 'fx']) for (const o of S[k]) { o.y = H - o.y; if (o.uy) o.uy = -o.uy; if (o.y2 != null) o.y2 = H - o.y2; }
  for (const a of [S.ess, S.maos, S.baralhos, S.stats.cartas, S.stats.danoEstr, S.stats.uso]) a.reverse();
  if (S.fim && S.fim.vencedor >= 0) S.fim.vencedor = 1 - S.fim.vencedor;
}

/* ---------- Partida sincronizada ---------- */
function redeResumo() {
  let h = S.unid.length * 31 + S.projs.length;
  for (const u of S.unid) h = (h * 33 + Math.round(u.x * 1000) + Math.round(u.y * 1000) * 7 + Math.round(u.hp * 10)) % 2147483647;
  for (const s of S.estr) h = (h * 33 + Math.round(s.hp * 10)) % 2147483647;
  return (h + Math.round(S.ess[0] * 1000) + Math.round(S.ess[1] * 1000) * 3) % 2147483647;
}
function redeConfere(k) {
  if (!(k in R.hMeu) || !(k in R.hDele)) return;
  const igual = R.hMeu[k] === R.hDele[k];
  delete R.hMeu[k]; delete R.hDele[k];
  if (!igual) redeCaiu('dessinc');
}
function redeAplica(lado, j) {
  if (!j || !Number.isInteger(j.i) || j.i < 0 || j.i > 3 || !Number.isFinite(j.x) || !Number.isFinite(j.y)) return;
  const chave = S.maos[lado].mao[j.i], c = CARTAS[chave];
  if (chave !== j.c || S.ess[lado] < c.custo || !podeColocar(lado, chave, j.x, j.y)) { if (lado === EU) S.refazMao = true; return; }
  jogaCarta(lado, j.i, j.x, j.y);
}
// Chamado pela interface, com o lugar na visão de quem joga.
function redePede(i, chave, x, y) {
  R.pend.push({ i, c: chave, x: Math.round(x * 1000) / 1000, y: Math.round((EU ? H - y : y) * 1000) / 1000 });
  anel(x, y, 0.2, 1.1, COR[CARTAS[chave].el], 0.3); som('clique');
}
function redeAnda(dt) {
  acum += dt * (S.pare > 0 ? 0.05 : 1);
  let parou = false;
  if (EU) espelha();
  while (acum >= PASSO && !S.fim) {
    if (R.tick % TURNO === 0) {
      const k = R.tick / TURNO;
      if (!(k + ATRASO in R.meus)) {
        R.meus[k + ATRASO] = R.pend; R.hMeu[k] = redeResumo();
        redeEnvia({ t: 'j', n: R.n, k: k + ATRASO, j: R.pend, hk: k, h: R.hMeu[k] });
        R.pend = [];
        redeConfere(k);
        if (S.fim) break;
      }
      if (k >= ATRASO) {
        if (!(k in R.deles)) { parou = true; break; }
        const js = EU ? [R.deles[k], R.meus[k]] : [R.meus[k], R.deles[k]];
        for (const lado of [0, 1]) for (const j of js[lado]) redeAplica(lado, j);
        delete R.meus[k]; delete R.deles[k];
      }
    }
    passo(PASSO); R.tick++; acum -= PASSO;
  }
  if (EU) espelha();
  if (S.refazMao) { S.refazMao = false; renderMao(); }
  if (!parou) { R.espera = 0; return; }
  acum = Math.min(acum, PASSO); R.espera += dt;
  if (R.espera > 1.2 && !S.aviso) avisa('Esperando o outro jogador', 'A partida continua quando ele voltar', 1.5);
  if (R.espera > 20) { redeCaiu('saiu'); redeFecha(); }
}
// Fim fora das regras: o outro saiu, ou as duas telas ficaram diferentes.
function redeCaiu(motivo) {
  if (!S || !S.rede || S.fim) return;
  S.fim = { vencedor: -1, motivo };
  const essa = S;
  setTimeout(() => { if (S === essa) mostraFim(); }, 700);
}
function redeComeca(semente, baralhos, eu) {
  ligaSom(); fechaTudo(); redeLimpa();
  novaPartida({ rede: true, eu, semente, baralhos, difs: [DIFS.normal, DIFS.normal] });
  if (EU) espelha();
  renderMao();
  $('btDeNovo').textContent = 'Jogar de novo';
  som('tic');
  if (document.activeElement && document.activeElement.blur) document.activeElement.blur();
}
function redeSorteia() {
  const s = (Math.random() * 4294967296) >>> 0;
  R.n++;
  redeEnvia({ t: 'inicio', n: R.n, s, b: prefs.baralho, nome: prefs.nome });
  redeComeca(s, [prefs.baralho.slice(), R.baralhoDele.slice()], 0);
}
function redeDeNovo() {
  R.deNovo[0] = true; redeEnvia({ t: 'denovo' });
  $('btDeNovo').textContent = 'Esperando o outro…';
  if (R.deNovo[1] && R.anfitriao) redeSorteia();
}

/* ---------- Mensagens ---------- */
function baralhoDeFora(b) { return Array.isArray(b) && b.length === 8 && b.every(k => typeof k === 'string' && TODAS.includes(k)) && new Set(b).size === 8; }
function redeEnvia(m) { if (R.canal) try { R.canal.envia(m); } catch (e) { /* a queda aparece pelo fechamento do canal */ } }
function redeRecebe(m) {
  if (!m || typeof m !== 'object' || !R.ligado) return;
  if (m.t === 'ola') {
    if (!R.anfitriao || !baralhoDeFora(m.b)) return;
    if (m.v !== VERSAO) { salaEstado('O outro jogador está com outra versão do jogo. Os dois precisam abrir a mesma.'); return; }
    R.baralhoDele = m.b; R.nomeDele = limpaNome(m.nome) || 'Amigo'; redeSorteia();
  } else if (m.t === 'inicio') {
    if (R.anfitriao || !baralhoDeFora(m.b) || !Number.isInteger(m.s) || !Number.isInteger(m.n)) return;
    R.n = m.n; R.baralhoDele = m.b; R.nomeDele = limpaNome(m.nome) || 'Amigo';
    redeComeca(m.s >>> 0, [m.b.slice(), prefs.baralho.slice()], 1);
  } else if (m.t === 'j') {
    if (!S || !S.rede || m.n !== R.n || !Number.isInteger(m.k) || !Number.isInteger(m.hk) || !Array.isArray(m.j) || m.j.length > 8) return;
    if (!(m.k in R.deles)) R.deles[m.k] = m.j;
    R.hDele[m.hk] = m.h; redeConfere(m.hk);
  } else if (m.t === 'denovo') {
    R.deNovo[1] = true;
    if (R.deNovo[0] && R.anfitriao && S && S.fim) redeSorteia();
  } else if (m.t === 'r') { if (S && S.rede && Number.isInteger(m.i) && REACOES[m.i]) balao(1, REACOES[m.i]); }
  else if (m.t === 'tchau') redePerdeu();
}

/* ---------- Ligação ---------- */
function redeLiga(envia, fecha) {
  R.canal = { envia, fecha }; R.ligado = true;
  salaEstado('Ligado. Começando a partida…');
  if (!R.anfitriao) redeEnvia({ t: 'ola', v: VERSAO, b: prefs.baralho, nome: prefs.nome });
}
function redePerdeu() {
  if (!R.ligado) return;
  redeFecha(true);
  if (S && S.rede && !S.fim) redeCaiu('saiu');
  else if (S && S.rede) $('btDeNovo').textContent = 'Jogar contra o computador';
  salaEstado('A ligação caiu.');
}
function redeFecha(calado) {
  if (R.ligado && !calado) redeEnvia({ t: 'tchau' });
  const c = R.canal, pc = R.pc, bc = R.bc;
  R.canal = null; R.pc = null; R.bc = null; R.par = null; R.ligado = false; R.anfitriao = false;
  try { if (c) c.fecha(); } catch (e) { /* já fechado */ }
  try { if (pc) pc.close(); } catch (e) { /* já fechado */ }
  try { if (bc) bc.close(); } catch (e) { /* já fechado */ }
}
addEventListener('pagehide', () => redeFecha());

// Código de convite: a descrição da ligação, compactada, em letras que dá para colar numa mensagem.
async function comprime(txt) {
  if (!window.CompressionStream) return 'W0' + btoa(txt);
  const buf = await new Response(new Blob([txt]).stream().pipeThrough(new CompressionStream('deflate-raw'))).arrayBuffer();
  let s = ''; for (const b of new Uint8Array(buf)) s += String.fromCharCode(b);
  return 'W1' + btoa(s);
}
async function descomprime(cod) {
  cod = String(cod).replace(/\s+/g, '');
  if (cod.length < 20 || cod.length > 20000 || !/^W[01]/.test(cod)) throw new Error('código');
  const bin = atob(cod.slice(2));
  const txt = cod[1] === '0' ? bin
    : await new Response(new Blob([Uint8Array.from(bin, c => c.charCodeAt(0))]).stream().pipeThrough(new DecompressionStream('deflate-raw'))).text();
  const d = JSON.parse(txt);
  if (!d || (d.type !== 'offer' && d.type !== 'answer') || typeof d.sdp !== 'string') throw new Error('código');
  return { type: d.type, sdp: d.sdp };
}
function redePC() {
  const pc = new RTCPeerConnection(GELO); R.pc = pc;
  pc.addEventListener('connectionstatechange', () => { if (R.pc === pc && pc.connectionState === 'failed') { if (R.ligado) redePerdeu(); else salaEstado('Não deu para ligar os dois computadores. Algumas redes bloqueiam ligação direta.'); } });
  return pc;
}
function redeCanal(pc, dc) {
  dc.onopen = () => { if (R.pc === pc) redeLiga(m => dc.send(JSON.stringify(m)), () => dc.close()); };
  dc.onmessage = e => { if (R.pc !== pc) return; let m; try { m = JSON.parse(e.data); } catch (x) { return; } redeRecebe(m); };
  dc.onclose = () => { if (R.pc === pc) redePerdeu(); };
}
function gelo(pc) {
  return new Promise(ok => {
    if (pc.iceGatheringState === 'complete') { ok(); return; }
    pc.addEventListener('icegatheringstatechange', () => { if (pc.iceGatheringState === 'complete') ok(); });
    setTimeout(ok, 4000);
  });
}

/* ---------- Tela da sala ---------- */
let salaModo = null;
function salaEstado(s) { $('salaEstado').textContent = s; }
function salaAbre(modo) {
  if (!baralhoValido(prefs.baralho)) { $('montaAviso').textContent = 'Monte um baralho de 8 cartas antes de jogar com um amigo.'; return; }
  redeFecha(); salaModo = modo;
  $('apelido').value = prefs.nome;
  $('salaMeu').value = ''; $('salaDele').value = ''; salaEstado('');
  const gm = $('salaGrupoMeu'), gd = $('salaGrupoDele');
  gm.hidden = gd.hidden = modo === 'abas';
  if (modo === 'cria') {
    $('salaTitulo').textContent = 'Criar sala';
    $('salaTexto').textContent = 'Mande o convite ao seu amigo, por qualquer mensagem. Ele devolve uma resposta, que você cola embaixo.';
    gm.style.order = 1; gd.style.order = 2;
    $('salaRotMeu').textContent = '1. Seu convite'; $('salaRotDele').textContent = '2. Resposta do seu amigo'; $('btSalaUsar').textContent = 'Ligar';
    salaCria();
  } else if (modo === 'entra') {
    $('salaTitulo').textContent = 'Entrar numa sala';
    $('salaTexto').textContent = 'Cole o convite que o seu amigo mandou. O jogo gera uma resposta para você mandar de volta.';
    gd.style.order = 1; gm.style.order = 2;
    $('salaRotDele').textContent = '1. Convite do seu amigo'; $('salaRotMeu').textContent = '2. Sua resposta'; $('btSalaUsar').textContent = 'Gerar resposta';
  } else {
    $('salaTitulo').textContent = 'Duas abas neste computador';
    $('salaTexto').textContent = 'Serve para testar: abra o jogo em outra aba do mesmo navegador e clique no mesmo botão.';
    redeAbas();
  }
  abre('veuSala', 'btSalaFechar');
}
async function salaCria() {
  try {
    salaEstado('Preparando o convite…');
    R.anfitriao = true;
    const pc = redePC();
    redeCanal(pc, pc.createDataChannel('wee'));
    await pc.setLocalDescription(await pc.createOffer());
    await gelo(pc);
    if (R.pc !== pc) return;
    $('salaMeu').value = await comprime(JSON.stringify(pc.localDescription));
    salaEstado('Convite pronto. Copie e mande.');
  } catch (e) { salaEstado('Este navegador não deixou criar a sala.'); }
}
async function salaUsa() {
  const cod = $('salaDele').value;
  try {
    if (salaModo === 'cria') {
      if (!R.pc) return;
      const d = await descomprime(cod);
      if (d.type !== 'answer') throw new Error('código');
      await R.pc.setRemoteDescription(d);
      salaEstado('Ligando…');
    } else {
      const d = await descomprime(cod);
      if (d.type !== 'offer') throw new Error('código');
      redeFecha(); R.anfitriao = false;
      const pc = redePC();
      pc.ondatachannel = e => redeCanal(pc, e.channel);
      await pc.setRemoteDescription(d);
      await pc.setLocalDescription(await pc.createAnswer());
      await gelo(pc);
      if (R.pc !== pc) return;
      $('salaMeu').value = await comprime(JSON.stringify(pc.localDescription));
      salaEstado('Resposta pronta. Copie e mande ao seu amigo. A partida começa quando ele colar.');
    }
  } catch (e) { salaEstado('Esse código não serviu. Copie de novo, inteiro, e cole aqui.'); }
}
function redeAbas() {
  if (!window.BroadcastChannel) { salaEstado('Este navegador não tem esse recurso.'); return; }
  const bc = new BroadcastChannel('wee-beasts-abas'), meu = Math.random().toString(36).slice(2);
  R.bc = bc; R.anfitriao = false;
  const liga = () => redeLiga(d => bc.postMessage({ de: meu, para: R.par, d }), () => {});
  bc.onmessage = e => {
    const m = e.data;
    if (!m || R.bc !== bc) return;
    if (m.t === 'quem' && R.anfitriao && !R.ligado) { R.par = m.de; bc.postMessage({ t: 'aqui', de: meu, para: m.de }); liga(); }
    else if (m.t === 'aqui' && m.para === meu && !R.ligado && !R.anfitriao) { R.par = m.de; liga(); }
    else if (m.d && m.para === meu && m.de === R.par) redeRecebe(m.d);
  };
  bc.postMessage({ t: 'quem', de: meu });
  salaEstado('Procurando outra aba…');
  setTimeout(() => { if (R.bc === bc && !R.ligado) { R.anfitriao = true; salaEstado('Sala aberta. Esperando a outra aba.'); } }, 500);
}
$('btCriar').addEventListener('click', () => salaAbre('cria'));
$('btEntrar').addEventListener('click', () => salaAbre('entra'));
$('btAbas').addEventListener('click', () => salaAbre('abas'));
$('btSalaUsar').addEventListener('click', salaUsa);
$('btSalaFechar').addEventListener('click', () => { redeFecha(); fecha(); });
$('btSalaCopiar').addEventListener('click', () => {
  const t = $('salaMeu');
  if (!t.value) return;
  t.select();
  const ok = () => salaEstado('Copiado. Agora cole na mensagem para o seu amigo.');
  if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(t.value).then(ok, () => salaEstado('Selecionei o código. Aperte Ctrl+C para copiar.'));
  else salaEstado('Selecionei o código. Aperte Ctrl+C para copiar.');
});
