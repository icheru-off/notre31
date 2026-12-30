/* Moteur de la soirée : temps, foule, fermetures, itinéraires, guidage.
   Aucune dépendance et aucun accès à la page : le site et l'app iPhone exécutent exactement ce même fichier. Licence MIT. */
(function (root) {
'use strict';
function create(D) {
  /* ---------- contexte fourni par l'interface ---------- */
  const C = { now: -300, preview: true, wall: 0, live: null, reports: [], pos: null, acc: null, speed: null, mode: 'calme', guide: null, log: {}, home: null, blocked: {}, raw: null, wrong: false, vehicle: 0, still: 0 };
  const MIDNIGHT = 1798758000;                                       // 1er janvier 2027, 0 h, heure de Paris (secondes)
  const KX = 73200, KY = 111200, PACE = 74;                          // 74 m/min : pas tranquille
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  const hm = m => { m = ((Math.floor(m + 1e-6) % 1440) + 1440) % 1440; return String(Math.floor(m / 60)).padStart(2, '0') + ':' + String(m % 60).padStart(2, '0'); };
  const dur = m => { m = Math.max(0, Math.round(m)); return m < 60 ? m + ' min' : Math.floor(m / 60) + ' h ' + String(m % 60).padStart(2, '0'); };
  const mtr = d => d < 1000 ? Math.max(10, Math.round(d / 10) * 10) + ' m' : (d / 1000).toFixed(1).replace('.', ',') + ' km';
  const cap = t => t.charAt(0).toUpperCase() + t.slice(1), low = t => t.charAt(0).toLowerCase() + t.slice(1);
  const nrm = s => String(s).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9]+/g, ' ').trim();
  const interp = (k, x) => { if (x <= k[0][0]) return k[0][1]; for (let i = 1; i < k.length; i++) if (x <= k[i][0]) { const a = k[i - 1], b = k[i]; return a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0]); } return k[k.length - 1][1]; };
  const dist = (a, b) => { const r = Math.PI / 180, x = (b[1] - a[1]) * r * Math.cos((a[0] + b[0]) / 2 * r), y = (b[0] - a[0]) * r; return Math.hypot(x, y) * 6371000; };
  const pace = () => clamp(C.speed || PACE, 45, 105);
  const walkMin = (a, b) => dist(a, b) * 1.32 / pace();

  /* ---------- lieux ---------- */
  const PT = { jourdain: [48.8752, 2.3893], belleville: [48.8721, 2.3771], resto: [48.87007, 2.2841], vh: [48.86975, 2.28535], controle: [48.86922, 2.30272], sortie: [48.87006, 2.301], arc: [48.87379, 2.29504], nation: [48.8484, 2.3959], vincennes: [48.8472, 2.4108], belair: [48.8413, 2.4009], foch: [48.87235, 2.2901] };
  const STATIONS = {
    victorhugo: { n: 'Victor Hugo', p: PT.vh, lines: { 2: { ride: 31, last: 132 } }, qmax: 5, f: .32, trace: 'victorhugo', why: 'La 2 part de la station d\'avant : les rames arrivent presque vides.' },
    dauphine: { n: 'Porte Dauphine', p: [48.87139, 2.27795], lines: { 2: { ride: 33, last: 330 } }, qmax: 2, f: .18, trace: 'versdauphine', why: 'Terminus de la 2 : places assises, ouvert toute la nuit.' },
    alma: { n: 'Alma-Marceau', p: [48.8647, 2.3011], lines: { 9: { ride: 22, last: 330 } }, qmax: 35, f: 1, trace: 'alma', why: 'La plus proche de la sortie sud, donc la plus prise d\'assaut. Un métro toutes les 6 min.' },
    trocadero: { n: 'Trocadéro', p: [48.863, 2.287], lines: { 6: { ride: 30, last: 325, bel: 27, belLast: 100 }, 9: { ride: 24, last: 330 } }, qmax: 22, f: .8, trace: 'trocadero', why: 'La 6 y fait terminus ce soir-là. Beaucoup de monde vient aussi de la tour Eiffel.' },
    courcelles: { n: 'Courcelles', p: [48.8792, 2.3032], lines: { 2: { ride: 27, last: 136 } }, qmax: 8, f: .45, why: 'Utile si vous sortez côté nord des Champs.' },
    georgev: { n: 'George V', p: [48.8719, 2.3008], lines: { 1: { ride: 20, last: 330 } }, qmax: 30, f: 1, reopen: 1, why: 'Au pied de l\'avenue, mais fermée pendant la fête.' },
    etoile: { n: 'Charles de Gaulle-Étoile', p: [48.874, 2.2955], lines: { 1: { ride: 21, last: 330 }, 2: { ride: 29, last: 330 } }, qmax: 30, f: 1, reopen: 1, why: 'Au pied de l\'Arc, mais fermée pendant la fête.' },
  };
  const SPOTS = {
    's-lincoln': { n: 'Entre George V et Lincoln', p: [48.8714, 2.30235], arc: 590, view: 5, f: 1.12, ent: 'rue Lincoln', ep: [48.8696, 2.30221], txt: 'La plus belle vue sur le mapping. C\'est là que ça pousse le plus.' },
    's-charron': { n: 'Angle Pierre-Charron', p: [48.87036, 2.305], arc: 840, view: 4, f: .97, ent: 'rue Pierre-Charron', ep: [48.86922, 2.30272], txt: 'Bon équilibre : l\'Arc de face, et une rue pour ressortir.' },
    's-marbeuf': { n: 'Angle Marbeuf', p: [48.86992, 2.306], arc: 930, view: 3.7, f: .88, ent: 'rue Marbeuf', ep: [48.86865, 2.3037], txt: 'Un peu plus loin, un peu plus d\'air.' },
    's-montaigne': { n: 'Rond-point des Champs', p: [48.86895, 2.3088], arc: 1150, view: 3, f: .74, ent: 'avenue Montaigne', ep: [48.86702, 2.30632], txt: 'Large et respirable. Le mapping est plus petit, le feu reste superbe.' },
    's-clemenceau': { n: 'Vers les jardins', p: [48.86815, 2.3125], arc: 1450, view: 2.2, f: .58, ent: 'rue Jean-Goujon', ep: [48.86679, 2.31007], txt: 'Le plus calme dans la zone, mais loin de l\'Arc.' },
    's-foch': { n: 'Avenue Foch, hors zone', p: PT.foch, arc: 390, view: 1.6, f: .34, out: 1, txt: 'Plan B sans contrôle, de l\'autre côté de l\'Arc. Le feu oui, le mapping non.' },
  };
  const GATES = [
    { id: 'charron', n: 'Pierre-Charron', p: [48.86922, 2.30272] }, { id: 'lincoln', n: 'Lincoln', p: [48.8696, 2.30221] }, { id: 'marbeuf', n: 'Marbeuf', p: [48.86865, 2.3037] },
    { id: 'marignan', n: 'Marignan', p: [48.86723, 2.30598] }, { id: 'montaigne', n: 'avenue Montaigne', p: [48.86702, 2.30632] }, { id: 'goujon', n: 'Jean-Goujon', p: [48.86679, 2.31007] },
  ];
  const LEVEL = ['', 'Fluide', 'Chargé', 'Dense', 'Saturé'], REPVAL = [0, 18, 48, 74, 100];
  const DIRN = { 1: 'Château de Vincennes', 2: 'Nation', 6: 'Nation', 9: 'Mairie de Montreuil', 11: 'Châtelet' };
  // fermetures officielles du 31 (minutes après minuit). « r » : réouverture annoncée vers 1 h, non garantie
  const SHUT = [['charles de gaulle etoile', -600, 330, 'r'], ['argentine', -600, 330], ['george v', -480, 330, 'r'], ['franklin d roosevelt', -480, 330, 'r'], ['champs elysees clemenceau', -480, 330], ['concorde', -480, 330, 'r'], ['tuileries', -480, 330], ['kleber', -480, 330, 'r'], ['boissiere', -480, 330], ['iena', -480, 330], ['saint philippe du roule', -480, 330], ['passy', -180, 330], ['dupleix', -180, 330], ['ternes', 0, 330]];

  /* ---------- tracés ---------- */
  function alongAt(g, f) {
    f = clamp(f, 0, 1); let tot = 0; const L = []; for (let i = 1; i < g.length; i++) { const l = Math.hypot((g[i][0] - g[i - 1][0]) * KX, (g[i][1] - g[i - 1][1]) * KY); L.push(l); tot += l; }
    let d = tot * f; for (let i = 0; i < L.length; i++) { if (d <= L[i] || i === L.length - 1) { const k = L[i] ? clamp(d / L[i], 0, 1) : 0; return [g[i][1] + (g[i + 1][1] - g[i][1]) * k, g[i][0] + (g[i + 1][0] - g[i][0]) * k]; } d -= L[i]; }
    return [g[0][1], g[0][0]];
  }
  function along(g, p) {
    let b = { off: 1e9, cum: 0 }, cum = 0;
    for (let i = 1; i < g.length; i++) {
      const ax = (g[i - 1][0] - p[1]) * KX, ay = (g[i - 1][1] - p[0]) * KY, dx = (g[i][0] - g[i - 1][0]) * KX, dy = (g[i][1] - g[i - 1][1]) * KY, l = Math.hypot(dx, dy);
      const t = l ? clamp(-(ax * dx + ay * dy) / (l * l), 0, 1) : 0, d = Math.hypot(ax + t * dx, ay + t * dy);
      if (d < b.off) b = { off: d, cum: cum + t * l }; cum += l;
    }
    b.total = cum; return b;
  }
  if (!D.routes.versdauphine) {
    const a = D.routes.victorhugo, b = D.routes.dauphine, e = a.g[a.g.length - 1], t = along(a.g, [e[1], e[0]]).total;
    D.routes.versdauphine = { d: a.d + b.d, min: a.min + b.min, g: a.g.concat(b.g.slice(1)), s: a.s.concat(b.s.slice(1).map(x => [x[0] + Math.round(t), x[1], x[2]])), end: b.end };
  }
  for (const L of Object.values(D.lines)) L.pt = L.st.map(s => alongAt(L.g, s[2]));

  /* ---------- étapes ---------- */
  const LEGS = [
    { id: 'rdv', a: -400, h: -265, t: 'Rendez-vous à Jourdain', c: '#A8743A' }, { id: 'm11', a: -262, h: -260, t: 'Métro 11', c: '#A8743A' }, { id: 'corr', a: -258, h: -258, t: 'Changement à Belleville', c: '#2F7BE0' },
    { id: 'm2', a: -255, h: -255, t: 'Métro 2 vers Victor Hugo', c: '#2F7BE0' }, { id: 'resto', a: -233, h: -230, t: 'Dîner chez Mr Zhang', c: '#E2362B' }, { id: 'go', a: -130, h: -130, t: 'À pied vers les Champs', c: '#F4F6F8' },
    { id: 'gate', a: -105, h: -105, t: 'Contrôle', c: '#FF7A1A' }, { id: 'place', a: -80, h: -80, t: 'Prendre place', c: '#8A5BFF' }, { id: 'show', a: -12, h: -10, t: 'Mapping et feu d\'artifice', c: '#8A5BFF' },
    { id: 'back', a: 11, h: 11, t: 'À pied vers le métro', c: '#F4F6F8' }, { id: 'metro', a: 50, h: 50, t: 'Métro du retour', c: '#2F7BE0' }, { id: 'change', a: 84, h: 84, t: 'Changement à Nation', c: '#FFCE00' }, { id: 'home', a: 90, h: 90, t: 'Dernière marche', c: '#4C7BF0' },
  ];
  const IX = {}; LEGS.forEach((l, i) => { IX[l.id] = i; });
  const legByClock = n => { let r = LEGS[0].id; for (const l of LEGS) if (n >= l.a) r = l.id; return r; };
  const leg = () => C.guide ? C.guide.leg : legByClock(C.now);

  /* ---------- position ---------- */
  const inParis = () => C.pos && dist(C.pos, [48.862, 2.34]) < 12000;
  const nearby = () => C.pos && dist(C.pos, PT.arc) < 9000;
  function planned() {
    const n = C.now, id = leg();
    if (id === 'go') return alongAt(D.routes.aller.g, (n + 130) / 25);
    if (id === 'back') return n < 22 ? PT.sortie : alongAt(D.routes.victorhugo.g, (n - 22) / 26);
    if (id === 'm2') return alongAt(D.lines['2d'].g, D.lines['2d'].st.find(s => s[0] === 'Belleville')[2] + (n + 255) / 22 * .62);
    if (id === 'metro') return alongAt(D.lines['2n'].g, .03 + (n - 52) / 31 * .97);
    return { rdv: PT.jourdain, m11: PT.jourdain, corr: PT.belleville, resto: PT.resto, gate: PT.controle, place: SPOTS['s-charron'].p, show: SPOTS['s-charron'].p, change: PT.nation, home: PT.vincennes }[id];
  }
  const RIDES = ['m11', 'm2', 'metro', 'change'];
  const here = () => C.preview ? planned() : aboard() || (inParis() ? C.pos : planned());   // l'aperçu montre la soirée prévue, jamais votre vraie position
  const gpos = () => C.preview ? planned() : inParis() ? C.pos : null;

  /* ---------- suivi précis : filtre de Kalman, calage sur le trajet, podomètre ----------
     Le GPS saute entre les immeubles. On prédit la marche, on pèse chaque point selon sa précision, on écarte les sauts
     impossibles, puis on cale le résultat sur la rue suivie. Quand le GPS faiblit, les pas font avancer la position. */
  const track = (() => {
    let S = null; const M = 111195;
    const kx = la => M * Math.cos(la * Math.PI / 180), ll = () => [S.la + S.y / M, S.lo + S.x / kx(S.la)];
    function init(e, acc) { S = { la: e.p[0], lo: e.p[1], x: 0, y: 0, vx: 0, vy: 0, a: acc * acc, b: 0, c: 1.4, t: e.t, seen: e.t, acc, rej: 0, s: null, ps: 0, route: null, dir: 1, wrong: false, v: S && S.v, hist: [], ah: [], cw: 0, crs: null, src: 'gps', off: 0, lost: 0, ped: S && S.ped, st: e.t }; }
    function predict(t) {
      const d = clamp(t - S.t, 0, 30); if (!d) return; const still = C.still > 8, q = still ? .02 : .22, f = Math.exp(-d / (still ? 1.5 : 25));
      S.x += S.vx * d; S.y += S.vy * d; S.vx *= f; S.vy *= f;
      S.a += 2 * d * S.b + d * d * S.c + q * d * d * d / 3; S.b = (S.b + d * S.c + q * d * d / 2) * f; S.c = S.c * f * f + q * d; S.t = t;
    }
    /* projection sur le trajet près de l'endroit attendu : deux rues voisines ne se confondent pas */
    function near(g, p, s0) {
      let best = null, cum = 0; const m = [p[1] * kx(p[0]), p[0] * M], k = kx(p[0]);
      for (let i = 1; i < g.length; i++) {
        const ax = g[i - 1][0] * k, ay = g[i - 1][1] * M, dx = g[i][0] * k - ax, dy = g[i][1] * M - ay, l = Math.hypot(dx, dy); if (!l) continue;
        const u = clamp(((m[0] - ax) * dx + (m[1] - ay) * dy) / (l * l), 0, 1), off = Math.hypot(ax + dx * u - m[0], ay + dy * u - m[1]), at = cum + u * l, w = off + (s0 === null ? 0 : Math.max(0, Math.abs(at - s0) - 45) * .55);
        if (!best || w < best.w) best = { w, off, at }; cum += l;
      }
      best.total = cum; return best;
    }
    const med = l => l.map(x => x[1]).sort((x, y) => x - y)[l.length >> 1];
    function snap(name) {                                             // avance le long de la rue : les pas prédisent, le GPS corrige doucement
      const r = name && D.routes[name]; if (!r) { S.route = null; S.s = null; S.wrong = false; return; }
      if (S.route !== name) { S.route = name; S.s = null; S.hist = []; S.ah = []; S.cw = 0; S.dir = 1; S.wrong = false; S.lost = 0; }
      const q = near(r.g, ll(), S.s), gate = clamp(Math.sqrt(S.a) * 1.6 + 16, 22, 50), ped = S.t - (S.ped || -99) < 9, dt = clamp(S.t - (S.st || S.t), 0, 20); S.st = S.t; S.off = q.off; S.total = q.total;
      if (q.off > gate) { if (++S.lost > 5) S.s = null; return; } S.lost = 0;
      if (S.s === null) { S.s = q.at; S.ps = S.a + 60; S.ah = []; }
      else {
        if (!ped && C.still < 8) { S.s += clamp(S.spd >= 0 ? S.spd : Math.hypot(S.vx, S.vy), 0, 1.9) * dt * S.dir; S.ps += dt * dt * .3 + dt * .6; }
        const e = q.at - S.s, R = Math.max(S.acc, 7) ** 2 * (ped ? 9 : 5); if (Math.abs(e) > 3.2 * Math.sqrt(S.ps + S.acc * S.acc)) S.ps += 40;
        const k = S.ps / (S.ps + R); S.s = clamp(S.s + e * k, 0, q.total); S.ps *= 1 - k;
      }
      S.ah.push([S.t, q.at]); while (S.t - S.ah[0][0] > 50) S.ah.shift();
      if (S.crs !== null && S.crs !== undefined) { const u = S.s / q.total, A = alongAt(r.g, clamp(u - .004, 0, 1)), B = alongAt(r.g, clamp(u + .012, 0, 1)), b = Math.atan2((B[1] - A[1]) * kx(A[0]), (B[0] - A[0]) * M) * 180 / Math.PI, z = Math.abs(((S.crs - b) % 360 + 540) % 360 - 180); S.cw += ((z > 115 ? 1 : z < 70 ? -1 : 0) - S.cw) * .1; S.crs = null; }
      const o = S.ah.filter(x => S.t - x[0] > 30), w = S.ah.filter(x => S.t - x[0] < 9);
      if (o.length > 3 && w.length > 2) { const d = med(w) - med(o); const bad = !S.wrong && d < (S.cw > .3 ? -24 : S.cw > -.2 ? -56 : -90) - S.acc * .25 && C.still < 8 && S.t - (S.jump || -99) > 60; if (!bad) S.wt = 0; else if (!S.wt) S.wt = S.t; if (bad && S.t - S.wt > 9) { S.wrong = true; S.dir = -1; S.s = med(w); S.ps = 500; } else if (S.wrong && d > 6) { S.wrong = false; S.dir = 1; S.s = med(w); S.ps = 500; } }
      if (!S.hist.length || S.t - S.hist[S.hist.length - 1][0] > 8) { S.hist.push([S.t, S.s]); if (S.hist.length > 60) S.hist.shift(); }
      const h = S.hist[0], T = S.t - h[0], v = (S.s - h[1]) / T * 60; if (T > 75 && v > 30 && v < 125) { const w8 = clamp(T / 420, .25, 1); S.v = PACE * (1 - w8) + v * w8; }
    }
    function out() {
      if (!S) return null; const on = S.s !== null && S.route, p = on ? alongAt(D.routes[S.route].g, S.s / S.total) : ll(), v = Math.hypot(S.vx, S.vy);
      return { p, acc: Math.round(clamp(Math.sqrt(on ? Math.min(S.a, S.ps + 9) : S.a) * 1.15, 3, 1500)), src: S.src, on: !!on, s: on ? S.s : null, off: S.off, v: S.v, wrong: S.wrong, crs: v > .45 ? (Math.atan2(S.vx, S.vy) * 180 / Math.PI + 360) % 360 : null };
    }
    /* e : {t, p, acc, spd, crs} en secondes, degrés, mètres et m/s */
    function fix(e, route) {
      if (!S || e.t - (S.ped || -99) > 9) C.still = e.spd >= 0 && e.spd < .3 ? Math.min(60, C.still + (S ? clamp(e.t - S.t, 0, 5) : 0)) : 0;  // sans podomètre, la vitesse du GPS dit si l'on s'arrête
      const acc = Math.max(4, e.acc || 30); C.raw = { p: e.p, acc, t: e.t };
      if (C.guide && !C.preview && RIDES.includes(C.guide.leg)) { init(e, acc); return out(); }   // en rame, pas de marche à lisser
      if (!S || e.t - S.t > 120 || acc < 60 && Math.sqrt(S.a) > 250) { init(e, acc); snap(route); return out(); }
      if (e.t < S.t - 1) return out(); if (acc > 150 && Math.sqrt(S.a) < 120 && e.t - S.seen < 90) return out();   // antenne lointaine : inutile tant qu'on sait mieux
      predict(e.t); const zx = (e.p[1] - S.lo) * kx(S.la), zy = (e.p[0] - S.la) * M, R = acc * acc, dx = zx - S.x, dy = zy - S.y, sv = S.a + R;
      if ((dx * dx + dy * dy) / sv > 11 && S.rej < 4) { S.rej++; return out(); }
      if (S.rej >= 4) { init(e, acc); S.jump = e.t; snap(route); return out(); } S.rej = 0;
      const k = S.a / sv, kv = S.b / sv; S.x += k * dx; S.y += k * dy; S.vx += kv * dx; S.vy += kv * dy; S.c -= kv * S.b; S.b *= 1 - k; S.a *= 1 - k;
      if (e.spd > .4 && e.spd < 3 && e.crs >= 0) { const w = .3, a = e.crs * Math.PI / 180; S.vx += (Math.sin(a) * e.spd - S.vx) * w; S.vy += (Math.cos(a) * e.spd - S.vy) * w; }
      const sp = Math.hypot(S.vx, S.vy); if (sp > 2.6) { S.vx *= 2.6 / sp; S.vy *= 2.6 / sp; }
      S.a = Math.max(S.a, acc * acc * .12); S.seen = e.t; S.src = acc > 65 ? 'reseau' : 'gps'; S.acc = acc; S.spd = e.spd >= 0 ? e.spd : -1; S.crs = e.spd > .5 && e.crs >= 0 && acc < 40 ? e.crs : null; snap(route); return out();
    }
    /* d mètres marchés depuis le dernier appel ; hdg : cap de la boussole si connu */
    function steps(t, d, hdg, route) {
      if (!S || !(d >= 0) || d > 200) return out(); S.ped = t; const blind = t - S.seen > 6 || S.acc > 40;
      if (S.s !== null && S.route) { S.s = clamp(S.s + d * S.dir, 0, S.total); S.ps += d * .35 + (d * .07) ** 2; if (!blind || !d) return out(); const p = alongAt(D.routes[S.route].g, S.s / S.total); S.x = (p[1] - S.lo) * kx(S.la); S.y = (p[0] - S.la) * M; }
      else if (!blind || !d) return out();
      else if (hdg !== null && hdg !== undefined && hdg >= 0) { const a = hdg * Math.PI / 180; S.x += Math.sin(a) * d; S.y += Math.cos(a) * d; } else { S.a += d * d * .5; return out(); }
      S.t = Math.max(S.t, t); S.a += (d * .16) * (d * .16) + d * .4; S.src = 'pas'; return out();
    }
    return { fix, steps, out, reset() { S = null; } };
  })();

  /* ---------- suivi dans le métro : montée détectée, prochain arrêt, arrivée recalée ---------- */
  const PASS = [['etoile', -600, 270], ['argentine', -600, 270], ['ternes', 0, 270], ['george v', -480, 270], ['franklin', -480, 270], ['clemenceau', -480, 270], ['concorde', -480, 270], ['tuileries', -480, 270], ['kleber', -480, 270], ['boissiere', -480, 270], ['iena', -480, 270], ['philippe du roule', -480, 270], ['passy', -180, 270], ['dupleix', -180, 270]];
  const passes = (name, n) => { const k = nrm(name); return PASS.some(s => k.includes(s[0]) && n >= s[1] && n <= s[2]); };
  function rideOf(id) {                                               // rame de l'étape : ligne, montée, descente
    const g = C.guide || {}, R = { m11: ['11c', 'Jourdain', 'Belleville'], m2: ['2d', 'Belleville', 'Victor Hugo'], change: ['1v', 'Nation', 'Porte de Vincennes'] }[id] || (id === 'metro' ? [{ 2: '2n', 6: '6n', 9: '9m', 1: '1v' }[g.line || 2], g.sn || 'Victor Hugo', g.stop || 'Nation'] : null);
    if (!R || !D.lines[R[0]]) return null; const L = D.lines[R[0]], ix = q => L.st.findIndex(s => nrm(s[0]) === nrm(q) || nrm(s[0]).includes(nrm(q))), a = ix(R[1]), b = ix(R[2]);
    return a < 0 || b <= a ? null : { L, a, b, x0: L.st[a][1], x1: L.st[b][1] };
  }
  function rideTime(r, p) {                                           // position -> minutes depuis le début de la ligne
    const q = along(r.L.g, p), f = q.cum / q.total, st = r.L.st; let i = 1; while (i < st.length - 1 && st[i][2] < f) i++;
    const s = st[i - 1], e = st[i]; return { off: q.off, x: s[1] + (e[1] - s[1]) * clamp((f - s[2]) / Math.max(1e-6, e[2] - s[2]), 0, 1), m: Math.abs(q.cum - r.L.st[r.a][2] * q.total), fwd: f > r.L.st[r.a][2] };
  }
  function rideAuto(id) {                                             // note la montée sans appui, puis recale l'arrivée
    const g = C.guide, r = rideOf(id), w = C.raw, n = C.now; if (!r) return;
    const ok = w && Math.abs(C.wall - w.t) < 50 && w.acc < 700, q = ok ? rideTime(r, w.p) : null;
    if (g.board == null) {
      if (q && q.fwd && q.off < 180 + w.acc * .6 && q.m > 330 + w.acc * .7) g.board = n - Math.max(.5, q.x - r.x0);
      else if (C.vehicle > 25) { const c = { m11: ['jourdain', '11'], m2: ['belleville', '2'], metro: [g.st, g.line || '2'] }[id], l = c && c[0] && D.sched[c[0]] ? departures(c[0], c[1], n - 6).filter(x => x.m <= n - .2) : []; g.board = l.length ? l[l.length - 1].m : n - .6; }
      if (g.board != null) g.auto = 1;
    } else if (q && q.fwd && w.acc < 260 && q.off < 200 + w.acc * .5 && w.t !== g.seen) { const e = n - (q.x - r.x0); g.seen = w.t; if (Math.abs(e - g.board) < 14) g.board += (e - g.board) * (w.acc < 90 ? .45 : .2); }
  }
  function aboard() {                                                 // sous terre, votre place est celle de la rame
    const g = C.guide, id = g && g.leg; if (!g || g.board == null || !RIDES.includes(id)) return null; const r = rideOf(id); if (!r) return null;
    const x = clamp(r.x0 + C.now - g.board, r.x0, r.x1), st = r.L.st; let i = 1; while (i < st.length - 1 && st[i][1] < x) i++;
    const a = st[i - 1], e = st[i]; return alongAt(r.L.g, a[2] + (e[2] - a[2]) * (e[1] > a[1] ? clamp((x - a[1]) / (e[1] - a[1]), 0, 1) : 1));
  }
  function stops(id, board) {                                         // prochain arrêt et nombre d'arrêts restants
    const r = rideOf(id); if (!r) return null; const x = r.x0 + Math.max(0, C.now - board), l = r.L.st.slice(r.a + 1, r.b + 1).filter((s, i, z) => i === z.length - 1 || !passes(s[0], C.now)), k = l.filter(s => s[1] > x + .15);
    const rest = k.length ? k : [l[l.length - 1]]; return { next: rest[0][0].replace(/ - /g, '-'), left: rest.length, dest: l[l.length - 1][0].replace(/ - /g, '-') };
  }

  /* ---------- foule ---------- */
  const AVENUE = [[-300, 4], [-240, 20], [-180, 40], [-120, 64], [-75, 80], [-10, 100], [12, 100], [30, 84], [60, 55], [90, 34], [150, 14], [240, 5]];
  const EXITS = [[-60, 14], [0, 25], [10, 60], [20, 100], [45, 96], [60, 84], [75, 65], [90, 50], [120, 30], [180, 12]];
  const avenue = t => interp(AVENUE, t);
  const queueAt = t => Math.round(4 + 32 * Math.pow(avenue(t) / 100, 1.6));  // file au contrôle, en minutes
  function reportFor(id) { if (C.preview) return null; let r = null; for (const x of C.reports) if (x.id === id && C.wall - x.t < 2700 && (!r || x.t > r.t)) r = x; return r; }
  function crowd(id, at) {
    const st = STATIONS[id], sp = SPOTS[id], n = at === undefined ? C.now : at;
    const base = clamp(st ? interp(EXITS, n) * st.f : avenue(n) * (sp ? sp.f : 1), 2, 100), r = reportFor(id);
    if (!r) return { v: base, n: lvl(base), src: 'est' };
    const age = Math.max(0, (C.wall - r.t) / 60), w = Math.exp(-age / 28), v = base * (1 - w) + REPVAL[r.level] * w;
    return { v, n: lvl(v), src: 'rep', age };
  }
  const lvl = v => v < 32 ? 1 : v < 60 ? 2 : v < 86 ? 3 : 4;
  const srcTxt = c => c.src === 'rep' ? (c.age < 1.5 ? 'Signalé à l\'instant' : `Signalé il y a ${Math.round(c.age)} min`) : 'Estimation selon l\'heure et les années passées';

  /* ---------- métros ---------- */
  const live = () => !C.preview && C.live && C.wall - C.live.at < 420 ? C.live : null;
  function departures(id, line, from) {
    const l = live(), th = ((D.sched[id] || {})[line] || []).map(m => ({ m, rt: false })); let list = th;
    const d = l && l.stations[id] && l.stations[id].dep && l.stations[id].dep[line];
    if (d && d.length) { const a = d.map(x => ({ m: (x.t - MIDNIGHT) / 60, rt: !!x.rt })), end = a[a.length - 1].m; list = th.filter(x => x.m < Math.min(a[0].m, C.now) - 1).concat(a, th.filter(x => x.m > end + 1)); }
    return list.filter(x => x.m >= from - .3);
  }
  const liveTexts = () => { const l = live(); if (!l) return []; const o = []; for (const s of Object.values(l.stations)) { for (const a of Object.values(s.shut || {})) for (const t of a) o.push(nrm(t)); for (const t of Object.values(s.closed || {})) o.push(nrm(t)); } return o; };
  function shutByName(name, line, at) {                              // une station quelconque est-elle fermée à cette heure ?
    const k = nrm(name), l = live();
    for (const s of SHUT) if (k.includes(s[0]) && at >= s[1] && at <= s[2]) {
      if (s[3] === 'r' && at >= 60 && l && !liveTexts().some(t => t.includes(s[0]))) return null;
      return at < 60 || s[3] !== 'r' ? 'Fermée par sécurité.' : 'Réouverture annoncée vers 1 h, à confirmer sur place.';
    }
    if (l && liveTexts().some(t => t.includes(k))) return 'Fermée en ce moment.';
    return null;
  }
  function closure(id, line) {
    const st = STATIONS[id], l = live(), c = l && l.stations[id] && l.stations[id].closed;
    if (C.blocked[id] !== undefined && C.now - C.blocked[id] < 45 && C.now >= C.blocked[id] - 1) return 'Vous l\'avez signalée fermée.';
    if (c && c[line]) return c[line];
    if (st.reopen) { if (C.now < 60) return 'Fermée par sécurité. Réouverture annoncée vers 1 h.'; if (!l) return 'Réouverture annoncée vers 1 h, à confirmer sur place.'; }
    if (C.now > st.lines[line].last) return 'Dernier métro passé à ' + hm(st.lines[line].last) + '.';
    return null;
  }
  const infoOf = id => { const l = live(); return (l && l.stations[id] && l.stations[id].info) || []; };

  /* ---------- risque de fermeture ----------
     Point de départ : les fermetures des cinq derniers réveillons. Puis les signaux en direct. */
  const PRIOR = { victorhugo: 8, dauphine: 3, alma: 15, trocadero: 25, courcelles: 6, georgev: 45, etoile: 45 };
  const NEAR = { victorhugo: ['porte dauphine'], dauphine: [], alma: ['trocadero'], trocadero: ['alma marceau', 'bir hakeim'], courcelles: [], georgev: [], etoile: [] };
  function headway(id, line, n) { const l = ((D.sched[id] || {})[line] || []).filter(m => m > n - 12 && m < n + 32); return l.length > 2 ? (l[l.length - 1] - l[0]) / (l.length - 1) : 6; }
  function risk(id, line) {
    const n = C.now, l = live(), st = l && l.stations[id], why = [], sh = closure(id, line);
    if (sh) return { p: 100, why: ['station fermée'], k: 3 };
    let p = PRIOR[id] * interp([[-60, .3], [0, .6], [15, 1], [60, 1], [90, .5], [120, .25]], n);
    const c = crowd(id);
    if (c.src === 'rep') { if (c.v > 86) { p += 25; why.push('file signalée bloquée'); } else if (c.v > 66) { p += 10; why.push('file signalée dense'); } }
    if (st) {
      const so = st.soon && st.soon[line];
      if (so) { const at = (so.t - MIDNIGHT) / 60; if (at - n < 90) return { p: at - n < 50 ? 100 : 70, at, why: ['fermeture annoncée à ' + hm(at)], k: 3 }; }
      const d = ((st.dep && st.dep[line]) || []).filter(x => x.rt);
      if (d.length > 1) {
        const f = d.slice(0, 4), late = f.reduce((a, x) => a + (x.t - (x.s || x.t)) / 60, 0) / f.length;
        if (late > 6) { p += 18; why.push('métros très en retard'); } else if (late > 3) { p += 9; why.push('métros en retard'); }
        const ts = [n].concat(d.slice(0, 6).map(x => (x.t - MIDNIGHT) / 60)); let gap = 0; for (let i = 1; i < ts.length; i++) gap = Math.max(gap, ts[i] - ts[i - 1]);
        if (gap > 7 && gap > headway(id, line, n) * 2.3) { p += 14; why.push(`trou de ${Math.round(gap)} min entre deux métros`); }
      } else if (Object.keys(l.stations).some(k => k !== id && Object.values(l.stations[k].dep || {}).some(a => a.some(y => y.rt)))) { p += 12; why.push('plus d\'horaires en direct ici'); }
      if (st.cancel > 1) { p += 10; why.push('métros supprimés'); }
      const tx = liveTexts(); for (const v of NEAR[id]) if (tx.some(t => t.includes(v))) { p += 24; why.push('station voisine fermée'); break; }
      if ((st.info || []).some(t => !/etoile et (trocadero|kleber)/.test(nrm(t)))) { p += 12; why.push('perturbation sur la ligne'); }
    }
    p = clamp(Math.round(p), 1, 96); return { p, why, k: p < 20 ? 1 : p < 45 ? 2 : 3 };
  }
  const riskTxt = r => `Risque de fermeture : ${r.p >= 96 ? 'très élevé' : '≈ ' + r.p + ' %'}`;
  const riskWhy = r => r.why.length ? cap(r.why.join(', ')) : ['', 'Rien d\'anormal', 'À surveiller', 'Élevé'][r.k];

  /* ---------- fin du trajet et derniers métros ---------- */
  function tail(nat) {                                               // de Nation à la maison
    if (nat + 4 <= 130) return { min: 18, txt: 'Ligne 1, un arrêt, puis 12 min à pied' };
    return { min: 24, txt: 'Bus N11 ou 23 min à pied' };
  }
  // last : dernier métro à la station ; easy : dernier départ qui attrape encore la ligne 1 à Nation (ou la 6 directe)
  const lasts = (o, last) => { o.last = Math.min(last === undefined ? 330 : last, 330); o.easy = Math.min(o.last, o.L.bel ? o.L.belLast : 126 - o.ride); return o; };
  const lastTxt = o => (o.last >= 320 ? 'Station ouverte toute la nuit.' : `Dernier métro ici à ${hm(o.last)}.`) + (o.easy >= o.last || C.now > o.easy ? '' : ` Avant ${hm(o.easy)}, vous évitez le bus de nuit à l'arrivée.`);
  const side = p => (p[0] - 48.87379) * 111200 * .905 + (p[1] - 2.29504) * 73200 * .425; // négatif : sud de l'avenue
  function crossing(a, b) { if (b[1] < 2.2935 || dist(a, PT.arc) > 2600) return 0; const x = side(a), y = side(b); if (x * y > 0 || Math.abs(y) < 60) return 0; return Math.abs(x) < 70 ? 8 : 20; }

  function homeOptions(from, at) {
    const p = from || here(), n = at === undefined ? C.now : at, out = [], start = Math.max(n, 10);
    const inZone = n < 45 && dist(p, [48.8705, 2.304]) < 950 && !(p[1] < 2.2985);
    for (const id of Object.keys(STATIONS)) {
      const st = STATIONS[id], c = crowd(id, start);
      for (const line of Object.keys(st.lines)) {
        const L = st.lines[line]; let shut = closure(id, line); const rk = risk(id, line), exit = inZone ? 9 : 0;
        let walk = walkMin(p, st.p) + crossing(p, st.p);
        if (st.trace && dist(p, PT.sortie) < 700) walk = D.routes[st.trace].d / pace() + Math.max(0, walkMin(p, PT.sortie) - 2);
        const queue = st.qmax * (c.src === 'rep' ? c.v / 100 : interp(EXITS, Math.max(start + exit + walk, 0)) / 100);
        const ready = start + exit + walk + queue + 1.5;
        if (!shut && rk.at !== undefined && ready > rk.at - 3) shut = `Fermeture annoncée à ${hm(rk.at)} : vous arriveriez trop tard.`;
        const dep = departures(id, line, ready)[0], o = { id, line, n: st.n, p: st.p, why: st.why, trace: st.trace, c, exit, walk, queue, shut, dep, L, rk };
        if (dep && dep.m <= L.last + 1) {
          const nat = dep.m + L.ride;
          if (L.bel && dep.m <= L.belLast) { o.direct = true; o.ride = L.bel; o.stop = 'Bel-Air'; o.off = dep.m + L.bel; o.end = '11 min à pied'; o.home = o.off + 11; }
          else { const t = tail(nat); o.ride = L.ride; o.stop = 'Nation'; o.off = nat; o.end = t.txt; o.home = nat + t.min; }
          o.wait = Math.max(0, dep.m - (ready - 1.5)); o.total = o.home - start; o.tail = o.home - o.off; lasts(o, L.last);
        } else if (!shut) o.shut = 'Plus de métro utile à cette heure.';
        out.push(o);
      }
    }
    const ok = out.filter(o => !o.shut && o.home), seen = {}, list = [];
    const far = dist(p, PT.arc) > 2600 || !ok.length || Math.min(...ok.map(o => o.walk)) > 32;
    if (far) for (const x of anyRoute(p, start)) ok.push(x);
    ok.sort((a, b) => score(a) - score(b));
    for (const o of ok) if (!seen[o.n]) { seen[o.n] = 1; list.push(o); }
    const shut = []; for (const o of out) if (o.shut && !seen[o.n]) { seen[o.n] = 1; shut.push(o); }
    return { list: list.slice(0, 7), shut, start };
  }
  // une station qui risque de fermer avant l'arrivée coûte un détour d'environ 28 min
  const score = o => o.home + o.c.v * (C.mode === 'rapide' ? .02 : .32) + (o.rk.p / 100) * clamp((o.exit + o.walk + o.queue) / 30, .35, 1) * 28;

  /* itinéraire de secours depuis n'importe où : toutes les stations des lignes 1, 2, 6 et 9 vers Nation */
  function anyRoute(p, n) {
    const out = [];
    for (const key of ['2n', '6n', '9m', '1v']) {
      const L = D.lines[key], sch = departures(L.ref, L.line, n - 40), iN = L.st.findIndex(s => s[0] === 'Nation'), nat = L.st[iN][1], last = D.last[key];
      for (let j = 0; j < iN; j++) {
        const nm = L.st[j][0], q = L.pt[j], w = walkMin(p, q) + crossing(p, q); if (w > 45) continue;
        const ready = n + w + 2, d = sch.find(x => x.m + L.st[j][1] >= ready); if (!d) continue;
        const m = d.m + L.st[j][1]; if (m > (last[nm] === undefined ? 0 : last[nm]) + 1 || shutByName(nm, L.line, m)) continue;
        if (Object.keys(C.blocked).some(b => STATIONS[b] && nrm(STATIONS[b].n) === nrm(nm))) continue;
        const ride = nat - L.st[j][1], t = tail(m + ride), v = clamp(interp(EXITS, m) * .4, 4, 60);
        out.push(lasts({ id: 'x-' + key + j, line: L.line, n: nm.replace(' - ', '-'), p: q, why: 'Station ouverte la plus pratique depuis votre position.', c: { v, n: lvl(v), src: 'est' }, exit: 0, walk: w, queue: 0, dep: { m, rt: d.rt }, L: { ride, last: last[nm] }, rk: { p: 5, why: [], k: 1 }, ride, stop: 'Nation', off: m + ride, end: t.txt, home: m + ride + t.min, wait: m - ready + 2, total: m + ride + t.min - n, tail: t.min }, last[nm]));
      }
    }
    out.sort((a, b) => a.home + a.walk * .3 - b.home - b.walk * .3); const seen = {}; return out.filter(o => !seen[o.n] && (seen[o.n] = 1)).slice(0, 4);
  }

  function spotOptions(at) {
    const p = here(), n = at === undefined ? C.now : at;
    return Object.keys(SPOTS).map(id => {
      const s = SPOTS[id], c = crowd(id), inside = dist(p, s.p) < 220;
      const walk = s.out ? walkMin(p, s.p) : inside ? 0 : walkMin(p, s.ep), queue = s.out || inside ? 0 : queueAt(n + walk);
      const eta = n + walk + queue + (s.out || inside ? 0 : 5), blocked = c.src === 'rep' && c.v > 92;
      let sc = s.view * 15 - Math.max(0, c.v - 45) * .62 - walk * .35;
      if (!s.out && eta > -10) sc -= 25; if (!s.out && eta > 0) sc -= 45; if (blocked) sc -= 80; if (C.guide && C.guide.planb) sc += s.out ? 200 : 0;
      return { id, n: s.n, p: s.p, ep: s.ep, ent: s.ent, arc: s.arc, out: !!s.out, txt: s.txt, c, walk, queue, eta, blocked, map: !s.out && eta <= -8, inside, sc };
    }).sort((a, b) => b.sc - a.sc);
  }
  function gate() {                                                  // entrée encore ouverte la plus proche
    const p = here(), b = (C.guide && C.guide.gates) || [], l = GATES.filter(g => !b.includes(g.id));
    if (!l.length) return null; return l.map(g => ({ ...g, w: dist(p, g.p) })).sort((x, y) => GATES.indexOf(GATES.find(g => g.id === x.id)) - GATES.indexOf(GATES.find(g => g.id === y.id)))[0];
  }

  /* ---------- moteur de temps ---------- */
  const goLen = D.routes.aller.d;
  function arriveIfLeave(x) { const a = x + goLen / pace(); return a + queueAt(a) + 5; }  // en place si on quitte la table à x
  function latestLeave() { let x = -160; while (x < -20 && arriveIfLeave(x + 1) <= -12) x++; return x; }
  const mealLeave = seat => Math.min(Math.max(-130, seat + 70), latestLeave());
  function chain() {
    const id0 = leg(), i0 = IX[id0], g = C.guide || {}, out = []; let t = C.now, best = null, seat = null;
    for (let i = 0; i < LEGS.length; i++) {
      const L = LEGS[i], id = L.id, cur = i === i0, lg = C.log[id];
      if (i < i0) { out.push({ id, t: L.t, c: L.c, plan: L.h, a: lg ? lg.a : null, b: lg ? lg.b : null, state: 'done' }); continue; }
      const a = cur ? (lg && lg.a !== undefined ? lg.a : t) : t; let b = t, how = 'calcul';
      if (id === 'rdv') { b = Math.max(t, -262); how = 'prévu'; }
      else if (id === 'm11') { if (cur && g.board != null) b = g.board + 2; else { const d = departures('jourdain', '11', t + (cur ? 0 : .5))[0]; b = d ? d.m + 2 : t + 5; how = d && d.rt ? 'direct' : 'prévu'; } }
      else if (id === 'corr') b = cur ? Math.max(t + .5, a + 3) : t + 3;
      else if (id === 'm2') { if (cur && g.board != null) b = g.board + 22; else { const d = departures('belleville', '2', t)[0]; b = d ? d.m + 22 : t + 25; how = d && d.rt ? 'direct' : 'prévu'; } }
      else if (id === 'resto') { seat = lg && lg.a !== undefined ? lg.a + 2 : cur ? Math.min(t + 2, -210) : Math.max(t + 2, -215); b = Math.max(t, mealLeave(Math.max(seat, -210))); }
      else if (id === 'go') { let left = goLen; if (cur) { const p = gpos(); if (p) { const x = along(D.routes.aller.g, p); left = x.off < 200 ? x.total - x.cum : dist(p, PT.controle) * 1.3; } } b = t + left / pace(); }
      else if (id === 'gate') { const w = queueAt(a); b = cur ? Math.max(t + 2, a + w) : t + w; how = 'estimé'; }
      else if (id === 'place') { b = t + (cur ? Math.min(5, walkMin(here(), spotOptions()[0].p)) : 5); }
      else if (id === 'show') { out.push({ id, t: L.t, c: L.c, plan: L.h, a: cur ? a : Math.max(t, -10), b: Math.max(t, 11), ready: cur ? null : t, state: cur ? 'now' : 'next', how: 'prévu' }); t = Math.max(t, 11); continue; }
      else if (id === 'back') { best = cur || i0 > 8 ? pickQuiet() : homeOptions(g.planb ? PT.foch : PT.sortie, t).list[0]; if (best) { b = cur ? t + best.exit + best.walk + best.queue : best.start || t + best.exit + 9 * (best.exit ? 0 : 1) + best.walk + best.queue; how = 'estimé'; } else b = t + 35; }
      else if (id === 'metro') { const o = best || pickQuiet(); if (!o) b = t + 40; else if (cur && g.board != null) b = g.board + o.ride; else { const d = STATIONS[o.id] ? departures(o.id, o.line, t)[0] : o.dep; b = (d ? d.m : t + 4) + o.ride; how = d && d.rt ? 'direct' : 'prévu'; } best = o; }
      else if (id === 'change') { if ((best && best.direct) || g.direct) { out.push({ id, t: L.t, c: L.c, plan: L.h, state: 'skip' }); continue; } b = cur ? Math.max(t + 1, a + 6) : t + 6; }
      else if (id === 'home') { const p = gpos(); b = cur && C.home && p ? t + dist(p, C.home) * 1.28 / pace() : t + ((best && best.direct) || g.direct ? 11 : tail(t - 6).min > 20 ? 18 : 12); }
      out.push({ id, t: L.t, c: L.c, plan: L.h, a, b, state: cur ? 'now' : 'next', how }); t = b;
    }
    const pl = out[IX.show], ready = pl.ready != null ? pl.ready : null;
    return { legs: out, margin: ready === null ? null : -12 - ready, home: t, latest: latestLeave(), leave: out[IX.resto].state === 'done' ? null : out[IX.resto].b, best };
  }
  function pickQuiet() { const o = homeOptions(), g = C.guide; return (g && g.st && o.list.find(x => x.id === g.st)) || o.list[0] || null; }

  /* ---------- choix et changement de station ---------- */
  function pick() {
    const g = C.guide, o = homeOptions(), b = o.list[0]; if (!g) return b || null; if (!b) return null;
    const cur = g.st && o.list.find(x => x.id === g.st), p = gpos(), close = cur && p && dist(p, cur.p) < 200;
    const swap = msg => { g.st = b.id; g.msg = msg; g.msgAt = C.now; g.swaps = (g.swaps || 0) + 1; };
    if (!g.st) g.st = b.id;
    else if (!cur) { const x = o.shut.find(y => y.id === g.st); swap(`${x ? x.n : 'Cette station'} n'est plus possible. ${x && x.shut ? x.shut + ' ' : ''}Nouveau trajet vers ${b.n}.`); }
    else if (b.id !== g.st && !close && score(cur) > score(b) + 6) swap(`Mieux vaut changer : ${cur.n} devient risquée${cur.rk.why.length ? ' (' + cur.rk.why.join(', ') + ')' : ''}. Nouveau trajet vers ${b.n}.`);
    const r = o.list.find(x => x.id === g.st) || b; g.line = r.line; g.direct = !!r.direct; g.ride = r.ride; g.stop = r.stop; g.sn = r.n; g.sp = r.p; return r;
  }

  /* ---------- consigne de marche ---------- */
  const DEG = { '': 0, 'tout droit': 0, 'légèrement à droite': 45, 'à droite': 90, 'demi-tour': 180, 'à gauche': -90, 'légèrement à gauche': -45 };
  function walkStep(name, first) {
    const r = D.routes[name], p = gpos();
    if (!p) return { left: r.d, turn: { deg: 0, over: `${mtr(r.d)}, ${Math.round(r.d / pace())} min`, text: cap(r.s[0][2]) }, then: 'Position introuvable pour l\'instant. Suivez les rues dans l\'ordre : ' + r.s.slice(1).map(x => x[2]).filter((x, i, a) => a.indexOf(x) === i).join(', ') + '.' };
    const a = along(r.g, p), left = a.total - a.cum;
    if (a.off > 110) return { off: a.off, left: left + a.off * 1.3, turn: { deg: 0, icon: 'join', over: `À ${mtr(a.off)} du tracé`, text: first && a.cum < 40 ? first : 'Rejoignez le tracé blanc' }, then: '' };
    const nx = r.s.find(x => x[0] > a.cum + 14 && x[1] !== 'tout droit'), cu = r.s.filter(x => x[0] <= a.cum + 14).pop() || r.s[0], af = nx && r.s[r.s.indexOf(nx) + 1];
    if (!nx) return { left, turn: { deg: 0, over: mtr(left), text: 'Tout droit jusqu\'au bout' }, then: `Arrivée : ${r.end}.` };
    return { left, turn: { deg: DEG[nx[1]] || 0, over: nx[0] - a.cum < 22 ? 'Maintenant' : 'Dans ' + mtr(nx[0] - a.cum), text: `${cap(nx[1])}, ${nx[2]}` }, then: `Vous suivez : ${cu[2]}.${af ? ` Ensuite, ${af[1]}, ${af[2]}.` : ''}` };
  }
  const trainList = (id, line, from, k) => departures(id, line, from).slice(0, k || 4).map(x => ({ m: x.m, rt: x.rt, w: x.m - C.now, t: hm(x.m) }));

  /* ---------- contenu de l'étape en cours : même texte sur le site et sur l'iPhone ---------- */
  function view() {
    const id = leg(), g = C.guide || {}, n = C.now, ch = chain(), v = { id, i: IX[id], total: LEGS.length, title: '', sub: '', body: '', turn: null, then: '', kpi: [], warn: [], main: 'Étape suivante', target: null, route: null, trains: null, station: null, spot: null, dinner: null, count: null, progress: null, mood: 'calm' };
    if (g.msg && n - g.msgAt < 12 && n >= g.msgAt - 1) v.warn.push(g.msg);
    if (id === 'rdv') {
      v.title = 'Rendez-vous à Jourdain'; v.body = 'Retrouvez-vous sur le quai de la 11, direction Châtelet, sans ressortir de la station.'; v.main = 'On est ensemble'; v.target = PT.jourdain;
      if (n < -265) v.count = { to: -265, label: 'avant le rendez-vous' }; else if (n > -255) v.warn.push(`Prenez un métro avant 19:55 pour être à l'heure chez Mr Zhang.`);
      v.trains = { line: '11', dir: DIRN[11], at: 'Jourdain', list: trainList('jourdain', '11', n) };
    }
    if (id === 'm11') { v.title = 'Ligne 11, direction Châtelet'; v.body = 'Deux arrêts : descendez à Belleville.'; v.target = PT.belleville; v.main = g.board == null ? 'On est dedans' : 'On est à Belleville'; v.trains = { line: '11', dir: DIRN[11], at: 'Jourdain', list: trainList('jourdain', '11', n) }; }
    if (['m11', 'm2', 'metro', 'change'].includes(id)) {
      const b = g.board != null ? g.board : C.preview ? { m11: -260, m2: -255, metro: 52, change: 84 }[id] : null, z = b === null ? null : stops(id, b);
      if (z) { v.ride = z; v.kpi = [[String(z.left), z.left > 1 ? 'arrêts' : 'arrêt'], [z.next, 'prochain']]; if (z.left === 1 && id !== 'change') v.warn.push(`Descendez au prochain arrêt, ${z.dest}.`); }
    }
    if (id === 'corr') { v.title = 'Changez à Belleville'; v.body = 'Suivez la ligne 2, direction Porte Dauphine.'; v.main = 'On est sur le quai'; v.target = PT.belleville; v.trains = { line: '2', dir: 'Porte Dauphine', at: 'Belleville', list: trainList('belleville', '2', n) }; }
    if (id === 'm2') {
      const b = g.board; v.title = 'Ligne 2, direction Porte Dauphine'; v.body = 'Descendez à Victor Hugo. Le métro traverse Étoile sans s\'arrêter, c\'est prévu.'; v.target = PT.vh; v.main = b == null && !C.preview ? 'On est dedans' : 'On est à Victor Hugo';
      const s = b != null ? b : C.preview ? -255 : null; if (s !== null) { v.progress = clamp((n - s) / 22, 0, 1); v.count = { to: s + 22, label: 'avant Victor Hugo' }; } else v.trains = { line: '2', dir: 'Porte Dauphine', at: 'Belleville', list: trainList('belleville', '2', n) };
    }
    if (id === 'resto') {
      const lg = C.log.resto, a = lg && lg.a !== undefined ? lg.a : C.preview ? -230 : n, lv = ch.leave, wait = n < -212 && n - a < 25, toGo = lv - n;
      v.mood = 'dinner'; v.target = PT.resto; v.route = 'aller';
      v.title = wait ? 'Bien arrivés' : toGo > 12 ? 'Bon appétit' : toGo > 0 ? 'Demandez l\'addition' : 'C\'est l\'heure d\'y aller';
      v.body = wait ? 'Votre table est à 20:30. Demandez à vous asseoir tout de suite, c\'est autant de gagné pour après.' : toGo > 12 ? 'Profitez, on s\'occupe du reste. L\'app surveille la foule et les métros, et vous prévient quand il faut bouger.' : toGo > 0 ? `Départ conseillé dans ${dur(toGo)}. Vestes, téléphones, batterie externe.` : `Dernier départ raisonnable : ${hm(ch.latest)}. Après, vous risquez de manquer le mapping.`;
      const o = [0, 15, 30].map(k => { const x = Math.max(n, lv) + k, e = arriveIfLeave(x); return { leave: hm(x), place: hm(e), margin: Math.round(-12 - e) }; });
      v.dinner = { since: Math.max(0, n - a), leave: lv, leaveTxt: hm(lv), latest: ch.latest, latestTxt: hm(ch.latest), scen: o, bill: lv - 10, crowd: LEVEL[lvl(avenue(n))], crowdN: lvl(avenue(n)), queue: queueAt(n + goLen / pace()) };
      v.count = toGo > 0 ? { to: lv, label: 'avant de partir' } : null; v.main = 'On part'; if (n > ch.latest) v.warn.push('Vous êtes en retard sur le mapping. Le feu de minuit reste jouable, sinon plan B avenue Foch.');
    }
    if (id === 'go') { const w = walkStep('aller'); v.title = w.turn.text; v.turn = w.turn; v.then = w.then; v.left = w.left; v.route = 'aller'; v.target = PT.controle; v.main = 'On est au contrôle'; v.kpi = [[mtr(w.left), 'à pied'], [hm(n + w.left / pace()), 'au contrôle'], [ch.margin !== null ? dur(ch.margin) : '', 'de marge']]; if (ch.margin !== null && ch.margin < 8) v.warn.push('Peu de marge avant le mapping : gardez un bon pas.'); }
    if ((id === 'go' || id === 'back') && C.wrong && !C.preview) v.warn.push('Demi-tour : vous partez dans l\'autre sens.');
    if (id === 'gate') {
      const x = gate(), q = queueAt(n); v.target = x ? x.p : PT.foch; v.main = 'On est passés';
      if (!x || g.planb) { v.title = 'Plan B : avenue Foch'; v.body = 'Les entrées sont fermées. L\'avenue Foch donne sur l\'Arc de l\'autre côté : vous verrez le feu, pas le mapping. Sans contrôle, à 2 km.'; v.target = PT.foch; v.main = 'On y est'; }
      else { v.title = `Contrôle, ${/^avenue/.test(x.n) ? x.n : 'rue ' + x.n}`; v.body = x.id === 'charron' ? 'Deux entrées à 50 m l\'une de l\'autre : Pierre-Charron et Lincoln. Prenez la file la plus courte, sac ouvert.' : 'Longez la rue François-Ier jusqu\'à cette entrée. Sac ouvert.'; v.kpi = [['~' + q + ' min', 'de file'], [hm(ch.legs[IX.gate].b), 'passés vers'], [ch.margin !== null ? dur(ch.margin) : '', 'de marge']]; }
    }
    if (id === 'place') { const o = spotOptions()[0]; v.spot = o; v.title = o.inside ? 'Vous êtes bien placés' : 'Allez vers : ' + o.n; v.body = o.txt; v.target = o.p; v.main = 'On est placés'; v.kpi = [[o.arc + ' m', 'de l\'Arc'], [o.inside ? 'Sur place' : dur(walkMin(here(), o.p)), o.inside ? 'vous y êtes' : 'à pied']]; if (n < -10) v.count = { to: -10, label: 'avant le mapping' }; v.report = o.id; }
    if (id === 'show') { v.mood = 'fire'; v.target = PT.arc; v.title = n < -10 ? 'Tout commence bientôt' : n < 0 ? 'Le mapping est lancé' : n < 11 ? 'Bonne année 2027' : 'C\'était beau'; v.body = n < 0 ? 'Regardez l\'Arc. Le guidage du retour reprend tout seul après le feu.' : 'Votre sortie : avenue George-V, angle Christophe-Colomb.'; v.count = n < -10 ? { to: -10, label: 'avant le mapping' } : n < 0 ? { to: 0, label: 'avant minuit' } : null; v.main = 'On sort'; }
    if (id === 'back') {
      const o = C.preview && !C.guide ? pickQuiet() : pick(); v.main = 'On est à la station';
      if (!o) { v.title = 'Marchez vers Porte Dauphine'; v.body = 'Ouverte toute la nuit.'; v.target = STATIONS.dauphine.p; }
      else {
        const tr = g.planb && o.id === 'victorhugo' ? 'fochvh' : o.trace, w = tr ? walkStep(tr, 'Sortez par l\'avenue George-V, angle Christophe-Colomb') : null, useW = w && !(w.off && dist(here(), o.p) < dist(PT.sortie, o.p) * .85), left = useW ? w.left : walkMin(here(), o.p) * pace();
        v.station = o; v.target = o.p; v.route = useW ? tr : null; v.left = left; v.turn = useW ? w.turn : { deg: 0, icon: 'join', over: mtr(left), text: 'Vers ' + o.n }; v.then = useW ? w.then : 'Pas de tracé préparé depuis ici : ouvrez Plans pour les rues.'; v.title = v.turn.text;
        v.kpi = [[mtr(left), 'à pied'], [hm(n + left / pace() + (useW && w.off ? 0 : o.exit)), 'à la station'], [hm(o.home), 'maison']]; v.report = o.id;
        if (STATIONS[o.id]) v.trains = { line: o.line, dir: DIRN[o.line], at: o.n, list: trainList(o.id, o.line, n + left / pace()) };
        if (o.last - n < 35) v.warn.push(`Dernier métro à ${o.n} à ${hm(o.last)}. Ne traînez pas.`);
        else if (o.easy > n && o.easy - n < left / pace() + 14) v.warn.push(`Montez avant ${hm(o.easy)} pour attraper la dernière ligne 1 à Nation.`);
        for (const t of infoOf(o.id)) v.warn.push(t);
      }
    }
    if (id === 'metro') {
      const o = g.st ? { line: g.line, ride: g.ride, stop: g.stop, n: g.sn, direct: g.direct, id: g.st } : (C.preview ? null : pickQuiet()) || { line: '2', ride: 31, stop: 'Nation', n: 'Victor Hugo', id: 'victorhugo' }, s = g.board != null ? g.board : C.preview ? 52 : null;
      v.title = `Ligne ${o.line}, direction ${DIRN[o.line]}`; v.target = o.direct ? PT.belair : PT.nation; v.body = `Descendez à ${o.stop}.${o.line === '2' ? ' Le métro passe Étoile et Ternes sans s\'arrêter.' : ''}`; v.main = s === null ? 'On est dedans' : 'On est arrivés'; v.line = o.line;
      if (s !== null) { v.progress = clamp((n - s) / o.ride, 0, 1); v.count = { to: s + o.ride, label: 'avant ' + o.stop }; v.then = o.direct ? 'Ensuite, 11 min à pied.' : 'Ensuite, la 1 direction Château de Vincennes, un seul arrêt.'; }
      else if (STATIONS[o.id]) v.trains = { line: o.line, dir: DIRN[o.line], at: o.n, list: trainList(o.id, o.line, n) };
    }
    if (id === 'change') { v.target = PT.vincennes; v.line = '1'; if (n > 131) { v.title = 'Finissez à pied ou en N11'; v.body = 'La ligne 1 ne dessert plus Porte de Vincennes. Bus N11 direction Château de Vincennes, ou 23 min à pied par le cours de Vincennes.'; } else { v.title = 'Ligne 1, direction Château de Vincennes'; v.body = `Un seul arrêt : Porte de Vincennes. Dernier passage vers 02:10.`; } v.main = 'On est sortis'; }
    if (id === 'home') { const p = gpos(), d = C.home && p ? dist(p, C.home) * 1.28 : null; v.mood = 'home'; v.title = 'Dernière ligne droite'; v.body = d ? `Encore ${mtr(d)}, environ ${dur(d / pace())}.` : `Environ ${(g.direct ? 11 : 12)} min à pied.`; v.target = C.home || null; v.main = 'On est rentrés'; }
    v.chain = ch.legs.filter(x => x.state !== 'skip').map(x => ({ id: x.id, t: x.t, c: x.c, state: x.state, how: x.how || '', at: x.a == null ? hm(x.plan) : hm(x.a), end: x.b == null ? '' : hm(x.b), dur: x.b != null && x.a != null ? dur(x.b - x.a) : '', drift: x.a == null || x.state === 'done' && x.a == null ? 0 : Math.round(x.a - x.plan) }));
    v.margin = ch.margin; v.homeAt = hm(ch.home); v.leaveAt = ch.leave == null ? null : hm(ch.leave); v.latest = hm(ch.latest); v.nowTxt = hm(n);
    if (v.count) { v.count.min = v.count.to - n; v.count.at = hm(v.count.to); }
    return v;
  }

  /* ---------- passage automatique d'une étape à l'autre ---------- */
  function auto() {
    const g = C.guide; if (!g || C.preview) return null;
    const p = inParis() && !(C.acc && C.acc > 95) ? C.pos : null, id = g.leg, n = C.now, near = (q, d) => p && dist(p, q) < d;
    if (id === 'rdv' || id === 'corr') { const nx = id === 'rdv' ? 'm11' : 'm2', r = rideOf(nx), w = C.raw; if (r && w && Math.abs(C.wall - w.t) < 50 && w.acc < 400 && n > -268) { const q = rideTime(r, w.p); if (q.fwd && q.off < 160 + w.acc * .5 && q.m > 380 + w.acc * .8 && !(id === 'rdv' && dist(w.p, PT.belleville) < 220)) return nx; } }
    if (['m11', 'm2', 'metro', 'change'].includes(id)) rideAuto(id);
    if (IX[id] < IX.resto && near(PT.resto, 70)) return 'resto';
    if (id === 'rdv' && p && n > -266 && dist(p, PT.belleville) < 220) return 'corr';
    if (id === 'm11' && g.board != null && n > g.board + 2.4) return 'corr';
    if (id === 'm2' && g.board != null && n > g.board + 26 && near(PT.vh, 160)) return 'resto';
    if (id === 'resto' && p) {                                         // un seul point de travers ne vous fait pas sortir de table
      if (dist(p, PT.resto) <= 130) g.out = null; else if (n > (C.log.resto ? C.log.resto.a : -230) + 20) { if (g.out == null) g.out = C.wall; else if (C.wall - g.out >= 35) return 'go'; }
    }
    if (id === 'go' && (near(PT.controle, 45) || near([48.8696, 2.30221], 35))) return 'gate';
    if (id === 'gate' && p && side(p) > -95 && dist(p, PT.arc) < 1700 && p[1] > 2.299) return 'place';
    if (id === 'place' && (n >= -12 || (spotOptions()[0].inside && n > -20))) return 'show';
    if (id === 'show' && n >= 11) return 'back';
    if (id === 'back' && g.sp && near(g.sp, 42)) return 'metro';
    if (id === 'metro' && ((g.board != null && n > g.board + (g.ride || 31) + 1.5) || near(g.direct ? PT.belair : PT.nation, 260))) return g.direct ? 'home' : 'change';
    if (id === 'change' && near(PT.vincennes, 230)) return 'home';
    if (id === 'home' && C.home && near(C.home, 55)) return 'fin';
    return null;
  }
  function move(to) {                                                // change d'étape et note les heures réelles
    const g = C.guide; if (!g) return; const n = Math.round(C.now * 10) / 10, from = g.leg;
    if (IX[to] > IX[from]) { const x = C.log[from] || (C.log[from] = { a: n }); x.b = n; C.log[to] = { a: n }; } else { delete C.log[from]; if (C.log[to]) delete C.log[to].b; }
    g.leg = to; g.board = null; g.auto = 0; g.out = null; g.seen = 0; if (to === 'back') { g.st = null; pick(); } return g;
  }
  const next = d => { const g = C.guide; if (!g) return null; let i = IX[g.leg] + d; if (LEGS[i] && LEGS[i].id === 'change' && g.direct) i += d; return i < 0 ? null : i >= LEGS.length ? 'fin' : LEGS[i].id; };
  function start(id) { C.log = {}; C.guide = { leg: id || startLeg() }; C.log[C.guide.leg] = { a: Math.round((C.guide.leg === 'resto' ? Math.min(C.now, -215) : C.now) * 10) / 10 }; if (IX[C.guide.leg] >= IX.back) pick(); return C.guide; }
  function startLeg() {                                              // reprend la soirée là où vous êtes vraiment
    const c = legByClock(C.now), p = inParis() ? C.pos : null; if (!p) return c;
    if (dist(p, PT.resto) < 90 && C.now < -40) return 'resto';
    if (IX[c] > IX.resto && C.now < -12 && side(p) < -150 && p[1] < 2.2995) return 'go';
    return c;
  }

  /* ---------- imprévus ---------- */
  function troubles() {
    const id = leg();
    const l = { rdv: ['late', 'lost'], m11: ['stuck', 'lost'], corr: ['stuck', 'lost'], m2: ['stuck', 'lost'], resto: ['late', 'lost'], go: ['late', 'lost'], gate: ['gate', 'lost', 'crush'], place: ['crush', 'lost'], show: ['crush', 'lost'], back: ['closed', 'crush', 'lost'], metro: ['closed', 'stuck', 'lost'], change: ['stuck', 'lost'], home: ['lost'] }[id];
    const T = { late: 'On est en retard', lost: 'On s\'est perdus de vue', stuck: 'Le métro est bloqué', gate: 'L\'entrée est fermée', closed: 'La station est fermée', crush: 'Trop de monde' }; return l.map(k => ({ k, t: T[k] }));
  }
  function trouble(k) {                                              // sans guidage lancé : réponse calculée sur un guidage provisoire
    if (C.guide || !['gate', 'closed'].includes(k)) return solve(k);
    const log = C.log, bl = { ...C.blocked }; start(leg()); if (!C.guide.st && k === 'closed') pick(); const r = solve(k); C.guide = null; C.log = log; if (C.preview) C.blocked = bl; return r;
  }
  function solve(k) {
    const g = C.guide, n = C.now, id = leg(), r = { k, title: '', body: '', opts: [] };
    if (k === 'late') { const c = chain(), m = c.margin; r.title = m === null ? 'Tout va bien' : m > 25 ? 'Pas d\'inquiétude' : m > 5 ? 'Ça passe, sans traîner' : 'Il faut choisir'; r.body = m === null ? '' : m > 5 ? `Au rythme actuel, vous serez en place à ${hm(-12 - m)}, soit ${dur(m)} avant le mapping. Quittez la table avant ${hm(c.latest)}.` : `Vous arriveriez à ${hm(-12 - m)}. Allez avenue Foch : 9 min à pied depuis le resto, sans contrôle, vue sur le feu.`; if (m !== null && m <= 5) r.opts = [{ n: 'Avenue Foch', sub: 'Feu d\'artifice, sans mapping', p: PT.foch }]; }
    if (k === 'lost') { r.title = 'Point de ralliement'; r.body = IX[id] < IX.go ? 'Retrouvez-vous à la bouche de métro Victor Hugo, à 2 min du restaurant.' : 'Sortez de la foule chacun de votre côté et retrouvez-vous à la bouche de métro Victor Hugo. Un SMS passe souvent quand l\'appel échoue.'; r.opts = [{ n: 'Métro Victor Hugo', sub: 'Point de ralliement', p: PT.vh }]; r.share = true; }
    if (k === 'crush') { r.title = 'Sortez de la compression'; r.body = 'Ne poussez pas, ne luttez pas contre le flux. Avancez en diagonale vers le bord et prenez la première rue latérale. Gardez les bras devant la poitrine. En cas de malaise : 112.'; r.opts = GATES.slice(0, 5).map(x => ({ n: 'Rue ' + x.n, sub: mtr(dist(here(), x.p) * 1.2), p: x.p, d: dist(here(), x.p) })).sort((a, b) => a.d - b.d).slice(0, 2); }
    if (k === 'gate') { if (g) { const x = gate(); g.gates = (g.gates || []).concat(x ? [x.id].concat(x.id === 'charron' ? ['lincoln'] : []) : []); const y = gate(); if (!y || n > -14) g.planb = true; r.title = g.planb ? 'Plan B : avenue Foch' : 'Entrée suivante : ' + y.n; r.body = g.planb ? 'Plus d\'entrée utile à temps. Avenue Foch, vous verrez le feu sans contrôle.' : `À ${mtr(dist(here(), y.p) * 1.2)}, en longeant la rue François-Ier.`; r.opts = [{ n: g.planb ? 'Avenue Foch' : y.n, sub: g.planb ? 'Feu, sans mapping' : 'Entrée du public', p: g.planb ? PT.foch : y.p }]; } }
    if (k === 'closed') { if (g && g.st) { C.blocked[g.st] = n; const old = g.sn; if (g.leg === 'metro') { g.leg = 'back'; C.log.back = { a: n }; delete C.log.metro; g.board = null; } const b = pick(); r.title = b ? 'Nouvelle station : ' + b.n : 'Marchez vers Porte Dauphine'; r.body = b ? `${old} est écartée. ${b.n} vous ramène à ${hm(b.home)}.` : ''; if (b) r.opts = [{ n: b.n, sub: 'Ligne ' + b.line, p: b.p }]; } }
    if (k === 'stuck') { const l = anyRoute(here(), Math.max(n, -300)); r.title = 'Si ça dure plus de 5 min'; r.body = IX[id] <= IX.m2 ? 'Descendez au prochain arrêt et marchez, ou prenez la 9 jusqu\'à Rue de la Pompe, à 10 min à pied du restaurant. Prévenez Mr Zhang : 01 45 62 15 81.' : 'Descendez dès que possible. Voici les stations ouvertes les plus utiles depuis votre position.'; if (IX[id] > IX.m2) r.opts = l.slice(0, 3).map(o => ({ n: o.n, sub: `Ligne ${o.line} à ${hm(o.dep.m)}, maison ${hm(o.home)}`, p: o.p })); if (IX[id] <= IX.m2) r.tel = '0145621581'; }
    return r;
  }

  /* ---------- lecture directe de la source, quand le relais du site ne répond pas ---------- */
  const FEEDS = {
    aller: { jourdain: [71868, 'Jourdain', { 11: 'Châtelet' }], belleville: [71853, 'Belleville', { 2: 'Porte Dauphine' }] },
    retour: { victorhugo: [71315, 'Victor Hugo', { 2: 'Nation' }], dauphine: [474152, 'Porte Dauphine', { 2: 'Nation' }], alma: [71290, 'Alma - Marceau', { 9: 'Mairie de Montreuil' }], trocadero: [71285, 'Trocadéro', { 6: 'Nation', 9: 'Mairie de Montreuil' }] },
  };
  function digest(j, phase, key, t) {                                // même tri que api.php
    const [, name, lines] = FEEDS[phase][key];
    const dep = {}, closed = {}, soon = {}, shut = {}, info = new Set(); let cancel = 0; Object.keys(lines).forEach(l => { dep[l] = []; });
    for (const x of j.stopTimes || []) {
      const l = x.routeShortName, pl = x.place || {};
      for (const a of (pl.alerts || [])) {
        const txt = String(a.descriptionText || '').replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim(); if (a.effect === 'ACCESSIBILITY_ISSUE' || !txt) continue; const mine = a.effect === 'NO_SERVICE' && nrm(txt).includes(nrm(name));
        for (const w of (a.impactPeriod || [])) { const b = Date.parse(w.start) / 1000, e = Date.parse(w.end) / 1000; if (e > 86400 && e < t) continue; if (b <= t) { if (mine) closed[l] = txt; else if (a.effect === 'NO_SERVICE') { shut[l] = shut[l] || []; if (!shut[l].includes(txt)) shut[l].push(txt); } else info.add(txt); } else if (mine && b - t < 21600 && (!soon[l] || b < soon[l].t)) soon[l] = { t: b, txt }; }
      }
      if (!lines[l] || !x.headsign || !x.headsign.includes(lines[l]) || !pl.departure) continue; if (x.cancelled || x.tripCancelled) { cancel++; continue; }
      dep[l].push({ t: Date.parse(pl.departure) / 1000, s: Date.parse(pl.scheduledDeparture || pl.departure) / 1000, rt: !!x.realTime });
    }
    Object.values(dep).forEach(l => l.sort((a, b) => a.t - b.t)); return { dep, closed, soon, shut, cancel, info: [...info].slice(0, 3) };
  }

  /* ---------- métros animés ---------- */
  function trains(key, n) {
    const L = D.lines[key], st = L.st, a = st[0][1], b = st[st.length - 1][1], out = [];
    for (const d of departures(L.ref, L.line, n - b)) {
      const x = n - d.m; if (x < a) break; if (x > b) continue;
      let i = 1; while (i < st.length - 1 && st[i][1] < x) i++;
      const s = st[i - 1], e = st[i], k = e[1] > s[1] ? clamp((x - s[1]) / (e[1] - s[1]), 0, 1) : 1, z = k * k * (3 - 2 * k);
      out.push({ f: s[2] + (e[2] - s[2]) * z, p: alongAt(L.g, s[2] + (e[2] - s[2]) * z), rt: d.rt, id: Math.round(d.m * 10) });
    }
    return out;
  }
  /* ---------- la plaque : ce qu'il faut chercher des yeux, là, maintenant ---------- */
  const STREET = /^(rue|avenue|place|boulevard|cours|quai) /i;
  function sign(tab, pop) {
    const o = (skin, top, name, x) => ({ skin, top, name: name.replace(/George V\b/, 'George\u00a0V').replace(/ Ier\b/, '\u00a0Ier'), caps: STREET.test(name), line: null, icon: null, big: null, deg: null, dist: null, ...x });
    if (pop) return o('gate', pop === 'list' ? 'Dites ce qui se passe' : 'Voici quoi faire', pop === 'list' ? 'Un imprévu ?' : pop, { icon: 'alerte' });
    if (tab === 'info') return o('rue', 'Fermetures et urgences', 'À savoir', { icon: 'info' });
    if (tab === 'spot') { const a = spotOptions()[0]; return o('scene', a.inside ? 'Restez là' : 'Allez vers', a.inside ? 'Vous êtes bien placés' : a.n, { icon: 'drapeau' }); }
    if (tab === 'home') { const a = homeOptions().list[0]; return a ? o('l' + a.line, 'Maison vers ' + hm(a.home), a.n, { line: String(a.line) }) : o('rue', 'Aucun métro conseillé', 'Porte Dauphine', { icon: 'pieton' }); }
    if (!C.guide && !C.preview) return o('maison', 'Notre 31 décembre', 'Prêts pour la soirée ?', { big: '31' });
    const v = view(), id = v.id, L = /^Ligne (\d+), direction (.+)$/.exec(v.title);
    if (v.turn) {
      const t = v.turn, now = t.over === 'Maintenant', d = (/[\d,\s\u00a0]*\d\s?k?m\b/.exec(t.over) || [''])[0].trim(), k = t.text.indexOf(', ');
      if (t.icon === 'join') return o('rue', t.over, t.text, { icon: 'repere', dist: d });
      const act = k > 0 ? t.text.slice(0, k) : 'Tout droit', nm = k > 0 ? t.text.slice(k + 2) : STREET.test(t.text) ? t.text : 'Jusqu\'au bout';
      return o('rue', act, nm, { deg: t.deg, dist: now ? 'Ici' : d });
    }
    if (L) return o('l' + L[1], 'Direction', L[2], { line: L[1] });
    if (id === 'rdv') return o('l11', 'Rendez-vous sur le quai', 'Jourdain', { line: '11' });
    if (id === 'corr') return o('l2', 'Changez ici', 'Belleville', { line: '2' });
    if (id === 'resto') return o('resto', v.title === 'Bon appétit' ? 'Chez Mr Zhang' : 'Mr Zhang', v.title, { icon: 'table' });
    if (id === 'gate') { const k = v.title.search(/[,:] /); return o('gate', v.title.slice(0, k).trim(), v.title.slice(k + 2), { icon: 'controle' }); }
    if (id === 'place') { const k = v.title.indexOf(': '); return o('scene', k > 0 ? 'Allez vers' : 'Restez là', k > 0 ? v.title.slice(k + 2) : v.title, { icon: 'drapeau' }); }
    if (id === 'show') return o('scene', C.now < 0 ? 'Regardez l\'Arc' : C.now < 11 ? 'Champs-Élysées, minuit' : 'Direction la sortie', v.title, { icon: 'feu' });
    if (id === 'home') return o('maison', v.title, 'Maison', { icon: 'maison' });
    return o('rue', 'À pied', v.title, { icon: 'pieton' });
  }
  const SPAN = [-300, 110], RIBBON = LEGS.map((l, i) => ({ id: l.id, c: l.c, a: Math.max(SPAN[0], l.a), b: i + 1 < LEGS.length ? LEGS[i + 1].a : SPAN[1] }));
  /* où en est-on sur le ruban : de 0 à 1, à l'échelle du temps */
  function ribbonAt() {
    const w = SPAN[1] - SPAN[0]; if (C.preview || !C.guide) return clamp((C.now - SPAN[0]) / w, 0, 1);
    const i = IX[leg()], r = RIBBON[i], l = chain().legs[i], k = l && l.b > l.a ? clamp((C.now - l.a) / (l.b - l.a), 0, 1) : .5; return clamp((r.a + (r.b - r.a) * k - SPAN[0]) / w, 0, 1);
  }
  return { lvl, rideCount: id => { const r = rideOf(id); if (!r) return 0; return r.L.st.filter(x => x[1] > r.x0 + .01 && x[1] <= r.x1 + .01).length; }, sign, RIBBON, SPAN, ribbonAt, C, D, PT, STATIONS, SPOTS, GATES, LEGS, IX, LEVEL, DIRN, hm, dur, mtr, dist, along, alongAt, walkMin, crowd, srcTxt, risk, riskTxt, riskWhy, closure, shutByName, departures, trainList, homeOptions, anyRoute, spotOptions, chain, view, auto, move, next, start, startLeg, pick, leg, legByClock, here, gpos, planned, inParis, nearby, latestLeave, arriveIfLeave, queueAt, avenue, troubles, trouble, trains, live, infoOf, score, lastTxt, track, rideOf, stops, nrm, digest, FEEDS, MIDNIGHT };
}
root.N31Engine = { create };
if (typeof module !== 'undefined' && module.exports) module.exports = { create };
})(typeof globalThis !== 'undefined' ? globalThis : this);
