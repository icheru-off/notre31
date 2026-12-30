/* Notre 31 décembre : la grille bento. Décrit les tuiles de chaque écran, dessinées à l'identique par le site et l'iPhone. Licence MIT. */
(function (root) {
'use strict';
/* Une rangée : h = hauteur ('hero' : ce qui reste, 0 : selon le contenu), f = 1 si elle doit tenir sans défiler.
   Une tuile : k = genre, w = largeur en sixièmes, c = couleur, a = action au toucher. */
function create(E) {
  const { C, D, hm, dur } = E, LEVEL = E.LEVEL, TONE = ['', 'mint', 'amber', 'orange', 'coral'], LC = { 1: 'l1', 2: 'blue', 6: 'l6', 9: 'l9', 11: 'l11' };
  const BOX = { center: [.31, .03, -.03, .03, 'b'], right: [.27, -.13, -.02, -.02, 'br'], bol: [.35, -.02, -.05, .2, 'br'], side: [.08, .05, .45, .52, 'tr'], bottom: [.5, -.05, -.05, .12, 'br'], half: [.47, -.2, -.03, .02, 'br'], tower: [.35, .06, -.02, .06, 'b'], home: [.26, .03, -.02, .36, 'br'], turn: [.09, .05, .53, .5, 'tr'], tall: [.08, .12, .47, .12, 'c'], stat: [.36, .03, -.04, .56, 'br'], level: [.47, .03, -.12, .3, 'br'], photo: [.08, .035, .08, .7, 'r'], pic: [.06, .05, .02, .05, 'c'], pick: [.36, .03, -.05, .48, 'br'], low: null };
  const T = (k, w, c, x) => { const t = { k, w, c, ...x }; if (t.img) { const b = BOX[t.pos || (t.tall ? 'tall' : k)]; if (b) t.box = b; } return t; }, R = (h, t, f) => ({ h, f: f === undefined ? 1 : f, t: t.filter(Boolean) });
  const lv = c => ({ n: c.n, t: LEVEL[c.n] }), two = s => { const m = /^(~?[\d.,\s\u00a0]*\d)[\s\u00a0](m|km|min)$/.exec(s); return m ? { big: m[1], unit: m[2] } : { big: s, unit: null }; };
  const stat = (w, c, top, v, x) => T('stat', w, c, { top, ...two(String(v || '–')), ...x });
  const level = (w, top, c, x) => T('level', w, 'dark', { top, level: c, img: 'foule', ...x });
  const warns = v => v.warn.map(t => R(0, [T('warn', 6, 'coral', { body: t })], 0));
  const acts = (main, o) => R(68, [T('acts', 6, null, { main, ...o })]);
  const live = () => !C.preview && !!C.guide;
  const report = (id, label) => R(0, [T('report', 6, 'dark', { id, label })], 0);
  const board = (w, t) => T('trains', w, 'white', { line: String(t.line), title: t.at, dir: t.dir, rt: t.list.some(x => x.rt), list: t.list.slice(0, 4).map(x => ({ w: Math.max(0, Math.floor(x.w)), t: x.t })) });
  function arrow(t) {                                                // l'image 3D de la flèche, retournée pour la gauche
    const d = ((t.deg % 360) + 540) % 360 - 180, a = Math.abs(d); return t.icon === 'join' ? { img: 'repere', flip: false } : { img: a < 20 ? 'fleche-tout' : a < 68 ? 'fleche-legere' : a < 150 ? 'fleche-droite' : 'fleche-demi', flip: d < 0 };
  }
  function timeline(v) {
    const m = v.margin;
    return [R(0, [T('timeline', 6, 'dark', { title: 'Votre soirée', note: m == null ? null : (m > 0 ? dur(m) : 'Aucune') + ' de marge', tone: m == null ? 'mint' : m < 8 ? 'coral' : m < 25 ? 'amber' : 'mint', sub: v.leaveAt ? `Dernier départ du resto : ${v.latest}` : null,
      steps: v.chain.map(x => ({ id: x.id, at: x.at, t: x.t, c: x.c, state: x.state, note: x.state === 'done' ? (x.dur ? 'Fait en ' + x.dur : 'Fait') : [x.dur && x.dur !== '0 min' ? x.dur : '', x.how === 'direct' ? 'métro en direct' : x.how === 'estimé' ? 'selon la foule' : ''].filter(Boolean).join(', '), drift: x.state !== 'done' && Math.abs(x.drift) >= 4 ? Math.round(x.drift) : 0 })).concat({ id: 'maison', at: v.homeAt, t: 'Maison', c: '#FFFFFF', state: 'next', note: '', drift: 0 }) })], 0)];
  }
  const foot = v => R(56, [v.i > 0 && (C.guide || C.preview) ? T('btn', 3, 'dark', { t: 'Étape précédente', a: 'prev' }) : null, live() ? T('btn', v.i > 0 ? 3 : 6, 'dark', { t: 'Quitter le guidage', a: 'stop' }) : v.i > 0 ? T('btn', 3, 'dark', { t: 'Un imprévu ?', a: 'trouble' }) : null], 0);
  const say = (...t) => { const l = t.filter(Boolean); return l.length ? R(0, [T('text', 6, 'dark', { body: l.join(' ') })], 0) : null; };

  function now(o) {
    const v = E.view(), g = C.guide, on = !!g || C.preview, id = v.id, s = E.sign('now'), rows = [], main = { t: v.main, a: 'next' };
    const map = T('map', 6, 'map', { target: v.target || null });
    if (!on) {
      rows.push(R('hero', [T('hero', 6, 'violet', { top: 'Notre 31 décembre', title: 'Prêts ?', img: 'arc', pos: 'center', fx: 'feu' })]), R(76, [T('btn', 6, 'white', { t: 'Commencer la soirée', a: 'start', xl: true })]), R(104, [stat(3, 'blue', 'Rendez-vous à Jourdain', '19:35', { img: 'metro' }), stat(3, 'amber', 'Table chez Mr Zhang', '20:30', { img: 'bol' })]));
      if (o.ios && !o.home) rows.push(home(o)); if (o.ios) rows.push(R(0, [duo(6, o)], 0));
      return rows.concat(timeline(v));
    }
    const plan = v.target ? { plans: v.target } : {}, go = (x) => acts(main, { cone: true, ...x });
    if (v.turn) {
      const t = v.turn, w = arrow(t), r = E.D.routes[v.route], tot = r ? r.d : v.left, back = id === 'back';
      rows.push(R('hero', [map]), R(176, [T('turn', 4, t.icon === 'join' ? 'violet' : 'blue', { ...two(s.dist || ''), top: s.dist === 'Ici' ? s.top : t.icon === 'join' ? null : t.deg === 0 ? s.top : 'puis ' + s.top.charAt(0).toLowerCase() + s.top.slice(1), title: s.name, ...w }),
        stat(2, 'white', v.kpi[1][1], v.kpi[1][0], { img: back ? 'metro' : 'portique', tall: true })]));
      rows.push(R(104, [back ? stat(2, 'amber', 'Maison à', v.kpi[2][0]) : stat(2, v.margin != null && v.margin < 8 ? 'coral' : v.margin != null && v.margin < 25 ? 'amber' : 'mint', 'De marge', v.kpi[2][0]), stat(2, 'dark', 'À pied', v.kpi[0][0], { p: tot ? Math.max(.03, Math.min(1, 1 - v.left / tot)) : null }), back && v.station ? level(2, 'La station', lv(v.station.c)) : level(2, 'La foule', { n: E.lvl(E.avenue(C.now)), t: LEVEL[E.lvl(E.avenue(C.now))] })]));
      rows.push(go(plan), ...warns(v), say(v.then, id === 'back' && !v.route ? '' : ''));
      if (back && v.station) { rows.push(R(104, [v.trains ? board(4, v.trains) : null, stat(v.trains ? 2 : 6, ['', 'mint', 'amber', 'coral'][v.station.rk.k] || 'mint', 'Risque de fermeture', E.riskTxt(v.station.rk).replace(/^.*?:[\s\u00a0]*/, '').replace('≈ ', ''))], 0), say(E.riskWhy(v.station.rk) + '.', E.lastTxt(v.station)), report(v.station.id, 'Vous voyez la station ? Signalez la file.')); }
    } else if (s.line) {
      rows.push(R('hero', [T('hero', 6, LC[s.line] || 'blue', { line: s.line, top: s.top, title: s.name, img: 'metro', pos: 'right' })]));
      const wait = v.trains && v.trains.list[0], cell = v.ride ? T('stat', 2, 'mint', { big: String(v.ride.left), unit: null, sub: v.ride.left > 1 ? 'arrêts' : 'arrêt', num: true }) : wait ? T('stat', 2, 'mint', { big: wait.w < 1 ? 'À quai' : String(Math.floor(wait.w)), unit: null, sub: wait.w < 1 ? wait.t : 'min', num: wait.w >= 1 }) : null;
      if (v.count) rows.push(R(128, [T('count', cell ? 4 : 6, 'white', { to: v.count.to, label: v.count.label, at: id === 'rdv' ? null : v.count.at }), cell])); else if (v.trains) rows.push(R(128, [board(6, v.trains)]));
      if (v.ride) rows.push(R(112, [T('stops', 6, 'dark', { title: v.ride.next, left: v.ride.left, total: E.rideCount(id), dest: v.ride.dest, p: v.progress })]));
      rows.push(go({ map: true }), ...warns(v), say(v.body, v.then)); if (v.trains && v.count) rows.push(R(118, [board(6, v.trains)], 0));
    } else if (id === 'resto') {
      const d = v.dinner; rows.push(R('hero', [T('hero', 6, 'amber', { top: 'Chez Mr Zhang', title: v.title, img: 'bol', pos: 'bol' })]));
      rows.push(R(128, [v.count ? T('count', 4, 'coral', { to: v.count.to, label: v.count.label, at: null }) : stat(4, 'coral', 'Dernier départ', v.latest), level(2, 'Les Champs', { n: d.crowdN, t: d.crowd })]));
      rows.push(R(116, d.scen.map((x, i) => T('stat', 2, i ? 'dark' : 'mint', { top: i ? 'ou à' : 'Partir à', big: x.leave, unit: null, sub: x.margin > 0 ? dur(x.margin) + ' d\'avance' : 'trop tard', tone: i ? (x.margin < 8 ? 'coral' : x.margin < 40 ? 'amber' : 'mint') : null }))));
      rows.push(go({ map: true }), ...warns(v), say(v.body, `À table depuis ${dur(d.since)}. La file au contrôle, qui s'allonge avec l'heure, est déjà comptée.`));
    } else if (id === 'gate') {
      rows.push(R('hero', [map]), R(176, [T('hero', 4, 'orange', { top: s.top, title: s.name, img: 'portique', pos: 'side' }), stat(2, 'white', v.kpi.length ? 'après la file' : 'à pied', v.kpi.length ? v.kpi[1][0] : '2 km', { img: 'arc', tall: true })]));
      if (v.kpi.length) rows.push(R(104, [stat(2, 'dark', 'File', v.kpi[0][0]), stat(2, v.margin != null && v.margin < 8 ? 'coral' : v.margin != null && v.margin < 25 ? 'amber' : 'mint', 'De marge', v.kpi[2][0]), level(2, 'La foule', { n: E.lvl(E.avenue(C.now)), t: LEVEL[E.lvl(E.avenue(C.now))] })]));
      rows.push(go(plan), ...warns(v), say(v.body));
    } else if (id === 'place') {
      rows.push(R('hero', [map]), R(176, [T('hero', 4, 'lilac', { top: s.top, title: s.name, img: 'repere', pos: 'side' }), stat(2, 'white', 'de l\'Arc', v.kpi[0][0], { img: 'arc', tall: true })]));
      rows.push(R(104, [v.count ? T('count', 4, 'violet', { to: v.count.to, label: v.count.label, at: v.count.at, small: true }) : stat(4, 'violet', 'Le mapping', 'En cours'), level(2, 'Ici', lv(v.spot.c))]), go(plan), ...warns(v), say(v.body, E.srcTxt(v.spot.c) + '.'), report(v.spot.id, 'C\'est comment autour de vous ?'));
    } else if (id === 'show') {
      const n = C.now; rows.push(R('hero', [T('hero', 6, 'violet', { top: v.count ? v.title + (n < 0 && n >= -10 ? ', minuit dans' : ', mapping dans') : 'Champs-Élysées', title: v.count ? null : v.title, count: v.count ? { to: v.count.to } : null, img: 'arc', pos: 'center', fx: 'feu' })]));
      rows.push(R(142, [T('pic', 2, 'amber', { img: 'coupes' }), T('text', 4, 'dark', { top: n < 11 ? 'Votre sortie, après le feu' : 'Votre sortie', title: 'avenue George-V', sub: 'angle Christophe-Colomb' })]), go({ map: true, duo: !!o.ios }), ...warns(v), say(v.body));
    } else {
      const d = C.home && E.gpos() ? E.dist(E.gpos(), C.home) * 1.28 : null; rows.push(R('hero', [v.target ? map : T('hero', 6, 'amber', { top: v.title, title: d ? E.mtr(d) : id === 'home' ? 'Maison' : 'À pied', img: 'immeuble', pos: 'home' })]));
      rows.push(R(104, [stat(3, 'mint', 'Maison à', v.homeAt), stat(3, 'dark', 'Encore', (/(\d[\d\s]*min)/.exec(v.body) || ['', '12 min'])[1])]), go({ map: true }), ...warns(v), say(v.body));
    }
    if (o.ios && id !== 'show') rows.push(R(0, [duo(6, o)], 0)); if (o.ios && !o.home && C.preview) rows.push(home(o));
    return rows.concat(timeline(v), foot(v));
  }
  const duo = (w, o) => T('photo', w, 'pink', { title: 'Se retrouver', body: o.duo ? 'Vos deux iPhone sont reliés, même sans réseau.' : 'Reliez vos deux iPhone avant de partir. Ça marche sans réseau.', img: 'phones', a: 'duo' });
  const home = o => R(0, [T('photo', 6, 'amber', { title: o.home ? 'Votre maison' : 'Vous êtes à la maison ?', body: o.home ? 'Enregistrée sur ce téléphone, nulle part ailleurs. Touchez pour l\'effacer.' : 'Touchez ici chez vous : le guidage ira jusqu\'à la porte.', img: 'immeuble', a: o.home ? 'nohome' : 'home' })], 0);

  function pop(p) {
    if (p === 'list') {
      const l = E.troubles(), rows = [R(196, [T('hero', 6, 'orange', { top: 'Dites ce qui se passe', title: 'Un imprévu ?', img: 'cone', pos: 'side' })])];
      for (let i = 0; i < l.length; i += 2) rows.push(R(112, l.slice(i, i + 2).map(t => T('pick', l.length - i === 1 ? 6 : 3, 'white', { title: t.t, a: 'tr:' + t.k, img: { late: 'fleche-tout', lost: 'phones', stuck: 'metro', gate: 'portique', closed: 'metro', crush: 'foule' }[t.k] }))));
      return rows.concat(R(60, [T('btn', 6, 'dark', { t: 'Fermer', a: 'close' })]));
    }
    const rows = [R(0, [T('hero', 6, 'orange', { top: 'Voici quoi faire', title: p.title, body: p.body, img: 'cone', pos: 'low' })])];
    for (const o of p.opts || []) rows.push(R(0, [T('pick', 6, 'white', { title: o.n, sub: o.sub, a: `plans:${o.p[0]},${o.p[1]}` })]));
    if (p.share) rows.push(R(60, [T('btn', 6, 'pink', { t: 'Envoyer ma position', a: 'share' })])); if (p.tel) rows.push(R(60, [T('btn', 6, 'amber', { t: 'Appeler Mr Zhang', a: 'tel:' + p.tel })]));
    return rows.concat(R(64, [T('btn', 6, p.share ? 'dark' : 'white', { t: C.guide ? 'Reprendre le guidage' : 'Fermer', a: 'close' })]));
  }

  function spot(o) {
    const l = E.spotOptions(), a = l[0], n = C.now, p = C.pos, nr = E.nearby() && l.map(x => [x, E.dist(p, x.p)]).sort((x, y) => x[1] - y[1])[0], s = E.sign('spot');
    const eta = a.inside ? 'C\'est le meilleur endroit pour vous.' : a.out ? 'Sans contrôle, à l\'écart de la foule.' : a.map ? `En place vers ${hm(a.eta)}, à temps pour le mapping.` : a.eta < 0 ? `En place vers ${hm(a.eta)}, juste pour le feu.` : 'Vous risquez de manquer minuit : pensez au plan B.', ent = x => x.out ? '' : `Entrée : ${x.ent}, angle ${x.id === 's-clemenceau' ? 'avenue F.-D.-Roosevelt' : 'rue François-Ier'}.`;
    const rows = []; if (n > 12) rows.push(R(0, [T('warn', 6, 'coral', { body: 'Le feu est terminé. Passez à « Rentrer ».' })]));
    rows.push(R(256, [T('hero', 3, 'lilac', { top: s.top, title: s.name, img: 'repere', pos: 'bottom' }), T('map', 3, 'map', { target: null, mini: true })]));
    rows.push(R(104, [stat(2, 'dark', 'De l\'Arc', a.arc + ' m'), a.inside ? stat(2, 'mint', 'Vous y êtes', 'Sur place') : stat(2, a.map || a.out ? 'mint' : 'amber', 'En place à', hm(a.eta)), stat(2, 'dark', 'File', a.out ? 'Aucune' : a.inside ? '–' : a.queue + ' min')]));
    rows.push(R(68, [T('btn', 6, 'white', { t: 'Y aller avec Plans', a: `plans:${(a.inside || a.out ? a.p : a.ep || a.p).join(',')}` })]), say(eta, a.txt, ent(a)));
    rows.push(R(0, [T('list', 6, 'dark', { title: 'Les autres endroits', items: l.slice(1).map(x => ({ id: x.id, t: x.n, v: x.arc + ' m', n: x.c.n, line: null, a: 'focus:' + x.id, body: [x.txt, x.inside ? '' : `À ${dur(x.walk)} à pied.`, ent(x)].filter(Boolean).join(' '), rep: x.id })) })], 0));
    rows.push(report(nr && nr[1] < 160 ? nr[0].id : a.id, nr && nr[1] < 160 ? `Vous êtes ici : ${nr[0].n}. C'est comment ?` : `${a.n} : c'est comment ?`), say('Ne remontez jamais l\'avenue à contre-courant. Si ça se comprime, prenez la première rue sur le côté.'));
    return rows;
  }

  function back(o) {
    const h = E.homeOptions(), a = h.list[0], n = C.now;
    if (!a) return [R('hero', [T('map', 6, 'map', { target: null })]), say('Aucun métro conseillé pour l\'instant. Marchez vers Porte Dauphine ou Trocadéro : les deux restent ouvertes toute la nuit.')];
    const o2 = h.list[1], cmp = !o2 ? '' : Math.abs(o2.home - a.home) < 4 ? 'comme les autres' : a.home < o2.home ? dur(o2.home - a.home) + ' de mieux' : dur(a.home - o2.home) + ' de plus';
    const parts = x => [[x.exit + x.walk, 'white', 'à pied'], [x.queue, 'coral', 'de file'], [x.wait, 'grey', 'd\'attente'], [x.ride, LC[x.line] || 'blue', 'de métro'], [x.tail, 'mint', 'pour finir']].filter(p => p[0] >= .8).map(p => ({ m: Math.round(p[0] * 10) / 10, c: p[1], t: `${Math.round(p[0])} ${p[2]}` }));
    const rows = [R(60, [T('mode', 6, 'dark', { value: C.mode || 'calme' })])];
    rows.push(R(256, [T('hero', 4, LC[a.line] || 'blue', { top: `Prenez la ${a.line} à`, title: a.n, sub: `${dur(a.walk)} à pied`, img: 'metro', pos: 'half' }), T('hero', 2, 'amber', { top: 'Maison à', title: hm(a.home), img: 'immeuble', pos: 'tower' })]));
    rows.push(R(132, [T('bar', 6, 'dark', { title: dur(a.total) + ' en tout', note: cmp, parts: parts(a) })]), R(68, [T('acts', 6, null, { main: { t: 'Y aller avec Plans', a: `plans:${a.p.join(',')}` }, map: true })]));
    const risk = stat(2, ['', 'mint', 'amber', 'coral'][a.rk.k] || 'mint', 'Risque de fermeture', E.riskTxt(a.rk).replace(/^.*?:[\s\u00a0]*/, '').replace('≈ ', ''));
    if (E.STATIONS[a.id]) rows.push(R(110, [board(4, { line: a.line, at: a.n, dir: E.DIRN[a.line], list: E.trainList(a.id, a.line, n < 10 ? 10 : n) }), risk], 0)); else rows.push(R(104, [level(4, a.n, lv(a.c)), risk], 0));
    rows.push(say(a.why, E.riskWhy(a.rk) + '.', E.lastTxt(a), n < 10 ? 'Simulation d\'un départ à 0 h 10 : le calcul passera en direct après le feu.' : ''));
    for (const t of E.infoOf(a.id)) rows.push(R(0, [T('warn', 6, 'coral', { body: t })], 0));
    rows.push(R(0, [T('steps', 6, 'dark', { title: 'Le trajet', items: [[hm(h.start), `Partez vers ${a.n}${a.exit ? ', sortie de la foule comprise' : ''}.`], [hm(a.dep.m), `Ligne ${a.line}, direction ${E.DIRN[a.line]}${a.dep.rt ? ' (en direct)' : ''}`], [hm(a.off), `${a.stop}. ${a.end}.`], [hm(a.home), 'Maison']].map(x => ({ at: x[0], t: x[1] })) })], 0));
    rows.push(R(0, [T('list', 6, 'dark', { title: 'Les autres stations', items: h.list.slice(1).map(x => ({ id: x.id, t: x.n, v: hm(x.home), n: x.c.n, line: String(x.line), a: 'focus:' + x.id, body: [x.why, E.riskTxt(x.rk) + '.', E.lastTxt(x)].join(' '), rep: E.STATIONS[x.id] ? x.id : null })).concat(h.shut.map(x => ({ id: x.id, t: x.n, v: 'Fermée', n: 0, line: String(x.line), a: C.blocked[x.id] !== undefined ? 'open:' + x.id : null, body: x.shut || '', rep: null }))) })], 0));
    if (E.STATIONS[a.id]) rows.push(report(a.id, `${a.n} : signalez la file.`));
    return rows;
  }

  function info(o) {
    const x = (t, ...l) => T('facts', 6, 'dark', { title: t, items: l.map(i => ({ t: i[0], body: i[1] })) }), rows = [];
    if (o.ios) rows.push(R(0, [T('photo', 6, 'violet', { title: 'Dynamic Island', body: 'L\'essai fait défiler la soirée en 30 secondes. Lancez-le avant le 31.', img: 'arc', a: 'island', btn: o.testing ? 'Essai en cours…' : 'Tester' })]), R(0, [duo(6, o)]));
    rows.push(home(o), R(0, [T('photo', 6, 'blue', { title: 'Si vous vous perdez', body: 'Rendez-vous devant la bouche de métro Victor Hugo. Retenez l\'endroit, le réseau peut tomber à minuit.', img: 'repere', a: 'share', btn: 'Envoyer ma position' })]), R(118, [T('tels', 6, 'coral', { items: [['112', 'Urgences'], ['17', 'Police'], ['15', 'Samu'], ['3117', 'Métro']].map(i => ({ t: i[0], body: i[1] })) })]));
    rows.push(R(0, [T('photo', 6, 'orange', { title: 'Au contrôle', body: 'Interdit : verre, alcool, parfum et aérosols, objets coupants, pétards, vélo, trottinette. Prenez : petit sac, batterie externe, gants. Il fera autour de 4 °C.', img: 'portique' })], 0));
    rows.push(R(0, [x('Stations fermées', ['Dès 14 h', 'Charles de Gaulle-Étoile, Argentine.'], ['Dès 16 h', 'George V, Franklin-Roosevelt, Champs-Élysées-Clemenceau, Concorde, Tuileries, Kléber, Boissière, Iéna, Saint-Philippe-du-Roule.'], ['Dès 21 h', 'Passy, Dupleix. À minuit : Ternes.'], ['Vers 1 h', 'Réouvertures annoncées : Étoile, Kléber, George V, Franklin-Roosevelt, Concorde. Ne comptez pas dessus.'])], 0));
    rows.push(R(0, [x('Derniers métros', ['02:12', 'Victor Hugo, ligne 2. Ensuite, Porte Dauphine, ouverte toute la nuit, à 8 min à pied.'], ['02:10', 'Porte de Vincennes, ligne 1, environ. Ensuite, bus N11 ou 23 min à pied depuis Nation.'], ['Toute la nuit', 'Porte Dauphine, Trocadéro, Alma-Marceau, Nation.'])], 0));
    rows.push(R(0, [x('L\'app', ...(o.status || []), ['Fermetures', 'Le risque part des cinq derniers réveillons, puis change en direct selon les annonces, les retards, les trous entre métros, les stations voisines et vos signalements.'], ['Affluence', 'Aucune source publique ne la mesure en direct. L\'app l\'estime, puis vos signalements la corrigent.'])], 0));
    for (const b of o.buttons || []) rows.push(R(60, [T('btn', 6, b[2] || 'dark', { t: b[0], a: b[1] })], 0));
    rows.push(R(0, [T('sources', 6, null, {})], 0));
    return rows;
  }
  const api = { rows(tab, p, o) { o = o || {}; return (p ? pop(p) : tab === 'spot' ? spot(o) : tab === 'home' ? back(o) : tab === 'info' ? info(o) : now(o)).filter(r => r && r.t.length); } };
  return api;
}
root.N31Bento = { create };
if (typeof module !== 'undefined' && module.exports) module.exports = { create };
})(typeof globalThis !== 'undefined' ? globalThis : this);
