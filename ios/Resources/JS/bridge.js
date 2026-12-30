/* Pont entre l'app iPhone et le moteur partagé avec le site. Licence MIT. */
(function (root) {
'use strict';
const E = root.N31Engine.create(root.DATA), B = root.N31Bento.create(E), C = E.C, D = E.D, { hm, dur } = E, feeds = { aller: null, retour: null };
const KEYS = { 2: '2n', 6: '6n', 9: '9m', 1: '1v' }, r1 = n => Math.round(n * 10) / 10;
const lvl = c => ({ n: c.n, t: E.LEVEL[c.n], src: E.srcTxt(c) }), rk = r => ({ t: E.riskTxt(r), why: E.riskWhy(r), k: r.k });
const list = l => l.map(x => ({ m: x.m, t: x.t, w: Math.max(0, Math.floor(x.w)), rt: !!x.rt }));
const feed = () => { C.live = feeds[C.now < -200 ? 'aller' : 'retour']; };
function set(i) { C.now = i.now; C.wall = i.wall; C.preview = i.preview; C.pos = i.pos || null; C.acc = i.acc || 0; C.speed = i.speed || null; C.mode = i.mode || 'calme'; C.home = i.home || null; if (i.still != null) C.still = i.still; C.vehicle = i.vehicle || 0; C.wrong = !!i.wrong; feed(); }
function out(moved) {
  const v = E.view(); road = v.route; const s = v.station, sp = v.spot, g = C.guide, dinner = v.dinner;
  return {
    id: v.id, index: v.i, total: v.total, title: v.title, sign: E.sign('now'), at: E.ribbonAt(), body: v.body, turn: v.turn, then: v.then, kpi: v.kpi, warn: v.warn, main: v.main, target: v.target, route: v.route,
    trains: v.trains ? { line: String(v.trains.line), dir: v.trains.dir, at: v.trains.at, list: list(v.trains.list) } : null,
    station: s ? { id: s.id, line: String(s.line), n: s.n, p: s.p, level: lvl(s.c), risk: rk(s.rk), last: E.lastTxt(s) } : null,
    spot: sp ? { id: sp.id, n: sp.n, p: sp.p, level: lvl(sp.c) } : null,
    dinner: dinner ? { since: dur(dinner.since), scen: dinner.scen, crowd: dinner.crowd, crowdN: dinner.crowdN, leave: dinner.leave, latest: dinner.latest, bill: dinner.bill } : null,
    count: v.count, progress: v.progress == null ? null : v.progress, aboard: !!(g && g.board != null && ['m11', 'm2', 'metro', 'change'].includes(v.id)), mood: v.mood, ride: v.ride || null, line: v.line ? String(v.line) : null,
    chain: v.chain.map(x => ({ id: x.id, t: x.t, c: x.c, state: x.state, how: x.how || '', at: x.at, dur: x.dur || '', drift: Math.round(x.drift || 0) })),
    margin: v.margin == null ? null : Math.round(v.margin), homeAt: v.homeAt, leaveAt: v.leaveAt, latest: v.latest, now: hm(C.now), here: E.here(), real: !!E.inParis(), avenue: E.avenue(C.now),
    guide: !!g, board: g && g.board != null ? g.board : null, msg: (g && g.msg) || null, moved: moved || null, live: !!E.live(), liveAt: E.live() ? E.live().at : null,
    lines: { rdv: ['11c', '2d'], m11: ['11c', '2d'], corr: ['11c', '2d'], m2: ['2d'], back: [KEYS[s ? s.line : 2]], metro: [KEYS[v.line || 2]], change: ['1v'], home: ['1v'] }[v.id] || [],
  };
}
let road = null;
const onRoad = () => C.guide && !C.preview && ['go', 'back'].includes(E.leg()) ? road : null;
const ride = () => ['m11', 'm2', 'metro'].includes(E.leg());
const opt = o => {
  if (!o.dep) return { id: o.id, line: String(o.line), n: o.n, p: o.p, why: o.why || '', level: { n: 1, t: '', src: '' }, risk: { t: '', why: '', k: 3 }, parts: [], dep: '', rt: false, dir: '', off: '', stop: '', end: '', homeM: 0, home: '', total: '', walk: '', last: '', shut: o.shut || 'Fermée.', trace: null, info: [], official: !!E.STATIONS[o.id] };
  const parts = [[o.exit + o.walk, 'walk', 'à pied'], [o.queue, 'queue', 'de file'], [o.wait, 'wait', 'd\'attente'], [o.ride, 'ride', 'de métro'], [o.tail, 'tail', 'pour finir']].filter(p => p[0] >= .8).map(p => ({ m: r1(p[0]), k: p[1], t: Math.round(p[0]) + ' min ' + p[2] }));
  return { id: o.id, line: String(o.line), n: o.n, p: o.p, why: o.why, level: lvl(o.c), risk: rk(o.rk), parts, dep: hm(o.dep.m), rt: !!o.dep.rt, dir: E.DIRN[o.line], off: hm(o.off), stop: o.stop, end: o.end, homeM: r1(o.home), home: hm(o.home), total: dur(o.total), walk: dur(o.walk), last: E.lastTxt(o), shut: o.shut || null, trace: o.trace || null, info: E.infoOf(o.id), official: !!E.STATIONS[o.id] };
};
let sol = null;                                                         // dernière réponse à un imprévu
const item = x => ({ id: x.id, at: x.at, t: x.t, body: x.body, v: x.v, n: x.n, line: x.line, a: x.a || undefined, rep: x.rep || undefined, c: x.c, state: x.state, note: x.note, drift: x.drift });
function tile(t) {                                                      // une forme unique, facile à lire en Swift
  const { box, list: runs, steps, items, count, big, line, ...o } = t; if (box) o.box = { t: box[0], r: box[1], b: box[2], l: box[3], al: box[4] };
  if (runs) o.runs = runs; if (steps || items) o.items = (steps || items).map(item); if (count) o.to = count.to; if (big !== undefined) o.big = String(big); if (line) o.line = String(line); if (o.k === 'pick' || o.k === 'btn') delete o.id; return o;
}
const api = {
  rows(i) { return B.rows(i.tab, i.pop === 'solution' ? sol : i.pop || null, { ios: true, home: i.home, duo: i.duo, testing: i.testing, status: i.status, buttons: i.buttons }).map(r => ({ h: r.h === 'hero' ? -1 : r.h, f: !!r.f, t: r.t.map(tile) })); },
  state(i) { set(i); return out(); },
  tick(i) { set(i); let m = null; if (C.guide && !C.preview) { if (E.leg() === 'back') E.pick(); const a = E.auto(); if (a === 'fin') { C.guide = null; C.log = {}; m = 'fin'; } else if (a) { E.move(a); m = a; } } return out(m); },
  sign(i) { return E.sign(i.tab, i.pop || null); },
  start() { E.start(); return out(E.leg()); },
  stop() { C.guide = null; C.log = {}; return out(); },
  next() {
    const g = C.guide; if (!g) return out(); if (ride() && g.board == null) { g.board = C.now; return out(); }
    const n = E.next(1); if (n === 'fin') { C.guide = null; C.log = {}; return out('fin'); } E.move(n); return out(n);
  },
  prev() { const n = E.next(-1); if (n) { E.move(n); return out(n); } return out(); },
  legStart(d) { const i = E.IX[E.leg()] + d; return i < 0 ? -300 : i >= E.LEGS.length ? -300 : Math.max(-300, E.LEGS[i].a); },
  troubles() { return E.troubles(); },
  trouble(k) { const r = sol = E.trouble(k); return { title: r.title, body: r.body, share: !!r.share, tel: r.tel || null, opts: r.opts.map(o => ({ n: o.n, sub: o.sub, p: o.p })) }; },
  homes() { const h = E.homeOptions(), n = Math.max(10, C.now), a = h.list[0]; return { start: hm(h.start), sim: C.now < 10, list: h.list.map(opt), shut: h.shut.map(opt), trains: a && E.STATIONS[a.id] ? { line: String(a.line), dir: E.DIRN[a.line], at: a.n, list: list(E.trainList(a.id, a.line, n)) } : null }; },
  spots() { return { over: C.now > 12, list: E.spotOptions().map(x => ({ id: x.id, n: x.n, p: x.p, ep: x.ep || null, txt: x.txt, ent: x.ent || null, arc: x.arc, inside: !!x.inside, out: !!x.out, level: lvl(x.c), walk: dur(x.walk), queue: x.queue, eta: r1(x.eta), etaT: hm(x.eta), map: !!x.map })) }; },
  report(i) { C.reports = (C.reports || []).filter(r => !(r.id === i.id && r.mine)); C.reports.push({ id: i.id, level: i.level, t: C.wall, mine: 1 }); if (E.STATIONS[i.id]) { if (i.level === 4) C.blocked[i.id] = C.now; else delete C.blocked[i.id]; } return out(); },
  reports(l) { const mine = (C.reports || []).filter(r => r.mine && C.wall - r.t < 2700); C.reports = l.filter(r => !mine.some(m => m.id === r.id && Math.abs(m.t - r.t) < 120)).concat(mine); return true; },
  feed(i) { feeds[i.phase] = { at: i.at, stations: i.stations }; feed(); return true; },
  digest(i) { return E.digest(i.raw, i.phase, i.key, i.t); },
  fix(i) { if (i.still != null) C.still = i.still; return E.track.fix({ t: i.t, p: i.p, acc: i.acc, spd: i.spd, crs: i.crs }, onRoad()); },
  steps(i) { return E.track.steps(i.t, i.d, i.hdg, onRoad()); },
  phase() { return C.now < -200 ? 'aller' : 'retour'; },
  sources(p) { return Object.keys(E.FEEDS[p]).map(k => ({ key: k, id: E.FEEDS[p][k][0] })); },
  trains(i) { return i.keys.map(k => ({ line: String(D.lines[k].line), t: E.trains(k, i.now).map(t => { const q = E.alongAt(D.lines[k].g, Math.min(1, t.f + .0035)); return [t.p[0], t.p[1], q[0], q[1]]; }) })); },
  geometry() { const f = g => g.map(c => [c[1], c[0]]); return { routes: Object.fromEntries(Object.entries(D.routes).map(([k, v]) => [k, f(v.g)])), lines: Object.fromEntries(Object.entries(D.lines).map(([k, v]) => [k, { line: String(v.line), g: f(v.g) }])), zone: f(D.zone), pts: E.PT }; },
  save() { return { guide: C.guide, log: C.log, blocked: C.blocked }; },
  restore(s) { if (s && s.guide) { C.guide = s.guide; C.log = s.log || {}; C.blocked = s.blocked || {}; } return !!C.guide; },
  along(i) { const g = D.routes[i.route].g, a = E.along(g, i.p), at = u => E.alongAt(g, Math.min(1, (a.cum + u) / a.total)); return { off: a.off, left: a.total - a.cum, ahead: at(95), centre: at(40) }; },
  path(i) { const g = D.routes[i.route].g; return E.alongAt(g, i.f); },
};
root.n31 = (name, arg) => JSON.stringify({ v: api[name](arg === undefined || arg === '' ? undefined : JSON.parse(arg)) ?? null }).replace(/ ([:;!?»%])/g, '\u00a0$1');
})(globalThis);
