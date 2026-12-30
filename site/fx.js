/* Moteurs de rendu : feux d'artifice, mapping, dîner, métros et foule animés. Licence MIT. */
(() => {
'use strict';
const TAU = Math.PI * 2, rnd = (a, b) => a + Math.random() * (b - a), pick = a => a[Math.random() * a.length | 0];
const calm = matchMedia('(prefers-reduced-motion:reduce)');
const FIRE = ['#FFCB6B', '#FF6A55', '#76E6B9', '#F3F8F7', '#7CC7FF', '#FFE3A6'];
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
        P.push({ x, y, vx: Math.cos(a) * s, vy: Math.sin(a) * s, px: x, py: y, l: 0, m: rnd(1.1, type > .8 ? 2.5 : 1.8), c: type < .35 && i % 2 ? '#F3F8F7' : c, w: big ? 2.5 : 1.9, g: type > .8 ? 95 : 62, tw: type > .6 });
      }
    },
    step(x, dt, ground) {
      x.globalCompositeOperation = 'lighter'; x.lineCap = 'round';
      for (let i = R.length - 1; i >= 0; i--) { const r = R[i]; r.k += dt * r.v / .95; const e = 1 - Math.pow(1 - Math.min(1, r.k), 2.2), y = r.y0 + (r.ty - r.y0) * e; x.strokeStyle = '#FFE3A6'; x.globalAlpha = .85; x.lineWidth = 2; x.beginPath(); x.moveTo(r.x, y + 16 * (1 - e) + 3); x.lineTo(r.x, y); x.stroke(); if (r.k >= 1) { this.burst(r.x, r.ty, r.c, r.big); R.splice(i, 1); } }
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
function skyline(x, w, h, base) {
  x.fillStyle = '#081D29'; x.beginPath(); x.moveTo(0, h); x.lineTo(0, base + 8);
  const n = 15; for (let i = 0; i < n; i++) { const a = i / n * w, b = (i + 1) / n * w, y = base + 4 - ((i * 7919) % 13); if (Math.abs((a + b) / 2 - w / 2) < w * .17) { x.lineTo(a, base + 12); x.lineTo(b, base + 12); } else { x.lineTo(a, y); x.lineTo(a + (b - a) * .12, y - 7); x.lineTo(b - (b - a) * .12, y - 7); x.lineTo(b, y); } }
  x.lineTo(w, h); x.closePath(); x.fill();
}
/* L'Arc : silhouette simple, sur laquelle le mapping se projette */
function arch(x, cx, by, s, t, on) {
  const w = s, hh = s * 1.06, L = cx - w / 2, T = by - hh, d = s * .30;
  const path = () => { x.beginPath(); x.moveTo(L, by); x.lineTo(L, T + s * .12); x.lineTo(L - s * .03, T + s * .12); x.lineTo(L - s * .03, T + s * .05); x.lineTo(L + s * .03, T + s * .05); x.lineTo(L + s * .03, T); x.lineTo(L + w - s * .03, T); x.lineTo(L + w - s * .03, T + s * .05); x.lineTo(L + w + s * .03, T + s * .05); x.lineTo(L + w + s * .03, T + s * .12); x.lineTo(L + w, T + s * .12); x.lineTo(L + w, by); x.lineTo(cx + d / 2, by); x.lineTo(cx + d / 2, by - s * .46); x.arc(cx, by - s * .46, d / 2, 0, Math.PI, true); x.lineTo(cx - d / 2, by); x.closePath(); };
  path(); x.fillStyle = on ? '#1B495E' : '#2A5D74'; x.fill();
  if (on) {
    x.save(); path(); x.clip(); const ph = (t / 3.6) % 5 | 0, k = (t / 3.6) % 1;
    if (ph === 0) for (let i = 0; i < 16; i++) { x.fillStyle = FIRE[i % 5]; const y = T + ((i / 16 + k) % 1) * hh; x.globalAlpha = .9; x.fillRect(L - 9, y, w + 18, hh / 26); }
    if (ph === 1) for (let i = 9; i >= 0; i--) { x.strokeStyle = FIRE[(i + (t * 2 | 0)) % 5]; x.lineWidth = s * .035; x.beginPath(); x.arc(cx, by - s * .46, ((i / 9 + k * .11) % 1) * s * .95, 0, TAU); x.stroke(); }
    if (ph === 2) for (let i = 0; i < 9; i++) for (let j = 0; j < 9; j++) { x.fillStyle = FIRE[(i * 3 + j * 2 + (t * 4 | 0)) % 6]; x.globalAlpha = .25 + .75 * Math.abs(Math.sin(t * 2.4 + i * .8 + j)); x.fillRect(L - 6 + i * (w + 12) / 9, T + j * hh / 9, (w + 12) / 9 - 1.5, hh / 9 - 1.5); }
    if (ph === 3) { x.fillStyle = '#FFCB6B'; x.fillRect(L - 9, T, w + 18, hh); x.fillStyle = '#0A2533'; x.font = `800 ${s * .235}px Unbounded,sans-serif`; x.textAlign = 'center'; x.fillText('2027', cx, T + s * .37); }
    if (ph === 4) for (let i = 0; i < 26; i++) { const a = i / 26 * TAU + t * .6; x.strokeStyle = FIRE[i % 5]; x.lineWidth = s * .03; x.beginPath(); x.moveTo(cx, by - s * .6); x.lineTo(cx + Math.cos(a) * s, by - s * .6 + Math.sin(a) * s); x.stroke(); }
    x.restore();
  }
  x.strokeStyle = '#0A2533'; x.lineWidth = Math.max(1, s * .013); x.globalAlpha = .55; x.beginPath(); x.moveTo(L, T + s * .24); x.lineTo(L + w, T + s * .24); x.stroke(); x.globalAlpha = 1;
}
/* scène « spectacle » : phase = attente | mapping | feu */
function show(c, phase) {
  const f = Fire(); let next = .2, tap = null;
  c.addEventListener('pointerdown', e => { const b = c.getBoundingClientRect(); f.launch(e.clientX - b.left, b.height * .86, Math.max(24, e.clientY - b.top), true); });
  const st = [...Array(46)].map(() => [Math.random(), Math.random() * .7, rnd(.5, 1.5), Math.random() * 6]);
  const s = { fps: 60, phase, draw(dt, t) {
    const { x, w, h } = sizer(c); if (!x) return; x.clearRect(0, 0, w, h); const base = h * .86;
    x.fillStyle = '#F3F8F7'; for (const a of st) { x.globalAlpha = .25 + .35 * Math.abs(Math.sin(t * .7 + a[3])); x.fillRect(a[0] * w, a[1] * h, a[2], a[2]); } x.globalAlpha = 1;
    skyline(x, w, h, base);
    const go = s.phase === 'feu' || s.phase === 'attente' && !calm.matches;
    if (go && (next -= dt) < 0) { f.launch(rnd(.1, .9) * w, base, rnd(.12, .46) * h, s.phase === 'feu' && Math.random() < .5); next = s.phase === 'feu' ? rnd(.16, .55) : rnd(1.6, 3); }
    f.step(x, dt, base + 10); arch(x, w / 2, base + 3, Math.min(w * .27, h * .42), t, s.phase === 'mapping' || s.phase === 'feu');
    x.fillStyle = '#081D29'; x.fillRect(0, base + 2, w, h);
  } }; return run(c, s);
}
/* scène « dîner » : lanternes qui se balancent, bol fumant */
function dinner(c) {
  const lan = [[.10, .11, 25, 0], [.33, .03, 19, 1.3], [.66, .05, 21, 2.1], [.90, .13, 26, 3.4]], sm = [...Array(5)].map((_, i) => ({ x: (i - 2) * 13, p: i * 1.7 }));
  return run(c, { fps: 40, draw(dt, t) {
    const { x, w, h } = sizer(c); if (!x) return; x.clearRect(0, 0, w, h); const cx = w / 2, by = h * .94;
    for (const [fx, fy, r, p] of lan) {
      const a = calm.matches ? 0 : Math.sin(t * .9 + p) * .075, X = fx * w, L = fy * h; x.save(); x.translate(X, -6); x.rotate(a); x.strokeStyle = '#2A5D74'; x.lineWidth = 1.5; x.beginPath(); x.moveTo(0, 0); x.lineTo(0, L); x.stroke();
      const g = x.createRadialGradient(0, L + r, r * .3, 0, L + r, r * 3.1); g.addColorStop(0, 'rgba(255,106,85,.34)'); g.addColorStop(1, 'rgba(255,106,85,0)'); x.fillStyle = g; x.beginPath(); x.arc(0, L + r, r * 3.1, 0, TAU); x.fill();
      x.fillStyle = '#FF6A55'; x.beginPath(); x.ellipse(0, L + r, r, r * .84, 0, 0, TAU); x.fill(); x.strokeStyle = '#C63F2D'; x.lineWidth = 1.4; for (const k of [.33, .7]) { x.beginPath(); x.ellipse(0, L + r, r * k, r * .84, 0, 0, TAU); x.stroke(); }
      x.fillStyle = '#FFCB6B'; x.fillRect(-r * .42, L + r * .10, r * .84, 5); x.fillRect(-r * .42, L + r * 1.76, r * .84, 5); x.strokeStyle = '#FFCB6B'; x.lineWidth = 2; for (const k of [-4, 0, 4]) { x.beginPath(); x.moveTo(k, L + r * 1.8); x.lineTo(k * 1.3, L + r * 1.8 + 13); x.stroke(); } x.restore();
    }
    const R = Math.min(74, w * .19); x.lineCap = 'round';
    for (const s of sm) { x.strokeStyle = '#F3F8F7'; x.lineWidth = 3.4; x.beginPath(); for (let i = 0; i <= 18; i++) { const k = i / 18, y = by - R * .74 - k * h * .30, X = cx + s.x + Math.sin(k * 5.2 - t * 1.7 + s.p) * 9 * k; i ? x.lineTo(X, y) : x.moveTo(X, y); } x.globalAlpha = .13 + .10 * Math.sin(t * 1.3 + s.p); x.stroke(); } x.globalAlpha = 1;
    x.strokeStyle = '#D9A05B'; x.lineWidth = 5; x.beginPath(); x.moveTo(cx + R * .15, by - R * .7); x.lineTo(cx + R * 1.5, by - R * 1.34); x.moveTo(cx + R * .36, by - R * .64); x.lineTo(cx + R * 1.66, by - R * 1.16); x.stroke();
    x.fillStyle = '#FFCB6B'; x.beginPath(); x.ellipse(cx, by - R * .66, R * .93, R * .20, 0, 0, TAU); x.fill(); x.strokeStyle = '#E8A93F'; x.lineWidth = 3; for (let i = -3; i <= 3; i++) { x.beginPath(); x.ellipse(cx + i * R * .22, by - R * .66, R * .16, R * .09, 0, 0, Math.PI); x.stroke(); }
    x.fillStyle = '#76E6B9'; for (const [a, b] of [[-.5, -.02], [.42, .05], [.02, -.08]]) { x.beginPath(); x.arc(cx + a * R, by - R * .66 + b * R, 3.6, 0, TAU); x.fill(); }
    x.fillStyle = '#F3F8F7'; x.beginPath(); x.moveTo(cx - R, by - R * .66); x.bezierCurveTo(cx - R * .92, by + R * .02, cx - R * .5, by + R * .12, cx, by + R * .12); x.bezierCurveTo(cx + R * .5, by + R * .12, cx + R * .92, by + R * .02, cx + R, by - R * .66); x.ellipse(cx, by - R * .66, R, R * .23, 0, 0, Math.PI, false); x.fill();
    x.strokeStyle = '#FF6A55'; x.lineWidth = 5; x.beginPath(); x.moveTo(cx - R * .84, by - R * .26); x.quadraticCurveTo(cx, by - R * .02, cx + R * .84, by - R * .26); x.stroke();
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
      for (let i = 0; i < n; i++) { const q = crowd[i]; q.k += q.s * dt * .0045 * move; if (q.k > 1) q.k = 0; if (q.k < 0) q.k = 1; const dens = Math.pow(q.k, 1.35), P = map.project([A[0] + (B[0] - A[0]) * dens, A[1] + (B[1] - A[1]) * dens]), off = q.o * 21 * sc; x.globalAlpha = .55 + .35 * Math.sin(t * 2 + q.p); x.fillStyle = dens < .3 ? '#FF6A55' : dens < .62 ? '#FF9A5C' : '#FFCB6B'; x.beginPath(); x.arc(P.x + off * .29, P.y + off * .957, clamp(1.5 * sc, 1.3, 3.4), 0, TAU); x.fill(); } x.globalAlpha = 1;
    }
    for (const L of g.lines || []) for (const tr of L.trains) { const P = pr(tr.p), q = pr(tr.q), a = Math.atan2(q.y - P.y, q.x - P.x); if (P.x < -30 || P.y < -30 || P.x > w + 30 || P.y > h + 30) continue; const l = clamp(5 + (z - 11) * 3.4, 6, 21), m = clamp(2.6 + (z - 11) * .95, 3, 8); x.save(); x.translate(P.x, P.y); x.rotate(a); x.fillStyle = '#0A2533'; rr(x, -l - 1.8, -m / 2 - 1.8, l * 2 + 3.6, m + 3.6, m); x.fill(); x.fillStyle = L.col; rr(x, -l, -m / 2, l * 2, m, m / 2); x.fill(); x.fillStyle = '#fff'; x.globalAlpha = .92; x.beginPath(); x.arc(l - m * .55, 0, m * .27, 0, TAU); x.fill(); x.restore(); }
    if (g.route) { const k = (t * .16) % 1; for (let i = 0; i < 13; i++) { const u = k - i * .0062; if (u < 0) continue; const P = pr(g.at(u)); x.globalAlpha = (1 - i / 13) * .95; x.fillStyle = '#FFF6DF'; x.beginPath(); x.arc(P.x, P.y, 4.6 * (1 - i / 17), 0, TAU); x.fill(); } x.globalAlpha = 1; }
    if (g.fire) { const P = pr([48.87379, 2.29504]); if ((next -= dt) < 0) { f.launch(P.x + rnd(-46, 46), P.y, P.y - rnd(46, 128), false); next = rnd(.18, .6); } } if (g.fire || f.busy) f.step(x, dt);
  } });
}
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
function rr(x, a, b, w, h, r) { r = Math.min(r, w / 2, h / 2); x.beginPath(); x.moveTo(a + r, b); x.arcTo(a + w, b, a + w, b + h, r); x.arcTo(a + w, b + h, a, b + h, r); x.arcTo(a, b + h, a, b, r); x.arcTo(a, b, a + w, b, r); x.closePath(); }
/* accueil : bouquet dessiné une fois, puis au doigt */
function welcome(c) {
  const f = Fire(); let n = 0, next = .15;
  c.addEventListener('pointerdown', e => { const b = c.getBoundingClientRect(); f.launch(e.clientX - b.left, b.height * .62, e.clientY - b.top, true); });
  return run(c, { fps: 60, draw(dt) { const { x, w, h } = sizer(c); if (!x) return; x.clearRect(0, 0, w, h); if ((next -= dt) < 0 && !(calm.matches && n > 2)) { f.launch(rnd(.14, .86) * w, h * .62, rnd(.10, .36) * h, n % 2 === 0); n++; next = n < 6 ? .32 : rnd(.8, 1.9); } f.step(x, dt); } });
}
window.FX = { show, dinner, mapLayer, welcome, stop: c => scenes.delete(c), count: () => scenes.size };
})();
