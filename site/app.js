/* Notre 31 décembre : interface. Toute la logique est dans engine.js. Licence MIT. */
(() => {
'use strict';
const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
const E = window.N31Engine.create(window.DATA), C = E.C, D = E.D, { hm, dur, dist } = E;
const NIGHT_START = -7 * 60, NIGHT_END = 6 * 60, BASE = location.href.replace(/[?#].*$/, '').replace(/[^/]*$/, '');
const store = {
  get(k, d) { try { const v = localStorage.getItem('n31.' + k); return v === null ? d : JSON.parse(v); } catch { return d; } },
  set(k, v) { try { if (v === null) localStorage.removeItem('n31.' + k); else localStorage.setItem('n31.' + k, JSON.stringify(v)); } catch { /* navigation privée */ } },
};
const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const LCOL = { 1: '#FFCE00', 2: '#1D77D0', 6: '#82DC73', 9: '#D2D200', 11: '#8D5E2A' }, LTXT = { 1: '#111', 2: '#fff', 6: '#111', 9: '#111', 11: '#fff' };
const COL = ['', '#76E6B9', '#FFCB6B', '#FF9A5C', '#FF6A55'], REPORT = ['', 'Ça passe', 'Chargé', 'Dense', 'Bloqué'], KEYS = { 2: '2n', 6: '6n', 9: '9m', 1: '1v' };
const calm = matchMedia('(prefers-reduced-motion:reduce)');

/* ---------- état ---------- */
const S = { tab: 'now', geo: 'off', live: { aller: null, retour: null }, mine: store.get('mine', {}), off: null, play: false, open: {}, tiles: 0, pop: null, fx: store.get('fx', true), lastMsg: null };
C.mode = store.get('mode', 'calme'); C.home = store.get('home', null);
const q = new URLSearchParams(location.search);
if (q.has('t')) { const m = /^(\d{1,2})[:h](\d{2})$/.exec(q.get('t')); if (m) { let v = +m[1] * 60 + +m[2]; if (v > 720) v -= 1440; S.off = v; } }
if (q.has('pos')) { const p = q.get('pos').split(',').map(Number); if (p.length === 2 && p.every(Number.isFinite)) { C.pos = p; C.acc = 15; S.geo = 'test'; } }
const realMin = () => (Date.now() / 1000 - E.MIDNIGHT) / 60, isNight = () => { const m = realMin(); return m >= NIGHT_START && m <= NIGHT_END; };
function sync() {                                                    // met le moteur à l'heure
  C.preview = S.off !== null; C.now = C.preview ? S.off : Math.max(NIGHT_START, Math.min(NIGHT_END, realMin())); C.wall = Date.now() / 1000;
  C.live = S.live[C.now < -200 ? 'aller' : 'retour'] || null;
}
function restore() { const g = store.get('guide', null); if (g && g.guide && Date.now() - g.at < 36e6) { C.guide = g.guide; C.log = g.log || {}; C.blocked = g.blocked || {}; } }
function save() { if (S.off === null) store.set('guide', C.guide ? { at: Date.now(), guide: C.guide, log: C.log, blocked: C.blocked } : null); } // l'aperçu n'écrase jamais la vraie soirée

/* ---------- briques ---------- */
const ln = l => `<span class="ln l${l}">${l}</span>`, bars = '<s aria-hidden="true"><i></i><i></i><i></i><i></i></s>';
const lvHTML = c => `<span class="lv v${c.n}">${bars}${E.LEVEL[c.n]}</span>`;
const riskHTML = r => `<p class="rk r${r.k}"><b>${E.riskTxt(r)}</b>${esc(E.riskWhy(r))}</p>`;
const kpi = k => k.length ? `<div class="kv">${k.map(x => `<div><b>${esc(x[0]) || '–'}</b>${esc(x[1])}</div>`).join('')}</div>` : '';
const mapsURL = p => /iPhone|iPad|Macintosh/.test(navigator.userAgent) ? `https://maps.apple.com/?daddr=${p[0]},${p[1]}&dirflg=w` : `https://www.google.com/maps/dir/?api=1&destination=${p[0]},${p[1]}&travelmode=walking`;
const plans = p => `<a class="btn ghost" href="${mapsURL(p)}" target="_blank" rel="noopener">Dans Plans</a>`;
const arrow = (d, icon) => `<svg class="ar" viewBox="0 0 24 24" style="--d:${d}deg" aria-hidden="true">${icon === 'join' ? '<path d="M12 21s7-6.1 7-11.5a7 7 0 0 0-14 0C5 14.9 12 21 12 21z"/><circle cx="12" cy="9.5" r="2.3"/>' : '<path d="M12 21V4M5 11l7-7 7 7"/>'}</svg>`;
const cross = '<svg viewBox="0 0 24 24"><path d="M6 6l12 12M18 6L6 18"/></svg>';
function trainsHTML(t) {
  if (!t) return ''; const l = t.list, rt = l.some(x => x.rt);
  return `<h2 class="t2 row">${ln(t.line)}<span>${esc(t.at)}</span></h2><p class="soft how0">Direction ${esc(t.dir)}</p>${l.length ? `<ul class="trains">${l.map(x => `<li><b>${x.w < 1 ? 'À quai' : x.w < 60 ? Math.floor(x.w) + ' min' : x.t}</b>${x.w < 60 ? x.t : 'prévu'}</li>`).join('')}</ul><p class="src ${rt ? 'live' : ''}"><i></i>${rt ? 'En direct' : 'Horaires prévus'}</p>` : '<p class="soft">Plus de départ prévu ici.</p>'}`;
}
const myRep = id => { const m = S.mine[id]; return m && Date.now() - m.t < 2700000 ? m.l : 0; };
const repHTML = (id, label) => `<div class="rep"><p>${label}</p><div>${[1, 2, 3, 4].map(v => `<button type="button" data-rep="${id}" data-lv="${v}" class="${myRep(id) === v ? 'me' : ''}" style="--k:${COL[v]}">${REPORT[v]}</button>`).join('')}</div></div>`;
const two = n => String(n).padStart(2, '0');
const countTxt = m => { const s = Math.max(0, Math.round(m * 60)); return s < 3600 ? two(Math.floor(s / 60)) + ':' + two(s % 60) : Math.floor(s / 3600) + ' h ' + two(Math.floor(s % 3600 / 60)); };
const countHTML = c => `<div class="cnt"><span class="big" data-dig="c" data-to="${c.to}"></span><span>${esc(c.label)}<b>${esc(c.at)}</b></span></div>`;

/* ---------- fil de métro : la signature de l'app ---------- */
function thread(v) {
  const ch = v.chain, i = Math.max(0, ch.findIndex(x => x.state === 'now')), n = ch.length, k = v.progress != null ? v.progress : .5;
  return `<div class="thread" role="img" aria-label="Étape ${i + 1} sur ${n}" style="--p:${(Math.min(n - 1, i + Math.min(.98, k)) / (n - 1) * 100).toFixed(2)}%">${ch.map((x, j) => `<i class="${x.state}" style="--c:${x.c};left:${(j / (n - 1) * 100).toFixed(2)}%"></i>`).join('')}<svg viewBox="0 0 34 18" aria-hidden="true"><rect x="1" y="2" width="32" height="14" rx="6"/><path d="M7 6.5h5v4H7zM14.5 6.5h5v4h-5zM22 6.5h5v4h-5z"/></svg></div>`;
}
function chainHTML(v) {
  return `<h2 class="t2">Votre soirée, recalculée</h2>${v.margin !== null ? `<p class="mar ${v.margin < 8 ? 'bad' : v.margin < 25 ? 'mid' : ''}"><b>${v.margin > 0 ? dur(v.margin) : 'Aucune'}</b> de marge avant le mapping${v.leaveAt ? `. Dernier départ du resto : ${v.latest}` : ''}</p>` : ''}
  <ol class="line">${v.chain.map(x => `<li class="${x.state}" style="--c:${x.c}"><b>${x.at}</b>${esc(x.t)}${x.state !== 'done' && Math.abs(x.drift) >= 4 ? `<em class="${x.drift > 0 ? 'late' : 'early'}">${x.drift > 0 ? '+' : '−'}${dur(Math.abs(x.drift))}</em>` : ''}<small>${x.state === 'done' ? (x.dur ? 'Fait en ' + x.dur : 'Fait') : [x.dur && x.dur !== '0 min' ? x.dur : '', x.how === 'direct' ? 'métro en direct' : x.how === 'estimé' ? 'selon la foule' : ''].filter(Boolean).join(', ')}</small></li>`).join('')}<li class="next end" style="--c:#76E6B9"><b>${v.homeAt}</b>Maison</li></ol>`;
}
function vNow() {
  if (S.pop) return vPop();
  const v = E.view(), g = C.guide; let h = '';
  if (!g && !C.preview) h += `<div class="go"><h1 class="t1">Prêts pour la soirée ?</h1><p class="soft">L'app vous guide étape par étape, de Jourdain à la maison, et recalcule tout en direct.</p><button type="button" class="btn xl" data-act="start">Commencer la soirée</button></div>`;
  h += thread(v);
  const fx = v.mood === 'dinner' ? 'dinner' : v.mood === 'fire' ? 'fire' : '', cf = fx === 'fire' && v.count;
  if (fx) h += `<div class="scene ${fx}"><canvas data-fx="${fx}" data-phase="${C.now < -10 ? 'attente' : C.now < 0 ? 'mapping' : 'feu'}"></canvas><div class="over">${cf ? `<span class="big xl" data-dig="c" data-to="${v.count.to}"></span><span>${esc(v.count.label)}</span>` : `<h1 class="t0">${esc(v.title)}</h1>`}</div></div>`;
  if (v.turn) h += `<div class="turn">${arrow(v.turn.deg, v.turn.icon)}<div aria-live="polite"><b>${esc(v.turn.over)}</b><h1 class="t1">${esc(v.turn.text)}</h1></div></div>${v.then ? `<p class="soft do">${esc(v.then)}</p>` : ''}`;
  else {
    const L = /^Ligne (\d+), /.exec(v.title);
    if (!fx) h += `<h1 class="t1 lead">${L ? ln(L[1]) + ' ' + esc(v.title.slice(L[0].length).replace(/^./, c => c.toUpperCase())) : esc(v.title)}</h1>`; else if (cf) h += `<h1 class="t1">${esc(v.title)}</h1>`;
    if (v.count && !cf) h += countHTML(v.count);
    if (v.progress != null) h += `<div class="prog"><i style="width:${(v.progress * 100).toFixed(1)}%"></i></div>`;
    if (v.body) h += `<p class="do">${esc(v.body)}</p>`; if (v.then) h += `<p class="soft do">${esc(v.then)}</p>`;
  }
  h += v.warn.map(w => `<p class="warn">${esc(w)}</p>`).join('') + kpi(v.kpi);
  if (v.dinner) { const d = v.dinner; h += `<div class="card"><div class="row sp"><h3>Si vous partez à…</h3><span class="lv v${d.crowdN}">${bars}${d.crowd}</span></div><ul class="scen">${d.scen.map((s, i) => `<li class="${i ? '' : 'best'}"><b>${s.leave}</b><span>en place ${s.place}</span><em class="${s.margin < 8 ? 'late' : ''}">${s.margin > 0 ? dur(s.margin) + ' de marge' : 'trop tard'}</em></li>`).join('')}</ul><p class="how">À table depuis ${dur(d.since)}. La file au contrôle, qui s'allonge avec l'heure, est déjà comptée.</p></div>`; }
  if (v.spot) h += `<div class="card"><div class="row sp"><h3>Affluence</h3>${lvHTML(v.spot.c)}</div><p class="how">${E.srcTxt(v.spot.c)}</p>${repHTML(v.spot.id, 'C\'est comment autour de vous ?')}</div>`;
  if (v.station) h += `<div class="card"><div class="row sp"><h3 class="row">${ln(v.station.line)}<span>${esc(v.station.n)}</span></h3>${lvHTML(v.station.c)}</div>${riskHTML(v.station.rk)}<p class="how">${E.lastTxt(v.station)}</p></div>`;
  h += `<div class="btns${v.target && (g || C.preview) ? ' two' : ''}">${g || C.preview ? `<button type="button" class="btn" data-act="next">${esc(v.main)}</button>` : ''}${v.target ? plans(v.target) : ''}</div>`;
  h += `<div class="links">${v.i && (g || C.preview) ? '<button type="button" data-act="prev">Étape précédente</button>' : ''}<button type="button" class="imp" data-act="trouble">Un imprévu ?</button></div>`;
  h += trainsHTML(v.trains) + chainHTML(v);
  if (g && !C.preview) h += '<div class="links"><button type="button" data-act="stop">Quitter le guidage</button></div>';
  return h;
}
function vPop() {
  const p = S.pop, top = t => `<div class="row sp"><h1 class="t1">${esc(t)}</h1><button type="button" class="x" data-act="close" aria-label="Fermer">${cross}</button></div>`;
  if (p === 'list') return `${top('Un imprévu ?')}<p class="soft do">Dites ce qui se passe, l'app refait le plan.</p><div class="opts">${E.troubles().map(t => `<button type="button" data-tr="${t.k}">${esc(t.t)}</button>`).join('')}</div>`;
  return `${top(p.title)}<p class="do">${esc(p.body)}</p>${p.opts.map(o => `<a class="opt" href="${mapsURL(o.p)}" target="_blank" rel="noopener"><b>${esc(o.n)}</b><span>${esc(o.sub)}</span></a>`).join('')}<div class="btns">${p.share ? '<button type="button" class="btn ghost" data-act="share">Envoyer ma position</button>' : ''}${p.tel ? `<a class="btn ghost" href="tel:${p.tel}">Appeler Mr Zhang</a>` : ''}<button type="button" class="btn" data-act="close">${C.guide ? 'Reprendre le guidage' : 'Fermer'}</button></div>`;
}
function vSpot() {
  const o = E.spotOptions(), a = o[0], n = C.now, p = C.pos, nr = E.nearby() && o.map(x => [x, dist(p, x.p)]).sort((x, y) => x[1] - y[1])[0];
  const body = x => `<p class="d">${esc(x.txt)}</p>${kpi([[x.arc + ' m', 'de l\'Arc'], [x.inside ? 'Sur place' : dur(x.walk), x.inside ? 'vous y êtes' : 'à pied'], [x.out ? 'Aucune' : x.inside ? '–' : '~' + x.queue + ' min', 'file au contrôle']])}${x.out ? '' : `<p class="how">Entrée : ${esc(x.ent)}, angle ${x.id === 's-clemenceau' ? 'avenue F.-D.-Roosevelt' : 'rue François-Ier'}.</p>`}`;
  const eta = a.inside ? 'Restez là, c\'est le meilleur endroit pour vous.' : a.out ? 'Sans contrôle, à l\'écart de la foule.' : a.map ? `En place vers ${hm(a.eta)}, à temps pour le mapping.` : a.eta < 0 ? `En place vers ${hm(a.eta)}, juste pour le feu.` : 'Vous risquez de manquer minuit : pensez au plan B.';
  return `${n > 12 ? '<p class="warn">Le feu est terminé. Passez à « Rentrer ».</p>' : ''}<h1 class="t1">${a.inside ? 'Vous êtes bien placés' : 'Allez vers : ' + esc(a.n)}</h1><p class="soft do">${eta}</p>
  <div class="card top"><div class="row sp"><h3>${esc(a.n)}</h3>${lvHTML(a.c)}</div><p class="how">${E.srcTxt(a.c)}</p>${body(a)}<div class="btns two"><button type="button" class="btn" data-focus="${a.id}">Sur la carte</button>${plans(a.inside || a.out ? a.p : a.ep)}</div></div>
  ${nr && nr[1] < 160 ? `<div class="card"><h3>Vous êtes ici</h3><p class="soft">${esc(nr[0].n)}</p>${repHTML(nr[0].id, 'C\'est comment autour de vous ?')}</div>` : ''}
  <h2 class="t2">Les autres endroits</h2>${o.slice(1).map(x => `<details data-k="${x.id}" ${S.open[x.id] ? 'open' : ''}><summary><span class="h"><b>${esc(x.n)}</b><span class="soft">${x.arc} m</span></span>${lvHTML(x.c)}</summary><div>${body(x)}<div class="btns"><button type="button" class="btn ghost" data-focus="${x.id}">Sur la carte</button></div>${repHTML(x.id, 'Vous y êtes ? Signalez l\'affluence.')}</div></details>`).join('')}
  <p class="tip">Ne remontez jamais l'avenue à contre-courant. Si ça se comprime, prenez la première rue sur le côté.</p>`;
}
function vHome() {
  const { list, shut, start } = E.homeOptions(), a = list[0], n = C.now;
  if (!a) return '<h1 class="t1">Aucun métro conseillé pour l\'instant</h1><p class="do">Marchez vers Porte Dauphine ou Trocadéro : les deux restent ouvertes toute la nuit.</p>';
  const parts = o => [[o.exit + o.walk, '#FFCB6B', 'à pied'], [o.queue, '#FF6A55', 'de file'], [o.wait, '#5E8797', 'd\'attente'], [o.ride, LCOL[o.line], 'de métro'], [o.tail, '#76E6B9', 'pour finir']].filter(p => p[0] >= .8);
  const body = o => `<div class="bar" aria-hidden="true">${parts(o).map(p => `<i style="flex:${p[0].toFixed(1)};background:${p[1]}"></i>`).join('')}</div><ul class="leg">${parts(o).map(p => `<li><i style="background:${p[1]}"></i>${Math.round(p[0])} min ${p[2]}</li>`).join('')}</ul>
   <ol class="steps"><li><b>${hm(start)}</b><span>Partez vers ${esc(o.n)}${o.exit ? ', sortie de la foule comprise' : ''}.</span></li><li><b>${hm(o.dep.m)}</b><span>${ln(o.line)} direction ${E.DIRN[o.line]}${o.dep.rt ? ' (en direct)' : ''}</span></li><li><b>${hm(o.off)}</b><span>${o.stop}. ${o.end}.</span></li><li><b>${hm(o.home)}</b><span>Maison</span></li></ol><p class="how">${E.lastTxt(o)}</p>`;
  const o2 = list[1], cmp = o2 ? (Math.abs(o2.home - a.home) < 4 ? 'comme les autres' : a.home < o2.home ? dur(o2.home - a.home) + ' de mieux' : dur(a.home - o2.home) + ' de plus') : '';
  return `<div class="seg" role="group" aria-label="Priorité"><button type="button" data-mode="calme" aria-pressed="${C.mode === 'calme'}">Moins de monde</button><button type="button" data-mode="rapide" aria-pressed="${C.mode === 'rapide'}">Plus rapide</button></div>
  <div class="now-h"><div><p class="l">Maison vers</p><div class="big" data-dig="h">${hm(a.home)}</div></div><p>${dur(a.total)}<b>${cmp}</b></p></div>
  <h1 class="t1">Prenez la ${ln(a.line)} à ${esc(a.n)}</h1>${n < 10 ? '<p class="soft do">Simulation d\'un départ à 0 h 10. Le calcul passera en direct après le feu.</p>' : ''}
  <div class="card top"><div class="row sp">${lvHTML(a.c)}<span class="soft">${dur(a.walk)} à pied</span></div><p class="how">${E.srcTxt(a.c)}</p>${riskHTML(a.rk)}<p class="d">${esc(a.why)}</p>${body(a)}${E.infoOf(a.id).map(t => `<p class="warn">${esc(t)}</p>`).join('')}
  <div class="btns two"><button type="button" class="btn" data-focus="${a.id}">Sur la carte</button>${plans(a.p)}</div>${E.STATIONS[a.id] ? repHTML(a.id, 'Vous voyez la station ? Signalez la file.') : ''}</div>
  ${E.STATIONS[a.id] ? trainsHTML({ line: a.line, dir: E.DIRN[a.line], at: a.n, list: E.trainList(a.id, a.line, n < 10 ? 10 : n) }) : ''}
  <h2 class="t2">Les autres stations</h2>${list.slice(1).map(o => `<details data-k="h-${o.id}" ${S.open['h-' + o.id] ? 'open' : ''}><summary><span class="h"><b>${esc(o.n)} ${ln(o.line)}</b><span>${hm(o.home)}</span></span>${lvHTML(o.c)}</summary><div><p>${esc(o.why)}</p>${riskHTML(o.rk)}${body(o)}<div class="btns"><button type="button" class="btn ghost" data-focus="${o.id}">Sur la carte</button></div>${E.STATIONS[o.id] ? repHTML(o.id, 'Signalez la file à cette station.') : ''}</div></details>`).join('')}
  ${shut.map(o => `<details class="shut" data-k="h-${o.id}" ${S.open['h-' + o.id] ? 'open' : ''}><summary><span class="h"><b>${esc(o.n)} ${ln(o.line)}</b><span>Fermée</span></span></summary><div><p>${esc(o.shut)}</p>${C.blocked[o.id] !== undefined ? `<div class="btns"><button type="button" class="btn ghost" data-rep="${o.id}" data-lv="1">Elle est ouverte, la rétablir</button></div>` : ''}</div></details>`).join('')}`;
}
function vInfo() {
  const l = E.live();
  return `<h1 class="t1">À savoir</h1>
  <h2 class="t2">Votre maison</h2><p>${C.home ? 'Enregistrée sur ce téléphone, nulle part ailleurs.' : 'Chez vous, appuyez ici avant de partir : le guidage ira jusqu\'à la porte.'}</p><div class="btns"><button type="button" class="btn ghost" data-act="${C.home ? 'nohome' : 'home'}">${C.home ? 'Effacer ma maison' : 'Je suis à la maison'}</button></div>
  <h2 class="t2">Si vous vous perdez</h2><p>Rendez-vous <b>devant la bouche de métro Victor Hugo</b>. Le réseau peut tomber à minuit : retenez-le.</p><div class="btns"><button type="button" class="btn ghost" data-act="share">Envoyer ma position</button></div>
  <h2 class="t2">Au contrôle</h2><ul class="list"><li><b>Interdit :</b> verre, alcool, parfum et aérosols, objets coupants, pétards, vélo, trottinette.</li><li><b>Prenez :</b> petit sac, batterie externe, gants. Il fera autour de 4 °C.</li></ul>
  <h2 class="t2">Stations fermées</h2><ul class="list"><li><b>Dès 14 h :</b> Charles de Gaulle-Étoile, Argentine.</li><li><b>Dès 16 h :</b> George V, Franklin-Roosevelt, Champs-Élysées-Clemenceau, Concorde, Tuileries, Kléber, Boissière, Iéna, Saint-Philippe-du-Roule.</li><li><b>Dès 21 h :</b> Passy, Dupleix. <b>À minuit :</b> Ternes.</li><li><b>Réouvertures annoncées vers 1 h :</b> Étoile, Kléber, George V, Franklin-Roosevelt, Concorde. Ne comptez pas dessus.</li></ul>
  <h2 class="t2">Derniers métros</h2><ul class="list"><li><b>Victor Hugo, ligne 2 :</b> 02:12. Ensuite, Porte Dauphine, ouverte toute la nuit, à 8 min à pied.</li><li><b>Porte de Vincennes, ligne 1 :</b> 02:10 environ. Ensuite, bus N11 ou 23 min à pied depuis Nation.</li><li><b>Toute la nuit :</b> Porte Dauphine, Trocadéro, Alma-Marceau, Nation.</li></ul>
  <h2 class="t2">En cas de souci</h2><div class="tels"><a href="tel:112"><b>112</b>Urgences</a><a href="tel:17"><b>17</b>Police</a><a href="tel:15"><b>15</b>Samu</a><a href="tel:3117"><b>3117</b>Métro</a></div>
  <h2 class="t2">L'app</h2><ul class="list">
   <li><b>Position :</b> ${S.geo === 'on' ? 'active, précision ' + Math.round(C.acc) + ' m' : S.geo === 'no' ? 'refusée. Réglages, Safari, Position, puis « Autoriser ».' : S.geo === 'err' ? 'introuvable pour l\'instant, l\'app utilise l\'endroit prévu.' : 'inactive'}</li>
   <li><b>Vitesse de marche :</b> ${C.speed ? (C.speed * .06).toFixed(1).replace('.', ',') + ' km/h, mesurée' : '4,4 km/h, puis la vôtre dès que vous marchez'}</li>
   <li><b>Métros :</b> ${l ? 'en direct, mis à jour à ' + new Date(l.at * 1000).toLocaleTimeString('fr-FR', { hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Paris' }) : 'horaires prévus du 31'}</li>
   <li><b>Sans réseau :</b> ${S.tiles >= 1 ? 'tout est enregistré, carte comprise' : S.tiles > 0 ? 'enregistrement ' + Math.round(S.tiles * 100) + ' %' : 'gardez l\'app ouverte un instant en Wi-Fi'}</li>
   <li><b>Fermetures :</b> le risque part des cinq derniers réveillons, puis change en direct selon les annonces, les retards, les trous entre métros, les stations voisines et vos signalements.</li>
   <li><b>Affluence :</b> aucune source publique ne la mesure en direct. L'app l'estime, puis vos signalements la corrigent sur vos deux téléphones.</li></ul>
  <div class="btns">${S.geo !== 'on' && S.geo !== 'test' ? '<button type="button" class="btn" data-act="geo">Activer ma position</button>' : ''}<button type="button" class="btn ghost" data-act="prev31">${C.preview ? 'Quitter l\'aperçu' : 'Essayer l\'app à une autre heure'}</button><button type="button" class="btn ghost" data-act="fx">Animations : ${S.fx ? 'activées' : 'coupées, batterie préservée'}</button></div>
  <h2 class="t2">Sources</h2><p class="soft">Métros : <a href="https://transitous.org/sources" target="_blank" rel="noopener">Transitous</a> et Île-de-France Mobilités. Fermetures : RATP, Préfecture de police, Mairie du 8e. Carte : <a href="https://openfreemap.org" target="_blank" rel="noopener">OpenFreeMap</a>, © OpenMapTiles, © OpenStreetMap. Zone de contrôle tracée approximativement.</p>
  <p class="soft do">App gratuite et non commerciale, <a href="https://github.com/icheru-off/notre31" target="_blank" rel="noopener">code source</a> sous <a href="LICENSE" target="_blank" rel="noopener">licence MIT</a>. Contact : <a href="https://fixit-service.fr" target="_blank" rel="noopener">fixit-service.fr</a>.</p>`;
}

/* ---------- affichage ---------- */
let lastHTML = '', lastKey = ''; const digs = {};
function render() {
  sync(); if (C.guide && !C.preview) step();
  const html = ({ now: vNow, spot: vSpot, home: vHome, info: vInfo }[S.tab])().replace(/ ([:;!?»%])/g, '\u00a0$1').replace(/« /g, '«\u00a0'), v = $('#view'), key = S.tab + '|' + (S.tab === 'now' ? E.leg() + (S.pop ? 'p' : '') : '');
  if (html !== lastHTML) {
    lastHTML = html; const f = document.activeElement, sel = f && v.contains(f) ? [...f.attributes].filter(a => a.name.startsWith('data-')).map(a => `[${a.name}="${CSS.escape(a.value)}"]`).join('') : '';
    patch(v, html);
    if (key !== lastKey && !calm.matches) { v.classList.remove('enter'); void v.offsetWidth; v.classList.add('enter'); }
    if (sel) { const e = $(sel, v); if (e) e.focus({ preventScroll: true }); }
    for (const c of $$('canvas[data-fx]', v)) if (!c._s && window.FX) c._s = c.dataset.fx === 'dinner' ? FX.dinner(c) : FX.show(c, c.dataset.phase);
  }
  lastKey = key; roll(); $$('#tabs button').forEach(b => b.setAttribute('aria-current', b.dataset.tab === S.tab)); prevBar(); pill(); drawMap();
}
function patch(v, html) {                                            // garde la scène animée en place quand elle ne change pas
  const t = document.createElement('div'); t.innerHTML = html; const keep = $('canvas[data-fx]', v), n = keep && $(`canvas[data-fx="${keep.dataset.fx}"]`, t);
  if (!n) return v.replaceChildren(...t.childNodes);
  const box = keep.closest('.scene'), nb = n.closest('.scene'); keep.dataset.phase = n.dataset.phase; if (keep._s) keep._s.phase = n.dataset.phase;
  const a = $('.over', box), b = $('.over', nb); if (a._h !== b.innerHTML) { a._h = b.innerHTML; a.innerHTML = b.innerHTML; }
  const kids = [...t.childNodes], i = kids.indexOf(nb); for (const c of [...v.childNodes]) if (c !== box) c.remove(); box.before(...kids.slice(0, i)); box.after(...kids.slice(i + 1));
}
function roll() {                                                    // chiffres qui basculent un par un
  for (const e of $$('[data-dig]')) {
    const t = e.dataset.to !== undefined ? countTxt(+e.dataset.to - C.now) : e._v || (e._v = e.textContent), k = e.dataset.dig, o = digs[k] || ''; if (e._t === t) continue; e._t = t;
    e.innerHTML = [...t].map((c, i) => `<span${!calm.matches && !S.play && o.length === t.length && o[i] !== c ? ' class="r"' : ''}>${c === ' ' ? '&nbsp;' : c}</span>`).join(''); digs[k] = t;
  }
}
function prevBar() {
  const e = $('#preview'); e.hidden = !C.preview; if (!C.preview) { e.innerHTML = ''; S.play = false; return; }
  if (!e.firstChild) { e.innerHTML = '<div><span>Aperçu à <b></b></span><button type="button" data-act="play"></button></div><input type="range" min="-300" max="110" step="1" aria-label="Heure simulée"><p></p>'; $('input', e).addEventListener('input', ev => { S.off = +ev.target.value; S.play = false; C.guide = null; S.pop = null; render(); }); }
  $('b', e).textContent = hm(S.off); const r = $('input', e), x = String(Math.round(S.off)); if (r.value !== x) r.value = x; const b = $('button', e), bt = S.play ? 'Pause' : 'Jouer la soirée'; if (b.textContent !== bt) b.textContent = bt;
  const j = Math.ceil((E.MIDNIGHT - 86400 - Date.now() / 1000) / 86400), pt = isNight() ? 'Vous regardez une autre heure que maintenant.' : (j === 1 ? 'C\'est demain. ' : j > 1 ? `C'est dans ${j} jours. ` : '') + 'En direct dès le 31 à 17 h.'; const pe = $('p', e); if (pe.textContent !== pt) pe.textContent = pt;
}
function pill() {
  const p = $('#pill'), l = E.live(), st = C.preview ? ['plan', 'Aperçu, horaires prévus'] : !navigator.onLine ? ['off', 'Sans réseau, tout fonctionne'] : l ? ['live', 'Métros en direct'] : ['plan', 'Horaires prévus'];
  if (p.className !== st[0]) p.className = st[0]; const s = $('span', p); if (s.textContent !== st[1]) s.textContent = st[1]; $('#btnMe').classList.toggle('on', S.geo === 'on' || S.geo === 'test');
}

/* ---------- guidage ---------- */
function step() {
  if (E.leg() === 'back') E.pick();
  const a = E.auto(), m = C.guide.msg; if (m && m !== S.lastMsg) { S.lastMsg = m; buzz([60, 60, 60]); fkey = ''; save(); }
  if (a === 'fin') finish(); else if (a) go2(a);
  const g = C.guide; if (g && g.leg === 'resto' && !g.yum && E.view().title === 'Bon appétit') { g.yum = 1; save(); $('#panel').scrollTop = 0; buzz([30, 40, 30]); toast('Bon appétit à vous deux !'); }
}
function go2(id) { E.move(id); S.pop = null; fkey = ''; save(); $('#panel').scrollTop = 0; buzz(35); if (id === 'resto') toast('Bien arrivés chez Mr Zhang'); }
function finish() { toast('Bien rentrés. Bonne année !'); C.guide = null; C.log = {}; save(); unlock(); S.lastMsg = null; fkey = ''; }
const buzz = p => { try { if (navigator.vibrate) navigator.vibrate(p); } catch { /* non géré */ } };
function act(a) {
  if (a === 'start') { E.start(); save(); lock(); if (S.geo !== 'on') { watch = null; geoStart(); } fkey = ''; $('#panel').scrollTop = 0; buzz(35); }
  else if (a === 'next') {
    if (C.preview && !C.guide) { const i = E.IX[E.leg()] + 1; S.off = i < E.LEGS.length ? E.LEGS[i].a : -300; S.play = false; $('#panel').scrollTop = 0; }
    else if (C.guide) { const g = C.guide; if (['m11', 'm2', 'metro'].includes(g.leg) && g.board == null) { g.board = C.now; save(); } else { const n = E.next(1); if (n === 'fin') finish(); else go2(n); } }
  }
  else if (a === 'prev') { if (C.preview && !C.guide) { const i = Math.max(0, E.IX[E.leg()] - 1); S.off = Math.max(-300, E.LEGS[i].a); S.play = false; } else { const n = E.next(-1); if (n) go2(n); } }
  else if (a === 'trouble') { S.pop = 'list'; $('#panel').scrollTop = 0; }
  else if (a === 'close') S.pop = null;
  else if (a === 'stop') { C.guide = null; C.log = {}; save(); unlock(); fkey = ''; $('#panel').scrollTop = 0; }
  else if (a === 'share') share();
  else if (a === 'geo') { watch = null; geoStart(); toast('Recherche de votre position'); }
  else if (a === 'home') { if (C.pos) { C.home = C.pos.slice(); store.set('home', C.home); toast('Maison enregistrée sur ce téléphone'); } else toast('Activez d\'abord votre position.'); }
  else if (a === 'nohome') { C.home = null; store.set('home', null); toast('Maison effacée'); }
  else if (a === 'fx') { S.fx = !S.fx; store.set('fx', S.fx); }
  else if (a === 'play') { S.play = !S.play; if (S.play) { if (S.off >= 108) S.off = -270; C.guide = null; S.pop = null; S.tab = 'now'; fkey = ''; playLoop(); } }
  else if (a === 'prev31') { if (C.preview && isNight()) { S.off = null; restore(); } else if (!C.preview) { save(); C.guide = null; S.off = -130; } else toast('L\'app passera en direct le 31 à 17 h.'); fkey = ''; $('#panel').scrollTop = 0; refresh(true); }
  render();
}
let pl = 0;
function playLoop() {                                                // joue toute la soirée en deux minutes environ
  cancelAnimationFrame(pl); let t0 = performance.now(), acc = 0;
  const f = t => { if (!S.play || S.off === null) return; const dt = Math.min(.1, (t - t0) / 1000); t0 = t; S.off = Math.min(108, S.off + dt * ({ resto: 9, rdv: 4, show: 2.2, place: 7 }[E.leg()] || 2.6)); acc += dt; if (acc > .12) { acc = 0; render(); } if (S.off >= 108) { S.play = false; render(); return; } pl = requestAnimationFrame(f); }; pl = requestAnimationFrame(f);
}

/* ---------- carte ---------- */
let map = null, mapOK = false, meMk = null, fkey = '', rkey, lkey; const marks = {};
const FC = f => ({ type: 'FeatureCollection', features: f }), G = (type, c, p = {}) => ({ type: 'Feature', properties: p, geometry: { type, coordinates: c } });
function initMap() {
  if (!window.maplibregl) return mapFail();
  const cls = (...a) => ['in', ['get', 'class'], ['literal', a]], label = { 'text-color': '#CFE3EA', 'text-halo-color': '#0A2533', 'text-halo-width': 1.6 };
  const line = (id, f, c, w, x = {}) => ({ id, type: 'line', source: 'v', 'source-layer': 'transportation', filter: f, layout: { 'line-cap': 'round', 'line-join': 'round' }, paint: { 'line-color': c, 'line-width': ['interpolate', ['exponential', 1.6], ['zoom'], 11, w[0], 14, w[1], 17, w[2]], ...x } });
  try {
    map = new maplibregl.Map({
      container: 'map', center: [2.2975, 48.8703], zoom: 13.6, minZoom: 10, maxZoom: 18, maxPitch: 62, maxBounds: [[2.20, 48.78], [2.47, 48.93]], attributionControl: false, dragRotate: false, pitchWithRotate: false, touchPitch: false, fadeDuration: 0,
      style: {
        version: 8, glyphs: BASE + 'map/fonts/{fontstack}/{range}.pbf', light: { anchor: 'viewport', color: '#BFE0EE', intensity: .32, position: [1.2, 210, 40] },
        sources: { v: { type: 'vector', tiles: [BASE + 'map/tiles/{z}/{x}/{y}.pbf'], minzoom: 9, maxzoom: 14, bounds: [2.235, 48.805, 2.435, 48.91] } },
        layers: [
          { id: 'bg', type: 'background', paint: { 'background-color': '#0F3042' } },
          { id: 'park', type: 'fill', source: 'v', 'source-layer': 'landcover', filter: cls('wood', 'grass'), paint: { 'fill-color': '#13443F' } },
          { id: 'park2', type: 'fill', source: 'v', 'source-layer': 'park', paint: { 'fill-color': '#13443F', 'fill-opacity': .7 } },
          { id: 'water', type: 'fill', source: 'v', 'source-layer': 'water', paint: { 'fill-color': '#0B4F72' } },
          line('r4', cls('path'), '#235468', [0, .5, 3], { 'line-dasharray': [1.5, 1.5] }), line('r3', cls('service', 'track'), '#1D4C60', [0, .6, 5]), line('r2', cls('minor', 'pedestrian', 'busway'), '#28596F', [.3, 1.6, 11]), line('r1', cls('tertiary', 'secondary'), '#32687F', [.7, 2.8, 16]), line('r0', cls('primary', 'trunk', 'motorway'), '#3D7890', [1.1, 3.8, 20]),
          { id: 'bld', type: 'fill-extrusion', source: 'v', 'source-layer': 'building', minzoom: 14, paint: { 'fill-extrusion-color': ['interpolate', ['linear'], ['coalesce', ['get', 'render_height'], 8], 0, '#17425A', 25, '#1E5069', 60, '#2B6A86'], 'fill-extrusion-height': ['interpolate', ['linear'], ['zoom'], 14.4, 0, 15.6, ['coalesce', ['get', 'render_height'], 8]], 'fill-extrusion-opacity': .82 } },
          { id: 'names', type: 'symbol', source: 'v', 'source-layer': 'transportation_name', minzoom: 14.3, layout: { 'symbol-placement': 'line', 'text-field': ['get', 'name'], 'text-font': ['Noto-Sans-Regular'], 'text-size': ['interpolate', ['linear'], ['zoom'], 14.3, 10.5, 17, 14], 'symbol-spacing': 320 }, paint: label },
          { id: 'places', type: 'symbol', source: 'v', 'source-layer': 'place', maxzoom: 14.3, filter: ['!', ['in', 'Arrondissement', ['get', 'name']]], layout: { 'text-field': ['get', 'name'], 'text-font': ['Noto-Sans-Bold'], 'text-size': 12 }, paint: { ...label, 'text-color': '#8FB3C0' } },
        ],
      },
    });
  } catch { return mapFail(); }
  map.touchZoomRotate.disableRotation();
  map.on('load', () => {
    const add = (id, data, layers) => { map.addSource(id, { type: 'geojson', data }); layers.forEach(l => map.addLayer({ ...l, source: id }, id === 'route' ? 'names' : 'bld')); }, rj = { 'line-cap': 'round', 'line-join': 'round' };
    add('zone', G('Polygon', [D.zone]), [{ id: 'zoneF', type: 'fill', paint: { 'fill-color': '#FF6A55', 'fill-opacity': .15 } }, { id: 'zoneL', type: 'line', paint: { 'line-color': '#FF6A55', 'line-width': 2, 'line-dasharray': [2, 2] } }]);
    add('metro', FC([]), [{ id: 'metroL', type: 'line', layout: rj, paint: { 'line-color': ['get', 'c'], 'line-width': ['interpolate', ['linear'], ['zoom'], 11, 2, 16, 4.5], 'line-opacity': .6 } }]);
    add('route', FC([]), [{ id: 'routeC', type: 'line', layout: rj, paint: { 'line-color': '#0A2533', 'line-width': 11 } }, { id: 'routeL', type: 'line', layout: rj, paint: { 'line-color': '#FFCB6B', 'line-width': 6 } }]);
    mapOK = true; const c = document.createElement('canvas'); c.id = 'mapfx'; $('#map').after(c); if (window.FX) FX.mapLayer(c, map, fxState); drawMap();
  });
  map.on('dragstart', () => { if (fkey[0] === 'g') fkey = 'libre'; }); map.on('error', () => { /* une tuile absente ne bloque rien */ });
}
function mapFail() { map = null; $('#mapfail').hidden = false; }
const fxs = { on: true, lines: [], keys: [], crowd: 0, route: false, at: null, fire: false };
function fxState() {                                                 // positions des rames, 30 fois par seconde
  fxs.on = S.fx; if (!fxs.on) return fxs; const n = S.off !== null ? S.off + (S.play ? 0 : (performance.now() / 1000 * .15) % 3) : realMin();
  fxs.lines = fxs.keys.map(k => ({ col: LCOL[D.lines[k].line], trains: E.trains(k, n).map(t => ({ p: t.p, q: E.alongAt(D.lines[k].g, Math.min(1, t.f + .0035)) })) })); return fxs;
}
const ICON = { resto: '<path d="M7 3v7a2.5 2.5 0 0 0 5 0V3M9.5 12.5V21M17 21V3c-2.5 1.5-3 4-3 7.500h3"/>', arc: '<path d="M4 21V5h16v16h-5v-7a3 3 0 0 0-6 0v7z"/>', gate: '<path d="M5 20V8l7-4 7 4v12M9 20v-7h6v7"/>', flag: '<path d="M6 21V4h12l-3 4 3 4H6"/>', home: '<path d="M4 11l8-7 8 7v9H4zM10 20v-6h4v6"/>' };
const lb = t => `<span class="lb">${esc(t)}</span>`, goal = (ic, t) => `<div class="dot"><svg viewBox="0 0 24 24">${ICON[ic]}</svg></div>${lb(t)}`, stn = (l, t) => `<div class="dot" style="background:${LCOL[l]};color:${LTXT[l]}">${l}</div>${t ? lb(t) : ''}`;
function mk(key, p, cls, inner, cb) {
  let m = marks[key]; if (!m) { const e = document.createElement('div'); m = marks[key] = { e, m: new maplibregl.Marker({ element: e, anchor: 'center' }).setLngLat([p[1], p[0]]).addTo(map), h: '', k: [], at: '' }; e.addEventListener('click', ev => { ev.stopPropagation(); if (m.cb) m.cb(); }); }
  m.cb = cb; m.used = true; if (m.at !== p.join()) { m.at = p.join(); m.m.setLngLat([p[1], p[0]]); }
  if (m.h !== cls + inner) { m.h = cls + inner; m.e.classList.remove(...m.k); m.k = ('mk ' + cls).split(' '); m.e.classList.add(...m.k); m.e.innerHTML = inner; }
}
const bear = (a, b) => (Math.atan2((b[1] - a[1]) * .658, b[0] - a[0]) * 180 / Math.PI + 360) % 360;
function cam(key, o, d = 900) { if (!map || key === fkey) return; fkey = key; map.easeTo({ ...o, duration: calm.matches ? 0 : d }); }
function fit(pts, key, o = {}) { if (!map || key === fkey) return; const b = new maplibregl.LngLatBounds(); pts.filter(Boolean).forEach(p => b.extend([p[1], p[0]])); const c = map.cameraForBounds(b, { padding: { top: 74, bottom: 66, left: 48, right: 72 }, maxZoom: o.z || 16, bearing: o.b || 0 }); if (c) cam(key, { center: c.center, zoom: c.zoom, pitch: o.p || 0, bearing: o.b || 0 }); }
const src = (id, f) => { const s = map.getSource(id); if (s) s.setData(FC(f)); };
function route(name) { const r = name && D.routes[name]; fxs.route = !!r; if (r) fxs.at = u => E.alongAt(r.g, u); if (rkey === name) return; rkey = name; src('route', r ? [G('LineString', r.g)] : []); }
function metro(keys) { fxs.keys = keys; const k = keys.join(); if (lkey === k) return; lkey = k; src('metro', keys.map(x => G('LineString', D.lines[x].g, { c: LCOL[D.lines[x].line] }))); }
function chase(key, c, o, far) {                                     // suit un point sans à-coups
  if (fkey === 'libre' || fkey[0] === 'f') return; const m = map.getCenter(), db = Math.abs(((o.bearing - map.getBearing()) + 540) % 360 - 180);
  if (fkey === key && dist([m.lat, m.lng], c) < far && db < 9) return; const first = fkey !== key; fkey = key; map.easeTo({ ...o, center: [c[1], c[0]], duration: calm.matches ? 0 : S.play && !first ? 340 : 950, ...(S.play && !first ? { easing: x => x } : {}) });
}
function drawMap() {
  if (!mapOK) return; Object.values(marks).forEach(m => { m.used = false; });
  const p = E.here(), real = E.inParis(), P = E.PT;
  if (real || C.preview) { if (!meMk) meMk = new maplibregl.Marker({ element: document.createElement('div') }).setLngLat([p[1], p[0]]).addTo(map); const e = meMk.getElement(); e.classList.add('me'); e.classList.toggle('sim', !real); meMk.setLngLat([p[1], p[0]]); }
  mk('arc', P.arc, 'goal', goal('arc', 'Arc')); fxs.crowd = E.avenue(C.now); fxs.fire = C.now >= 0 && C.now < 10;
  if (S.tab === 'now' || S.tab === 'info') {
    const v = E.view(), id = v.id, tg = v.target;
    if (E.IX[id] <= E.IX.go) mk('resto', P.resto, 'goal', goal('resto', 'Mr Zhang'));
    if (['rdv', 'm11', 'corr'].includes(id)) { mk('j', P.jourdain, 'st', stn(11, 'Jourdain')); mk('b', P.belleville, 'st', stn(2, 'Belleville')); }
    if (id === 'go' || id === 'gate') mk('gate', id === 'gate' && tg ? tg : P.controle, 'goal', goal('gate', 'Contrôle'));
    if (id === 'place') mk('best', v.spot.p, 'goal', goal('flag', v.spot.n)); if (id === 'show' || id === 'back') mk('out', P.sortie, 'goal', goal('flag', 'Sortie'));
    if (id === 'back' && v.station) mk('st', v.station.p, 'st best', stn(v.station.line, v.station.n));
    if (id === 'metro' || id === 'change') { mk('nat', P.nation, 'st', stn(1, 'Nation')); if (id === 'change') mk('pv', P.vincennes, 'st', stn(1, 'Porte de Vincennes')); }
    if (id === 'home' && C.home) mk('home', C.home, 'goal', goal('home', 'Maison'));
    route(v.route); metro({ rdv: ['11c', '2d'], m11: ['11c', '2d'], corr: ['11c', '2d'], m2: ['2d'], back: [KEYS[v.station ? v.station.line : 2]], metro: [KEYS[v.line || 2]], change: ['1v'], home: ['1v'] }[id] || []);
    if (v.turn && v.route && (id === 'go' || id === 'back')) {       // vue 3D orientée dans le sens de la marche
      const g = D.routes[v.route].g, a = E.along(g, p), on = a.off < 140, at = u => E.alongAt(g, Math.min(1, (a.cum + u) / a.total)); chase('g' + id, on ? at(46) : p, { zoom: 16.55, pitch: 56, bearing: on && a.total - a.cum > 30 ? bear(p, at(95)) : map.getBearing() }, 12);
    } else if (id === 'm2' || id === 'metro') chase('g' + id, p, { zoom: 13.1, pitch: 0, bearing: 0 }, 260);
    else if (id === 'resto') cam('resto', { center: [2.2902, 48.8712], zoom: 14.7, pitch: 48, bearing: 62 }, 1400);
    else if (id === 'show') cam('show', { center: [2.2986, 48.87255], zoom: 15.2, pitch: 60, bearing: -66 }, 1600);
    else if (id === 'gate') fit([tg || P.controle, P.arc], id + (tg || '').toString(), { p: 45, b: -25 }); else if (id === 'place') fit([P.arc, v.spot.p], id + v.spot.id, { p: 50, b: -66 });
    else if (id === 'change' || id === 'home') fit([id === 'home' && C.home ? C.home : P.nation, P.vincennes], id); else fit([P.jourdain, P.belleville], 'rdv');
  } else if (S.tab === 'spot') {
    const o = E.spotOptions(), a = o[0]; o.forEach((x, i) => mk(x.id, x.p, 'st' + (i ? '' : ' best'), `<div class="dot" style="background:${COL[x.c.n]}">${i ? '' : `<svg viewBox="0 0 24 24" width="20" height="20">${ICON.flag}</svg>`}</div>${i ? '' : lb(x.n)}`, () => focus(x.id)));
    if (!a.out && !a.inside) mk('ent', a.ep, 'goal', goal('gate', 'Entrée')); route(dist(p, P.resto) < 350 ? (a.out ? 'foch' : 'aller') : null); metro([]); fit([P.arc, E.SPOTS['s-montaigne'].p, P.foch], 'spot', { p: 38, b: -20 });
  } else {
    const h = E.homeOptions(), a = h.list[0]; h.list.forEach((o, i) => mk(o.id, o.p, 'st' + (i ? '' : ' best'), stn(o.line, i ? '' : o.n), () => focus(o.id))); h.shut.forEach(o => mk(o.id, o.p, 'st shut', '<div class="dot">✕</div>', () => focus(o.id)));
    route(a && a.trace && dist(p, P.sortie) < 700 ? a.trace : null); metro([...new Set(h.list.slice(0, 4).map(o => KEYS[o.line]))]); if (a) fit([p, a.p, P.arc], 'home-' + a.id);
  }
  for (const k of Object.keys(marks)) if (!marks[k].used) { marks[k].m.remove(); delete marks[k]; }
}
function focus(k) {
  const x = E.STATIONS[k] || E.SPOTS[k] || E.homeOptions().list.find(y => y.id === k); if (x) { cam('f' + k + Date.now(), { center: [x.p[1], x.p[0]], zoom: 16.3, pitch: 50, bearing: 0 }, 1100); const d = $(`details[data-k="${CSS.escape(E.SPOTS[k] ? k : 'h-' + k)}"]`); if (d) d.open = true; } $('#panel').scrollTo({ top: 0, behavior: 'smooth' });
}

/* ---------- données en direct ---------- */
const TR = 'https://api.transitous.org/api/v5/stoptimes', PRE = 'fr-reseau-urbain-et-interurbain-dile-de-france-mobilites_IDFM:';
async function getJSON(u, ms, opt) { const c = new AbortController(), t = setTimeout(() => c.abort(), ms); try { const r = await fetch(u, { ...opt, signal: c.signal, cache: 'no-store' }); if (!r.ok) throw new Error(r.status); return await r.json(); } finally { clearTimeout(t); } }
async function direct(ph) { const out = {}, t = Date.now() / 1000; await Promise.all(Object.entries(E.FEEDS[ph]).map(async ([k, [id]]) => { try { out[k] = E.digest(await getJSON(`${TR}?stopId=${encodeURIComponent(PRE + id)}&n=50&mode=SUBWAY`, 9000), ph, k, t); } catch { /* station suivante */ } })); if (!Object.keys(out).length) throw new Error('vide'); return { ok: true, at: t, stations: out }; }
let busy = false, nextAt = 0;
async function refresh(force) {
  if (busy || document.hidden || S.off !== null || !isNight() || !navigator.onLine || (!force && Date.now() < nextAt)) return; busy = true; const ph = realMin() < -200 ? 'aller' : 'retour';
  try {
    let j; try { j = await getJSON(`api.php?a=live&p=${ph}`, 12000); if (!j.ok && !Array.isArray(j.reports)) throw new Error('relais'); } catch { j = null; }
    if (j && Array.isArray(j.reports)) C.reports = merge(j.reports); if (!j || !j.ok) j = await direct(ph); S.live[ph] = { at: j.at, stations: j.stations }; nextAt = Date.now() + (E.leg() === 'resto' ? 90000 : 45000);
  } catch { nextAt = Date.now() + 25000; } busy = false; render();
}
function merge(l) { l = l.slice(); for (const [id, m] of Object.entries(S.mine)) if (Date.now() - m.t < 2700000 && !l.some(r => r.id === id && r.t * 1000 > m.t - 90000)) l.push({ id, level: m.l, t: m.t / 1000 }); return l; }
async function sendRep(id) { const m = S.mine[id]; if (!m || m.sent) return; try { const j = await getJSON('api.php?a=report', 8000, { method: 'POST', body: new URLSearchParams({ id, level: m.l }) }); if (j.ok) { m.sent = true; store.set('mine', S.mine); C.reports = merge(j.reports); render(); } } catch { /* renvoyé dès le retour du réseau */ } }
function report(id, l) {
  if (C.preview) return toast('Les signalements s\'ouvrent le soir du 31.'); S.mine[id] = { l, t: Date.now(), sent: false }; store.set('mine', S.mine); C.reports = merge(C.reports.filter(r => !(r.id === id && r.t * 1000 > Date.now() - 60000)));
  if (E.STATIONS[id]) { if (l === 4) C.blocked[id] = C.now; else delete C.blocked[id]; save(); } toast(l === 4 && E.STATIONS[id] ? 'Station écartée, trajet refait' : 'Merci, conseil mis à jour'); buzz(12); render(); sendRep(id);
}

/* ---------- position et vitesse ---------- */
let watch = null, fixAt = 0;
function geoStart() {
  if (S.geo === 'test' || watch !== null) return; if (!('geolocation' in navigator) || !window.isSecureContext) { S.geo = 'err'; return render(); }
  fixAt = Date.now(); watch = navigator.geolocation.watchPosition(p => {
    const co = p.coords, np = [co.latitude, co.longitude], t = Date.now(), id = E.leg(), first = S.geo !== 'on', old = C.pos;
    const o = E.track.fix({ t: t / 1000, p: np, acc: co.accuracy, spd: co.speed === null ? -1 : co.speed, crs: co.heading === null || Number.isNaN(co.heading) ? -1 : co.heading }, C.guide && !C.preview && (id === 'go' || id === 'back') ? E.view().route : null);
    C.pos = o.p; C.acc = o.acc; C.wrong = o.wrong; if (o.v) C.speed = o.v; fixAt = t; S.geo = 'on'; store.set('geo', 1); const moved = !old || dist(old, C.pos) > 4;
    if (moved || first) render();
  }, e => { S.geo = e.code === 1 ? 'no' : 'err'; if (e.code === 1) geoStop(); render(); }, { enableHighAccuracy: true, maximumAge: 5000, timeout: 20000 });
}
function geoCheck() { if (watch !== null && S.geo === 'on' && Date.now() - fixAt > 20000) { fixAt = Date.now(); geoStop(); geoStart(); } } // Safari oublie parfois de donner des nouvelles : on relance
function geoStop() { if (watch !== null) { navigator.geolocation.clearWatch(watch); watch = null; } }
let wl = null; async function lock() { try { if ('wakeLock' in navigator && !document.hidden) wl = await navigator.wakeLock.request('screen'); } catch { /* économie d'énergie */ } }
function unlock() { try { if (wl) wl.release(); } catch { /* déjà libéré */ } wl = null; }

/* ---------- divers ---------- */
let tt; function toast(t) { const e = $('#toast'); e.textContent = t; e.classList.add('on'); clearTimeout(tt); tt = setTimeout(() => e.classList.remove('on'), 2800); }
async function share() { if (!C.pos) return toast('Activez d\'abord votre position.'); const u = `https://maps.google.com/?q=${C.pos[0].toFixed(5)},${C.pos[1].toFixed(5)}`; try { if (navigator.share) await navigator.share({ title: 'Je suis ici', text: 'Je suis ici', url: u }); else { await navigator.clipboard.writeText(u); toast('Lien copié'); } } catch { /* partage annulé */ } }
document.addEventListener('click', e => {
  const b = e.target.closest('[data-tab],[data-focus],[data-act],[data-tr],[data-rep],[data-mode]'); if (!b) return; const d = b.dataset;
  if (d.tab) { S.tab = d.tab; S.pop = null; fkey = ''; $('#panel').scrollTop = 0; render(); refresh(); } else if (d.focus) focus(d.focus); else if (d.act) act(d.act);
  else if (d.tr) { S.pop = E.trouble(d.tr); fkey = ''; save(); $('#panel').scrollTop = 0; render(); } else if (d.rep) report(d.rep, +d.lv); else if (d.mode) { C.mode = d.mode; store.set('mode', d.mode); fkey = ''; render(); }
});
document.addEventListener('toggle', e => { if (e.target.dataset && e.target.dataset.k) S.open[e.target.dataset.k] = e.target.open; }, true);
$('#btnBig').addEventListener('click', () => { $('#app').classList.toggle('big'); setTimeout(() => { if (map) { map.resize(); fkey = ''; drawMap(); } }, 380); });
$('#btnMe').addEventListener('click', () => { if (S.geo === 'on' || S.geo === 'test') { if (S.tab === 'now' && fkey === 'libre') { fkey = ''; drawMap(); } else if (map && E.inParis()) cam('f' + Date.now(), { center: [C.pos[1], C.pos[0]], zoom: 16.3 }, 800); else toast('Vous êtes loin de Paris pour l\'instant.'); } else { watch = null; geoStart(); toast(S.geo === 'no' ? 'Position refusée : autorisez-la dans Réglages, Safari.' : 'Recherche de votre position'); } });
addEventListener('online', () => { nextAt = 0; refresh(true); Object.keys(S.mine).forEach(sendRep); render(); }); addEventListener('offline', () => render());
document.addEventListener('visibilitychange', () => { if (document.hidden) { geoStop(); save(); } else { if (store.get('geo', 0) && S.geo !== 'no') geoStart(); nextAt = 0; if (C.guide) lock(); render(); refresh(true); if (map) map.resize(); } });
addEventListener('resize', () => { if (map) map.resize(); }); addEventListener('pagehide', save);
function enter(g) { store.set('seen', 1); const w = $('#welcome'); w.classList.add('bye'); setTimeout(() => { w.hidden = true; const c = $('canvas', w); if (c) c.remove(); }, calm.matches ? 0 : 520); if (g) geoStart(); }
$('#wGo').addEventListener('click', () => enter(true)); $('#wSkip').addEventListener('click', () => enter(false));

/* ---------- démarrage ---------- */
if (!isNight() && S.off === null) S.off = -130; if (S.off === null) restore();
if (!store.get('seen', 0) && !q.has('t')) { $('#welcome').hidden = false; const c = document.createElement('canvas'); $('.w-sky').append(c); if (window.FX) FX.welcome(c); } else if (store.get('geo', 0)) geoStart();
sync(); initMap(); render(); refresh(true); if (C.guide) lock();
let was = isNight(); setInterval(() => { if (document.hidden) return; const n = isNight(); if (n && !was) { S.off = null; restore(); fkey = ''; render(); } was = n; if (S.off === null) { sync(); roll(); } }, 1000);
setInterval(() => { if (!document.hidden && !S.play) { geoCheck(); render(); refresh(); } }, 5000);
if ('serviceWorker' in navigator && (location.protocol === 'https:' || /^(127\.0\.0\.1|localhost)$/.test(location.hostname))) { const w = navigator.serviceWorker; w.register('sw.js').catch(() => {}); w.addEventListener('message', e => { if (e.data && e.data.tiles !== undefined) { S.tiles = e.data.tiles; if (S.tab === 'info') render(); } }); w.ready.then(r => { if (r.active) r.active.postMessage('cache'); }).catch(() => {}); }
window.N31 = { S, E, C, D, render, refresh, act, get map() { return map; }, get fkey() { return fkey; } };
})();
