/* Notre 31 décembre : interface. Toute la logique est dans engine.js. Licence MIT. */
(() => {
'use strict';
const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
const E = window.N31Engine.create(window.DATA), B = window.N31Bento.create(E), C = E.C, D = E.D, { hm, dur, dist } = E;
const NIGHT_START = -7 * 60, NIGHT_END = 6 * 60, BASE = location.href.replace(/[?#].*$/, '').replace(/[^/]*$/, '');
const store = {
  get(k, d) { try { const v = localStorage.getItem('n31.' + k); return v === null ? d : JSON.parse(v); } catch { return d; } },
  set(k, v) { try { if (v === null) localStorage.removeItem('n31.' + k); else localStorage.setItem('n31.' + k, JSON.stringify(v)); } catch { /* navigation privée */ } },
};
const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const LCOL = { 1: '#FFCE00', 2: '#5D83FF', 6: '#82DC73', 9: '#D2D200', 11: '#C08A4E' }, LTXT = { 1: '#111', 2: '#fff', 6: '#111', 9: '#111', 11: '#fff' };
const COL = ['', '#3DF0A6', '#FFC53D', '#FF8A3D', '#FF4655'], REPORT = ['', 'Ça passe', 'Chargé', 'Dense', 'Bloqué'], KEYS = { 2: '2n', 6: '6n', 9: '9m', 1: '1v' };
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
const svg = (d, c = '') => `<svg class="${c}" viewBox="0 0 24 24" aria-hidden="true">${d}</svg>`;
const ICON = {
  table: '<path d="M3.5 12.5h17a8.5 8.5 0 0 1-5.5 7.5h-6a8.5 8.5 0 0 1-5.5-7.5zM12.5 12.5 20 3.5M9.5 12.5 16 2.8M8 22h8"/>', controle: '<path d="M12 3l7.5 2.8v5.7c0 4.7-3.2 8-7.5 9.7-4.3-1.7-7.5-5-7.5-9.7V5.8zM8.8 11.8l2.3 2.3 4.3-4.5"/>',
  drapeau: '<path d="M6 21.5V3.5h12.5l-3.3 4.3 3.3 4.3H6"/>', maison: '<path d="M4 11.5 12 4l8 7.5V20.5h-5.5V15h-5v5.5H4z"/>', arc: '<path d="M4 20.5V5h16v15.5h-4.8V14a3.2 3.2 0 0 0-6.4 0v6.5zM4 9h16"/>', croix: '<path d="M6 6l12 12M18 6 6 18"/>', sortie: '<path d="M5 12h13M12.5 6l6 6-6 6"/>',
  carte: '<path d="M9 4 3.5 6.200V20L9 17.800l6 2.2 5.5-2.200V4L15 6.200zM9 4v13.800M15 6.200V20"/>', aller: '<path d="M20.5 3.5 3.8 10.700l7 2.6 2.7 7z"/>',
};
const nb = t => String(t).replace(/ ([:;!?»%])/g, '\u00a0$1').replace(/« /g, '«\u00a0'), tx = t => esc(nb(t)).replace(/\bIer\b/g, 'I<sup>er</sup>');
const mapsURL = p => /iPhone|iPad|Macintosh/.test(navigator.userAgent) ? `https://maps.apple.com/?daddr=${p[0]},${p[1]}&dirflg=w` : `https://www.google.com/maps/dir/?api=1&destination=${p[0]},${p[1]}&travelmode=walking`;
const two = n => String(n).padStart(2, '0');
const countTxt = m => { const s = Math.max(0, Math.round(m * 60)); return s < 3600 ? two(Math.floor(s / 60)) + ':' + two(s % 60) : Math.floor(s / 3600) + ' h ' + two(Math.floor(s % 3600 / 60)); };
const myRep = id => { const m = S.mine[id]; return m && Date.now() - m.t < 2700000 ? m.l : 0; };
const repHTML = (id, label) => `<div class="rep"><p>${tx(label)}</p><div>${[1, 2, 3, 4].map(v => `<button type="button" data-rep="${id}" data-lv="${v}" class="${myRep(id) === v ? 'me' : ''}" style="--k:${COL[v]}">${REPORT[v]}</button>`).join('')}</div></div>`;
const sq = n => `<span class="sq q${n}" role="img" aria-label="${E.LEVEL[n] || 'Fermée'}"><i></i><i></i><i></i><i></i></span>`;
function act$(a, cls, inner, st = '') {                              // une action = un vrai bouton, ou un vrai lien
  const k = a ? a.split(':')[0] : '', v = a ? a.slice(k.length + 1) : '';
  if (k === 'plans') return `<a class="${cls}" ${st} href="${mapsURL(v.split(','))}" target="_blank" rel="noopener">${inner}</a>`; if (k === 'tel') return `<a class="${cls}" ${st} href="tel:${v}">${inner}</a>`;
  const d = k === 'tr' ? `data-tr="${v}"` : k === 'focus' ? `data-focus="${v}"` : k === 'open' ? `data-rep="${v}" data-lv="1"` : `data-act="${k}"`; return `<button type="button" class="${cls}" ${st} ${d}>${inner}</button>`;
}
const pc = v => (v * 100).toFixed(1) + '%', AL = { b: 'center bottom', br: 'right bottom', tr: 'right top', c: 'center', r: 'right center' };
const pic = t => t.img && t.box ? `<img class="im ${t.pos || ''}${t.flip ? ' flip' : ''}" src="img/${t.img}.webp" alt="" decoding="sync" style="top:${pc(t.box[0])};left:${pc(t.box[3])};width:${pc(1 - t.box[1] - t.box[3])};height:${pc(1 - t.box[0] - t.box[2])};object-position:${t.flip && t.box[4] === 'tr' ? 'left top' : AL[t.box[4]]}">` : '';
const len = (s, a, b) => s.length > b ? ' xlong' : s.length > a ? ' long' : '', unit = t => `${tx(t.big)}${t.unit ? `<small>${t.unit}</small>` : ''}`;
const bigCd = (c, key) => `<div class="cd" data-dig="${key}" data-to="${c}"></div>`, lab = t => `<span class="lbl">${tx(t)}</span>`, tone = t => t ? ` tone-${t}` : '';

/* ---------- une fonction par genre de tuile ---------- */
const TILE = {
  hero(t) {
    const n = t.w === 6 ? 'hero6' : 'hero' + t.w, ttl = t.title ? `<h1 class="ttl${len(t.title, t.line ? 16 : t.w === 6 ? 13 : 99, 99)}">${tx(t.title)}</h1>` : '';
    if (t.pos === 'low') return ['low', `<div><p class="top">${tx(t.top)}</p>${ttl}<p>${tx(t.body)}</p></div><img src="img/${t.img}.webp" alt="">`];
    if (t.line) return [n, `${pic(t)}<div class="line"><span class="badge">${t.line}</span><div><p class="lbl">${tx(t.top)}</p>${ttl}</div></div>`];
    const fx = t.fx && S.fx ? '<canvas data-keep data-fx="feu" aria-hidden="true"></canvas>' : '', hd = `<p class="top">${tx(t.top)}</p>`;
    if (t.pos === 'side') return [n, `${pic(t)}${hd}<div>${ttl}</div>`];
    return [n + (t.pos === 'half' ? ' half' : '') + (t.fx && C.now >= -10 && C.now < 0 ? ' mapping' : ''), `${fx}${pic(t)}<div>${hd}${ttl}${t.count ? bigCd(t.count.to, 'h') : ''}${t.sub ? `<p class="top" style="margin-top:5px">${tx(t.sub)}</p>` : ''}</div>`];
  },
  map(t) { return ['', '', `data-map${t.mini ? '="mini"' : ''}`]; },
  turn(t) { return ['', `${pic(t)}<div class="big${t.big.length > 5 || !t.big ? ' long' : ''}">${unit(t)}</div><div>${t.top ? `<p class="top">${tx(t.top)}</p>` : ''}<h1 class="ttl${len(t.title, 24, 99)}">${tx(t.title)}</h1></div>`]; },
  stat(t) {
    const n = `<div class="n${(t.w === 2 && /[a-zà-ÿ]{4}/i.test(t.big) ? (t.big.length > 7 ? ' xlong' : ' long') : len(t.big + (t.unit ? '  ' : ''), t.w === 2 ? 6 : 14, t.w === 2 ? 8 : 99))}">${unit(t)}</div>`;
    if (t.num) return ['num', `<div class="big">${unit(t)}</div>${lab(t.sub)}`]; if (t.tall) return ['tall', `${pic(t)}${n}${lab(t.top)}`];
    return ['', `${pic(t)}${t.sub !== undefined && t.top ? `<div>${lab(t.top)}${n}</div>` : (t.top ? lab(t.top) : '') + n}${t.sub ? `<span class="lbl${tone(t.tone)}">${tx(t.sub)}</span>` : ''}${t.p != null ? `<div class="track"><i style="width:${pc(t.p)}"></i></div>` : ''}`];
  },
  level(t) { return ['', `${pic(t)}${lab(t.top)}<b class="lv${tone(TONE[t.level.n])}">${t.level.t}</b>`]; },
  count(t) { return [t.small ? 'sm' : '', `${bigCd(t.to, 'c')}<span class="lbl">${tx(t.label.charAt(0).toUpperCase() + t.label.slice(1))}${t.at ? ` à ${t.at}` : ''}</span>`]; },
  stops(t) { return ['', `<div class="hd">${lab(t.left > 1 ? 'Prochain arrêt' : 'Descendez au prochain')}${t.left > 1 ? lab('Descente à ' + t.dest) : ''}</div><b>${tx(t.title)}</b><div class="dots"><u style="width:${pc(Math.min(1, t.p != null ? t.p : (t.total - t.left) / t.total))}"></u>${Array.from({ length: t.total + 1 }, (_, i) => `<i class="${i <= t.total - t.left ? 'on' : ''}"></i>`).join('')}</div>`]; },
  trains(t) { return ['w' + t.w, `<div class="hd"><span class="badge s b${t.line}">${t.line}</span><span>${tx(t.title)}</span><em class="${t.rt ? 'rt' : ''}"><i></i>${t.rt ? 'En direct' : 'Prévu'}</em></div>${t.list.length ? `<ul>${t.list.map(x => `<li><b${x.w < 1 ? ' class="q"' : ''}>${x.w < 1 ? 'À quai' : x.w < 60 ? x.w + '<small>min</small>' : x.t}</b>${x.w < 60 ? x.t : 'prévu'}</li>`).join('')}</ul>` : '<span class="lbl">Plus de départ prévu ici.</span>'}`]; },
  acts(t) { return ['', `${act$(t.main.a, 'go', tx(t.main.t))}${t.map ? `<button type="button" class="c-dark" data-act="map" aria-label="Voir la carte">${svg(ICON.carte)}</button>` : ''}${t.plans ? `<a class="c-dark" href="${mapsURL(t.plans)}" target="_blank" rel="noopener" aria-label="Ouvrir dans Plans">${svg(ICON.aller)}</a>` : ''}${t.cone ? '<button type="button" class="c-dark" data-act="trouble" aria-label="Un imprévu ?"><img src="img/cone.webp" alt=""></button>' : ''}`]; },
  text(t) { return ['', `${t.top ? lab(t.top) : ''}${t.title ? `<div><h2 class="ttl">${tx(t.title)}</h2>${t.sub ? `<p class="sub">${tx(t.sub)}</p>` : ''}</div>` : ''}${t.body ? `<p class="b">${tx(t.body)}</p>` : ''}`]; },
  pic(t) { return ['', pic(t)]; },
  warn(t) { return ['', `<p class="warn">${tx(t.body)}</p>`]; },
  btn(t) { return ['=btn' + (t.xl ? ' xl' : ''), tx(t.t)]; },
  pick(t) { return ['', `${pic(t)}<span>${tx(t.title)}</span>${t.sub ? lab(t.sub) : ''}`]; },
  photo(t) { return ['', `${pic(t)}<h2>${tx(t.title)}</h2><p>${tx(t.body)}</p>${t.btn ? act$(t.a, 'b2n', tx(t.btn)) : ''}`]; },
  timeline(t) { return ['sec', `<h2>${t.title}${t.note ? `<em class="tone-${t.tone}">${tx(t.note)}</em>` : ''}</h2>${t.sub ? `<p>${tx(t.sub)}</p>` : ''}<ol class="tl">${t.steps.map(x => `<li class="${x.state}" style="--c:${x.c}"><b>${x.at}</b><i></i><span>${tx(x.t)}${x.drift ? `<em class="${x.drift > 0 ? 'late' : ''}">${x.drift > 0 ? '+' : '−'}${dur(Math.abs(x.drift))}</em>` : ''}${x.note ? `<small>${tx(x.note)}</small>` : ''}</span></li>`).join('')}</ol>`]; },
  list(t) { return ['sec', `<h2>${t.title}</h2>${t.items.map(x => `<details data-k="${x.id}" ${S.open[x.id] ? 'open' : ''}><summary class="${x.line ? '' : 'nol'}">${x.line ? `<span class="badge s b${x.line}">${x.line}</span>` : ''}<span>${tx(x.t)}</span>${x.n ? sq(x.n) : '<span></span>'}<span class="v">${tx(x.v)}</span></summary><div class="in"><p>${tx(x.body)}</p>${x.a ? act$(x.a, 'btn', x.a[0] === 'o' ? 'Elle est ouverte, la rétablir' : 'Voir sur la carte') : ''}${x.rep ? repHTML(x.rep, 'Vous y êtes ? Signalez l\'affluence.') : ''}</div></details>`).join('')}`]; },
  steps(t) { return ['sec', `<h2>${t.title}</h2><ol class="st">${t.items.map(x => `<li><b>${x.at}</b><span>${tx(x.t)}</span></li>`).join('')}</ol>`]; },
  facts(t) { return ['sec', `<h2>${t.title}</h2><ul class="fa">${t.items.map(x => `<li><b>${tx(x.t)}</b>${tx(x.body)}</li>`).join('')}</ul>`]; },
  bar(t) { return ['', `<div class="hd"><b>${tx(t.title)}</b><span>${tx(t.note)}</span></div><div class="pp" aria-hidden="true">${t.parts.map(p => `<i class="p-${p.c}" style="flex:${p.m}"></i>`).join('')}</div><div class="lg2">${t.parts.map(p => `<span><i class="p-${p.c}"></i>${p.t}</span>`).join('')}</div>`]; },
  mode(t) { return ['', [['calme', 'Moins de monde'], ['rapide', 'Plus rapide']].map(m => `<button type="button" data-mode="${m[0]}" aria-pressed="${t.value === m[0]}">${m[1]}</button>`).join('')]; },
  report(t) { return ['', repHTML(t.id, t.label)]; },
  tels(t) { return ['', t.items.map(x => `<a href="tel:${x.t}"><b>${x.t}</b>${x.body}</a>`).join('')]; },
  sources() { return ['=src', `<p>Métros : <a href="https://transitous.org/sources" target="_blank" rel="noopener">Transitous</a> et Île-de-France Mobilités. Fermetures : RATP, Préfecture de police, Mairie du 8e. Carte : <a href="https://openfreemap.org" target="_blank" rel="noopener">OpenFreeMap</a>, © OpenMapTiles, © OpenStreetMap. Zone de contrôle tracée approximativement.</p><p>App gratuite et non commerciale, <a href="https://github.com/icheru-off/notre31" target="_blank" rel="noopener">code source</a> sous <a href="LICENSE" target="_blank" rel="noopener">licence MIT</a>. Contact : <a href="https://fixit-service.fr" target="_blank" rel="noopener">fixit-service.fr</a>.</p>`]; },
};
const TONE = ['', 'mint', 'amber', 'orange', 'coral'], BIG = new Set(['hero', 'turn', 'count', 'stops', 'trains', 'timeline', 'list', 'steps', 'facts', 'photo', 'warn', 'pic', 'map', 'tels', 'bar']);
function tileHTML(t, i) {
  const [cls, inner, extra] = TILE[t.k](t), st = `style="grid-column:span ${t.w};--i:${i}"`, c = t.c ? ' c-' + t.c : '';
  if (t.k === 'acts') return `<div class="actrow">${inner}</div>`; if (t.k === 'sources') return `<div class="src">${inner}</div>`;
  if (t.k === 'btn') return act$(t.a, cls.slice(1) + c, inner, st);
  const k = `tile ${t.k}${t.k === 'text' && t.title || t.tall || t.num || BIG.has(t.k) ? ' lg' : ''}${c}${cls ? ' ' + cls : ''}`;
  if (t.a && (t.k === 'pick' || t.k === 'photo' && !t.btn)) return act$(t.a, k, inner, st);
  return `<section class="${k}" ${st} ${extra || ''}>${inner}</section>`;
}

/* ---------- affichage ---------- */
const wide = matchMedia('(min-width:700px)'); let lastHTML = '', lastKey = ''; const digs = {};
function options() {
  const l = E.live(), geo = S.geo === 'on' ? 'Active, précision ' + Math.round(C.acc) + ' m' : S.geo === 'no' ? 'Refusée. Réglages, Safari, Position, puis « Autoriser ».' : S.geo === 'err' ? 'Introuvable pour l\'instant, l\'app utilise l\'endroit prévu.' : 'Inactive';
  return { home: !!C.home, status: [['Position', geo], ['Vitesse de marche', C.speed ? (C.speed * .06).toFixed(1).replace('.', ',') + ' km/h, mesurée' : '4,4 km/h, puis la vôtre dès que vous marchez'], ['Métros', l ? 'En direct, mis à jour à ' + new Date(l.at * 1000).toLocaleTimeString('fr-FR', { hour: '2-digit', minute: '2-digit', timeZone: 'Europe/Paris' }) : 'Horaires prévus du 31'], ['Sans réseau', S.tiles >= 1 ? 'Tout est enregistré, carte comprise' : S.tiles > 0 ? 'Enregistrement ' + Math.round(S.tiles * 100) + ' %' : 'Gardez l\'app ouverte un instant en Wi-Fi']],
    buttons: [S.geo !== 'on' && S.geo !== 'test' ? ['Activer ma position', 'geo', 'white'] : null, [C.preview ? 'Quitter l\'aperçu' : 'Essayer l\'app à une autre heure', 'prev31'], ['Animations : ' + (S.fx ? 'activées' : 'coupées, batterie préservée'), 'fx']].filter(Boolean) };
}
function viewHTML() {
  let rows = B.rows(S.tab, S.tab === 'now' ? S.pop : null, options()), i = 0;
  if (wide.matches) rows = rows.map(r => { const t = r.t.filter(x => x.k !== 'map'); if (t.length && t.length < r.t.length) t[0] = { ...t[0], w: 6 }; return { ...r, t }; }).filter(r => r.t.length); // la carte est déjà à droite
  const h = rows.map(r => `<div class="row${r.h === 'hero' ? ' hero' : ''}${r.t[0].k === 'acts' ? ' acts' : ''}"${r.h > 0 && r.t[0].k !== 'acts' ? ` style="--h:${r.h}"` : ''}>${r.t.map(t => tileHTML(t, i++)).join('')}</div>`);
  const a = rows.findIndex(r => r.h === 'hero'); if (a < 0) return h.join(''); let z = a; while (z < rows.length && rows[z].f) z++;
  return `<div class="fold">${h.slice(0, z).join('')}</div>${h.slice(z).join('')}`;
}
/* ne touche que ce qui a changé : ni image qui clignote, ni bouton qui perd le doigt */
function morph(a, b) {
  if (a.nodeType !== b.nodeType || a.nodeName !== b.nodeName) return a.replaceWith(b); if (a.nodeType === 3) { if (a.data !== b.data) a.data = b.data; return; } if (a.nodeType !== 1) return;
  for (const { name, value } of [...b.attributes]) if (a.getAttribute(name) !== value) { if (name === 'src') return a.replaceWith(b); a.setAttribute(name, value); }
  for (const { name } of [...a.attributes]) if (!b.hasAttribute(name)) a.removeAttribute(name);
  if (a.dataset.keep !== undefined || a.dataset.dig) return; const x = [...a.childNodes], y = [...b.childNodes]; y.forEach((n, i) => { if (x[i]) morph(x[i], n); else a.append(n); }); x.slice(y.length).forEach(n => n.remove());
}
function render() {
  sync(); if (C.guide && !C.preview) step(); const v = $('#view'), p = $('#panel'), key = S.tab + '|' + (S.tab === 'now' ? E.leg() + (C.guide || C.preview ? 'g' : '') + (S.pop ? 'p' + (S.pop.title || '') : '') : '') + (wide.matches ? 'w' : ''), html = viewHTML(), fresh = key !== lastKey; prevBar();
  if (html !== lastHTML || fresh) {
    lastHTML = html; const t = document.createElement('div'); t.innerHTML = html;
    if (fresh) { v.replaceChildren(...t.childNodes); v.classList.remove('enter'); void v.offsetWidth; v.classList.add('enter'); clearTimeout(v._t); v._t = setTimeout(() => v.classList.remove('enter'), 1300); } else morph(v, Object.assign(t, { id: 'view', className: v.className }));
  }
  if (fresh && (fkey[0] === 'f' || fkey === 'libre')) { fkey = ''; big(false); } lastKey = key; layout(); roll(); fireworks(); $$('#tabs button').forEach(b => b.setAttribute('aria-current', b.dataset.tab === S.tab)); pill(); drawMap();
}
let mapSize = '';
function layout() {                                                  // la vraie carte vient se poser sur sa tuile
  const p = $('#panel'), v = $('#view'), f = $('.fold', v), m = $('#mapbox'), t = $('[data-map]', v), top = v.offsetTop, H = p.clientHeight; if (f) f.style.setProperty('--fold', Math.max(0, H - top - 34) + 'px');
  m.classList.toggle('on', !!t); m.classList.toggle('mini', !!t && t.dataset.map === 'mini' && !S.big && !wide.matches);
  if (t) { const a = t.getBoundingClientRect(), b = p.getBoundingClientRect(); Object.assign(m.style, { left: a.left - b.left + 'px', top: a.top - b.top + p.scrollTop + 'px', width: a.width + 'px', height: a.height + 'px' }); } else if (!m.style.width) Object.assign(m.style, { width: '366px', height: '330px' });
  const r = m.offsetWidth + 'x' + m.offsetHeight; if (r !== mapSize) { mapSize = r; if (map) { map.resize(); if (!held('x')) fkey = ''; } }
}
function big(on) { if (!!S.big === on) return; S.big = on; if (!on) S.focus = null; $('#app').classList.toggle('big', on); $('#btnBig').setAttribute('aria-label', on ? 'Fermer la carte' : 'Agrandir la carte'); layout(); }
function fireworks() { const c = $('canvas[data-fx]', $('#view')); if (!c || !window.FX) return; const ph = !C.guide && !C.preview || C.now < -10 ? 'attente' : C.now < 0 ? 'mapping' : C.now < 11 ? 'feu' : 'calme'; if (!c._s) c._s = FX.tile(c, ph); c._s.phase = ph; }
function roll() {                                                    // chiffres qui basculent un par un
  for (const e of $$('[data-dig]')) {
    const t = countTxt(+e.dataset.to - C.now), k = e.dataset.dig, o = digs[k] || ''; if (e._t === t) continue; e._t = t; e.classList.toggle('h', t.length > 5);
    e.innerHTML = [...t].map((c, i) => `<span${!calm.matches && !S.play && o.length === t.length && o[i] !== c ? ' class="r"' : ''}>${c === ' ' ? '&nbsp;' : c}</span>`).join(''); digs[k] = t;
  }
}
function prevBar() {                                                 // l'aperçu : l'heure se règle au doigt, sur les couleurs de la soirée
  const e = $('#preview'); e.hidden = !C.preview; if (!C.preview) { S.play = false; return; }
  if (!e.firstChild) {
    const w = E.SPAN[1] - E.SPAN[0]; e.innerHTML = `<p><b></b><span></span></p><button type="button" data-act="play"></button><div class="rl"><div class="seg" aria-hidden="true">${E.RIBBON.map(x => `<i style="flex:${((x.b - x.a) / w).toFixed(4)};background:${x.c}"></i>`).join('')}</div><div class="th" aria-hidden="true"></div><input type="range" min="-300" max="110" step="1" aria-label="Heure simulée"></div>`;
    $('input', e).addEventListener('input', ev => { S.off = +ev.target.value; S.play = false; C.guide = null; S.pop = null; render(); });
  }
  const j = Math.ceil((E.MIDNIGHT - 86400 - Date.now() / 1000) / 86400), pt = isNight() ? 'Aperçu d\'une autre heure' : j === 1 ? 'Aperçu, en direct demain' : j > 1 ? `Aperçu, en direct dans ${j} jours` : 'Aperçu, en direct dès 17 h', set = (n, t) => { if (n.textContent !== t) n.textContent = t; }; set($('b', e), hm(S.off)); set($('span', e), pt);
  const b = $('button', e); if (b._p !== S.play) { b._p = S.play; b.innerHTML = svg(S.play ? '<path d="M7 4.500h3.500v15H7zM13.5 4.500H17v15h-3.500z"/>' : '<path d="M8 4.500v15L20 12z"/>'); b.setAttribute('aria-label', S.play ? 'Pause' : 'Jouer la soirée'); }
  const i = E.IX[E.leg()], inp = $('input', e), v = String(Math.round(S.off)); $$('.seg i', e).forEach((s, n) => s.classList.toggle('p', n <= i)); $('.th', e).style.left = (E.ribbonAt() * 100).toFixed(2) + '%'; if (inp.value !== v) inp.value = v; inp.setAttribute('aria-valuetext', hm(S.off));
}
function pill() {
  const p = $('#pill'), l = E.live(), st = C.preview ? ['plan', 'Horaires prévus'] : !navigator.onLine ? ['off', 'Sans réseau, tout fonctionne'] : l ? ['live', 'Métros en direct'] : ['plan', 'Horaires prévus'];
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
  else if (a === 'map') { big(true); fkey = ''; drawMap(); }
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
  const cls = (...a) => ['in', ['get', 'class'], ['literal', a]], label = { 'text-color': '#E3E5EC', 'text-halo-color': '#14151B', 'text-halo-width': 1.7 };
  const line = (id, f, c, w, x = {}) => ({ id, type: 'line', source: 'v', 'source-layer': 'transportation', filter: f, layout: { 'line-cap': 'round', 'line-join': 'round' }, paint: { 'line-color': c, 'line-width': ['interpolate', ['exponential', 1.6], ['zoom'], 11, w[0], 14, w[1], 17, w[2]], ...x } });
  try {
    map = new maplibregl.Map({
      container: 'map', center: [2.2975, 48.8703], zoom: 13.6, minZoom: 10, maxZoom: 18, maxPitch: 62, maxBounds: [[2.20, 48.78], [2.47, 48.93]], attributionControl: false, dragRotate: false, pitchWithRotate: false, touchPitch: false, fadeDuration: 0,
      style: {
        version: 8, glyphs: BASE + 'map/fonts/{fontstack}/{range}.pbf', light: { anchor: 'viewport', color: '#E4E6F0', intensity: .3, position: [1.2, 210, 40] },
        sources: { v: { type: 'vector', tiles: [BASE + 'map/tiles/{z}/{x}/{y}.pbf'], minzoom: 9, maxzoom: 14, bounds: [2.235, 48.805, 2.435, 48.91] } },
        layers: [
          { id: 'bg', type: 'background', paint: { 'background-color': '#1B1C24' } },
          { id: 'park', type: 'fill', source: 'v', 'source-layer': 'landcover', filter: cls('wood', 'grass'), paint: { 'fill-color': '#1B3A2E' } },
          { id: 'park2', type: 'fill', source: 'v', 'source-layer': 'park', paint: { 'fill-color': '#1B3A2E', 'fill-opacity': .7 } },
          { id: 'water', type: 'fill', source: 'v', 'source-layer': 'water', paint: { 'fill-color': '#173A63' } },
          line('r4', cls('path'), '#3A3C48', [0, .5, 3], { 'line-dasharray': [1.5, 1.5] }), line('r3', cls('service', 'track'), '#2F313C', [0, .6, 5]), line('r2', cls('minor', 'pedestrian', 'busway'), '#3D404D', [.3, 1.6, 11]), line('r1', cls('tertiary', 'secondary'), '#4B4E5E', [.7, 2.8, 16]), line('r0', cls('primary', 'trunk', 'motorway'), '#5B5F71', [1.1, 3.8, 20]),
          { id: 'bld', type: 'fill-extrusion', source: 'v', 'source-layer': 'building', minzoom: 14, paint: { 'fill-extrusion-color': ['interpolate', ['linear'], ['coalesce', ['get', 'render_height'], 8], 0, '#262833', 25, '#30323F', 60, '#43465A'], 'fill-extrusion-height': ['interpolate', ['linear'], ['zoom'], 14.4, 0, 15.6, ['coalesce', ['get', 'render_height'], 8]], 'fill-extrusion-opacity': .82 } },
          { id: 'names', type: 'symbol', source: 'v', 'source-layer': 'transportation_name', minzoom: 14.3, layout: { 'symbol-placement': 'line', 'text-field': ['get', 'name'], 'text-font': ['Noto-Sans-Regular'], 'text-size': ['interpolate', ['linear'], ['zoom'], 14.3, 10.5, 17, 14], 'symbol-spacing': 320 }, paint: label },
          { id: 'places', type: 'symbol', source: 'v', 'source-layer': 'place', maxzoom: 14.3, filter: ['!', ['in', 'Arrondissement', ['get', 'name']]], layout: { 'text-field': ['get', 'name'], 'text-font': ['Noto-Sans-Bold'], 'text-size': 12 }, paint: { ...label, 'text-color': '#A9ADBC' } },
        ],
      },
    });
  } catch { return mapFail(); }
  map.touchZoomRotate.disableRotation();
  map.on('load', () => {
    const add = (id, data, layers) => { map.addSource(id, { type: 'geojson', data }); layers.forEach(l => map.addLayer({ ...l, source: id }, id === 'route' ? 'names' : 'bld')); }, rj = { 'line-cap': 'round', 'line-join': 'round' };
    add('zone', G('Polygon', [D.zone]), [{ id: 'zoneF', type: 'fill', paint: { 'fill-color': '#FF7A1A', 'fill-opacity': .13 } }, { id: 'zoneL', type: 'line', paint: { 'line-color': '#FF7A1A', 'line-width': 2.2, 'line-dasharray': [2, 2] } }]);
    add('metro', FC([]), [{ id: 'metroL', type: 'line', layout: rj, paint: { 'line-color': ['get', 'c'], 'line-width': ['interpolate', ['linear'], ['zoom'], 11, 2, 16, 4.5], 'line-opacity': .85 } }]);
    add('route', FC([]), [{ id: 'routeC', type: 'line', layout: rj, paint: { 'line-color': '#2B5CFF', 'line-width': 12.5 } }, { id: 'routeL', type: 'line', layout: rj, paint: { 'line-color': '#FFFFFF', 'line-width': 6.5 } }]);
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
const lb = t => `<span class="lb">${esc(t)}</span>`, goal = (ic, t) => `<div class="dot">${svg(ICON[ic])}</div>${lb(t)}`, stn = (l, t) => `<div class="dot" style="background:${LCOL[l]};color:${LTXT[l]}">${l}</div>${t ? lb(t) : ''}`;
function mk(key, p, cls, inner, cb) {
  let m = marks[key]; if (!m) { const e = document.createElement('div'); m = marks[key] = { e, m: new maplibregl.Marker({ element: e, anchor: 'center' }).setLngLat([p[1], p[0]]).addTo(map), h: '', k: [], at: '' }; e.addEventListener('click', ev => { ev.stopPropagation(); if (m.cb) m.cb(); }); }
  m.cb = cb; m.used = true; if (m.at !== p.join()) { m.at = p.join(); m.m.setLngLat([p[1], p[0]]); }
  if (m.h !== cls + inner) { m.h = cls + inner; m.e.classList.remove(...m.k); m.k = ('mk ' + cls).split(' '); m.e.classList.add(...m.k); m.e.innerHTML = inner; }
}
const bear = (a, b) => (Math.atan2((b[1] - a[1]) * .658, b[0] - a[0]) * 180 / Math.PI + 360) % 360;
const held = k => k[0] !== 'f' && (fkey[0] === 'f' || fkey === 'libre');                // vue choisie à la main : on n'y touche pas
function cam(key, o, d = 900) { if (!map || key === fkey || held(key)) return; fkey = key; map.easeTo({ ...o, duration: calm.matches ? 0 : d }); }
function fit(pts, key, o = {}) { if (!map || key === fkey || held(key)) return; const b = new maplibregl.LngLatBounds(); pts.filter(Boolean).forEach(p => b.extend([p[1], p[0]])); const mn = $('#mapbox').classList.contains('mini'), c = map.cameraForBounds(b, { padding: mn ? 30 : { top: 62, bottom: 34, left: 40, right: 86 }, maxZoom: o.z || 16, bearing: o.b || 0 }); if (c) cam(key, { center: c.center, zoom: c.zoom, pitch: o.p || 0, bearing: o.b || 0 }); }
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
  if (fkey === 'fme' && real && !map.isMoving() && dist([map.getCenter().lat, map.getCenter().lng], C.pos) > 10) map.easeTo({ center: [C.pos[1], C.pos[0]], duration: calm.matches ? 0 : 700 });
  mk('arc', P.arc, 'goal arc', goal('arc', 'Arc')); fxs.crowd = E.avenue(C.now); fxs.fire = C.now >= 0 && C.now < 10;
  if (S.tab === 'now' || S.tab === 'info') {
    const v = E.view(), id = v.id, tg = v.target;
    if (E.IX[id] <= E.IX.go) mk('resto', P.resto, 'goal resto', goal('table', 'Mr Zhang'));
    if (['rdv', 'm11', 'corr'].includes(id)) { mk('j', P.jourdain, 'st', stn(11, 'Jourdain')); mk('b', P.belleville, 'st', stn(2, 'Belleville')); }
    if (id === 'go' || id === 'gate') mk('gate', id === 'gate' && tg ? tg : P.controle, 'goal gate', goal('controle', 'Contrôle'));
    if (id === 'place') mk('best', v.spot.p, 'goal arc', goal('drapeau', v.spot.n)); if (id === 'show' || id === 'back') mk('out', P.sortie, 'goal', goal('sortie', 'Sortie'));
    if (id === 'back' && v.station) mk('st', v.station.p, 'st best', stn(v.station.line, v.station.n));
    if (id === 'metro' || id === 'change') { mk('nat', P.nation, 'st', stn(1, 'Nation')); if (id === 'change') mk('pv', P.vincennes, 'st', stn(1, 'Porte de Vincennes')); }
    if (id === 'home' && C.home) mk('home', C.home, 'goal', goal('maison', 'Maison'));
    route(v.route); metro({ rdv: ['11c', '2d'], m11: ['11c', '2d'], corr: ['11c', '2d'], m2: ['2d'], back: [KEYS[v.station ? v.station.line : 2]], metro: [KEYS[v.line || 2]], change: ['1v'], home: ['1v'] }[id] || []);
    if (v.turn && v.route && (id === 'go' || id === 'back')) {       // vue 3D orientée dans le sens de la marche
      const g = D.routes[v.route].g, a = E.along(g, p), on = a.off < 140, at = u => E.alongAt(g, Math.min(1, (a.cum + u) / a.total)); chase('g' + id, on ? at(46) : p, { zoom: 16.55, pitch: 56, bearing: on && a.total - a.cum > 30 ? bear(p, at(95)) : map.getBearing() }, 12);
    } else if (id === 'm2' || id === 'metro') chase('g' + id, p, { zoom: 13.1, pitch: 0, bearing: 0 }, 260);
    else if (id === 'resto') cam('resto', { center: [2.2902, 48.8712], zoom: 14.7, pitch: 48, bearing: 62 }, 1400);
    else if (id === 'show') cam('show', { center: [2.2986, 48.87255], zoom: 15.2, pitch: 60, bearing: -66 }, 1600);
    else if (id === 'gate') fit([tg || P.controle, P.arc], id + (tg || '').toString(), { p: 45, b: -25 }); else if (id === 'place') fit([P.arc, v.spot.p], id + v.spot.id, { p: 50, b: -66 });
    else if (id === 'change' || id === 'home') fit([id === 'home' && C.home ? C.home : P.nation, P.vincennes], id); else fit([P.jourdain, P.belleville], 'rdv');
  } else if (S.tab === 'spot') {
    const o = E.spotOptions(), a = o[0]; o.forEach((x, i) => mk(x.id, x.p, 'st sp' + (i ? '' : ' best'), `<div class="dot" style="background:${COL[x.c.n]};color:#0A0A10">${i ? '' : svg(ICON.drapeau)}</div>${i && S.focus !== x.id ? '' : lb(x.n)}`, () => focus(x.id)));
    if (!a.out && !a.inside) mk('ent', a.ep, 'goal gate', goal('controle', 'Entrée')); route(dist(p, P.resto) < 350 ? (a.out ? 'foch' : 'aller') : null); metro([]); fit([P.arc, E.SPOTS['s-montaigne'].p, P.foch], 'spot', { p: 38, b: -20 });
  } else {
    const h = E.homeOptions(), a = h.list[0]; h.list.forEach((o, i) => mk(o.id, o.p, 'st' + (i ? '' : ' best'), stn(o.line, i && S.focus !== o.id ? '' : o.n), () => focus(o.id))); h.shut.forEach(o => mk(o.id, o.p, 'st shut', `<div class="dot">${svg(ICON.croix)}</div>`, () => focus(o.id)));
    route(a && a.trace && dist(p, P.sortie) < 700 ? a.trace : null); metro([...new Set(h.list.slice(0, 4).map(o => KEYS[o.line]))]); if (a) fit([p, a.p, P.arc], 'home-' + a.id);
  }
  for (const k of Object.keys(marks)) if (!marks[k].used) { marks[k].m.remove(); delete marks[k]; }
}
function focus(k) {
  const x = E.STATIONS[k] || E.SPOTS[k] || E.homeOptions().list.find(y => y.id === k); if (x) { S.focus = k; big(!wide.matches); cam('f' + k + Date.now(), { center: [x.p[1], x.p[0]], zoom: 16.3, pitch: 50, bearing: 0 }, 1100); drawMap(); }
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
  if (d.tab) { S.tab = d.tab; S.pop = null; fkey = ''; big(false); $('#panel').scrollTop = 0; render(); refresh(); } else if (d.focus) focus(d.focus); else if (d.act) act(d.act);
  else if (d.tr) { S.pop = E.trouble(d.tr); fkey = ''; save(); $('#panel').scrollTop = 0; render(); } else if (d.rep) report(d.rep, +d.lv); else if (d.mode) { C.mode = d.mode; store.set('mode', d.mode); fkey = ''; render(); }
});
document.addEventListener('toggle', e => { if (e.target.dataset && e.target.dataset.k) S.open[e.target.dataset.k] = e.target.open; }, true);
$('#btnBig').addEventListener('click', () => { big(!S.big); fkey = ''; drawMap(); });
$('#btnMe').addEventListener('click', () => {                        // un appui : sur vous. Un deuxième : retour au trajet
  if (S.geo !== 'on' && S.geo !== 'test') { watch = null; geoStart(); return toast(S.geo === 'no' ? 'Position refusée : autorisez-la dans Réglages, Safari.' : 'Recherche de votre position'); }
  if (!map || !E.inParis()) return toast('Vous êtes loin de Paris pour l\'instant.');
  if (fkey === 'fme') { fkey = ''; drawMap(); toast('Vue du trajet'); } else { cam('fme', { center: [C.pos[1], C.pos[0]], zoom: 16.3, pitch: 0, bearing: 0 }, 800); toast(`Vous êtes ici, à ${Math.max(5, Math.round(C.acc || 10))} m près`); }
});
addEventListener('online', () => { nextAt = 0; refresh(true); Object.keys(S.mine).forEach(sendRep); render(); }); addEventListener('offline', () => render());
document.addEventListener('visibilitychange', () => { if (document.hidden) { geoStop(); save(); } else { if (store.get('geo', 0) && S.geo !== 'no') geoStart(); nextAt = 0; if (C.guide) lock(); render(); refresh(true); if (map) map.resize(); } });
addEventListener('resize', () => { mapSize = ''; render(); });
addEventListener('pagehide', save);
function enter(g) { store.set('seen', 1); const w = $('#welcome'); w.classList.add('bye'); setTimeout(() => { w.hidden = true;  }, calm.matches ? 0 : 520); if (g) geoStart(); }
$('#wGo').addEventListener('click', () => enter(true)); $('#wSkip').addEventListener('click', () => enter(false));

/* ---------- démarrage ---------- */
if (!isNight() && S.off === null) S.off = -130; if (S.off === null) restore();
if (!store.get('seen', 0) && !q.has('t')) { $('#welcome').hidden = false; if (window.FX) FX.tile($('#welcome canvas'), 'feu', $('.w-hero')); } else if (store.get('geo', 0)) geoStart();
sync(); initMap(); render(); refresh(true); if (C.guide) lock();
let was = isNight(); setInterval(() => { if (document.hidden) return; const n = isNight(); if (n && !was) { S.off = null; restore(); fkey = ''; render(); } was = n; if (S.off === null) { sync(); roll(); } }, 1000);
setInterval(() => { if (!document.hidden && !S.play) { geoCheck(); render(); refresh(); } }, 5000);
if ('serviceWorker' in navigator && (location.protocol === 'https:' || /^(127\.0\.0\.1|localhost)$/.test(location.hostname))) { const w = navigator.serviceWorker; w.register('sw.js').catch(() => {}); w.addEventListener('message', e => { if (e.data && e.data.tiles !== undefined) { S.tiles = e.data.tiles; if (S.tab === 'info') render(); } }); w.ready.then(r => { if (r.active) r.active.postMessage('cache'); }).catch(() => {}); }
window.N31 = { S, E, C, D, render, refresh, act, get map() { return map; }, get fkey() { return fkey; } };
})();
