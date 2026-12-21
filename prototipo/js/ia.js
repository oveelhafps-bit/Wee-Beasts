'use strict';
/* Wee Beasts · rival controlado pelo computador.
   Pensa sempre como se o próprio lado fosse o de cima (fy vira o vale quando ele joga embaixo).
   Só usa o sorteio da partida (S.rng), para a mesma semente repetir as mesmas jogadas. */

function iaPensa(lado, dt) {
  const ia = S.ias[lado], rng = S.rng;
  ia.t -= dt;
  if (ia.t > 0) return;
  ia.t = ia.dif.passo * (0.8 + rng() * 0.4);
  if (rng() < ia.dif.erro) return;
  const fy = y => (lado === 1 ? y : H - y);
  const ess = S.ess[lado];
  const pode = S.maos[lado].mao.map((k, i) => ({ k, i, c: CARTAS[k] })).filter(o => o.c.custo <= ess);
  if (!pode.length) return;
  const meus = S.unid.filter(u => u.vivo && u.lado === lado), deles = S.unid.filter(u => u.vivo && u.lado !== lado);
  const valor = u => CARTAS[u.chave].custo / CARTAS[u.chave].qtd;
  const joga = (o, x, yy) => {
    x = clamp(x, 0.8, W - 0.8); const y = fy(clamp(yy, 0.8, H - 0.8));
    if (!podeColocar(lado, o.k, x, y)) { x = clamp(x + (x < W / 2 ? 1.8 : -1.8), 0.8, W - 0.8); if (!podeColocar(lado, o.k, x, y)) return false; }
    jogaCarta(lado, o.i, x, y); return true;
  };

  // 1) Feitiço quando compensa
  for (const o of pode) {
    const c = o.c;
    if (!c.feitico) continue;
    if (c.curaArea) {                                   // cura: só quando há bastante vida para devolver
      let melhorC = null, mc = 0;
      for (const m of meus) {
        if (m.predio) continue;
        let fal = 0, x = 0, y = 0, n = 0;
        for (const e of meus) { if (e.predio || Math.hypot(e.x - m.x, e.y - m.y) > c.raio * 0.9) continue; fal += Math.min(c.curaArea, e.hpMax - e.hp); x += e.x; y += e.y; n++; }
        if (fal > mc) { mc = fal; melhorC = { x: x / n, y: y / n }; }
      }
      if (melhorC && mc >= c.curaArea * 1.3) { jogaCarta(lado, o.i, melhorC.x, melhorC.y); return; }
      continue;
    }
    const naEstr = c.dano * (c.raiz ? 0.3 : 0.35) * (c.el === S.mare.atual ? 1.2 : 1);
    for (const s of S.estr) if (s.lado !== lado && s.vivo && s.hp <= naEstr) { jogaCarta(lado, o.i, s.x, s.y); return; }   // totem por um fio
    let melhor = null, mv = 0;
    for (const centro of deles) {
      let v = 0, cx = 0, cy = 0, n = 0;
      for (const e of deles) {
        if (c.raiz && (e.voa || e.predio)) continue;
        if (Math.hypot(e.x - centro.x, e.y - centro.y) > c.raio * 0.9) continue;
        let peso;
        if (c.raiz) peso = fy(e.y) < FY1 ? 1 : 0.3;
        else if (c.atordoa) peso = Math.min(1, c.dano / e.hp) * 0.8 + (fy(e.y) < FY1 + 2 ? 0.45 : 0.15);
        else peso = Math.min(1, c.dano / e.hp) + 0.2;
        v += valor(e) * (FORTE[c.el] === e.el ? 1.4 : 1) * peso; cx += e.x; cy += e.y; n++;
      }
      if (n && v > mv) { mv = v; melhor = { x: cx / n, y: cy / n }; }
    }
    if (melhor && mv >= c.custo * 0.95) { jogaCarta(lado, o.i, melhor.x, melhor.y); return; }
  }

  // 2) Defesa: alguém entrou no meu lado
  const amea = deles.filter(u => !u.predio && fy(u.y) < FY1 + 1.5);
  if (amea.length) {
    let p = null, pv = -1e9;
    for (const u of amea) {
      let dmin = 1e9;
      for (const s of S.estr) if (s.vivo && s.lado === lado) dmin = Math.min(dmin, Math.hypot(s.x - u.x, s.y - u.y));
      const v = valor(u) * 1.5 - dmin * 0.6 + u.hp / u.hpMax;
      if (v > pv) { pv = v; p = u; }
    }
    let defesa = 0, forca = 0;
    for (const m of meus) if (!m.soEstr && (!p.voa || m.ar) && Math.hypot(m.x - p.x, m.y - p.y) < 5) defesa += valor(m);
    for (const u of amea) if (Math.hypot(u.x - p.x, u.y - p.y) < 4) forca += valor(u);
    if (defesa < forca * 0.9) {
      const perto = amea.filter(u => !u.voa && Math.hypot(u.x - p.x, u.y - p.y) < 2.2).length;
      const temPredio = meus.some(m => m.predio);
      let b = null, bs = -1e9;
      for (const o of pode) {
        const c = o.c;
        if (c.feitico) continue;
        let s = rng() - c.custo * 0.15;
        if (c.soEstr) s -= 6;
        if (p.voa && !c.ar) s -= 20;
        if (FORTE[c.el] === p.el) s += 3;
        if (FORTE[p.el] === c.el) s -= 2;
        if (c.area && perto >= 2) s += 3;
        if (p.hpMax > 1500 && o.k === 'fagulhas') s += 2.5;
        if (c.predio) s += temPredio ? -8 : (p.soEstr ? 3.5 : 1);     // construção atrai quem só ataca totens
        if (c.cura) s -= 3;
        if (c.casco) s += CARTAS[p.chave].proj ? 2 : 0.8;
        if (s > bs) { bs = s; b = o; }
      }
      if (b && bs > -4) {
        let x, yy;
        if (b.c.predio) { x = p.x + (9 - p.x) * 0.45; yy = clamp(fy(p.y) - 3.5, 4.5, FY0 - 2); }
        else { x = p.x + (rng() - 0.5) * 1.5; yy = clamp(fy(p.y) - (b.c.alc > 2 ? 4.5 : 2.2), 1.2, FY0 - 0.6); }
        if (joga(b, x, yy)) return;
      }
    }
  }

  // 3) Ataque: juntou essência, empurra um flanco
  const pressa = S.fase === 'folego';
  if (ess >= (pressa ? Math.min(ia.limiar, 5) : ia.limiar) || ess >= 9.6) {
    const frente = meus.filter(m => !m.predio && fy(m.y) > 9).sort((a, b) => fy(b.y) - fy(a.y))[0];
    const ts = S.estr.filter(s => s.lado !== lado && s.tipo === 'totem');
    const he = ts.find(s => s.x < W / 2), hd = ts.find(s => s.x > W / 2);
    let esquerda;
    if (frente) esquerda = frente.x < W / 2;
    else {
      const ve = he.vivo ? he.hp : 0, vd = hd.vivo ? hd.hp : 0;
      esquerda = ve === vd ? rng() < 0.5 : ve < vd;
      if (rng() < 0.25) esquerda = !esquerda;
    }
    const px = esquerda ? 3.5 : 14.5;
    const aberto = !(esquerda ? he : hd).vivo;         // totem caído: dá para chamar do outro lado da fenda
    let b = null, bs = -1e9;
    for (const o of pode) {
      const c = o.c;
      if (c.feitico) continue;
      let s = rng() * 1.5;
      if (frente) {
        if (c.alc > 2 && !c.predio) s += 3;
        if (o.k === 'fagulhas') s += 1;
        if (c.cura) s += frente.hpMax >= 800 ? 3.5 : 1.5;
        if (c.casco) s += frente.hpMax < 800 ? 2.5 : 0.5;
        if (c.soEstr) s += 1;
        if (c.predio) s -= 3;
      } else {
        if (o.k === 'pedregao') s += 4; else if (c.soEstr) s += 3;
        if (c.casco) s += 2;
        if (c.voa) s += 1;
        if (c.cura) s -= 3;
        if (c.predio) s += c.gera ? (meus.some(m => CARTAS[m.chave].gera) ? -4 : 2.5) : (ess >= 9.5 && !meus.some(m => m.predio) ? 0.5 : -4);
      }
      if (s > bs) { bs = s; b = o; }
    }
    if (b && bs > -2) {
      const c = b.c;
      let x, yy;
      if (c.predio) { x = 9 + (rng() - 0.5) * 3; yy = 10.5 + rng(); }
      else if (frente) {
        x = frente.x + (rng() - 0.5) * 2;
        yy = fy(frente.y) - (c.casco && frente.hpMax < 800 ? -1.5 : (c.alc > 2 ? 3 : 1.5));
        if (yy > FY0 - 0.6) yy = aberto && yy > 17.8 ? Math.min(yy, 22.5) : FY0 - 0.6;
        yy = Math.max(1.5, yy);
      }
      else if (aberto && b.k !== 'pedregao') { x = px + (rng() - 0.5); yy = 18.2 + rng() * 2; }
      else if (b.k === 'pedregao') { x = px + rng() - 0.5; yy = 9 + rng() * 2; }
      else if (c.soEstr || c.voa) { x = px; yy = FY0 - 1.2; }
      else { x = px + (rng() - 0.5) * 2; yy = 9 + rng() * 3; }
      if (joga(b, x, yy)) ia.limiar = pressa ? 4 + rng() * 2 : 5 + rng() * 3 + (ia.pressa || 0);
    }
  }
}
