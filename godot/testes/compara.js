// Mesmo resumo do testes/compara.gd, rodando as regras do protótipo do navegador no node.
// Uso: node testes/compara.js 20
const fs = require('fs'), vm = require('vm'), path = require('path');
const js = path.join(__dirname, '..', '..', 'prototipo', 'js');
const nada = () => {};
const ctx = { console, Math, Object, Array, Set, JSON, String, Number, setTimeout: nada,
  document: { getElementById: () => null }, matchMedia: () => ({ matches: false }), localStorage: { getItem: () => null, setItem: nada },
  som: nada, tremor: nada, renderMao: nada, pintaFundo: nada, mostraFim: nada, TOQUE: false, cam: { t: 0, trauma: 0 } };
vm.createContext(ctx);
let codigo = '';
for (const f of ['dados.js', 'jogo.js', 'ia.js']) codigo += fs.readFileSync(path.join(js, f), 'utf8').replace("'use strict';", '') + '\n';
codigo += `
const n = +(process_n) || 20, r = criaRng(1), t0 = Date.now();
for (let i = 0; i < n; i++) {
  const s = Math.floor(r() * 4294967296);
  novaPartida({ demo: true, quieto: true, semente: s });
  let guarda = 0;
  while (!S.fim && guarda < 30 * 400) { passo(PASSO); guarda++; }
  const f = S.fim || { vencedor: -1, motivo: 'travou' }, p = pontos();
  let hp = 0; for (const e of S.estr) hp += e.hp;
  console.log(s + ' ' + f.vencedor + ' ' + f.motivo + ' passos=' + guarda + ' id=' + S.id + ' pontos=' + p[0] + '-' + p[1] + ' hp=' + hp.toFixed(4) + ' cartas=' + S.stats.cartas[0] + '-' + S.stats.cartas[1]);
}
console.log('tempo_ms=' + (Date.now() - t0));
`;
ctx.process_n = process.argv[2];
vm.runInContext(codigo, ctx);
