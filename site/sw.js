/* Garde l'app et la carte sur le téléphone pour fonctionner sans réseau. */
const V = 'n31-f5dfc566';
const CORE = ['./', 'index.html', 'app.css', 'app.js', 'engine.js', 'bento.js', 'fx.js', 'data.js', 'manifest.webmanifest', 'lib/maplibre-gl.js', 'lib/maplibre-gl.css', 'lib/geist.woff2', 'img/arc.webp', 'img/bol.webp', 'img/cone.webp', 'img/coupes.webp', 'img/fleche-demi.webp', 'img/fleche-droite.webp', 'img/fleche-legere.webp', 'img/fleche-tout.webp', 'img/foule.webp', 'img/immeuble.webp', 'img/metro.webp', 'img/phones.webp', 'img/portique.webp', 'img/repere.webp', 'icons/icon-180.png', 'icons/icon-192.png', 'icons/icon-512.png'];
const MAP = ["map/tiles/9/259/176.pbf", "map/tiles/10/518/352.pbf", "map/tiles/11/1036/704.pbf", "map/tiles/11/1036/705.pbf", "map/tiles/11/1037/704.pbf", "map/tiles/11/1037/705.pbf", "map/tiles/12/2073/1408.pbf", "map/tiles/12/2073/1409.pbf", "map/tiles/12/2073/1410.pbf", "map/tiles/12/2074/1408.pbf", "map/tiles/12/2074/1409.pbf", "map/tiles/12/2074/1410.pbf", "map/tiles/12/2075/1408.pbf", "map/tiles/12/2075/1409.pbf", "map/tiles/12/2075/1410.pbf", "map/tiles/13/4146/2816.pbf", "map/tiles/13/4146/2817.pbf", "map/tiles/13/4146/2818.pbf", "map/tiles/13/4146/2819.pbf", "map/tiles/13/4146/2820.pbf", "map/tiles/13/4147/2816.pbf", "map/tiles/13/4147/2817.pbf", "map/tiles/13/4147/2818.pbf", "map/tiles/13/4147/2819.pbf", "map/tiles/13/4147/2820.pbf", "map/tiles/13/4148/2816.pbf", "map/tiles/13/4148/2817.pbf", "map/tiles/13/4148/2818.pbf", "map/tiles/13/4148/2819.pbf", "map/tiles/13/4148/2820.pbf", "map/tiles/13/4149/2816.pbf", "map/tiles/13/4149/2817.pbf", "map/tiles/13/4149/2818.pbf", "map/tiles/13/4149/2819.pbf", "map/tiles/13/4149/2820.pbf", "map/tiles/13/4150/2816.pbf", "map/tiles/13/4150/2817.pbf", "map/tiles/13/4150/2818.pbf", "map/tiles/13/4150/2819.pbf", "map/tiles/13/4150/2820.pbf", "map/tiles/13/4151/2816.pbf", "map/tiles/13/4151/2817.pbf", "map/tiles/13/4151/2818.pbf", "map/tiles/13/4151/2819.pbf", "map/tiles/13/4151/2820.pbf", "map/tiles/14/8294/5634.pbf", "map/tiles/14/8294/5635.pbf", "map/tiles/14/8294/5636.pbf", "map/tiles/14/8295/5634.pbf", "map/tiles/14/8295/5635.pbf", "map/tiles/14/8295/5636.pbf", "map/tiles/14/8296/5634.pbf", "map/tiles/14/8296/5635.pbf", "map/tiles/14/8296/5636.pbf", "map/tiles/14/8297/5634.pbf", "map/tiles/14/8297/5635.pbf", "map/tiles/14/8297/5636.pbf", "map/tiles/14/8298/5634.pbf", "map/tiles/14/8298/5635.pbf", "map/tiles/14/8298/5636.pbf", "map/tiles/14/8300/5636.pbf", "map/tiles/14/8300/5637.pbf", "map/tiles/14/8301/5636.pbf", "map/tiles/14/8301/5637.pbf", "map/fonts/Noto-Sans-Regular/0-255.pbf", "map/fonts/Noto-Sans-Regular/256-511.pbf", "map/fonts/Noto-Sans-Regular/8192-8447.pbf", "map/fonts/Noto-Sans-Bold/0-255.pbf", "map/fonts/Noto-Sans-Bold/256-511.pbf", "map/fonts/Noto-Sans-Bold/8192-8447.pbf"];
self.addEventListener('install', e => { e.waitUntil(caches.open(V).then(c => Promise.all(CORE.map(u => c.add(new Request(u, { cache: 'reload' }))))).then(() => self.skipWaiting())); });
self.addEventListener('activate', e => { e.waitUntil(caches.keys().then(k => Promise.all(k.filter(x => x.startsWith('n31-') && x !== V).map(x => caches.delete(x)))).then(() => self.clients.claim())); });
let job = null;
async function tell(v) { (await self.clients.matchAll({ includeUncontrolled: true })).forEach(c => c.postMessage({ tiles: v })); }
async function cacheMap() {
  const c = await caches.open(V); let ok = 0;
  const todo = [...MAP];
  await Promise.all([1, 2, 3, 4].map(async () => { while (todo.length) { const u = todo.shift(); try { if (!(await c.match(u))) await c.add(u); ok++; if (ok % 8 === 0) await tell(ok / MAP.length); } catch { /* réessayé à la prochaine ouverture */ } } }));
  await tell(ok / MAP.length);
}
self.addEventListener('message', e => { if (e.data === 'cache') { job = job || cacheMap().finally(() => { job = null; }); e.waitUntil(job); } });
self.addEventListener('fetch', e => {
  const r = e.request, u = new URL(r.url);
  if (r.method !== 'GET' || u.origin !== location.origin || /\.(php|zip)$/.test(u.pathname)) return;
  if (r.mode === 'navigate') {                       // la page : réseau d'abord, copie locale si ça traîne
    e.respondWith((async () => {
      const c = await caches.open(V), local = c.match('index.html');
      try {
        const net = fetch(r).then(x => { if (x.ok && u.pathname.endsWith('/')) c.put('index.html', x.clone()); return x; });
        const late = new Promise((_, no) => setTimeout(() => no(new Error('lent')), 2500));
        const x = await Promise.race([net, late]); if (x.ok) return x; throw new Error(x.status);
      } catch { return (await local) || fetch(r); }
    })());
    return;
  }
  e.respondWith((async () => {
    const c = await caches.open(V), hit = await c.match(r, { ignoreSearch: true });
    if (hit) return hit;
    const x = await fetch(r); if (x.ok && /map\/|lib\/|icons\/|img\//.test(u.pathname)) c.put(r, x.clone()); return x;
  })());
});
