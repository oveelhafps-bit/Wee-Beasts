'use strict';
/* Wee Beasts · som: efeitos e música feitos na hora pelo navegador, sem arquivos de áudio.
   O áudio só liga depois do primeiro clique, como os navegadores exigem. */

let ac = null, ganhoSfx = null, ganhoMus = null, chiado = null, ultimoGolpe = 0;

function ligaSom() {
  if (ac) { if (ac.state === 'suspended') ac.resume(); return; }
  try { ac = new (window.AudioContext || window.webkitAudioContext)(); } catch (err) { ac = null; return; }
  ganhoSfx = ac.createGain(); ganhoSfx.connect(ac.destination);
  const filtro = ac.createBiquadFilter(); filtro.type = 'lowpass'; filtro.frequency.value = 2400;
  ganhoMus = ac.createGain(); ganhoMus.connect(filtro); filtro.connect(ac.destination);
  chiado = ac.createBuffer(1, ac.sampleRate, ac.sampleRate);
  const d = chiado.getChannelData(0);
  for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
  aplicaAudio();
}
function aplicaAudio() {
  if (!ac) return;
  ganhoSfx.gain.value = prefs.audio > 0 ? 1 : 0;
  ganhoMus.gain.value = prefs.audio === 2 ? 0.5 : 0;
  if (prefs.audio === 2) musicaLiga(); else musicaPara();
}
function nota(dest, freq, dur, tipo, vol, freqFim, atraso) {
  const t = ac.currentTime + (atraso || 0);
  const o = ac.createOscillator(), g = ac.createGain();
  o.type = tipo; o.frequency.setValueAtTime(freq, t);
  if (freqFim) o.frequency.exponentialRampToValueAtTime(freqFim, t + dur);
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + 0.008); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  o.connect(g); g.connect(dest); o.start(t); o.stop(t + dur + 0.03);
}
function sopro(dest, dur, vol, freq, atraso) {
  const t = ac.currentTime + (atraso || 0);
  const s = ac.createBufferSource(), f = ac.createBiquadFilter(), g = ac.createGain();
  s.buffer = chiado; f.type = 'bandpass'; f.frequency.value = freq; f.Q.value = 0.8;
  g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
  s.connect(f); f.connect(g); g.connect(dest); s.start(t, Math.random() * 0.5, dur + 0.05);
}
const TOM_EL = { fogo: 392, agua: 330, planta: 294, eletrico: 523, pedra: 196 };

const avulso = { moeda: 1, liga: 1, clique: 1, nega: 1, vai: 1 };   // sons de menu tocam mesmo fora da partida
function som(tipo, el) {
  if (!ac || prefs.audio === 0 || (S && (S.demo || S.quieto) && !avulso[tipo])) return;
  const d = ganhoSfx;
  switch (tipo) {
    case 'golpe': { const n = performance.now(); if (n - ultimoGolpe < 70) return; ultimoGolpe = n; nota(d, 170 + Math.random() * 70, 0.06, 'square', 0.03, 80); sopro(d, 0.04, 0.03, 1800); break; }
    case 'tiro': nota(d, 620 + Math.random() * 120, 0.07, 'sine', 0.025, 380); break;
    case 'chama': { const f = TOM_EL[el] || 330; nota(d, f, 0.16, 'triangle', 0.1, f * 1.5); nota(d, f * 2, 0.12, 'sine', 0.04, 0, 0.05); break; }
    case 'pouso': sopro(d, 0.12, 0.09, 260); nota(d, 110, 0.12, 'sine', 0.1, 55); break;
    case 'feitico': nota(d, 880, 0.35, 'sine', 0.08, 180); sopro(d, 0.3, 0.05, 1200); break;
    case 'estouro': sopro(d, 0.35, 0.16, 500); nota(d, 150, 0.3, 'sine', 0.12, 50); break;
    case 'raio': sopro(d, 0.22, 0.18, 3200); nota(d, 1200, 0.18, 'sawtooth', 0.05, 90); break;
    case 'cura': nota(d, 660, 0.14, 'sine', 0.025, 990); break;
    case 'queda': nota(d, 120, 0.7, 'sawtooth', 0.12, 32); nota(d, 70, 0.8, 'sine', 0.2, 28); sopro(d, 0.6, 0.2, 300); break;
    case 'nega': nota(d, 150, 0.12, 'square', 0.05, 110); break;
    case 'clique': nota(d, 520, 0.05, 'triangle', 0.05, 700); break;
    case 'tic': nota(d, 880, 0.06, 'square', 0.035); break;
    case 'vai': nota(d, 523, 0.14, 'triangle', 0.1); nota(d, 784, 0.3, 'triangle', 0.1, 0, 0.1); break;
    case 'mare': { const f = TOM_EL[el] || 330; nota(d, f, 0.5, 'sine', 0.07); nota(d, f * 1.5, 0.6, 'sine', 0.05, 0, 0.12); break; }
    case 'moeda': for (let k = 0; k < 5; k++) { nota(d, 1320 + k * 90, 0.09, 'triangle', 0.045, 0, k * 0.07); nota(d, 1980 + k * 120, 0.06, 'sine', 0.025, 0, k * 0.07 + 0.02); } break;
    case 'liga': [523, 659, 784, 1047].forEach((f, k) => { nota(d, f, 0.4, 'triangle', 0.09, 0, k * 0.09); nota(d, f * 2, 0.25, 'sine', 0.03, 0, k * 0.09); }); break;
    case 'vitoria': [392, 494, 587, 784].forEach((f, i) => nota(d, f, 0.3, 'triangle', 0.1, 0, i * 0.13)); break;
    case 'derrota': [392, 330, 262, 196].forEach((f, i) => nota(d, f, 0.35, 'triangle', 0.1, 0, i * 0.16)); break;
  }
}

/* ---------- Música: um laço curto próprio, em ré menor, tocado nota a nota ---------- */
const MUS = { relogio: null, prox: 0, passo: 0 };
const MUS_RAIZ = [146.83, 130.81, 98.0, 110.0];                      // ré, dó, sol, lá
const MUS_ACORDE = [[0, 3, 7, 12], [0, 4, 7, 12], [0, 3, 7, 12], [0, 3, 7, 10]];
const MUS_ARPEJO = [0, 2, 1, 2, 3, 2, 1, 2];
const MUS_CANTO = [null, null, 12, null, null, 15, null, 14, null, null, 12, null, 10, null, null, null,
  null, null, 7, null, 10, null, 12, null, null, 15, null, 14, null, 12, null, null];
function musicaLiga() {
  if (!ac || MUS.relogio) return;
  MUS.prox = ac.currentTime + 0.1;
  MUS.relogio = setInterval(musicaAgenda, 120);
}
function musicaPara() { if (MUS.relogio) { clearInterval(MUS.relogio); MUS.relogio = null; } }
function musicaAgenda() {
  if (!ac || ac.state !== 'running') return;
  const corrida = S && !S.demo && !S.fim && S.fase !== 'partida';
  const dur = 60 / (corrida ? 116 : 92) / 2;
  if (MUS.prox < ac.currentTime) MUS.prox = ac.currentTime + 0.05;
  while (MUS.prox < ac.currentTime + 0.3) {
    const i = MUS.passo++, compasso = Math.floor(i / 8) % 4, s = i % 8, at = MUS.prox - ac.currentTime;
    const raiz = MUS_RAIZ[compasso], ac4 = MUS_ACORDE[compasso];
    nota(ganhoMus, raiz * 2 * Math.pow(2, ac4[MUS_ARPEJO[s]] / 12), dur * 1.6, 'sine', 0.09, 0, at);
    if (s === 0 || s === 4) nota(ganhoMus, raiz, dur * 3.2, 'triangle', 0.13, 0, at);
    const c = MUS_CANTO[i % 32];
    if (c != null) nota(ganhoMus, 293.66 * Math.pow(2, c / 12), dur * 2.4, 'triangle', 0.06, 0, at);
    if (corrida && s % 2 === 1) sopro(ganhoMus, 0.04, 0.04, 5000, at);
    MUS.prox += dur;
  }
}
