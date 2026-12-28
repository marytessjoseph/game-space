// Game Space offline cache: keeps the app working without a connection once installed.
const CACHE = 'game-space-v14';
const SHELL = ['./', './manifest.webmanifest', './icons/icon-192.png', './icons/icon-512.png', './icons/apple-touch-icon.png', './config.js', './vendor/supabase.js', './vendor/qrcode.js'];
// Every game picture, so all games look right offline (on a plane), not just the ones already opened.
// When you add or rename a file in img/, add it here too (and bump CACHE).
const IMGS = ["./img/ca-bear.webp", "./img/ca-elk.webp", "./img/ca-forest.webp", "./img/ca-fox.webp", "./img/ca-hawk.webp", "./img/ca-mountains.webp", "./img/ca-prairie.webp", "./img/ca-river.webp", "./img/ca-salmon.webp", "./img/ca-wetland.webp", "./img/cc-city-anim.webp", "./img/cc-city.webp", "./img/cc-farmer-anim.webp", "./img/cc-farmer.webp", "./img/cc-house-anim.webp", "./img/cc-house.webp", "./img/cc-knight-anim.webp", "./img/cc-knight.webp", "./img/cc-monastery-anim.webp", "./img/cc-monastery.webp", "./img/cc-monk-anim.webp", "./img/cc-monk.webp", "./img/cc-river-R1.webp", "./img/cc-river-R10.webp", "./img/cc-river-R2.webp", "./img/cc-river-R3.webp", "./img/cc-river-R4.webp", "./img/cc-river-R5.webp", "./img/cc-river-R6.webp", "./img/cc-river-R7.webp", "./img/cc-river-R8.webp", "./img/cc-river-R9.webp", "./img/cc-thief-anim.webp", "./img/cc-thief.webp", "./img/cc-tile-A.webp", "./img/cc-tile-B.webp", "./img/cc-tile-C.webp", "./img/cc-tile-D.webp", "./img/cc-tile-E.webp", "./img/cc-tile-F.webp", "./img/cc-tile-G.webp", "./img/cc-tile-H.webp", "./img/cc-tile-I.webp", "./img/cc-tile-J.webp", "./img/cc-tile-K.webp", "./img/cc-tile-L.webp", "./img/cc-tile-M.webp", "./img/cc-tile-N.webp", "./img/cc-tile-O.webp", "./img/cc-tile-P.webp", "./img/cc-tile-Q.webp", "./img/cc-tile-R.webp", "./img/cc-tile-S.webp", "./img/cc-tile-T.webp", "./img/cc-tile-U.webp", "./img/cc-tile-V.webp", "./img/cc-tile-W.webp", "./img/cc-tile-X.webp", "./img/sw-blue-cards.webp", "./img/sw-clay.webp", "./img/sw-cloth.webp", "./img/sw-giza.webp", "./img/sw-glass.webp", "./img/sw-green-cards.webp", "./img/sw-ore.webp", "./img/sw-papyrus.webp", "./img/sw-parthenon.webp", "./img/sw-purple-cards.webp", "./img/sw-red-cards.webp", "./img/sw-stone.webp", "./img/sw-wonder-colossus-of-rhodes.webp", "./img/sw-wonder-lighthouse-of-alexandria.webp", "./img/sw-wonder-mausoleum-halicarnassus.webp", "./img/sw-wonder-pyramids-of-egypt.webp", "./img/sw-wonder-statue-of-zeus.webp", "./img/sw-wonder-temple-of-artemis.webp", "./img/sw-wonder-walls-of-babylon.webp", "./img/sw-wood.webp", "./img/sw-yellow-cards.webp"];
// Save the exact Google Fonts the page uses (the stylesheet and its font files) so text looks right offline.
const saveFonts = c => fetch('./', { cache: 'no-cache' }).then(r => r.text()).then(html => {
  const links = [...html.matchAll(/https:\/\/fonts\.googleapis\.com\/css2\?[^"'<> ]+/g)].map(m => m[0].replace(/&amp;/g, '&'));
  return Promise.all([...new Set(links)].map(u => fetch(u).then(res => { if (!res.ok) return; const copy = res.clone(); return c.put(u, copy).then(() => res.text()).then(css =>
    Promise.all([...css.matchAll(/url\((https:\/\/fonts\.gstatic\.com[^)]+)\)/g)].map(m => c.add(m[1]).catch(() => {})))); }).catch(() => {})));
}).catch(() => {});
self.addEventListener('install', e => e.waitUntil(caches.open(CACHE).then(c => c.addAll(SHELL).then(() => Promise.all(IMGS.map(u => c.add(u).catch(() => {})))).then(() => saveFonts(c))).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim())));
// A saved copy that came through a redirect can't be shown for a page, so rebuild it as a plain response.
const clean = res => (res && res.redirected) ? res.blob().then(b => new Response(b, { status: 200, statusText: 'OK', headers: res.headers })) : Promise.resolve(res);
const appPage = () => caches.match('./').then(r => r || caches.match('./index.html')).then(clean);
self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET' || e.request.url.includes('supabase.co')) return;
  const isPage = e.request.mode === 'navigate' || /\/(index\.html)?$/.test(new URL(e.request.url).pathname);
  if (isPage) { // always try the newest app first, fall back to the saved copy when offline
    // The host redirects /index.html to /, and browsers refuse to show a redirected copy from the cache,
    // so the app is saved under './' and any redirect is stripped before it is used.
    e.respondWith(fetch(e.request, { cache: 'no-cache' }).then(res => {
      if (res.ok && res.type === 'basic') { const copy = res.clone(); clean(copy).then(r => caches.open(CACHE).then(c => c.put('./', r))); }
      return res;
    }).catch(() => appPage()));
    return;
  }
  e.respondWith(caches.match(e.request).then(hit => hit || fetch(e.request).then(res => {
    if ((res.ok || res.type === 'opaque') && (new URL(e.request.url).origin === location.origin || e.request.url.includes('fonts.g') || e.request.url.includes('upload.wikimedia.org'))) {
      const copy = res.clone(); caches.open(CACHE).then(c => c.put(e.request, copy));
    }
    return res;
  }).catch(() => e.request.destination === 'document' ? appPage() : Response.error())));
});

// Tapping a 'the team replied' notification opens Game Space
self.addEventListener('notificationclick', e => {
  e.notification.close();
  e.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then(cs => {
    for (const c of cs) { if ('focus' in c) return c.focus(); }
    return self.clients.openWindow('./');
  }));
});
