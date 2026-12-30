/* Moteurs de rendu : feux d'artifice, mapping, dîner, métros et foule animés. Licence MIT. */
(() => {
'use strict';
const TAU = Math.PI * 2, rnd = (a, b) => a + Math.random() * (b - a), pick = a => a[Math.random() * a.length | 0];
const calm = matchMedia('(prefers-reduced-motion:reduce)');
const FIRE = ['#FFC53D', '#FF7A85', '#3DF0A6', '#FFFFFF', '#8FA9FF', '#FF8FC0'];
function sizer(c) {
  const r = Math.min(2, window.devicePixelRatio || 1), b = c.getBoundingClientRect(), w = Math.max(1, Math.round(b.width)), h = Math.max(1, Math.round(b.height));
  if (c.width !== Math.round(w * r) || c.height !== Math.round(h * r)) { c.width = Math.round(w * r); c.height = Math.round(h * r); }
  const x = c.getContext('2d'); if (x) x.setTransform(r, 0, 0, r, 0, 0); return { x, w, h };
}
/* boucle unique, coupée quand la page est cachée ou l'élément retiré */
const scenes = new Map(); let raf = 0, last = 0;
function loop(t) {
  raf = 0; const dt = Math.min(.05, (t - last) / 1000 || .016); last = t;
  for (const [c, s] of scenes) { if (!c.isConnected) { scenes.delete(c); continue; } s.acc = (s.acc || 0) + dt; if (s.acc < 1 / (s.fps || 60) - .002) continue; const d = s.acc; s.acc = 0; try { s.draw(d, t / 1000); } catch { scenes.delete(c); } }
  if (scenes.size && !document.hidden) raf = requestAnimationFrame(loop);
}
function run(c, s) { scenes.set(c, s); if (!raf && !document.hidden) { last = performance.now(); raf = requestAnimationFrame(loop); } return s; }
document.addEventListener('visibilitychange', () => { if (!document.hidden && scenes.size && !raf) { last = performance.now(); raf = requestAnimationFrame(loop); } });

/* ---------- feux d'artifice : particules avec gravité, frottement et traînées ---------- */
function Fire() {
  const P = [], R = [];
  return {
    launch(x, y0, y, big) { if (R.length < 9) R.push({ x, y: y0, ty: y, v: rnd(.92, 1.1), c: pick(FIRE), big, k: 0, y0 }); },
    burst(x, y, c, big) {
      const type = Math.random(), n = big ? 92 : 58, v0 = big ? 210 : 150; if (P.length > 760) return;
      for (let i = 0; i < n; i++) {
        const a = i / n * TAU + rnd(-.03, .03), s = type < .35 ? v0 * (i % 2 ? .62 : 1) : type < .6 ? v0 * rnd(.82, 1) : v0 * Math.sqrt(Math.random());
        P.push({ x, y, vx: Math.cos(a) * s, vy: Math.sin(a) * s, px: x, py: y, l: 0, m: rnd(1.1, type > .8 ? 2.5 : 1.8), c: type < .35 && i % 2 ? '#FFFFFF' : c, w: big ? 2.5 : 1.9, g: type > .8 ? 95 : 62, tw: type > .6 });
      }
    },
    step(x, dt, ground) {
      x.globalCompositeOperation = 'lighter'; x.lineCap = 'round';
      for (let i = R.length - 1; i >= 0; i--) { const r = R[i]; r.k += dt * r.v / .95; const e = 1 - Math.pow(1 - Math.min(1, r.k), 2.2), y = r.y0 + (r.ty - r.y0) * e; x.strokeStyle = '#FFE9B8'; x.globalAlpha = .85; x.lineWidth = 2; x.beginPath(); x.moveTo(r.x, y + 16 * (1 - e) + 3); x.lineTo(r.x, y); x.stroke(); if (r.k >= 1) { this.burst(r.x, r.ty, r.c, r.big); R.splice(i, 1); } }
      const drag = Math.pow(.18, dt);
      for (let i = P.length - 1; i >= 0; i--) {
        const p = P[i]; p.l += dt; if (p.l > p.m) { P[i] = P[P.length - 1]; P.pop(); continue; }
        p.vx *= drag; p.vy = p.vy * drag + p.g * dt; const ox = p.x, oy = p.y; p.x += p.vx * dt; p.y += p.vy * dt; if (ground && p.y > ground) continue;
        const k = 1 - p.l / p.m; x.globalAlpha = p.tw && k < .5 ? k * (Math.random() < .5 ? .3 : 1.6) : k; x.strokeStyle = p.c; x.lineWidth = p.w * (.45 + k * .6); x.beginPath(); x.moveTo(ox - p.vx * .035, oy - p.vy * .035); x.lineTo(p.x, p.y); x.stroke();
      }
      x.globalAlpha = 1; x.globalCompositeOperation = 'source-over';
    },
    get busy() { return P.length + R.length; },
  };
}
/* tuile « feu » : les fusées partent derrière l'Arc. phase = attente | mapping | feu | calme */
function tile(c, phase, zone) {
  const f = Fire(); let next = .25;
  (zone || c.parentNode).addEventListener('pointerdown', e => { if (e.target.closest('button,a')) return; const b = c.getBoundingClientRect(); f.launch(e.clientX - b.left, b.height * .8, Math.max(20, e.clientY - b.top), true); });
  return run(c, { fps: 60, phase, draw(dt) {
    const { x, w, h } = sizer(c); if (!x) return; x.clearRect(0, 0, w, h); const on = this.phase === 'feu', soft = this.phase === 'attente' && !calm.matches;
    if ((on || soft) && (next -= dt) < 0) { f.launch(rnd(.06, .94) * w, h * .8, rnd(.18, .55) * h, on && Math.random() < .55); next = on ? rnd(.2, .55) : rnd(1.5, 3.2); }
    f.step(x, dt);
  } });
}
/* calque animé au-dessus de la carte : métros, foule, comète du tracé, feu au-dessus de l'Arc */
function mapLayer(c, map, get) {
  const f = Fire(); let next = 0; const crowd = [...Array(190)].map(() => ({ k: Math.random(), o: rnd(-1, 1), s: rnd(.4, 1.2) * (Math.random() < .5 ? -1 : 1), p: Math.random() * 6 }));
  const A = [2.2962, 48.87345], B = [2.3098, 48.86930];
  return run(c, { fps: 30, draw(dt, t) {
    const { x, w, h } = sizer(c); if (!x) return; x.clearRect(0, 0, w, h); const g = get(); if (!g || !g.on) return; const z = map.getZoom(), pr = p => map.project([p[1], p[0]]);
    if (g.crowd > 0 && z > 12.6) {                                  // densité : autant de points que de monde estimé
      const n = Math.round(crowd.length * g.crowd / 100), sc = Math.pow(2, z - 15), move = calm.matches ? 0 : 1;
      for (let i = 0; i < n; i++) { const q = crowd[i]; q.k += q.s * dt * .0045 * move; if (q.k > 1) q.k = 0; if (q.k < 0) q.k = 1; const dens = Math.pow(q.k, 1.35), P = map.project([A[0] + (B[0] - A[0]) * dens, A[1] + (B[1] - A[1]) * dens]), off = q.o * 21 * sc; x.globalAlpha = .55 + .35 * Math.sin(t * 2 + q.p); x.fillStyle = dens < .3 ? '#FF6257' : dens < .62 ? '#FF9A3D' : '#FFD23F'; x.beginPath(); x.arc(P.x + off * .29, P.y + off * .957, clamp(1.5 * sc, 1.3, 3.4), 0, TAU); x.fill(); } x.globalAlpha = 1;
    }
    for (const L of g.lines || []) for (const tr of L.trains) { const P = pr(tr.p), q = pr(tr.q), a = Math.atan2(q.y - P.y, q.x - P.x); if (P.x < -30 || P.y < -30 || P.x > w + 30 || P.y > h + 30) continue; const l = clamp(5 + (z - 11) * 3.4, 6, 21), m = clamp(2.6 + (z - 11) * .95, 3, 8); x.save(); x.translate(P.x, P.y); x.rotate(a); x.fillStyle = '#FFFFFF'; rr(x, -l - 1.8, -m / 2 - 1.8, l * 2 + 3.6, m + 3.6, m); x.fill(); x.fillStyle = L.col; rr(x, -l, -m / 2, l * 2, m, m / 2); x.fill(); x.fillStyle = '#fff'; x.globalAlpha = .92; x.beginPath(); x.arc(l - m * .55, 0, m * .27, 0, TAU); x.fill(); x.restore(); }
    if (g.route) { const k = (t * .16) % 1; for (let i = 0; i < 13; i++) { const u = k - i * .0062; if (u < 0) continue; const P = pr(g.at(u)); x.globalAlpha = (1 - i / 13) * .95; x.fillStyle = '#8FA9FF'; x.beginPath(); x.arc(P.x, P.y, 4.6 * (1 - i / 17), 0, TAU); x.fill(); } x.globalAlpha = 1; }
    if (g.fire) { const P = pr([48.87379, 2.29504]); if ((next -= dt) < 0) { f.launch(P.x + rnd(-46, 46), P.y, P.y - rnd(46, 128), false); next = rnd(.18, .6); } } if (g.fire || f.busy) f.step(x, dt);
  } });
}
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
function rr(x, a, b, w, h, r) { r = Math.min(r, w / 2, h / 2); x.beginPath(); x.moveTo(a + r, b); x.arcTo(a + w, b, a + w, b + h, r); x.arcTo(a + w, b + h, a, b + h, r); x.arcTo(a, b + h, a, b, r); x.arcTo(a, b, a + w, b, r); x.closePath(); }
window.FX = { tile, mapLayer, stop: c => scenes.delete(c), count: () => scenes.size };
})();
