'use strict';
/* Wee Beasts · desenho: feras, totens, vale e efeitos, tudo em canvas e em formas simples.
   O desenho nunca muda a partida: tremor e recuo mexem só na imagem. */

const cv = $('arena'), ctx = cv.getContext('2d');
const fundo = document.createElement('canvas');
let esc = 20, dpr = 1;
const cam = { trauma: 0, t: 0 };               // tremor de tela: sobe nos impactos e cai sozinho
const GLIFO_P = {};
for (const e of CICLO) GLIFO_P[e] = new Path2D(GLIFO[e]);

function tremor(q) { if (!prefs.tremor || calmo || (S && (S.demo || S.quieto))) return; cam.trauma = Math.min(1, cam.trauma + q); }
function rgba(hex, a) { const n = parseInt(hex.slice(1), 16); return 'rgba(' + (n >> 16) + ',' + ((n >> 8) & 255) + ',' + (n & 255) + ',' + a + ')'; }
function dGlifo(g, el, x, y, tam) { g.save(); g.translate(x - tam / 2, y - tam / 2); g.scale(tam / 24, tam / 24); g.fillStyle = COR[el]; g.fill(GLIFO_P[el]); g.restore(); }

/* ---------- Feras e feitiços (vistos de frente; r é o raio do corpo) ---------- */
let PISCA = 1;      // 1 = olho aberto; perto de 0 = piscando
function olhos(g, dx, y, s, cor) {
  s *= 1.32;      // olhos grandes e brilhantes, no estilo das feras de modelo 3D
  for (const k of [-1, 1]) {
    g.fillStyle = cor || '#1b1410'; g.beginPath(); g.ellipse(k * dx, y, s, s * 1.3 * PISCA, 0, 0, 6.3); g.fill();
    if (PISCA < 0.5) continue;
    if (!cor) { g.fillStyle = 'rgba(120,190,255,.5)'; g.beginPath(); g.ellipse(k * dx, y + s * 0.6, s * 0.6, s * 0.42, 0, 0, 6.3); g.fill(); }
    g.fillStyle = '#fff'; g.beginPath(); g.arc(k * dx + s * 0.3, y - s * 0.45, s * 0.4, 0, 6.3); g.fill();
    g.beginPath(); g.arc(k * dx - s * 0.36, y + s * 0.32, s * 0.16, 0, 6.3); g.fill();
  }
}
const DES = {
  fagulhas(g, r, o) {
    const b = Math.sin(o.t * 12 + o.f * 2) * r * 0.14;
    g.fillStyle = '#ff7043'; g.beginPath(); g.moveTo(0, -r * 1.9 - b);
    g.bezierCurveTo(r * 1.3, -r * 0.5, r * 1.05, r * 0.75, 0, r * 0.75); g.bezierCurveTo(-r * 1.05, r * 0.75, -r * 1.3, -r * 0.5, 0, -r * 1.9 - b); g.fill();
    g.fillStyle = '#ffc857'; g.beginPath(); g.moveTo(0, -r - b * 0.5);
    g.bezierCurveTo(r * 0.7, -r * 0.2, r * 0.6, r * 0.55, 0, r * 0.55); g.bezierCurveTo(-r * 0.6, r * 0.55, -r * 0.7, -r * 0.2, 0, -r - b * 0.5); g.fill();
    olhos(g, r * 0.3, r * 0.08, r * 0.13);
  },
  javabrasa(g, r, o) {
    g.fillStyle = '#ff7043';
    for (let i = -2; i <= 2; i++) { const h = r * (0.6 + 0.14 * Math.sin(o.t * 9 + i * 1.7)); g.beginPath(); g.moveTo(i * r * 0.36 - r * 0.24, -r * 0.6); g.lineTo(i * r * 0.36, -r * 0.6 - h); g.lineTo(i * r * 0.36 + r * 0.24, -r * 0.6); g.fill(); }
    g.fillStyle = '#5b3a30'; g.beginPath(); g.ellipse(0, 0, r * 1.2, r, 0, 0, 6.3); g.fill();
    g.fillStyle = '#6d483b'; for (const k of [-1, 1]) { g.beginPath(); g.moveTo(k * r * 0.95, -r * 0.55); g.lineTo(k * r * 1.25, -r * 1.05); g.lineTo(k * r * 0.6, -r * 0.8); g.fill(); }
    g.fillStyle = '#8a5a48'; g.beginPath(); g.ellipse(0, r * 0.4, r * 0.55, r * 0.4, 0, 0, 6.3); g.fill();
    g.fillStyle = '#3a221c'; for (const k of [-1, 1]) { g.beginPath(); g.arc(k * r * 0.2, r * 0.4, r * 0.08, 0, 6.3); g.fill(); }
    g.fillStyle = '#ffe2ad'; for (const k of [-1, 1]) { g.beginPath(); g.moveTo(k * r * 0.5, r * 0.55); g.quadraticCurveTo(k * r * 1.05, r * 0.5, k * r * 0.95, -r * 0.1); g.quadraticCurveTo(k * r * 0.8, r * 0.3, k * r * 0.42, r * 0.32); g.fill(); }
    olhos(g, r * 0.48, -r * 0.2, r * 0.13, '#ffc857');
  },
  coralina(g, r, o) {
    g.strokeStyle = '#ff9fb5'; g.lineWidth = r * 0.17; g.lineCap = 'round';
    for (const k of [-1, 1]) { g.beginPath(); g.moveTo(k * r * 0.35, -r * 0.8); g.lineTo(k * r * 0.6, -r * 1.7); g.moveTo(k * r * 0.5, -r * 1.3); g.lineTo(k * r * 1.0, -r * 1.55); g.moveTo(k * r * 0.42, -r * 1.05); g.lineTo(k * r * 0.1, -r * 1.5); g.stroke(); }
    g.fillStyle = '#2f9be0'; g.beginPath(); g.ellipse(0, 0, r, r * 1.1, 0, 0, 6.3); g.fill();
    g.fillStyle = '#c4ebff'; g.beginPath(); g.ellipse(0, r * 0.42, r * 0.6, r * 0.52, 0, 0, 6.3); g.fill();
    g.fillStyle = '#2f9be0'; const a = Math.sin(o.t * 6 + o.f) * 0.3;
    for (const k of [-1, 1]) { g.beginPath(); g.ellipse(k * r * 1.02, r * 0.2, r * 0.32, r * 0.16, k * (0.6 + a), 0, 6.3); g.fill(); }
    olhos(g, r * 0.36, -r * 0.2, r * 0.17);
  },
  orvalha(g, r, o) {
    const b = Math.sin(o.t * 4 + o.f) * r * 0.08;
    g.fillStyle = 'rgba(200,244,255,.85)';
    for (let i = 0; i < 3; i++) { const a = o.t * 1.6 + i * 2.094 + o.f; g.beginPath(); g.arc(Math.cos(a) * r * 1.3, -r * 0.3 + Math.sin(a) * r * 0.5, r * 0.13, 0, 6.3); g.fill(); }
    g.fillStyle = '#8fdcff'; g.beginPath(); g.moveTo(0, -r * 1.7 - b);
    g.bezierCurveTo(r * 1.25, -r * 0.3, r * 0.95, r * 0.85, 0, r * 0.85); g.bezierCurveTo(-r * 0.95, r * 0.85, -r * 1.25, -r * 0.3, 0, -r * 1.7 - b); g.fill();
    g.fillStyle = 'rgba(255,255,255,.6)'; g.beginPath(); g.ellipse(-r * 0.35, -r * 0.5, r * 0.16, r * 0.32, 0.5, 0, 6.3); g.fill();
    g.fillStyle = '#86d65a'; g.beginPath(); g.ellipse(r * 0.24, -r * 1.75 - b, r * 0.32, r * 0.14, -0.6, 0, 6.3); g.fill();
    g.fillStyle = 'rgba(255,150,180,.65)'; for (const k of [-1, 1]) { g.beginPath(); g.arc(k * r * 0.52, r * 0.32, r * 0.14, 0, 6.3); g.fill(); }
    olhos(g, r * 0.3, r * 0.05, r * 0.13, '#1c3a55');
  },
  cogumago(g, r, o) {
    g.strokeStyle = '#7a5a3a'; g.lineWidth = r * 0.14; g.lineCap = 'round'; g.beginPath(); g.moveTo(r * 0.95, r * 0.9); g.lineTo(r * 1.1, -r * 0.7); g.stroke();
    g.fillStyle = '#e6ffbf'; g.beginPath(); g.arc(r * 1.1, -r * 0.85, r * (0.2 + 0.05 * Math.sin(o.t * 7 + o.f)), 0, 6.3); g.fill();
    g.fillStyle = '#f1e7c6'; g.beginPath(); g.roundRect(-r * 0.55, -r * 0.2, r * 1.1, r * 1.15, r * 0.35); g.fill();
    g.fillStyle = '#4f9a3f'; g.beginPath(); g.ellipse(0, -r * 0.15, r * 1.35, r * 1.15, 0, Math.PI, 0); g.closePath(); g.fill();
    g.fillStyle = '#d6f5a8';
    g.beginPath(); g.arc(-r * 0.6, -r * 0.65, r * 0.22, 0, 6.3); g.fill();
    g.beginPath(); g.arc(r * 0.25, -r * 0.9, r * 0.27, 0, 6.3); g.fill();
    g.beginPath(); g.arc(r * 0.85, -r * 0.45, r * 0.16, 0, 6.3); g.fill();
    olhos(g, r * 0.24, r * 0.25, r * 0.12);
  },
  espinheiro(g, r, o) {
    g.fillStyle = '#3f7d33';
    for (let i = 0; i < 10; i++) {
      const a = i * 0.628 + 0.2, x = Math.cos(a) * r * 0.95, y = -r * 0.25 + Math.sin(a) * r * 0.85;
      g.beginPath(); g.moveTo(x - Math.sin(a) * r * 0.17, y + Math.cos(a) * r * 0.17); g.lineTo(x + Math.cos(a) * r * 0.5, y + Math.sin(a) * r * 0.5); g.lineTo(x + Math.sin(a) * r * 0.17, y - Math.cos(a) * r * 0.17); g.fill();
    }
    g.fillStyle = '#6b5236'; g.beginPath(); g.roundRect(-r * 0.6, r * 0.45, r * 1.2, r * 0.42, r * 0.12); g.fill();
    g.fillStyle = '#5aa845'; g.beginPath(); g.ellipse(0, -r * 0.25, r, r * 0.9, 0, 0, 6.3); g.fill();
    g.fillStyle = '#6fbf57'; g.beginPath(); g.ellipse(-r * 0.25, -r * 0.5, r * 0.55, r * 0.45, 0, 0, 6.3); g.fill();
    const p = 1 + Math.sin(o.t * 3 + o.f) * 0.08; g.fillStyle = '#ff8fb8';
    for (let i = 0; i < 5; i++) { const a = i * 1.257; g.beginPath(); g.arc(Math.cos(a) * r * 0.2 * p, -r * 1.15 + Math.sin(a) * r * 0.2 * p, r * 0.15, 0, 6.3); g.fill(); }
    g.fillStyle = '#ffe04d'; g.beginPath(); g.arc(0, -r * 1.15, r * 0.12, 0, 6.3); g.fill();
    olhos(g, r * 0.3, -r * 0.15, r * 0.12);
  },
  zunivolt(g, r, o) {
    const bate = 0.45 + 0.55 * Math.abs(Math.sin(o.t * 26 + o.f));
    g.fillStyle = 'rgba(240,250,255,.55)';
    for (const k of [-1, 1]) { g.beginPath(); g.ellipse(k * r * 0.95, -r * 0.5, r * 0.85, r * 0.4 * bate, k * -0.5, 0, 6.3); g.fill(); }
    g.fillStyle = '#ffe04d'; g.beginPath(); g.moveTo(-r * 0.25, r * 0.9); g.lineTo(0, r * 1.5); g.lineTo(r * 0.25, r * 0.9); g.fill();
    g.save(); g.beginPath(); g.ellipse(0, 0, r * 0.85, r * 1.1, 0, 0, 6.3); g.clip();
    g.fillStyle = '#ffe04d'; g.fillRect(-r, -r * 1.2, r * 2, r * 2.4);
    g.fillStyle = '#3a2f14'; g.fillRect(-r, r * 0.15, r * 2, r * 0.26); g.fillRect(-r, r * 0.62, r * 2, r * 0.22);
    g.restore();
    g.strokeStyle = '#fff6b8'; g.lineWidth = r * 0.1; g.lineJoin = 'round';
    for (const k of [-1, 1]) { g.beginPath(); g.moveTo(k * r * 0.25, -r * 0.95); g.lineTo(k * r * 0.55, -r * 1.3); g.lineTo(k * r * 0.35, -r * 1.4); g.lineTo(k * r * 0.65, -r * 1.75); g.stroke(); }
    olhos(g, r * 0.32, -r * 0.35, r * 0.15);
  },
  pedregao(g, r, o) {
    const P = [[-1, 0.2], [-0.82, -0.6], [-0.3, -1.0], [0.4, -0.95], [0.95, -0.45], [1.0, 0.3], [0.6, 0.85], [-0.5, 0.9]];
    g.fillStyle = '#4a4636'; g.fillRect(-r * 0.7, r * 0.75, r * 0.45, r * 0.3); g.fillRect(r * 0.25, r * 0.75, r * 0.45, r * 0.3);
    g.fillStyle = '#8d8672'; g.beginPath(); P.forEach(([x, y], i) => (i ? g.lineTo(x * r, y * r) : g.moveTo(x * r, y * r))); g.closePath(); g.fill();
    g.fillStyle = '#a69f89'; g.beginPath(); g.moveTo(-r * 0.82, -r * 0.6); g.lineTo(-r * 0.3, -r); g.lineTo(r * 0.4, -r * 0.95); g.lineTo(r * 0.1, -r * 0.35); g.lineTo(-r * 0.6, -r * 0.15); g.closePath(); g.fill();
    g.fillStyle = '#5aa845';
    g.beginPath(); g.arc(-r * 0.3, -r * 0.92, r * 0.28, 0, 6.3); g.fill();
    g.beginPath(); g.arc(r * 0.15, -r * 0.98, r * 0.22, 0, 6.3); g.fill();
    g.beginPath(); g.arc(-r * 0.68, -r * 0.62, r * 0.18, 0, 6.3); g.fill();
    g.strokeStyle = '#5f5a4a'; g.lineWidth = r * 0.07; g.beginPath(); g.moveTo(r * 0.5, -r * 0.3); g.lineTo(r * 0.7, r * 0.1); g.lineTo(r * 0.5, r * 0.4); g.moveTo(-r * 0.7, r * 0.3); g.lineTo(-r * 0.4, r * 0.55); g.stroke();
    g.fillStyle = '#3d392c'; g.fillRect(-r * 0.6, -r * 0.12, r * 1.2, r * 0.14);
    olhos(g, r * 0.3, r * 0.18, r * 0.11, '#ffc857');
  },
  cascudo(g, r, o) {
    const m = Math.sin(o.t * 10 + o.f) * r * 0.08;
    g.strokeStyle = '#4a3b28'; g.lineWidth = r * 0.15; g.lineCap = 'round';
    for (const k of [-1, 1]) { g.beginPath(); g.moveTo(k * r * 0.6, r * 0.5); g.lineTo(k * r * 1.02, r * 0.85 + k * m); g.moveTo(k * r * 0.3, r * 0.62); g.lineTo(k * r * 0.45, r * 0.98 - k * m); g.stroke(); }
    g.fillStyle = '#7a6244'; g.beginPath(); g.ellipse(0, r * 0.32, r * 0.62, r * 0.48, 0, 0, 6.3); g.fill();
    g.fillStyle = '#c2a377'; g.beginPath(); g.ellipse(0, -r * 0.05, r * 1.08, r * 1.0, 0, Math.PI, 0); g.closePath(); g.fill();
    g.fillStyle = '#dcc49c'; g.beginPath(); g.ellipse(-r * 0.32, -r * 0.5, r * 0.42, r * 0.26, -0.4, 0, 6.3); g.fill();
    g.strokeStyle = '#8a6f4a'; g.lineWidth = r * 0.08;
    g.beginPath(); g.moveTo(0, -r * 1.05); g.lineTo(0, -r * 0.05); g.moveTo(-r * 1.08, -r * 0.05); g.lineTo(r * 1.08, -r * 0.05);
    g.moveTo(-r * 0.55, -r * 0.9); g.quadraticCurveTo(-r * 0.4, -r * 0.5, -r * 0.6, -r * 0.05); g.moveTo(r * 0.55, -r * 0.9); g.quadraticCurveTo(r * 0.4, -r * 0.5, r * 0.6, -r * 0.05); g.stroke();
    olhos(g, r * 0.26, r * 0.32, r * 0.11);
  },
  geiser(g, r, o) {
    g.fillStyle = '#2f9be0'; g.beginPath(); g.roundRect(-r * 0.4, -r * 0.9, r * 0.8, r * 1.9, r * 0.4); g.fill();
    g.fillStyle = '#c4ebff'; g.beginPath(); g.arc(0, -r * 1.0, r * 0.62, 0, 6.3); g.fill();
    g.fillStyle = '#45b9ff';
    for (const [x, y, s] of [[-0.95, -0.9, 0.22], [0.95, -1.05, 0.26], [-0.7, -1.5, 0.16], [0.6, -1.6, 0.18], [0, -1.85, 0.2]]) { g.beginPath(); g.arc(x * r, y * r + Math.sin(o.t * 5 + x * 3) * r * 0.08, s * r, 0, 6.3); g.fill(); }
    g.fillStyle = 'rgba(196,235,255,.5)'; g.beginPath(); g.ellipse(0, r * 1.0, r * 1.2, r * 0.3, 0, 0, 6.3); g.fill();
  },
  enraizar(g, r, o) {
    g.strokeStyle = '#4f9a3f'; g.lineWidth = r * 0.26; g.lineCap = 'round';
    for (const k of [-1, 0, 1]) { g.beginPath(); g.moveTo(k * r * 0.8, r * 1.0); g.bezierCurveTo(k * r * 1.5, -r * 0.2, k * r * 0.1 + r * 0.5, -r * 0.6, k * r * 0.35, -r * 1.5); g.stroke(); }
    g.fillStyle = '#d6f5a8'; for (const [x, y] of [[-0.35, -1.5], [0, -1.5], [0.35, -1.5]]) { g.beginPath(); g.ellipse(x * r, y * r, r * 0.2, r * 0.32, x, 0, 6.3); g.fill(); }
  },
  trovoada(g, r, o) {
    g.fillStyle = '#566170';
    for (const [x, y, s] of [[-0.65, -0.95, 0.55], [0.1, -1.2, 0.72], [0.8, -0.9, 0.5], [0.05, -0.75, 0.7]]) { g.beginPath(); g.arc(x * r, y * r, s * r, 0, 6.3); g.fill(); }
    g.fillStyle = '#ffe04d'; g.beginPath(); g.moveTo(r * 0.2, -r * 0.5); g.lineTo(-r * 0.5, r * 0.5); g.lineTo(-r * 0.05, r * 0.42); g.lineTo(-r * 0.3, r * 1.35); g.lineTo(r * 0.6, r * 0.1); g.lineTo(r * 0.12, r * 0.2); g.lineTo(r * 0.5, -r * 0.5); g.closePath(); g.fill();
  }
};

/* ---------- Cartas novas e as feras que nascem delas ---------- */
Object.assign(DES, {
  cinzalada(g, r, o) {
    const bate = Math.sin(o.t * 9 + o.f) * 0.35;
    g.fillStyle = '#c8452c';
    for (const k of [-1, 1]) { g.save(); g.scale(k, 1); g.rotate(-0.25 + bate * 0.6); g.beginPath(); g.moveTo(r * 0.3, -r * 0.2); g.quadraticCurveTo(r * 1.5, -r * 1.3, r * 2.1, -r * 0.3); g.lineTo(r * 1.6, -r * 0.1); g.lineTo(r * 1.75, r * 0.3); g.lineTo(r * 1.2, r * 0.15); g.lineTo(r * 1.2, r * 0.5); g.quadraticCurveTo(r * 0.7, r * 0.4, r * 0.3, r * 0.3); g.fill(); g.restore(); }
    g.fillStyle = '#ff7043'; for (let i = -1; i <= 1; i++) { g.beginPath(); g.moveTo(i * r * 0.3 - r * 0.2, r * 0.7); g.lineTo(i * r * 0.36, r * (1.5 + 0.12 * Math.sin(o.t * 8 + i))); g.lineTo(i * r * 0.3 + r * 0.2, r * 0.7); g.fill(); }
    g.fillStyle = '#e2573a'; g.beginPath(); g.ellipse(0, 0, r * 0.75, r * 0.95, 0, 0, 6.3); g.fill();
    g.fillStyle = '#ffc857'; g.beginPath(); g.ellipse(0, r * 0.3, r * 0.48, r * 0.55, 0, 0, 6.3); g.fill();
    g.fillStyle = '#ff7043'; for (let i = -1; i <= 1; i++) { g.beginPath(); g.moveTo(i * r * 0.25 - r * 0.16, -r * 0.8); g.lineTo(i * r * 0.3, -r * (1.45 + 0.1 * Math.sin(o.t * 10 + i * 2))); g.lineTo(i * r * 0.25 + r * 0.16, -r * 0.8); g.fill(); }
    g.fillStyle = '#ffb03a'; g.beginPath(); g.moveTo(-r * 0.16, -r * 0.1); g.lineTo(0, r * 0.25); g.lineTo(r * 0.16, -r * 0.1); g.fill();
    olhos(g, r * 0.3, -r * 0.35, r * 0.13);
  },
  bolhuda(g, r, o) {
    const b = Math.sin(o.t * 3 + o.f) * 0.05;
    g.fillStyle = '#3aa5e6'; g.beginPath(); g.ellipse(0, r * 0.1, r * (1.1 + b), r * (0.95 - b), 0, 0, 6.3); g.fill();
    g.fillStyle = '#7fd0ff'; g.beginPath(); g.ellipse(0, r * 0.25, r * 0.85, r * 0.62, 0, 0, 6.3); g.fill();
    g.fillStyle = 'rgba(255,255,255,.7)'; g.beginPath(); g.ellipse(-r * 0.5, -r * 0.4, r * 0.2, r * 0.12, -0.5, 0, 6.3); g.fill();
    g.fillStyle = 'rgba(255,255,255,.5)'; for (const [x, y, s] of [[0.5, -0.2, 0.1], [0.3, 0.5, 0.07], [-0.3, 0.55, 0.08]]) { g.beginPath(); g.arc(x * r, y * r, s * r, 0, 6.3); g.fill(); }
    g.fillStyle = '#1c3a55'; g.beginPath(); g.ellipse(0, r * 0.32, r * 0.16, r * 0.1, 0, 0, Math.PI); g.fill();
    olhos(g, r * 0.34, -r * 0.05, r * 0.14, '#1c3a55');
  },
  bolhinha(g, r, o) {
    g.fillStyle = '#5fc0f5'; g.beginPath(); g.ellipse(0, r * 0.1, r * 1.05, r * 0.95, 0, 0, 6.3); g.fill();
    g.fillStyle = 'rgba(255,255,255,.7)'; g.beginPath(); g.ellipse(-r * 0.45, -r * 0.4, r * 0.2, r * 0.12, -0.5, 0, 6.3); g.fill();
    olhos(g, r * 0.34, 0, r * 0.17, '#1c3a55');
  },
  colmeia(g, r, o) {
    g.fillStyle = '#6b5236'; g.fillRect(-r * 0.12, r * 0.5, r * 0.24, r * 0.4);
    for (const [y, w] of [[0.45, 0.8], [0.1, 1.0], [-0.28, 0.95], [-0.64, 0.75], [-0.95, 0.45]]) { g.fillStyle = '#e2a92e'; g.beginPath(); g.ellipse(0, y * r, w * r, r * 0.26, 0, 0, 6.3); g.fill(); g.fillStyle = '#f7cf55'; g.beginPath(); g.ellipse(-w * r * 0.2, y * r - r * 0.06, w * r * 0.6, r * 0.1, 0, 0, 6.3); g.fill(); }
    g.fillStyle = '#3a2f14'; g.beginPath(); g.ellipse(0, r * 0.12, r * 0.24, r * 0.2, 0, 0, 6.3); g.fill();
    g.fillStyle = '#ffe04d'; const a = o.t * 4 + o.f; g.beginPath(); g.arc(Math.cos(a) * r * 1.15, -r * 0.4 + Math.sin(a * 1.3) * r * 0.5, r * 0.1, 0, 6.3); g.fill();
  },
  zangao(g, r, o) {
    const bate = 0.4 + 0.6 * Math.abs(Math.sin(o.t * 30 + o.f));
    g.fillStyle = 'rgba(240,250,255,.6)'; for (const k of [-1, 1]) { g.beginPath(); g.ellipse(k * r * 0.9, -r * 0.5, r * 0.8, r * 0.38 * bate, k * -0.5, 0, 6.3); g.fill(); }
    g.fillStyle = '#ffe04d'; g.beginPath(); g.ellipse(0, 0, r * 0.8, r, 0, 0, 6.3); g.fill();
    g.fillStyle = '#3a2f14'; g.fillRect(-r * 0.75, r * 0.1, r * 1.5, r * 0.25); g.beginPath(); g.moveTo(-r * 0.2, r * 0.9); g.lineTo(0, r * 1.4); g.lineTo(r * 0.2, r * 0.9); g.fill();
    olhos(g, r * 0.3, -r * 0.35, r * 0.17);
  },
  rolapedra(g, r, o) {
    g.save(); g.rotate(o.t * 3 + o.f);
    g.fillStyle = '#9a8660'; g.beginPath(); for (let i = 0; i < 9; i++) { const a = i * 0.698, k = i % 2 ? 1.0 : 0.88; g.lineTo(Math.cos(a) * r * k, Math.sin(a) * r * k); } g.closePath(); g.fill();
    g.strokeStyle = '#6e5d3e'; g.lineWidth = r * 0.09; g.beginPath(); g.arc(0, 0, r * 0.55, 0.3, 2.2); g.moveTo(-r * 0.6, -r * 0.2); g.lineTo(-r * 0.1, -r * 0.5); g.stroke();
    g.fillStyle = '#5aa845'; g.beginPath(); g.arc(r * 0.5, -r * 0.5, r * 0.2, 0, 6.3); g.fill();
    g.restore();
    g.fillStyle = '#c2a377'; g.beginPath(); g.ellipse(0, r * 0.05, r * 0.62, r * 0.5, 0, 0, 6.3); g.fill();
    g.strokeStyle = '#3d392c'; g.lineWidth = r * 0.1; g.lineCap = 'round'; g.beginPath(); g.moveTo(-r * 0.42, -r * 0.22); g.lineTo(-r * 0.12, -r * 0.1); g.moveTo(r * 0.42, -r * 0.22); g.lineTo(r * 0.12, -r * 0.1); g.stroke();
    olhos(g, r * 0.26, r * 0.08, r * 0.12);
  },
  faiscol(g, r, o) {
    const pisca = 0.6 + 0.4 * Math.abs(Math.sin(o.t * 6 + o.f));
    g.strokeStyle = '#9aa0c8'; g.lineWidth = r * 0.12; g.lineCap = 'round';           // rabo de mola
    g.beginPath(); for (let i = 0; i <= 24; i++) { const s = i / 24; g.lineTo(r * (0.55 + s * 0.5) + Math.cos(s * 18) * r * 0.16, r * (0.35 - s * 1.2) + Math.sin(s * 18) * r * 0.08); } g.stroke();
    g.fillStyle = 'rgba(255,224,77,' + (0.35 * pisca).toFixed(3) + ')'; g.beginPath(); g.arc(r * 1.08, -r * 0.92, r * 0.34, 0, 6.3); g.fill();
    g.fillStyle = '#ffe04d'; g.beginPath(); g.arc(r * 1.08, -r * 0.92, r * 0.17, 0, 6.3); g.fill();
    g.fillStyle = '#4f5683'; g.beginPath(); g.ellipse(0, r * 0.35, r * 0.75, r * 0.55, 0, 0, 6.3); g.fill();
    g.fillStyle = '#c9cdf0'; g.beginPath(); g.ellipse(0, r * 0.45, r * 0.42, r * 0.35, 0, 0, 6.3); g.fill();
    g.strokeStyle = '#4f5683'; g.lineWidth = r * 0.07;                                 // antenas
    for (const k of [-1, 1]) { g.beginPath(); g.moveTo(k * r * 0.28, -r * 0.7); g.quadraticCurveTo(k * r * 0.35, -r * 1.2, k * r * 0.55, -r * 1.3); g.stroke(); g.fillStyle = '#ffe04d'; g.beginPath(); g.arc(k * r * 0.55, -r * 1.3, r * 0.12 * (0.8 + 0.2 * pisca), 0, 6.3); g.fill(); }
    g.fillStyle = '#5d6596'; for (const k of [-1, 1]) { g.beginPath(); g.ellipse(k * r * 0.62, -r * 0.55, r * 0.2, r * 0.26, k * 0.4, 0, 6.3); g.fill(); }
    g.fillStyle = '#5d6596'; g.beginPath(); g.ellipse(0, -r * 0.3, r * 0.7, r * 0.52, 0, 0, 6.3); g.fill();
    g.fillStyle = '#ffe04d'; g.beginPath(); g.moveTo(-r * 0.12, -r * 0.8); g.lineTo(r * 0.06, -r * 0.6); g.lineTo(-r * 0.04, -r * 0.58); g.lineTo(r * 0.12, -r * 0.4); g.lineTo(-r * 0.08, -r * 0.6); g.lineTo(r * 0.02, -r * 0.62); g.closePath(); g.fill();
    g.fillStyle = '#c9cdf0'; g.beginPath(); g.ellipse(0, -r * 0.05, r * 0.32, r * 0.2, 0, 0, 6.3); g.fill();
    g.fillStyle = '#2a2d45'; g.beginPath(); g.arc(0, -r * 0.13, r * 0.06, 0, 6.3); g.fill();
    olhos(g, r * 0.3, -r * 0.32, r * 0.13, '#2a2d45');
  },
  fornalha(g, r, o) {
    const ch = 0.85 + 0.15 * Math.sin(o.t * 11 + o.f);
    g.fillStyle = '#6f6656'; g.beginPath(); g.roundRect(-r * 0.95, -r * 0.55, r * 1.9, r * 1.45, r * 0.3); g.fill();
    g.fillStyle = '#857b68'; for (const [x, y] of [[-0.6, -0.25], [0.15, -0.35], [0.6, 0.15], [-0.7, 0.45], [0.55, 0.6]]) { g.beginPath(); g.roundRect(x * r - r * 0.22, y * r - r * 0.12, r * 0.44, r * 0.24, r * 0.08); g.fill(); }
    g.fillStyle = '#5b5345'; g.beginPath(); g.moveTo(-r * 0.75, -r * 0.5); g.quadraticCurveTo(0, -r * 1.25, r * 0.75, -r * 0.5); g.fill();
    g.fillStyle = '#4a4236'; g.fillRect(r * 0.2, -r * 1.45, r * 0.34, r * 0.6);
    g.fillStyle = 'rgba(200,200,190,.5)'; for (let i = 0; i < 3; i++) { const s = (o.t * 0.8 + i / 3 + o.f) % 1; g.globalAlpha = 1 - s; g.beginPath(); g.arc(r * 0.37 + Math.sin(s * 6) * r * 0.15, -r * 1.5 - s * r * 0.9, r * (0.12 + s * 0.18), 0, 6.3); g.fill(); } g.globalAlpha = 1;
    g.fillStyle = '#2a1a10'; g.beginPath(); g.ellipse(0, r * 0.4, r * 0.5, r * 0.32, 0, Math.PI, 0); g.lineTo(r * 0.5, r * 0.62); g.lineTo(-r * 0.5, r * 0.62); g.closePath(); g.fill();
    g.fillStyle = '#ff7043'; g.beginPath(); g.ellipse(0, r * 0.55, r * 0.4 * ch, r * 0.22 * ch, 0, Math.PI, 0); g.fill();
    g.fillStyle = '#ffd24a'; g.beginPath(); g.ellipse(0, r * 0.58, r * 0.22 * ch, r * 0.12 * ch, 0, Math.PI, 0); g.fill();
    olhos(g, r * 0.32, -r * 0.05, r * 0.14);
  },
  maremoto(g, r, o) {
    g.fillStyle = '#2f8fd6'; g.beginPath(); g.moveTo(-r * 1.3, r * 0.9); g.quadraticCurveTo(-r * 1.2, -r * 0.6, 0, -r * 1.2); g.quadraticCurveTo(r * 1.2, -r * 1.4, r * 1.1, -r * 0.4); g.quadraticCurveTo(r * 0.6, -r * 0.9, r * 0.2, -r * 0.4); g.quadraticCurveTo(r * 0.9, r * 0.1, r * 1.3, r * 0.9); g.closePath(); g.fill();
    g.fillStyle = '#7fd0ff'; g.beginPath(); g.moveTo(-r * 0.9, r * 0.9); g.quadraticCurveTo(-r * 0.8, -r * 0.3, 0, -r * 0.8); g.quadraticCurveTo(-r * 0.3, -r * 0.1, -r * 0.2, r * 0.9); g.closePath(); g.fill();
    g.fillStyle = '#e8f7ff'; for (const [x, y, s] of [[1.05, -0.45, 0.16], [0.75, -0.75, 0.12], [0.35, -0.95, 0.1], [1.25, -0.15, 0.1]]) { g.beginPath(); g.arc(x * r, y * r, s * r, 0, 6.3); g.fill(); }
  },
  seiva(g, r, o) {
    g.fillStyle = '#86d65a'; g.beginPath(); g.moveTo(0, -r * 1.7); g.bezierCurveTo(r * 1.3, -r * 0.4, r * 1.0, r * 0.9, 0, r * 0.9); g.bezierCurveTo(-r * 1.0, r * 0.9, -r * 1.3, -r * 0.4, 0, -r * 1.7); g.fill();
    g.fillStyle = '#d6f5a8'; g.beginPath(); g.ellipse(-r * 0.3, -r * 0.3, r * 0.2, r * 0.42, 0.4, 0, 6.3); g.fill();
    g.fillStyle = '#ffffff'; g.fillRect(-r * 0.12, -r * 0.25, r * 0.24, r * 0.8); g.fillRect(-r * 0.4, r * 0.03, r * 0.8, r * 0.24);
  }
});

/* ---------- Detalhes das feras desenhadas: braços, pés, sorriso e bochechas, por baixo e por cima do desenho base ---------- */
function sorriso(g, y, w, cor) { g.strokeStyle = cor || '#1b1410'; g.lineWidth = w * 0.2; g.lineCap = 'round'; g.beginPath(); g.arc(0, y - w * 0.45, w * 0.62, 0.55, Math.PI - 0.55); g.stroke(); }
function rosado(g, dx, y, s) { g.fillStyle = 'rgba(255,120,150,.5)'; for (const k of [-1, 1]) { g.beginPath(); g.ellipse(k * dx, y, s * 1.25, s * 0.75, 0, 0, 6.3); g.fill(); } }
function bola(g, x, y, s, cor) { g.fillStyle = cor; g.beginPath(); g.arc(x, y, s, 0, 6.3); g.fill(); }
const ANTES = {
  fagulhas(g, r, o) { const a = Math.sin(o.t * 9 + o.f) * 0.3; g.fillStyle = '#ff8a50'; for (const k of [-1, 1]) { g.beginPath(); g.ellipse(k * r * 0.95, r * 0.05, r * 0.34, r * 0.17, k * (-0.7 + a), 0, 6.3); g.fill(); } g.fillStyle = '#d9502c'; for (const k of [-1, 1]) { g.beginPath(); g.ellipse(k * r * 0.36, r * 0.82, r * 0.26, r * 0.14, 0, 0, 6.3); g.fill(); } },
  orvalha(g, r) { g.fillStyle = 'rgba(143,220,255,.35)'; g.beginPath(); g.ellipse(0, r * 0.9, r * 1.25, r * 0.28, 0, 0, 6.3); g.fill(); g.fillStyle = '#6ec8f2'; for (const k of [-1, 1]) { g.beginPath(); g.ellipse(k * r * 0.95, r * 0.25, r * 0.28, r * 0.16, k * 0.6, 0, 6.3); g.fill(); } },
  cogumago(g, r) { g.fillStyle = '#d8cba4'; for (const k of [-1, 1]) { g.beginPath(); g.ellipse(k * r * 0.3, r * 0.98, r * 0.26, r * 0.14, 0, 0, 6.3); g.fill(); } },
  espinheiro(g, r, o) { const a = Math.sin(o.t * 3 + o.f) * 0.15; g.fillStyle = '#6fbf57'; for (const k of [-1, 1]) { g.beginPath(); g.ellipse(k * r * 1.15, r * 0.2, r * 0.5, r * 0.2, k * (0.5 + a), 0, 6.3); g.fill(); } },
  pedregao(g, r, o) { const b = Math.sin(o.t * 4 + o.f) * r * 0.05; for (const k of [-1, 1]) { g.fillStyle = '#7d7664'; g.beginPath(); g.ellipse(k * r * 1.12, r * 0.25 + k * b, r * 0.36, r * 0.55, k * 0.15, 0, 6.3); g.fill(); bola(g, k * r * 1.2, r * 0.75 + k * b, r * 0.33, '#9a937e'); } },
  cinzalada(g, r) { g.fillStyle = '#ffb03a'; for (const k of [-1, 1]) { g.beginPath(); g.moveTo(k * r * 0.2, r * 0.85); g.lineTo(k * r * 0.5, r * 1.2); g.lineTo(k * r * 0.1, r * 1.1); g.fill(); } }
};
const DEPOIS = {
  fagulhas(g, r) { g.fillStyle = 'rgba(255,255,225,.55)'; g.beginPath(); g.ellipse(0, r * 0.3, r * 0.3, r * 0.2, 0, 0, 6.3); g.fill(); sorriso(g, r * 0.42, r * 0.2); rosado(g, r * 0.5, r * 0.3, r * 0.1); },
  orvalha(g, r) { sorriso(g, r * 0.42, r * 0.18, '#1c3a55'); },
  cogumago(g, r) { g.fillStyle = 'rgba(30,70,30,.35)'; g.beginPath(); g.ellipse(0, -r * 0.13, r * 1.3, r * 0.14, 0, 0, 6.3); g.fill(); sorriso(g, r * 0.58, r * 0.17); rosado(g, r * 0.4, r * 0.48, r * 0.08); g.fillStyle = 'rgba(255,255,255,.4)'; g.beginPath(); g.ellipse(-r * 0.55, -r * 0.95, r * 0.3, r * 0.12, -0.5, 0, 6.3); g.fill(); },
  espinheiro(g, r) { sorriso(g, r * 0.2, r * 0.2); rosado(g, r * 0.52, r * 0.08, r * 0.09); g.fillStyle = '#fff'; g.beginPath(); g.moveTo(-r * 0.08, r * 0.2); g.lineTo(0, r * 0.34); g.lineTo(r * 0.08, r * 0.2); g.fill(); },
  zunivolt(g, r) { g.fillStyle = '#fff8dc'; g.beginPath(); g.ellipse(0, r * 0.02, r * 0.7, r * 0.17, 0, 0, 6.3); g.fill(); sorriso(g, -r * 0.08, r * 0.16); rosado(g, r * 0.52, -r * 0.14, r * 0.08); g.fillStyle = 'rgba(255,255,255,.45)'; g.beginPath(); g.ellipse(-r * 0.4, -r * 0.7, r * 0.2, r * 0.1, -0.6, 0, 6.3); g.fill(); },
  pedregao(g, r) { g.fillStyle = '#2c2920'; g.beginPath(); g.roundRect(-r * 0.36, r * 0.42, r * 0.72, r * 0.2, r * 0.06); g.fill(); g.fillStyle = '#e8e2cf'; for (const x of [-0.24, -0.06, 0.12]) g.fillRect(x * r, r * 0.42, r * 0.14, r * 0.1); bola(g, r * 0.55, -r * 0.7, r * 0.12, '#ffd9ec'); bola(g, r * 0.55, -r * 0.7, r * 0.05, '#ffe04d'); },
  cinzalada(g, r) { g.strokeStyle = '#7a2414'; g.lineWidth = r * 0.09; g.lineCap = 'round'; for (const k of [-1, 1]) { g.beginPath(); g.moveTo(k * r * 0.5, -r * 0.62); g.lineTo(k * r * 0.14, -r * 0.5); g.stroke(); } g.strokeStyle = 'rgba(200,90,20,.6)'; g.lineWidth = r * 0.06; for (const y of [0.3, 0.5]) { g.beginPath(); g.arc(0, y * r - r * 0.1, r * 0.22, 0.5, 2.64); g.stroke(); } },
  bolhuda(g, r) { rosado(g, r * 0.62, r * 0.18, r * 0.11); bola(g, r * 0.2, -r * 0.95, r * 0.2, 'rgba(160,220,255,.8)'); bola(g, r * 0.14, -r * 1.0, r * 0.06, '#fff'); },
  bolhinha(g, r) { rosado(g, r * 0.6, r * 0.25, r * 0.12); sorriso(g, r * 0.42, r * 0.2, '#1c3a55'); },
  zangao(g, r) { rosado(g, r * 0.5, -r * 0.1, r * 0.1); },
  rolapedra(g, r) { g.strokeStyle = '#3d392c'; g.lineWidth = r * 0.08; g.lineCap = 'round'; g.beginPath(); g.moveTo(-r * 0.16, r * 0.34); g.lineTo(r * 0.16, r * 0.34); g.stroke(); },
  colmeia(g, r) { g.fillStyle = 'rgba(255,255,255,.3)'; g.beginPath(); g.ellipse(-r * 0.4, -r * 0.5, r * 0.16, r * 0.5, 0.3, 0, 6.3); g.fill(); bola(g, -r * 0.5, r * 0.75, r * 0.14, '#ff8fb8'); bola(g, r * 0.55, r * 0.8, r * 0.12, '#ffe04d'); }
};
for (const k of new Set([...Object.keys(ANTES), ...Object.keys(DEPOIS)])) {
  const base = DES[k];
  DES[k] = (g, r, o) => { if (ANTES[k]) ANTES[k](g, r, o); base(g, r, o); if (DEPOIS[k]) DEPOIS[k](g, r, o); };
}

/* ---------- Feras com imagem pronta (tirada dos modelos 3D); as outras seguem no desenho simples ---------- */
const FOTO = {};
for (const [k, corte] of [['cascudo', 0.88], ['javabrasa', 1], ['coralina', 1]]) {
  const simples = DES[k], im = new Image();
  DES[k] = (g, r, o) => {
    if (!FOTO[k]) return simples(g, r, o);
    const s = r * 4.1, b = Math.sin(o.t * 5 + o.f) * r * 0.05;
    g.drawImage(im, 0, 0, 512, 512 * corte, -s / 2, -s * 0.56 - b, s, s * corte);
  };
  im.onload = () => {
    FOTO[k] = true;
    for (const c of document.querySelectorAll('[data-k="' + k + '"] canvas')) pintaArte(c, k);
    if (typeof S !== 'undefined' && S && S.maos[0].prox === k) pintaArte($('proxArte'), k);
    pintaHeroi();
  };
  im.src = 'img/' + k + '.png';
}

/* ---------- Acabamento das feras desenhadas: volume (luz de cima, sombra embaixo) e contorno escuro,
   para ficarem no mesmo estilo das que vieram de modelo 3D ---------- */
const BRILHO = document.createElement('canvas');
const TELA_A = document.createElement('canvas'), TELA_B = document.createElement('canvas');
for (const k of Object.keys(DES)) {
  if (['cascudo', 'javabrasa', 'coralina'].includes(k)) continue;
  const simples = DES[k];
  DES[k] = (g, r, o) => {
    const m = g.getTransform(), px = Math.hypot(m.a, m.b), n = Math.min(320, Math.ceil(r * 5 * px) + 4);
    if (n < 12) return simples(g, r, o);
    const cx = n / 2, cy = n * 0.6;
    for (const c of [TELA_A, TELA_B]) if (c.width !== n) { c.width = n; c.height = n; }
    const a = TELA_A.getContext('2d'), b = TELA_B.getContext('2d');
    a.setTransform(1, 0, 0, 1, 0, 0); a.globalCompositeOperation = 'source-over'; a.clearRect(0, 0, n, n);
    a.setTransform(px, 0, 0, px, cx, cy);
    simples(a, r, o);
    a.setTransform(1, 0, 0, 1, 0, 0); a.globalCompositeOperation = 'source-atop';
    const luz = a.createRadialGradient(cx - r * px * 0.45, cy - r * px * 0.9, 0, cx, cy - r * px * 0.2, r * px * 2.3);
    luz.addColorStop(0, 'rgba(255,255,255,.42)'); luz.addColorStop(0.4, 'rgba(255,255,255,0)'); luz.addColorStop(0.75, 'rgba(22,12,44,.16)'); luz.addColorStop(1, 'rgba(22,12,44,.42)');
    a.fillStyle = luz; a.fillRect(0, 0, n, n);
    b.setTransform(1, 0, 0, 1, 0, 0); b.globalCompositeOperation = 'source-over'; b.clearRect(0, 0, n, n);
    b.drawImage(TELA_A, 0, 0); b.globalCompositeOperation = 'source-in'; b.fillStyle = '#131a24'; b.fillRect(0, 0, n, n);
    const lado = n / px, x0 = -cx / px, y0 = -cy / px, e = Math.max(0.03, r * 0.075);
    for (let i = 0; i < 8; i++) g.drawImage(TELA_B, x0 + Math.cos(i * 0.785) * e, y0 + Math.sin(i * 0.785) * e, lado, lado);
    g.drawImage(TELA_A, x0, y0, lado, lado);
  };
}

/* ---------- Totens e Coração ---------- */
function rachas(g, f, pts) {
  if (f >= 0.6) return;
  g.strokeStyle = 'rgba(18,28,26,.75)'; g.lineWidth = 0.055; g.lineJoin = 'round';
  const n = f < 0.3 ? pts.length : Math.ceil(pts.length / 2);
  for (let i = 0; i < n; i++) { g.beginPath(); pts[i].forEach(([x, y], j) => (j ? g.lineTo(x, y) : g.moveTo(x, y))); g.stroke(); }
}
function dTotem(g, s, t) {
  const cor = LADO_COR[s.lado], esc2 = s.lado ? '#5a3791' : '#a98f3c';
  g.fillStyle = 'rgba(0,0,0,.34)'; g.beginPath(); g.ellipse(0.1, 0.78, 1.15, 0.42, 0, 0, 6.3); g.fill();
  if (!s.vivo) {
    for (const [x, y, w, a] of [[-0.6, 0.5, 0.55, 0.3], [0.1, 0.68, 0.7, -0.1], [0.6, 0.38, 0.45, 0.5], [-0.15, 0.22, 0.5, -0.4]]) {
      g.save(); g.translate(x, y); g.rotate(a);
      g.fillStyle = '#1b2422'; g.beginPath(); g.roundRect(-w / 2 - 0.05, -w / 3 - 0.05, w + 0.1, w * 0.66 + 0.1, 0.1); g.fill();
      g.fillStyle = '#69766d'; g.beginPath(); g.roundRect(-w / 2, -w / 3, w, w * 0.66, 0.08); g.fill();
      g.fillStyle = '#8d9a90'; g.fillRect(-w / 2 + 0.04, -w / 3 + 0.03, w - 0.08, w * 0.16);
      g.restore();
    }
    return;
  }
  // três blocos de pedra talhada, com contorno, luz de um lado e sombra do outro
  const blocos = [[0.78, 1.56, 0.7], [0.08, 1.34, 0.72], [-0.66, 1.14, 0.74]];
  for (const [y, w, h] of blocos) { g.fillStyle = '#18211f'; g.beginPath(); g.roundRect(-w / 2 - 0.07, y - h - 0.07, w + 0.14, h + 0.14, 0.16); g.fill(); }
  for (const [y, w, h] of blocos) {
    const gr = g.createLinearGradient(-w / 2, 0, w / 2, 0); gr.addColorStop(0, '#c3cec2'); gr.addColorStop(0.45, '#9aa89c'); gr.addColorStop(1, '#5d6b62');
    g.fillStyle = gr; g.beginPath(); g.roundRect(-w / 2, y - h, w, h, 0.11); g.fill();
    g.fillStyle = 'rgba(255,255,255,.2)'; g.fillRect(-w / 2 + 0.08, y - h + 0.05, w - 0.16, 0.07);
    g.fillStyle = 'rgba(20,30,28,.22)'; g.fillRect(-w / 2 + 0.05, y - 0.11, w - 0.1, 0.09);
  }
  // musgo e faixa de runas na cor do lado
  g.fillStyle = '#4f9a3f'; for (const [mx, my, mw] of [[-0.6, 0.1, 0.22], [0.5, -0.62, 0.2], [-0.3, -1.38, 0.24]]) { g.beginPath(); g.ellipse(mx, my, mw, 0.09, 0, 0, 6.3); g.fill(); }
  const brilho = 0.75 + 0.25 * Math.sin(t * 3 + s.id);
  g.strokeStyle = rgba(cor, brilho); g.lineWidth = 0.07; g.lineJoin = 'round'; g.lineCap = 'round';
  g.beginPath(); g.moveTo(-0.6, 0.38); g.lineTo(-0.4, 0.55); g.lineTo(-0.2, 0.38); g.lineTo(0, 0.55); g.lineTo(0.2, 0.38); g.lineTo(0.4, 0.55); g.lineTo(0.6, 0.38); g.stroke();
  // rosto talhado: olhos acesos, sobrancelha e boca
  g.fillStyle = '#263330'; g.beginPath(); g.roundRect(-0.5, -0.5, 0.36, 0.3, 0.06); g.roundRect(0.14, -0.5, 0.36, 0.3, 0.06); g.fill();
  g.save(); g.shadowColor = cor; g.shadowBlur = esc * dpr * 0.35;
  g.fillStyle = cor; g.fillRect(-0.44, -0.42, 0.24, 0.15); g.fillRect(0.2, -0.42, 0.24, 0.15);
  g.restore();
  g.strokeStyle = '#263330'; g.lineWidth = 0.09; g.beginPath(); g.moveTo(-0.55, -0.6); g.lineTo(-0.12, -0.5); g.moveTo(0.55, -0.6); g.lineTo(0.12, -0.5); g.stroke();
  g.fillStyle = '#263330'; g.beginPath(); g.roundRect(-0.3, -0.08, 0.6, 0.12, 0.04); g.fill();
  g.fillStyle = '#cfd8cc'; for (const x of [-0.2, 0, 0.2]) g.fillRect(x - 0.05, -0.08, 0.1, 0.07);
  rachas(g, s.hp / s.hpMax, [[[-0.6, 0.7], [-0.4, 0.4], [-0.55, 0.15]], [[0.3, -0.05], [0.15, -0.3], [0.35, -0.55]], [[0.55, 0.7], [0.35, 0.45], [0.5, 0.2]], [[-0.2, -0.7], [-0.05, -1.0], [-0.25, -1.25]]]);
  // cristal no topo, flutuando
  const b = Math.sin(t * 2 + s.id) * 0.06;
  g.save(); g.translate(0, -1.72 + b); g.shadowColor = cor; g.shadowBlur = esc * dpr * 0.6;
  g.fillStyle = '#18211f'; g.beginPath(); g.moveTo(0, -0.44); g.lineTo(0.36, 0); g.lineTo(0, 0.36); g.lineTo(-0.36, 0); g.closePath(); g.fill();
  const gc = g.createLinearGradient(0, -0.38, 0, 0.3); gc.addColorStop(0, '#ffffff'); gc.addColorStop(0.5, cor); gc.addColorStop(1, esc2);
  g.fillStyle = gc; g.beginPath(); g.moveTo(0, -0.38); g.lineTo(0.3, 0); g.lineTo(0, 0.3); g.lineTo(-0.3, 0); g.closePath(); g.fill();
  g.restore();
  g.fillStyle = 'rgba(255,255,255,.45)'; g.beginPath(); g.moveTo(0, -2.1 + b); g.lineTo(0.3, -1.72 + b); g.lineTo(0, -1.64 + b); g.closePath(); g.fill();
}
function dCoracao(g, s, t) {
  const cor = LADO_COR[s.lado], esc2 = s.lado ? '#5a3791' : '#a98f3c', f = s.hp / s.hpMax;
  g.fillStyle = 'rgba(0,0,0,.34)'; g.beginPath(); g.ellipse(0.1, 1.0, 1.6, 0.58, 0, 0, 6.3); g.fill();
  // pedestal em dois degraus, com runas
  g.fillStyle = '#18211f'; g.beginPath(); g.ellipse(0, 0.82, 1.45, 0.56, 0, 0, 6.3); g.fill();
  g.fillStyle = '#5d6b62'; g.beginPath(); g.ellipse(0, 0.84, 1.38, 0.5, 0, 0, 6.3); g.fill();
  g.fillStyle = '#84928a'; g.beginPath(); g.ellipse(0, 0.72, 1.38, 0.5, 0, 0, 6.3); g.fill();
  g.fillStyle = '#6a786f'; g.beginPath(); g.ellipse(0, 0.62, 1.0, 0.36, 0, 0, 6.3); g.fill();
  g.fillStyle = '#a9b6ab'; g.beginPath(); g.ellipse(0, 0.54, 1.0, 0.36, 0, 0, 6.3); g.fill();
  const brilho = s.vivo ? 0.6 + 0.3 * Math.sin(t * 3) : 0.15;
  g.fillStyle = rgba(cor, brilho);
  for (let i = 0; i < 8; i++) { const a = i * 0.785 + 0.39; g.beginPath(); g.ellipse(Math.cos(a) * 1.18, 0.72 + Math.sin(a) * 0.42, 0.09, 0.05, 0, 0, 6.3); g.fill(); }
  if (!s.vivo) {
    g.fillStyle = '#4a4458'; for (const [x, y, w] of [[-0.4, 0.4, 0.4], [0.3, 0.45, 0.5], [0, 0.2, 0.35]]) { g.beginPath(); g.moveTo(x, y - w * 0.6); g.lineTo(x + w * 0.5, y); g.lineTo(x, y + w * 0.3); g.lineTo(x - w * 0.5, y); g.closePath(); g.fill(); }
    return;
  }
  const p = Math.sin(t * (f < 0.35 ? 7 : 2.4)) * 0.08;       // bate mais rápido quando está por um fio
  // lascas girando em volta (as de trás primeiro)
  const lasca = frente => {
    for (let i = 0; i < 4; i++) {
      const a = t * 0.9 + i * 1.571, z = Math.sin(a);
      if ((z > 0) !== frente) continue;
      const x = Math.cos(a) * 1.15, y = -0.7 + z * 0.3 + Math.sin(t * 2 + i) * 0.08, k = 0.14 + 0.04 * z;
      g.fillStyle = '#18211f'; g.beginPath(); g.moveTo(x, y - k * 1.9); g.lineTo(x + k * 1.2, y); g.lineTo(x, y + k * 1.5); g.lineTo(x - k * 1.2, y); g.closePath(); g.fill();
      g.fillStyle = cor; g.beginPath(); g.moveTo(x, y - k * 1.5); g.lineTo(x + k * 0.85, y); g.lineTo(x, y + k * 1.1); g.lineTo(x - k * 0.85, y); g.closePath(); g.fill();
    }
  };
  lasca(false);
  g.save(); g.shadowColor = cor; g.shadowBlur = esc * dpr * 0.9;
  g.fillStyle = '#18211f'; g.beginPath(); g.moveTo(0, -2.32 - p); g.lineTo(0.9, -0.8); g.lineTo(0, 0.7); g.lineTo(-0.9, -0.8); g.closePath(); g.fill();
  g.restore();
  const gr = g.createLinearGradient(0, -2.2, 0, 0.6); gr.addColorStop(0, '#ffffff'); gr.addColorStop(0.45, cor); gr.addColorStop(1, esc2);
  g.fillStyle = gr; g.beginPath(); g.moveTo(0, -2.2 - p); g.lineTo(0.8, -0.8); g.lineTo(0, 0.6); g.lineTo(-0.8, -0.8); g.closePath(); g.fill();
  // facetas: uma clara, uma escura e o risco do meio
  g.fillStyle = 'rgba(255,255,255,.38)'; g.beginPath(); g.moveTo(0, -2.2 - p); g.lineTo(-0.8, -0.8); g.lineTo(-0.22, -0.95); g.closePath(); g.fill();
  g.fillStyle = 'rgba(20,10,40,.22)'; g.beginPath(); g.moveTo(0.8, -0.8); g.lineTo(0, 0.6); g.lineTo(0.22, -0.95); g.closePath(); g.fill();
  g.strokeStyle = 'rgba(255,255,255,.4)'; g.lineWidth = 0.04; g.beginPath(); g.moveTo(0, -2.2 - p); g.lineTo(-0.22, -0.95); g.lineTo(0, 0.6); g.moveTo(0, -2.2 - p); g.lineTo(0.22, -0.95); g.lineTo(0, 0.6); g.moveTo(-0.8, -0.8); g.lineTo(-0.22, -0.95); g.lineTo(0.22, -0.95); g.lineTo(0.8, -0.8); g.stroke();
  const cint = 0.5 + 0.5 * Math.sin(t * 1.7);
  g.fillStyle = 'rgba(255,255,255,' + (0.5 * cint).toFixed(2) + ')'; g.beginPath(); g.ellipse(-0.3, -1.35, 0.07, 0.22, 0.5, 0, 6.3); g.fill();
  rachas(g, f, [[[-0.3, -1.4], [-0.1, -1.0], [-0.35, -0.6]], [[0.4, -0.9], [0.15, -0.6], [0.3, -0.2]], [[0.05, -1.8], [0.2, -1.4], [0, -1.15]], [[-0.45, -0.5], [-0.2, -0.2], [-0.25, 0.15]]]);
  lasca(true);
}

/* ---------- Tela e fundo ---------- */
function ajusta() {
  const pal = $('palco'), lw = pal.clientWidth, lh = pal.clientHeight;
  if (lw < 20 || lh < 20) return;
  esc = Math.max(6, Math.floor(Math.min(lw / W, lh / H) * 100) / 100);
  dpr = Math.min(2, window.devicePixelRatio || 1);
  cv.style.width = W * esc + 'px'; cv.style.height = H * esc + 'px';
  cv.width = Math.round(W * esc * dpr); cv.height = Math.round(H * esc * dpr);
  fundo.width = cv.width; fundo.height = cv.height;
  pintaFundo();
}
function pintaFundo() {
  const g = fundo.getContext('2d'), T = TEMAS[temaAtual] || TEMAS.vale;
  if (!fundo.width) return;
  g.setTransform(esc * dpr, 0, 0, esc * dpr, 0, 0);
  let seed = 11; const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
  const naFenda = y => y > FY0 - 0.9 && y < FY1 + 0.9;
  // gramado: mais frio no lado do rival, mais quente no seu
  const gr = g.createLinearGradient(0, 0, 0, H);
  gr.addColorStop(0, T.chao[0]); gr.addColorStop(0.44, T.chao[1]); gr.addColorStop(0.56, T.chao[2]); gr.addColorStop(1, T.chao[3]);
  g.fillStyle = gr; g.fillRect(0, 0, W, H);
  // manchas grandes de luz e sombra
  for (let i = 0; i < 46; i++) {
    const x = rnd() * W, y = rnd() * H, r = 1.2 + rnd() * 2.6, claro = rnd() < 0.5;
    const m = g.createRadialGradient(x, y, 0, x, y, r);
    m.addColorStop(0, claro ? T.mancha : 'rgba(8,24,22,.16)'); m.addColorStop(1, 'rgba(0,0,0,0)');
    g.fillStyle = m; g.fillRect(x - r, y - r, r * 2, r * 2);
  }
  // xadrez bem leve, para dar noção de distância
  g.fillStyle = 'rgba(255,255,255,.028)';
  for (let y = 0; y < H; y++) for (let x = (y % 2); x < W; x += 2) if (!naFenda(y + 0.5)) g.fillRect(x, y, 1, 1);
  // trilhas de terra batida do Coração aos totens e às pontes
  g.lineCap = 'round'; g.lineJoin = 'round';
  const trilhas = () => { for (const [yC, yT, yP] of [[29, 25.5, 17], [3, 6.5, 15]]) for (const x of [3.5, 14.5]) { g.beginPath(); g.moveTo(9, yC); g.lineTo(x, yT); g.lineTo(x, yP); g.stroke(); } };
  g.strokeStyle = 'rgba(40,30,16,.28)'; g.lineWidth = 2.0; trilhas();
  g.strokeStyle = T.trilha; g.lineWidth = 1.6; trilhas();
  g.strokeStyle = 'rgba(214,190,140,.16)'; g.lineWidth = 0.9; trilhas();
  // calçamento de pedra sob os totens e os Corações
  for (const [x, y, r] of [[3.5, 25.5, 1.7], [14.5, 25.5, 1.7], [9, 29, 2.3], [3.5, 6.5, 1.7], [14.5, 6.5, 1.7], [9, 3, 2.3]]) {
    g.fillStyle = 'rgba(20,30,28,.35)'; g.beginPath(); g.ellipse(x, y + 0.75, r + 0.15, r * 0.52 + 0.1, 0, 0, 6.3); g.fill();
    g.fillStyle = '#6f7d74'; g.beginPath(); g.ellipse(x, y + 0.7, r, r * 0.5, 0, 0, 6.3); g.fill();
    g.fillStyle = '#84928a'; g.beginPath(); g.ellipse(x, y + 0.62, r * 0.86, r * 0.42, 0, 0, 6.3); g.fill();
    g.strokeStyle = 'rgba(30,42,40,.35)'; g.lineWidth = 0.05;
    for (let i = 0; i < 8; i++) { const a = i * 0.785 + 0.3; g.beginPath(); g.moveTo(x + Math.cos(a) * r * 0.3, y + 0.62 + Math.sin(a) * r * 0.15); g.lineTo(x + Math.cos(a) * r * 0.84, y + 0.62 + Math.sin(a) * r * 0.41); g.stroke(); }
  }
  // tufos de capim
  g.lineWidth = 0.05;
  for (let i = 0; i < 520; i++) {
    const x = rnd() * W, y = rnd() * H, h = 0.14 + rnd() * 0.16;
    if (naFenda(y)) continue;
    g.strokeStyle = rnd() < 0.5 ? T.capim[0] : T.capim[1];
    g.beginPath(); g.moveTo(x - 0.07, y); g.lineTo(x - 0.11, y - h * 0.8); g.moveTo(x, y); g.lineTo(x, y - h); g.moveTo(x + 0.07, y); g.lineTo(x + 0.12, y - h * 0.75); g.stroke();
  }
  // flores e pedras soltas
  for (let i = 0; i < 70; i++) {
    const x = 0.4 + rnd() * (W - 0.8), y = 0.4 + rnd() * (H - 0.8);
    if (naFenda(y)) continue;
    if (rnd() < 0.55) {
      const cor = ['#f6e9bd', '#ff9fb5', '#b9a2ff', '#ffe04d'][Math.floor(rnd() * 4)];
      g.fillStyle = cor; for (let k = 0; k < 5; k++) { const a = k * 1.257; g.beginPath(); g.arc(x + Math.cos(a) * 0.07, y + Math.sin(a) * 0.07, 0.05, 0, 6.3); g.fill(); }
      g.fillStyle = '#fff7d6'; g.beginPath(); g.arc(x, y, 0.035, 0, 6.3); g.fill();
    } else {
      const s = 0.14 + rnd() * 0.16;
      g.fillStyle = 'rgba(10,20,18,.35)'; g.beginPath(); g.ellipse(x + 0.04, y + s * 0.45, s * 1.1, s * 0.4, 0, 0, 6.3); g.fill();
      g.fillStyle = '#7c8a82'; g.beginPath(); g.ellipse(x, y, s, s * 0.72, rnd(), 0, 6.3); g.fill();
      g.fillStyle = '#a9b6ab'; g.beginPath(); g.ellipse(x - s * 0.25, y - s * 0.25, s * 0.5, s * 0.3, 0, 0, 6.3); g.fill();
    }
  }
  // a fenda: beirada de rocha, paredão e névoa brilhando no fundo
  const borda = (y, amp) => { const pts = []; for (let x = -0.5; x <= W + 0.5; x += 0.6) pts.push([x, y + (rnd() - 0.5) * amp]); return pts; };
  const cima = borda(FY0 + 0.05, 0.4), baixo = borda(FY1 - 0.05, 0.4);
  const forma = (a, b) => { g.beginPath(); a.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y))); b.slice().reverse().forEach(([x, y]) => g.lineTo(x, y)); g.closePath(); };
  forma(cima.map(([x, y]) => [x, y - 0.28]), baixo.map(([x, y]) => [x, y + 0.28])); g.fillStyle = '#5d6b60'; g.fill();          // beirada de pedra
  forma(cima.map(([x, y]) => [x, y - 0.12]), baixo.map(([x, y]) => [x, y + 0.12])); g.fillStyle = '#8b9a8c'; g.fill();
  forma(cima, baixo);
  const gf = g.createLinearGradient(0, FY0, 0, FY1); gf.addColorStop(0, '#2a2f33'); gf.addColorStop(0.28, '#0c1418'); gf.addColorStop(0.6, '#04090c'); gf.addColorStop(1, '#0a1114');
  g.fillStyle = gf; g.fill();
  g.save(); forma(cima, baixo); g.clip();
  g.strokeStyle = 'rgba(120,130,125,.22)'; g.lineWidth = 0.06;                      // estrias do paredão
  for (let x = 0.2; x < W; x += 0.35 + rnd() * 0.4) { g.beginPath(); g.moveTo(x, FY0 - 0.2); g.lineTo(x + (rnd() - 0.5) * 0.3, FY0 + 0.45 + rnd() * 0.3); g.stroke(); }
  for (let i = 0; i < 9; i++) {                                                       // névoa
    const x = rnd() * W, r = 1.2 + rnd() * 1.6, m = g.createRadialGradient(x, FY1 - 0.45, 0, x, FY1 - 0.45, r);
    m.addColorStop(0, rgba(T.nevoa, 0.2)); m.addColorStop(1, rgba(T.nevoa, 0));
    g.fillStyle = m; g.fillRect(x - r, FY0, r * 2, FY1 - FY0);
  }
  g.fillStyle = 'rgba(160,255,235,.5)'; for (let i = 0; i < 26; i++) { g.beginPath(); g.arc(rnd() * W, FY0 + 0.7 + rnd() * 1.1, 0.03 + rnd() * 0.03, 0, 6.3); g.fill(); }
  g.restore();
  // pontes de pedra, com sombra, parapeito e lajes
  for (const p of PONTES) {
    if (p.central) continue;
    const x0 = p.x - p.w / 2, y0 = FY0 - 0.4, alt = FY1 - FY0 + 0.8;
    g.fillStyle = 'rgba(0,0,0,.4)'; g.beginPath(); g.roundRect(x0 + 0.18, y0 + 0.1, p.w, alt, 0.12); g.fill();
    const gp = g.createLinearGradient(x0, 0, x0 + p.w, 0); gp.addColorStop(0, '#98a69b'); gp.addColorStop(0.5, '#86948a'); gp.addColorStop(1, '#6c7a71');
    g.fillStyle = gp; g.beginPath(); g.roundRect(x0, y0, p.w, alt, 0.12); g.fill();
    g.strokeStyle = 'rgba(30,45,42,.4)'; g.lineWidth = 0.05;
    let linha = 0;
    for (let y = y0 + 0.42; y < y0 + alt - 0.1; y += 0.42, linha++) {
      g.beginPath(); g.moveTo(x0 + 0.2, y); g.lineTo(x0 + p.w - 0.2, y); g.stroke();
      for (let x = x0 + 0.2 + (linha % 2 ? 0.45 : 0.9); x < x0 + p.w - 0.2; x += 0.9) { g.beginPath(); g.moveTo(x, y - 0.42); g.lineTo(x, y); g.stroke(); }
    }
    for (const xx of [x0, x0 + p.w - 0.2]) {
      g.fillStyle = '#b4c1b5'; g.fillRect(xx, y0, 0.2, alt);
      g.fillStyle = 'rgba(30,45,42,.3)'; g.fillRect(xx + (xx === x0 ? 0.2 : -0.06), y0, 0.06, alt);
      g.fillStyle = '#c9d4c8'; for (const yy of [y0, y0 + alt - 0.3]) g.fillRect(xx - 0.06, yy, 0.32, 0.3);
    }
  }
  // pedras em pé com runa, cogumelos e copas de árvore nos cantos
  for (const [x, y, cor] of [[0.75, 11.2, COR.ocaso], [17.25, 12.6, COR.ocaso], [0.75, 20.4, COR.luar], [17.25, 21.8, COR.luar]]) {
    g.fillStyle = 'rgba(8,18,16,.42)'; g.beginPath(); g.ellipse(x + 0.08, y + 0.1, 0.5, 0.2, 0, 0, 6.3); g.fill();
    g.fillStyle = '#18211f'; g.beginPath(); g.roundRect(x - 0.36, y - 1.26, 0.72, 1.42, 0.3); g.fill();
    const gm = g.createLinearGradient(x - 0.3, 0, x + 0.3, 0); gm.addColorStop(0, '#b4c1b5'); gm.addColorStop(1, '#5f6d64');
    g.fillStyle = gm; g.beginPath(); g.roundRect(x - 0.3, y - 1.2, 0.6, 1.3, 0.26); g.fill();
    g.strokeStyle = rgba(cor, 0.85); g.lineWidth = 0.06; g.beginPath(); g.moveTo(x, y - 0.95); g.lineTo(x, y - 0.3); g.moveTo(x - 0.14, y - 0.72); g.lineTo(x, y - 0.56); g.lineTo(x + 0.14, y - 0.72); g.stroke();
    g.fillStyle = '#4f9a3f'; g.beginPath(); g.ellipse(x - 0.1, y - 1.16, 0.2, 0.08, 0, 0, 6.3); g.fill();
  }
  for (let i = 0; i < 14; i++) {
    const x = 0.5 + rnd() * (W - 1), y = 0.6 + rnd() * (H - 1.2);
    if (naFenda(y) || Math.abs(x - 3.5) < 1.2 || Math.abs(x - 14.5) < 1.2) continue;
    for (const [dx, s] of [[0, 0.13], [0.2, 0.09]]) {
      g.fillStyle = '#f1e7c6'; g.fillRect(x + dx - s * 0.25, y - s * 0.6, s * 0.5, s);
      g.fillStyle = i % 2 ? '#e0554a' : '#c88ae8'; g.beginPath(); g.ellipse(x + dx, y - s * 0.6, s, s * 0.7, 0, Math.PI, 0); g.fill();
      g.fillStyle = 'rgba(255,255,255,.8)'; g.beginPath(); g.arc(x + dx - s * 0.3, y - s * 0.85, s * 0.18, 0, 6.3); g.fill();
    }
  }
  for (const [x, y, r] of [[0, 0.2, 1.5], [W, 0.3, 1.4], [0, H - 0.2, 1.5], [W, H - 0.3, 1.6], [-0.3, 13.2, 1.1], [W + 0.3, 18.8, 1.1]]) {
    g.fillStyle = 'rgba(4,12,12,.4)'; g.beginPath(); g.arc(x + 0.25, y + 0.35, r, 0, 6.3); g.fill();
    for (const [dx, dy, k, c] of [[0, 0, 1, T.copa[0]], [-0.25, -0.3, 0.72, T.copa[1]], [0.3, 0.1, 0.5, T.copa[1]], [-0.35, -0.45, 0.4, T.copa[2]]]) { g.fillStyle = c; g.beginPath(); g.arc(x + dx * r, y + dy * r, r * k, 0, 6.3); g.fill(); }
    g.fillStyle = 'rgba(170,225,140,.3)'; g.beginPath(); g.arc(x - 0.42 * r, y - 0.5 * r, r * 0.2, 0, 6.3); g.fill();
  }
  // moitas nas beiradas e escurecido nos cantos
  for (let i = 0; i < 44; i++) {
    const esq = i % 2 === 0, x = esq ? rnd() * 0.35 : W - rnd() * 0.35, y = rnd() * H, s = 0.35 + rnd() * 0.3;
    if (naFenda(y)) continue;
    g.fillStyle = 'rgba(8,18,16,.4)'; g.beginPath(); g.ellipse(x, y + s * 0.5, s * 1.1, s * 0.45, 0, 0, 6.3); g.fill();
    g.fillStyle = T.moita[0]; g.beginPath(); g.arc(x, y, s, 0, 6.3); g.fill();
    g.fillStyle = T.moita[1]; g.beginPath(); g.arc(x - s * 0.2, y - s * 0.25, s * 0.68, 0, 6.3); g.fill();
    g.fillStyle = 'rgba(160,220,130,.35)'; g.beginPath(); g.arc(x - s * 0.32, y - s * 0.4, s * 0.3, 0, 6.3); g.fill();
  }
  g.save(); g.globalCompositeOperation = 'lighter';
  for (const [x, l, a] of [[2.5, 2.2, 0.034], [7.5, 3.4, 0.028], [13, 1.8, 0.03], [16.5, 2.6, 0.022]]) {
    const lg = g.createLinearGradient(x, 0, x + 6, H); lg.addColorStop(0, 'rgba(255,240,190,' + a * 1.6 + ')'); lg.addColorStop(0.6, 'rgba(255,240,190,' + a + ')'); lg.addColorStop(1, 'rgba(255,240,190,0)');
    g.fillStyle = lg; g.beginPath(); g.moveTo(x, -1); g.lineTo(x + l, -1); g.lineTo(x + l + 7, H + 1); g.lineTo(x + 5.5, H + 1); g.closePath(); g.fill();
  }
  g.restore();
  const vg = g.createRadialGradient(W / 2, H / 2, H * 0.3, W / 2, H / 2, H * 0.66);
  vg.addColorStop(0, 'rgba(4,10,12,0)'); vg.addColorStop(1, 'rgba(4,10,12,.5)');
  g.fillStyle = vg; g.fillRect(0, 0, W, H);
}
function txt(g, s, x, y, tam, cor, o) {
  o = o || {};
  g.save(); g.setTransform(dpr, 0, 0, dpr, 0, 0);
  const px = Math.max(9, tam * esc);
  g.font = (o.peso || 700) + ' ' + px + 'px ' + (o.display ? FD : FT);
  g.textAlign = 'center'; g.textBaseline = 'middle';
  if (o.borda !== false) { g.lineWidth = Math.max(2, px * 0.2); g.strokeStyle = 'rgba(6,14,15,.85)'; g.lineJoin = 'round'; g.strokeText(s, x * esc, y * esc); }
  g.fillStyle = cor; g.fillText(s, x * esc, y * esc);
  g.restore();
}
// Plaquinha com nome e vida, para quando o mouse para em cima de alguém.
function placa(g, s, x, y, cor) {
  g.save(); g.setTransform(dpr, 0, 0, dpr, 0, 0);
  const px = Math.max(12, 0.62 * esc);
  g.font = '700 ' + px + 'px ' + FT; g.textAlign = 'center'; g.textBaseline = 'middle';
  const larg = g.measureText(s).width + px * 1.1, alt = px * 1.7;
  const cx = clamp(x * esc, larg / 2 + 4, W * esc - larg / 2 - 4), cy = Math.max(alt, y * esc);
  g.fillStyle = 'rgba(6,14,15,.88)'; g.fillRect(cx - larg / 2, cy - alt / 2, larg, alt);
  g.fillStyle = cor; g.fillRect(cx - larg / 2, cy - alt / 2, 3, alt);
  g.fillStyle = COR.nevoa; g.fillText(s, cx, cy);
  g.restore();
}
function barra(g, x, y, larg, f, cor) {
  g.fillStyle = 'rgba(6,14,15,.85)'; g.fillRect(x - larg / 2 - 0.05, y - 0.05, larg + 0.1, 0.25);
  g.fillStyle = cor; g.fillRect(x - larg / 2, y, larg * clamp(f, 0, 1), 0.15);
  g.fillStyle = 'rgba(255,255,255,.35)'; g.fillRect(x - larg / 2, y, larg * clamp(f, 0, 1), 0.05);
}

function dUnid(g, u, t, alfa) {
  const k = u.nasce > 0 ? 1 - u.nasce / T_NASCE : 1;
  let cai = 0, sx = 1, sy = 1, a = alfa || 1;
  if (k < 1) {
    if (u.voa || u.predio) { sx = sy = 0.4 + 0.6 * k; a *= 0.3 + 0.7 * k; }
    else if (k < 0.55) { const q = k / 0.55; cai = -(1 - q) * (1 - q) * 2.6; sx = 0.9; sy = 1.12; a *= 0.4 + 0.6 * q; }
    else { const p = (k - 0.55) / 0.45, amp = 0.3 * Math.sin(p * Math.PI) * (1 - p); sx = 1 + amp; sy = 1 - amp; }
  }
  g.save(); g.translate(u.x, u.y); g.globalAlpha = a;
  g.fillStyle = 'rgba(4,12,12,.34)'; g.beginPath(); g.ellipse(0.06, u.r * 0.7, u.r * (u.voa ? 0.9 : 1.3), u.r * (u.voa ? 0.36 : 0.56), 0, 0, 6.3); g.fill();
  // marca do lado: anel cheio para você, tracejado para o rival
  g.fillStyle = u.lado === 0 ? 'rgba(246,233,189,.2)' : 'rgba(183,124,255,.24)';
  g.strokeStyle = LADO_COR[u.lado]; g.lineWidth = 0.06;
  if (u.lado === 1) g.setLineDash([0.16, 0.12]);
  g.beginPath(); g.ellipse(0, u.r * 0.62, u.r * 1.36, u.r * 0.6, 0, 0, 6.3); g.fill(); g.stroke(); g.setLineDash([]);
  if (u.cura && k >= 1) { g.strokeStyle = 'rgba(143,220,255,' + (0.16 + 0.1 * Math.sin(t * 3)) + ')'; g.lineWidth = 0.06; g.beginPath(); g.arc(0, 0, u.raioCura, 0, 6.3); g.stroke(); }
  if (u.raiz > 0) {
    g.strokeStyle = '#4f9a3f'; g.lineWidth = 0.1; g.lineCap = 'round';
    for (let i = 0; i < 5; i++) { const q = i * 1.257 + u.id; g.beginPath(); g.moveTo(Math.cos(q) * u.r * 1.3, u.r * 0.6 + Math.sin(q) * u.r * 0.5); g.quadraticCurveTo(Math.cos(q) * u.r * 0.9, -u.r * 0.2, Math.cos(q + 0.8) * u.r * 0.4, -u.r * 0.5); g.stroke(); }
  }
  const andando = !u.voa && !u.predio && u.tMov != null && S.t - u.tMov < 0.12, pa = andando ? Math.sin(u.anda * 5) : 0;
  const sobe = u.voa ? -0.7 + Math.sin(t * 5 + u.id) * 0.1 : -Math.abs(pa) * 0.15;
  const gk = clamp(u.golpe / 0.18, 0, 1), bote = gk * (u.proj ? -0.1 : 0.3);     // quem atira recua, quem bate avança
  g.translate(u.dx * bote + (u.rx || 0), sobe + cai + u.dy * bote + (u.ry || 0));
  const resp = calmo ? 0 : Math.sin(t * 2.6 + u.id * 1.3) * 0.035;                  // respiração
  g.translate(0, u.r * 0.8); g.scale(sx * (1 - resp), sy * (1 + resp)); g.translate(0, -u.r * 0.8);
  if (andando) { g.translate(0, u.r * 0.8); g.rotate(pa * 0.1 + u.dx * 0.07); g.scale(1 - Math.abs(pa) * 0.05, 1 + Math.abs(pa) * 0.08); g.translate(0, -u.r * 0.8); }
  else if (u.voa && !calmo) g.rotate(Math.sin(t * 2.2 + u.id) * 0.07 + u.dx * 0.12);
  if (u.flash > 0) { const q = u.flash / 0.12; g.scale(1 + 0.13 * q, 1 - 0.1 * q); }      // apanhou: achata um instante
  if (gk > 0) { g.rotate(u.dx * 0.32 * gk * (u.proj ? -1 : 1)); g.scale(1 + 0.16 * gk, 1 - 0.1 * gk); }
  PISCA = !calmo && ((t * 0.31 + u.id * 0.618) % 1) > 0.96 ? 0.12 : 1;        // estica e achata a partir dos pés
  const vis = u.predio ? 1.15 : 1.38;
  g.translate(0, -u.r * (vis - 1) * 0.75);
  DES[u.chave](g, u.r * vis, { t, f: u.id });
  if (u.flash > 0) { g.globalCompositeOperation = 'lighter'; g.globalAlpha = a * 0.75 * (u.flash / 0.12); DES[u.chave](g, u.r * vis, { t, f: u.id }); g.globalCompositeOperation = 'source-over'; g.globalAlpha = a; }
  PISCA = 1;
  g.translate(0, u.r * (vis - 1) * 0.75);
  if (u.atord > 0) {
    g.fillStyle = COR.eletrico;
    for (let i = 0; i < 3; i++) { const q = t * 7 + i * 2.094; g.beginPath(); g.arc(Math.cos(q) * u.r * 0.9, -u.r * 1.9 + Math.sin(q) * u.r * 0.25, 0.09, 0, 6.3); g.fill(); }
  }
  g.restore();
  if (u.hp < u.hpMax && u.vivo) barra(g, u.x, u.y - u.r * 2.75 - (u.voa ? 0.7 : 0) - (u.predio ? 0.2 : 0), Math.max(0.7, u.r * 2), u.hp / u.hpMax, LADO_COR[u.lado]);
}
function dEstr(g, s, t) {
  const tr = s.treme > 0 ? Math.sin(s.treme * 80) * 0.07 : 0;
  g.save(); g.translate(s.x + tr, s.y);
  const rec = s.vivo && s.alvo && s.cd > s.cad - 0.16 ? (s.cd - (s.cad - 0.16)) / 0.16 : 0;      // acabou de atirar
  if (rec > 0) { g.translate(0, 0.9); g.scale(1 + 0.08 * rec, 1 - 0.07 * rec); g.translate(0, -0.9); }
  if (s.tipo === 'totem') dTotem(g, s, t); else dCoracao(g, s, t);
  if (s.flash > 0 && s.vivo) { g.globalAlpha = 0.4 * (s.flash / 0.12); g.fillStyle = '#fff'; g.beginPath(); g.arc(0, -0.4, s.r * 1.2, 0, 6.3); g.fill(); }
  if (s.atord > 0 && s.vivo) { g.globalAlpha = 1; g.fillStyle = COR.eletrico; for (let i = 0; i < 3; i++) { const q = t * 7 + i * 2.094; g.beginPath(); g.arc(Math.cos(q) * 0.6, -2.3 + Math.sin(q) * 0.18, 0.1, 0, 6.3); g.fill(); } }
  g.restore();
  if (s.vivo) {
    const topo = s.tipo === 'totem' ? 2.35 : 2.75;
    barra(g, s.x, s.y - topo, 1.8, s.hp / s.hpMax, LADO_COR[s.lado]);
    if (s.hp < s.hpMax) txt(g, String(Math.ceil(s.hp)), s.x, s.y - topo - 0.4, 0.5, COR.nevoa);
  }
}

/* ---------- Partículas com forma ---------- */
function dParte(g, p) {
  const al = clamp(p.t / p.max * 1.6, 0, 1), k = 1 - p.t / p.max, r = p.r;
  g.globalAlpha = al; g.fillStyle = p.cor;
  if (!p.f) { g.beginPath(); g.arc(p.x, p.y, r, 0, 6.3); g.fill(); return; }
  g.save(); g.translate(p.x, p.y);
  const gota = s => { g.beginPath(); g.moveTo(0, -s * 1.9); g.quadraticCurveTo(s * 1.2, 0, 0, s * 0.8); g.quadraticCurveTo(-s * 1.2, 0, 0, -s * 1.9); g.fill(); };
  if (p.f === 'fumo') { g.globalAlpha = al * 0.42; g.beginPath(); g.arc(0, 0, r * (1 + k * 1.7), 0, 6.3); g.fill(); }
  else if (p.f === 'chama') { const s = r * (1.7 - k); gota(s); g.fillStyle = '#ffe9a8'; g.beginPath(); g.arc(0, s * 0.15, s * 0.42, 0, 6.3); g.fill(); }
  else if (p.f === 'gota') { g.rotate(Math.atan2(p.vy, p.vx) + 1.571); gota(r * 1.25); g.fillStyle = 'rgba(255,255,255,.8)'; g.beginPath(); g.arc(-r * 0.25, 0, r * 0.3, 0, 6.3); g.fill(); }
  else if (p.f === 'folha') { g.rotate(p.g + k * 8); g.beginPath(); g.ellipse(0, 0, r * 1.9, r * 0.75, 0, 0, 6.3); g.fill(); g.fillStyle = 'rgba(30,80,30,.6)'; g.fillRect(-r * 1.6, -r * 0.08, r * 3.2, r * 0.16); }
  else if (p.f === 'raio') { g.rotate(p.g); g.strokeStyle = (k * 12 | 0) % 2 ? '#fff' : p.cor; g.lineWidth = r * 0.7; g.lineJoin = 'round'; g.lineCap = 'round'; g.beginPath(); g.moveTo(-r * 2.4, 0); g.lineTo(-r * 0.8, r); g.lineTo(r * 0.4, -r); g.lineTo(r * 2.2, 0); g.stroke(); }
  else if (p.f === 'lasca') { g.rotate(p.g + k * 10); g.beginPath(); g.moveTo(-r * 1.4, r); g.lineTo(0, -r * 1.5); g.lineTo(r * 1.5, r * 0.7); g.closePath(); g.fill(); g.fillStyle = 'rgba(255,255,255,.25)'; g.beginPath(); g.moveTo(-r * 0.6, r * 0.2); g.lineTo(0, -r * 1.2); g.lineTo(r * 0.4, 0); g.fill(); }
  else if (p.f === 'mais') { g.fillRect(-r * 0.35, -r * 1.2, r * 0.7, r * 2.4); g.fillRect(-r * 1.2, -r * 0.35, r * 2.4, r * 0.7); }
  else { const s = r * (1.3 + Math.sin(k * 9) * 0.5); g.beginPath(); for (let i = 0; i < 8; i++) { const a = i * 0.785, q = i % 2 ? s * 0.35 : s * 1.5; g.lineTo(Math.cos(a) * q, Math.sin(a) * q); } g.closePath(); g.fill(); }
  g.restore();
}

/* ---------- Tiros: cada elemento tem a sua forma ---------- */
function dTiro(g, p, x, y, ux, uy, cor, rr, t) {
  g.save(); g.translate(x, y);
  g.fillStyle = cor;
  for (let i = 4; i >= 1; i--) { g.globalAlpha = 0.12 * (5 - i); g.beginPath(); g.arc(-ux * i * 0.2, -uy * i * 0.2, rr * (1.15 - i * 0.17), 0, 6.3); g.fill(); }
  g.globalAlpha = 1;
  const gota = (c1, c2) => {
    g.rotate(Math.atan2(uy, ux));
    g.fillStyle = c1; g.beginPath(); g.moveTo(rr * 1.5, 0); g.quadraticCurveTo(rr * 0.2, rr * 1.4, -rr * 2.3, 0); g.quadraticCurveTo(rr * 0.2, -rr * 1.4, rr * 1.5, 0); g.fill();
    g.fillStyle = c2; g.beginPath(); g.ellipse(rr * 0.35, 0, rr * 0.75, rr * 0.45, 0, 0, 6.3); g.fill();
  };
  if (p.el === 'fogo') gota('#ff7043', '#ffe9a8');
  else if (p.el === 'agua') gota('#45b9ff', '#e6f7ff');
  else if (p.el === 'planta') {
    g.rotate(t * 14 + p.x0);
    g.fillStyle = '#86d65a'; g.beginPath(); g.ellipse(0, 0, rr * 1.8, rr * 0.75, 0, 0, 6.3); g.fill();
    g.strokeStyle = '#3f7d33'; g.lineWidth = rr * 0.25; g.beginPath(); g.moveTo(-rr * 1.6, 0); g.lineTo(rr * 1.6, 0); g.stroke();
  } else if (p.el === 'eletrico') {
    g.rotate(Math.atan2(uy, ux)); g.lineJoin = 'round'; g.lineCap = 'round';
    const z = () => { g.beginPath(); g.moveTo(-rr * 2.4, 0); g.lineTo(-rr * 1.1, rr * 0.9); g.lineTo(-rr * 0.2, -rr * 0.8); g.lineTo(rr * 0.8, rr * 0.7); g.lineTo(rr * 1.8, 0); g.stroke(); };
    g.strokeStyle = '#ffe04d'; g.lineWidth = rr * 0.9; z(); g.strokeStyle = '#fff'; g.lineWidth = rr * 0.35; z();
  } else if (p.el === 'pedra') {
    g.rotate(t * 10 + p.x0);
    g.fillStyle = '#9a8660'; g.beginPath(); for (let i = 0; i < 6; i++) { const a = i * 1.047, k = i % 2 ? 1.5 : 1.15; g.lineTo(Math.cos(a) * rr * k, Math.sin(a) * rr * k); } g.closePath(); g.fill();
    g.fillStyle = '#c9b68c'; g.beginPath(); g.arc(-rr * 0.3, -rr * 0.35, rr * 0.45, 0, 6.3); g.fill();
  } else {
    const pl = 1 + 0.2 * Math.sin(t * 20 + p.x0);
    g.globalAlpha = 0.45; g.fillStyle = cor; g.beginPath(); g.arc(0, 0, rr * 1.9 * pl, 0, 6.3); g.fill();
    g.globalAlpha = 1; g.beginPath(); g.arc(0, 0, rr * 1.15, 0, 6.3); g.fill();
    g.fillStyle = '#fff'; g.beginPath(); g.arc(0, 0, rr * 0.6, 0, 6.3); g.fill();
  }
  g.restore();
}
const CLIMA = { vale: ['#cfe88a', '#f2d16b'], vulcao: ['#ff9a4d', '#ffd27a'], pantano: ['#c9a6ff', '#9fe0b0'], neve: ['#ffffff', '#dff3ff'] };

/* ---------- Um quadro inteiro ---------- */
function desenha(t) {
  const g = ctx;
  g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, cv.width, cv.height);
  // tremor: trauma ao quadrado, com senos lentos somados (sem chuvisco de sorteio a cada quadro)
  const tq = cam.trauma * cam.trauma;
  const ox = tq * 0.42 * Math.sin(cam.t * 1.7), oy = tq * 0.32 * Math.sin(cam.t * 2.3);
  g.setTransform(esc * dpr, 0, 0, esc * dpr, ox * esc * dpr, oy * esc * dpr);
  g.drawImage(fundo, 0, 0, W, H);
  if (!calmo) { g.fillStyle = 'rgba(4,10,14,.11)'; for (let i = 0; i < 3; i++) { const x = ((t * 0.35 + i * 9.3) % (W + 14)) - 7, y = 5 + i * 10 + Math.sin(t * 0.1 + i) * 2; g.beginPath(); g.ellipse(x, y, 5.5, 3, 0.3, 0, 6.3); g.fill(); } }
  // luz dos Corações e dos totens no chão, e brilho que corre pelo fundo da fenda
  for (const s of S.estr) {
    if (!s.vivo) continue;
    const r = s.tipo === 'totem' ? 2.6 : 4.2, pulso = 0.16 + 0.05 * Math.sin(t * 2 + s.id);
    const lz = g.createRadialGradient(s.x, s.y + 0.4, 0, s.x, s.y + 0.4, r);
    lz.addColorStop(0, rgba(LADO_COR[s.lado], pulso)); lz.addColorStop(1, rgba(LADO_COR[s.lado], 0));
    g.fillStyle = lz; g.fillRect(s.x - r, s.y + 0.4 - r, r * 2, r * 2);
  }
  for (let i = 0; i < 3; i++) {
    const x = ((t * (calmo ? 0 : 0.7 + i * 0.25) + i * 7.3) % (W + 8)) - 4, br = g.createRadialGradient(x, FY1 - 0.5, 0, x, FY1 - 0.5, 2.4);
    br.addColorStop(0, rgba(COR[S.mare.atual], 0.2)); br.addColorStop(1, rgba(COR[S.mare.atual], 0));
    g.fillStyle = br; g.fillRect(x - 2.4, FY0 + 0.45, 4.8, FY1 - FY0 - 0.9);
  }
  const jogando = !S.demo && !S.fim;
  const corMare = COR[S.mare.atual];

  // a maré tinge as bordas do vale
  const vg = g.createRadialGradient(W / 2, H / 2, H * 0.28, W / 2, H / 2, H * 0.62);
  vg.addColorStop(0, rgba(corMare, 0)); vg.addColorStop(1, rgba(corMare, 0.2));
  g.fillStyle = vg; g.fillRect(0, 0, W, H);

  // ponte de raízes (nasce na maré alta)
  if (S.ponte > 0) {
    const p = PONTES[2], k = S.ponte, alt = FY1 - FY0 + 0.7;
    g.save(); g.beginPath(); g.rect(p.x - p.w / 2 - 0.3, FY1 + 0.35 - alt * k, p.w + 0.6, alt * k); g.clip();
    g.fillStyle = '#5a4630'; g.beginPath(); g.roundRect(p.x - p.w / 2, FY0 - 0.35, p.w, alt, 0.3); g.fill();
    g.strokeStyle = '#7a5f3e'; g.lineWidth = 0.22; g.lineCap = 'round';
    for (let i = 0; i < 5; i++) { const x = p.x - p.w / 2 + 0.25 + i * (p.w - 0.5) / 4; g.beginPath(); g.moveTo(x, FY1 + 0.4); g.bezierCurveTo(x + 0.4, FY1 - 0.4, x - 0.4, FY0 + 0.6, x + 0.1, FY0 - 0.4); g.stroke(); }
    g.fillStyle = '#86d65a'; for (let i = 0; i < 6; i++) { g.beginPath(); g.ellipse(p.x - 0.8 + (i * 0.37) % 1.7, FY0 - 0.1 + (i * 0.53) % 2.1, 0.16, 0.09, i, 0, 6.3); g.fill(); }
    g.restore();
  }
  // cristal da maré, com o desenho do elemento
  {
    const b = Math.sin(t * 2) * 0.12, lado = S.ponte > 0.5 ? 2.2 : 0;      // sai da frente quando a ponte nasce
    g.save(); g.translate(9 + lado, 16 + b);
    g.shadowColor = corMare; g.shadowBlur = esc * dpr * 0.9; g.fillStyle = corMare;
    g.beginPath(); g.moveTo(0, -0.78); g.lineTo(0.48, 0); g.lineTo(0, 0.78); g.lineTo(-0.48, 0); g.closePath(); g.fill();
    g.shadowBlur = 0; g.fillStyle = 'rgba(255,255,255,.4)'; g.beginPath(); g.moveTo(0, -0.78); g.lineTo(0.48, 0); g.lineTo(0, 0.1); g.closePath(); g.fill();
    g.globalAlpha = 0.55; g.translate(-0.26, -0.26); g.scale(0.52 / 24, 0.52 / 24); g.fillStyle = '#10201d'; g.fill(GLIFO_P[S.mare.atual]);
    g.restore();
  }
  // onde dá para colocar a carta escolhida
  const cSel = sel != null && jogando ? CARTAS[S.maos[0].mao[sel]] : null;
  if (cSel && !cSel.feitico) {
    g.fillStyle = 'rgba(8,6,14,.42)';
    const caiu = esq => { const tt = S.estr.find(s => s.lado === 1 && s.tipo === 'totem' && (s.x < W / 2) === esq); return tt && !tt.vivo; };
    for (const [x0, esq] of [[0, true], [W / 2, false]]) {
      if (caiu(esq)) { g.fillRect(x0, 0, W / 2, 9); g.fillRect(x0, FY0 - 0.4, W / 2, FY1 - FY0 + 0.8); }
      else g.fillRect(x0, 0, W / 2, FY1 + 0.4);
    }
    g.strokeStyle = 'rgba(246,233,189,.5)'; g.lineWidth = 0.06; g.setLineDash([0.4, 0.3]); g.beginPath(); g.moveTo(0, FY1 + 0.4); g.lineTo(W, FY1 + 0.4); g.stroke(); g.setLineDash([]);
  }
  // feitiços anunciados
  for (const f of S.feit) {
    const c = CARTAS[f.chave], k = 1 - f.t / T_FEITICO;
    g.strokeStyle = COR[c.el]; g.lineWidth = 0.1; g.globalAlpha = 0.9; g.beginPath(); g.arc(f.x, f.y, c.raio, 0, 6.3); g.stroke();
    g.globalAlpha = 0.18 + 0.2 * k; g.fillStyle = COR[c.el]; g.beginPath(); g.arc(f.x, f.y, c.raio * k, 0, 6.3); g.fill(); g.globalAlpha = 1;
  }
  // chão: estruturas e feras, de trás para frente
  const chao = S.estr.concat(S.unid.filter(u => !u.voa)).sort((a, b) => a.y - b.y);
  for (const e of chao) (e.estr ? dEstr(g, e, t) : dUnid(g, e, t));
  // projéteis, com um rastro curto
  for (const p of S.projs) {
    const tot = Math.hypot(p.ax - p.x0, p.ay - p.y0) || 1, k = clamp(Math.hypot(p.x - p.x0, p.y - p.y0) / tot, 0, 1);
    const e1 = p.alvo && p.alvo.voa ? 0.7 : 0, elev = p.e0 + (e1 - p.e0) * k + Math.sin(k * Math.PI) * (p.area ? 1.1 : 0.25);
    const dx = p.ax - p.x, dy = p.ay - p.y, L = Math.hypot(dx, dy) || 1, cor = p.el ? COR[p.el] : LADO_COR[p.lado], rr = p.area ? 0.24 : 0.16;
    dTiro(g, p, p.x, p.y - elev, dx / L, dy / L, cor, rr * 1.25, t);
  }
  for (const u of S.unid) if (u.voa) dUnid(g, u, t);
  // feitiços acontecendo: jorro de água, raízes brotando, raio caindo e seiva curando
  for (const f of S.fx) {
    const k = 1 - f.t / f.max;
    if (f.tipo === 'morte') {
      g.save(); g.translate(f.x, f.y - (f.voa ? 0.7 : 0) - k * (f.predio ? 0 : 1.1)); g.globalAlpha = 1 - k * k;
      g.rotate((f.id % 2 ? 1 : -1) * k * (f.predio ? 0.15 : 0.7)); g.scale(1 + 0.3 * Math.sin(k * 3.14) - 0.4 * k, 1 - 0.45 * k);
      const rv = f.r * (f.predio ? 1.15 : 1.38);
      DES[f.chave](g, rv, { t, f: f.id });
      g.globalCompositeOperation = 'lighter'; g.globalAlpha = (1 - k) * Math.min(1, k * 3) * 0.4; DES[f.chave](g, rv, { t, f: f.id });
      g.restore();
      g.globalAlpha = (1 - k) * 0.8; g.fillStyle = '#fff';
      for (let i = 0; i < 3; i++) { g.beginPath(); g.arc(f.x + Math.sin(k * 5 + i * 2.1) * 0.35, f.y - 0.6 - k * (1.6 + i * 0.4), 0.09 * (1 - k) + 0.03, 0, 6.3); g.fill(); }
      g.globalAlpha = 1;
      continue;
    }
    if (f.tipo === 'corte') {
      const R0 = f.gr ? 1.3 : 0.85;
      g.save(); g.translate(f.x - f.ux * R0 * 0.6, f.y - 0.35 - f.uy * R0 * 0.6); g.rotate(Math.atan2(f.uy, f.ux));
      g.globalAlpha = 1 - k; g.lineCap = 'round';
      g.strokeStyle = '#fff'; g.lineWidth = 0.36 * (1 - k) + 0.05; g.beginPath(); g.arc(0, 0, R0, -1.2 + k * 1.3, -0.1 + k * 1.5); g.stroke();
      g.strokeStyle = f.cor; g.lineWidth = 0.18; g.beginPath(); g.arc(0, 0, R0 + 0.2, -1.3 + k * 1.3, -0.2 + k * 1.5); g.stroke();
      g.restore(); g.globalAlpha = 1; continue;
    }
    if (f.tipo === 'invoca') {
      const h = 3.4 * Math.sin(Math.min(1, k * 1.6) * 1.57), al = 1 - k;
      const lg = g.createLinearGradient(0, f.y - h, 0, f.y); lg.addColorStop(0, rgba(f.cor, 0)); lg.addColorStop(1, rgba(f.cor, 0.85 * al));
      g.fillStyle = lg; g.fillRect(f.x - 0.6, f.y - h, 1.2, h);
      g.fillStyle = 'rgba(255,255,255,' + (0.65 * al).toFixed(3) + ')'; g.fillRect(f.x - 0.17, f.y - h, 0.34, h);
      g.save(); g.translate(f.x, f.y + 0.3); g.scale(1, 0.45); g.rotate(t * 4); g.globalAlpha = al; g.strokeStyle = f.cor; g.lineWidth = 0.08;
      g.beginPath(); g.arc(0, 0, 1.05 + k * 0.4, 0, 6.3); g.stroke();
      g.beginPath(); for (let i = 0; i < 3; i++) g.lineTo(Math.cos(i * 2.094) * 1.05, Math.sin(i * 2.094) * 1.05); g.closePath(); g.stroke();
      g.restore(); g.globalAlpha = 1; continue;
    }
    if (f.tipo === 'mare') {
      g.globalAlpha = (1 - k) * 0.55;
      for (const s of [-1, 1]) { const y = 16 + s * k * 17, lg = g.createLinearGradient(0, y - 1.6, 0, y + 1.6); lg.addColorStop(0, rgba(f.cor, 0)); lg.addColorStop(0.5, rgba(f.cor, 0.9)); lg.addColorStop(1, rgba(f.cor, 0)); g.fillStyle = lg; g.fillRect(0, y - 1.6, W, 3.2); }
      g.globalAlpha = 1; continue;
    }
    if (f.tipo === 'onda') {
      g.globalAlpha = 1 - k; g.strokeStyle = '#fff'; g.lineWidth = 0.32 * (1 - k) + 0.05;
      for (const m of [1, 0.6]) { g.beginPath(); g.ellipse(f.x, f.y, 6.5 * k * m, 3.6 * k * m, 0, 0, 6.3); g.stroke(); }
      g.globalAlpha = 1; continue;
    }
    if (f.tipo === 'elo') {
      g.globalAlpha = 1 - k; g.strokeStyle = '#fff6a0'; g.lineWidth = 0.12; g.lineJoin = 'round';
      g.beginPath(); g.moveTo(f.x, f.y - 0.3);
      for (let i = 1; i < 5; i++) { const s = i / 5; g.lineTo(f.x + (f.x2 - f.x) * s + Math.sin(i * 7 + t * 40) * 0.25, f.y - 0.3 + (f.y2 - f.y) * s + Math.cos(i * 5 + t * 40) * 0.25); }
      g.lineTo(f.x2, f.y2 - 0.3); g.stroke(); g.globalAlpha = 1; continue;
    }
    if (f.tipo === 'maremoto') {
      const R = f.raio * (0.3 + k * 0.9);
      g.globalAlpha = (1 - k) * 0.8; g.fillStyle = 'rgba(69,185,255,.35)'; g.beginPath(); g.ellipse(f.x, f.y, R, R * 0.7, 0, 0, 6.3); g.fill();
      g.strokeStyle = '#e8f7ff'; g.lineWidth = 0.28 * (1 - k) + 0.06; g.beginPath(); g.ellipse(f.x, f.y, R, R * 0.7, 0, 0, 6.3); g.stroke();
      g.strokeStyle = '#45b9ff'; g.lineWidth = 0.14; g.beginPath(); g.ellipse(f.x, f.y, R * 0.72, R * 0.5, 0, 0, 6.3); g.stroke();
      g.globalAlpha = 1; continue;
    }
    if (f.tipo === 'geiser') {
      const h = Math.sin(Math.min(1, k * 1.3) * Math.PI) * 4.4 + 0.2, w = f.raio * 0.42;
      const gg = g.createLinearGradient(0, f.y - h, 0, f.y); gg.addColorStop(0, 'rgba(240,250,255,.95)'); gg.addColorStop(1, 'rgba(69,185,255,.5)');
      g.fillStyle = gg; g.beginPath(); g.moveTo(f.x - w, f.y); g.quadraticCurveTo(f.x - w * 0.6, f.y - h * 0.6, f.x - w * 1.1, f.y - h); g.quadraticCurveTo(f.x, f.y - h - 0.8, f.x + w * 1.1, f.y - h); g.quadraticCurveTo(f.x + w * 0.6, f.y - h * 0.6, f.x + w, f.y); g.closePath(); g.fill();
      g.fillStyle = 'rgba(240,250,255,.9)';
      for (let i = 0; i < 10; i++) { const a = i * 0.628 + f.id, rr = f.raio * k; g.beginPath(); g.arc(f.x + Math.cos(a) * rr, f.y + Math.sin(a) * rr * 0.45 - Math.sin(k * Math.PI) * (1.4 + (i % 3) * 0.7), 0.13, 0, 6.3); g.fill(); }
      g.globalAlpha = 1 - k; g.strokeStyle = 'rgba(196,235,255,.95)'; g.lineWidth = 0.14; g.beginPath(); g.ellipse(f.x, f.y, f.raio * k, f.raio * k * 0.5, 0, 0, 6.3); g.stroke(); g.globalAlpha = 1;
    } else if (f.tipo === 'enraizar') {
      const cresce = Math.min(1, k * 3.5); g.globalAlpha = k < 0.75 ? 1 : (1 - k) / 0.25; g.lineCap = 'round';
      for (let i = 0; i < 11; i++) {
        const a = i * 0.571 + f.id, x1 = f.x + Math.cos(a) * f.raio * cresce, y1 = f.y + Math.sin(a) * f.raio * cresce * 0.85;
        g.strokeStyle = i % 2 ? '#3f7d33' : '#5aa845'; g.lineWidth = 0.2 - cresce * 0.06;
        g.beginPath(); g.moveTo(f.x, f.y); g.quadraticCurveTo(f.x + Math.cos(a + 0.7) * f.raio * 0.55 * cresce, f.y + Math.sin(a + 0.7) * f.raio * 0.45 * cresce - 0.7 * cresce, x1, y1); g.stroke();
        g.fillStyle = '#b8f08a'; g.beginPath(); g.ellipse(x1, y1 - 0.1, 0.16, 0.09, a, 0, 6.3); g.fill();
      }
      g.globalAlpha = 1;
    } else if (f.tipo === 'trovoada') {
      if (k < 0.55) {
        const quadro = Math.floor(k * 18), pts = [[f.x, f.y]];
        for (let i = 1; i <= 9; i++) pts.push([f.x + Math.sin(f.id * 3.7 + i * 2.3 + quadro * 1.9) * (0.9 - i * 0.03) + i * 0.12, f.y - i * 1.5]);
        const traca = () => { g.beginPath(); pts.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y))); g.stroke(); };
        g.lineJoin = 'round'; g.lineCap = 'round';
        g.strokeStyle = 'rgba(255,224,77,.45)'; g.lineWidth = 0.5; traca();
        g.strokeStyle = '#fff6b8'; g.lineWidth = 0.2; traca();
        g.strokeStyle = '#ffffff'; g.lineWidth = 0.08; traca();
      }
      g.globalAlpha = (1 - k) * 0.5; g.fillStyle = '#fff6b8'; g.beginPath(); g.ellipse(f.x, f.y, f.raio * (0.5 + k * 0.5), f.raio * (0.5 + k * 0.5) * 0.6, 0, 0, 6.3); g.fill(); g.globalAlpha = 1;
    } else if (f.tipo === 'seiva') {
      g.globalAlpha = (1 - k) * 0.3; g.fillStyle = '#9dffb0'; g.beginPath(); g.arc(f.x, f.y, f.raio, 0, 6.3); g.fill();
      g.globalAlpha = 1 - k; g.fillStyle = '#eaffef';
      for (let i = 0; i < 9; i++) { const a = i * 0.698 + f.id, x = f.x + Math.cos(a) * f.raio * 0.7, y = f.y + Math.sin(a) * f.raio * 0.6 - k * 1.8; g.fillRect(x - 0.05, y - 0.16, 0.1, 0.32); g.fillRect(x - 0.16, y - 0.05, 0.32, 0.1); }
      g.globalAlpha = 1;
    }
  }
  // com uma carta escolhida, marca quem ela pega bem (seta para cima) e quem resiste (seta para baixo)
  if (cSel) {
    for (const u of S.unid) {
      if (u.lado !== 1 || !u.vivo) continue;
      const bom = FORTE[cSel.el] === u.el, ruim = FORTE[u.el] === cSel.el;
      if (!bom && !ruim) continue;
      const x = u.x, y = u.y - u.r * 2.1 - (u.voa ? 0.7 : 0) - 0.55, s = 0.26, d = bom ? -1 : 1;
      g.fillStyle = bom ? '#7dff9a' : '#ff6b6b'; g.strokeStyle = 'rgba(6,14,15,.9)'; g.lineWidth = 0.07;
      g.beginPath(); g.moveTo(x, y + d * s); g.lineTo(x + s, y - d * s * 0.6); g.lineTo(x - s, y - d * s * 0.6); g.closePath(); g.stroke(); g.fill();
    }
  }
  // vaga-lumes
  for (let i = 0; i < 26; i++) {
    const q = calmo ? 0 : t, x = (i * 7.31 + Math.sin(q * 0.35 + i * 1.7) * 1.4 + 100) % W, y = (i * 12.77 + Math.cos(q * 0.27 + i * 2.3) * 1.2 + q * 0.12 * (i % 2 ? 1 : -1) + 320) % H;
    const br = 0.5 + 0.5 * Math.sin(q * 2.2 + i * 3.1);
    if (br < 0.15) continue;
    g.globalAlpha = br * 0.22; g.fillStyle = '#fff3a8'; g.beginPath(); g.arc(x, y, 0.22, 0, 6.3); g.fill();
    g.globalAlpha = br * 0.9; g.beginPath(); g.arc(x, y, 0.06, 0, 6.3); g.fill();
  }
  g.globalAlpha = 1;
  // anéis, faíscas e textos
  for (const a of S.aneis) { const k = 1 - a.t / a.max; g.globalAlpha = 1 - k; g.strokeStyle = a.cor; g.lineWidth = 0.14 * (1 - k) + 0.04; g.beginPath(); g.arc(a.x, a.y, a.r0 + (a.r1 - a.r0) * k, 0, 6.3); g.stroke(); }
  g.globalAlpha = 1;
  for (const p of S.parts) dParte(g, p);
  g.globalAlpha = 1;
  for (const x of S.textos) { g.globalAlpha = clamp(x.t / 0.4, 0, 1); txt(g, x.s, x.x, x.y, x.tam, x.cor, { peso: 800 }); }
  g.globalAlpha = 1;

  // mira da carta escolhida, ou plaquinha de quem está sob o mouse
  if (ponteiro && ponteiro.dentro && jogando) {
    if (cSel) {
      const chave = S.maos[0].mao[sel], ok = podeColocar(0, chave, ponteiro.x, ponteiro.y) && S.ess[0] >= cSel.custo;
      const cor = ok ? COR[cSel.el] : '#ff5a5a';
      if (cSel.feitico) { g.globalAlpha = 0.25; g.fillStyle = cor; g.beginPath(); g.arc(ponteiro.x, ponteiro.y, cSel.raio, 0, 6.3); g.fill(); g.globalAlpha = 0.9; g.strokeStyle = cor; g.lineWidth = 0.08; g.stroke(); g.globalAlpha = 1; }
      else {
        if (cSel.alc > 1) { g.globalAlpha = 0.5; g.strokeStyle = cor; g.lineWidth = 0.05; g.setLineDash([0.3, 0.25]); g.beginPath(); g.arc(ponteiro.x, ponteiro.y, cSel.alc, 0, 6.3); g.stroke(); g.setLineDash([]); g.globalAlpha = 1; }
        dUnid(g, { chave, lado: 0, x: ponteiro.x, y: ponteiro.y, r: cSel.r, voa: !!cSel.voa, predio: !!cSel.predio, nasce: 0, raiz: 0, anda: 0, golpe: 0, flash: 0, dx: 0, dy: -1, id: 0, hp: 1, hpMax: 1, vivo: true }, t, ok ? 0.75 : 0.4);
        if (!ok) { g.strokeStyle = cor; g.lineWidth = 0.12; g.beginPath(); g.moveTo(ponteiro.x - 0.4, ponteiro.y - 0.4); g.lineTo(ponteiro.x + 0.4, ponteiro.y + 0.4); g.moveTo(ponteiro.x + 0.4, ponteiro.y - 0.4); g.lineTo(ponteiro.x - 0.4, ponteiro.y + 0.4); g.stroke(); }
      }
    } else if (!TOQUE) {
      let m = null, md = 1e9;
      for (const e of todos()) { if (!e.vivo) continue; const d = Math.hypot(e.x - ponteiro.x, e.y - (e.voa ? 0.7 : 0) - (e.estr ? 0.6 : 0) - ponteiro.y); if (d < e.r + 0.7 && d < md) { md = d; m = e; } }
      if (m) {
        const nome = m.estr ? (m.tipo === 'totem' ? 'Totem' : 'Coração') : CARTAS[m.chave].nome + ' · ' + EL[m.el];
        placa(g, nome + '  ' + Math.ceil(m.hp) + ' / ' + m.hpMax, m.x, m.y - (m.estr ? 3.6 : m.r * 2.1 + (m.voa ? 1.5 : 0.8)), LADO_COR[m.lado]);
      }
    }
  }
  // clarão dos golpes grandes
  if (!calmo) {
    const CL = CLIMA[temaAtual] || CLIMA.vale, redondo = temaAtual === 'neve' || temaAtual === 'vulcao', sent = temaAtual === 'vulcao' ? -1 : 1;
    for (let i = 0; i < 18; i++) {
      const v = 0.6 + (i % 5) * 0.16, ph = i * 7.31;
      const y = (((t * v * sent + ph * 3) % (H + 2)) + H + 2) % (H + 2) - 1, x = (((i * 2.17 + Math.sin(t * 0.7 + ph) * 1.2 + t * 0.25) % (W + 2)) + W + 2) % (W + 2) - 1;
      g.save(); g.translate(x, y); g.rotate(t * 1.5 + ph); g.globalAlpha = 0.6; g.fillStyle = CL[i % 2]; g.beginPath();
      if (redondo) g.arc(0, 0, 0.07 + (i % 3) * 0.02, 0, 6.3); else g.ellipse(0, 0, 0.14, 0.06 * (0.4 + 0.6 * Math.abs(Math.sin(t * 2 + ph))), 0, 0, 6.3);
      g.fill(); g.restore();
    }
  }
  {
    const bw = Math.max(2, cv.width >> 2), bh = Math.max(2, cv.height >> 2);
    if (BRILHO.width !== bw || BRILHO.height !== bh) { BRILHO.width = bw; BRILHO.height = bh; }
    const b = BRILHO.getContext('2d');
    b.globalCompositeOperation = 'copy'; b.drawImage(cv, 0, 0, bw, bh);
    b.globalCompositeOperation = 'multiply'; b.drawImage(cv, 0, 0, bw, bh); b.drawImage(cv, 0, 0, bw, bh);
    g.save(); g.setTransform(1, 0, 0, 1, 0, 0); g.globalCompositeOperation = 'lighter'; g.globalAlpha = temaAtual === 'neve' ? 0.28 : 0.6;
    if ('filter' in g) g.filter = 'blur(' + Math.max(2, Math.round(cv.width / 110)) + 'px)';
    g.drawImage(BRILHO, 0, 0, cv.width, cv.height);
    if ('filter' in g) g.filter = 'none';
    g.restore();
  }
  if (S.flash > 0) { g.globalAlpha = Math.min(0.3, S.flash); g.fillStyle = '#fff'; g.fillRect(-1, -1, W + 2, H + 2); g.globalAlpha = 1; }
  // avisos e dicas
  if (S.aviso && !S.demo && !S.fim && S.contagem <= 0) {
    const a = S.aviso, k = clamp(Math.min(a.t / 0.3, (a.max - a.t) / 0.2, 1), 0, 1), dy = (1 - k) * -0.5;
    g.globalAlpha = 0.74 * k; g.fillStyle = '#060e0f'; g.fillRect(0, 10.6 + dy, W, a.sub ? 2.9 : 2); g.globalAlpha = k;
    txt(g, a.titulo, W / 2, 11.6 + dy, 1.25, COR.luar, { display: true, peso: 900, borda: false });
    if (a.sub) txt(g, a.sub, W / 2, 12.75 + dy, 0.64, COR.nevoa, { peso: 500, borda: false });
    g.globalAlpha = 1;
  }
  // contagem de início
  if (!S.demo && (S.contagem > 0 || S.vai > 0)) {
    const n = S.contagem > 0 ? String(Math.ceil(S.contagem)) : 'Vai!';
    const fr = S.contagem > 0 ? S.contagem - Math.floor(S.contagem) : S.vai / 0.7;
    g.globalAlpha = 0.5; g.fillStyle = '#060e0f'; g.fillRect(0, 13.4, W, 5.2); g.globalAlpha = clamp(fr * 2.5, 0, 1);
    txt(g, n, W / 2, 16, 3.2 + fr * 0.9, COR.luar, { display: true, peso: 900 });
    g.globalAlpha = 1;
  }
  // balões de fala, perto de cada Coração
  for (const k of [0, 1]) {
    const b = S.baloes[k];
    if (!b) continue;
    const ent = clamp((2.4 - b.t) / 0.16, 0, 1), s = 0.5 + 0.5 * ent + 0.12 * Math.sin(ent * 3.14), x = 13.3, y = k === 0 ? 29.4 : 2.6;
    const w = Math.max(3, b.txt.length * 0.34 + 1.1), h = 1.3;
    g.save(); g.translate(x, y); g.scale(s, s); g.globalAlpha = clamp(b.t / 0.3, 0, 1);
    g.fillStyle = 'rgba(0,0,0,.35)'; g.beginPath(); g.roundRect(-w / 2 + 0.08, -h / 2 + 0.12, w, h, 0.45); g.fill();
    g.fillStyle = k === 0 ? '#fbf1cf' : '#e4d2ff';
    g.beginPath(); g.roundRect(-w / 2, -h / 2, w, h, 0.45); g.fill();
    g.beginPath(); g.moveTo(-w / 2 + 0.05, -0.28); g.lineTo(-w / 2 - 0.6, 0.15); g.lineTo(-w / 2 + 0.05, 0.3); g.fill();
    g.restore();
    g.globalAlpha = clamp(b.t / 0.3, 0, 1);
    txt(g, b.txt, x, y + 0.04, 0.62 * s, '#1c1a0c', { peso: 800, borda: false });
    g.globalAlpha = 1;
  }
  // fim de partida: a palavra aparece no vale antes do painel
  if (S.fim && !S.demo) {
    const v = S.fim.vencedor, pal = v === 0 ? 'Vitória' : (v === 1 ? 'Derrota' : 'Empate');
    g.globalAlpha = 0.6; g.fillStyle = '#060e0f'; g.fillRect(0, 0, W, H); g.globalAlpha = 1;
    if (v >= 0 && !calmo) {          // raios girando atrás da palavra
      g.save(); g.translate(W / 2, 15.2); g.rotate(t * 0.35); g.fillStyle = v === 0 ? 'rgba(246,233,189,.13)' : 'rgba(183,124,255,.1)';
      for (let i = 0; i < 10; i++) { g.rotate(0.628); g.beginPath(); g.moveTo(0, 0); g.lineTo(-1.5, -14); g.lineTo(1.5, -14); g.closePath(); g.fill(); }
      g.restore();
      if (v === 0) for (let i = 0; i < 26; i++) { const ph = i * 3.7, y = ((t * (1.5 + (i % 4) * 0.5) + ph) % 20), x = (i * 0.71 + Math.sin(t * 2 + ph) * 0.6) % W; g.fillStyle = [COR.luar, COR.fogo, COR.agua, COR.planta, COR.eletrico][i % 5]; g.save(); g.translate(x, 5 + y); g.rotate(t * 3 + ph); g.fillRect(-0.14, -0.07, 0.28, 0.14); g.restore(); }
    }
    txt(g, pal, W / 2, 15.6, 3.2, v === 1 ? COR.ocaso : COR.luar, { display: true, peso: 900 });
  }
}

/* ---------- Faixa da tela inicial: as feras reunidas ---------- */
function pintaHeroi() {
  const c = $('heroi'); if (!c) return;
  const g = c.getContext('2d'), w = c.width, h = c.height;
  g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, w, h);
  const ch = g.createRadialGradient(w / 2, h * 0.82, 10, w / 2, h * 0.82, w * 0.55);
  ch.addColorStop(0, 'rgba(120,200,150,.45)'); ch.addColorStop(1, 'rgba(120,200,150,0)');
  g.fillStyle = ch; g.beginPath(); g.ellipse(w / 2, h * 0.84, w * 0.5, h * 0.2, 0, 0, 6.3); g.fill();
  const fila = [['cinzalada', 0.13, 0.42, 62], ['zunivolt', 0.87, 0.36, 60], ['pedregao', 0.3, 0.6, 58], ['cascudo', 0.72, 0.64, 64], ['orvalha', 0.93, 0.74, 70], ['fagulhas', 0.1, 0.8, 66], ['coralina', 0.6, 0.78, 86], ['javabrasa', 0.42, 0.8, 92]];
  fila.forEach(([k, x, y, s], i) => {
    const r = CARTAS[k].r;
    g.setTransform(1, 0, 0, 1, 0, 0); g.fillStyle = 'rgba(4,12,12,.4)'; g.beginPath(); g.ellipse(x * w, y * h + s * 0.55, s * 0.62, s * 0.2, 0, 0, 6.3); g.fill();
    g.setTransform(s / (r * 1.6), 0, 0, s / (r * 1.6), x * w, y * h);
    DES[k](g, r, { t: 0.4 + i, f: i + 1 });
  });
}

/* ---------- Retrato de uma carta ---------- */
function pintaArte(canvas, chave) {
  const g = canvas.getContext('2d'), n = canvas.width, c = CARTAS[chave];
  g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, n, n);
  const gr = g.createRadialGradient(n / 2, n * 0.55, n * 0.05, n / 2, n * 0.55, n * 0.62);
  gr.addColorStop(0, rgba(COR[c.el], 0.4)); gr.addColorStop(1, rgba(COR[c.el], 0));
  g.fillStyle = gr; g.fillRect(0, 0, n, n);
  const r = c.feitico ? 0.5 : c.r, k = n / (r * 4.4);
  g.setTransform(k, 0, 0, k, n / 2, n * (c.feitico ? 0.62 : 0.6));
  DES[chave](g, r, { t: 0.4, f: 1 });
  if (c.qtd === 3) { g.translate(-r * 1.5, r * 0.5); g.scale(0.7, 0.7); DES[chave](g, r, { t: 1, f: 2 }); g.translate(r * 4.3, 0); DES[chave](g, r, { t: 2, f: 3 }); }
}
