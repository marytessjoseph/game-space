// Game Space offline cache: keeps the app working without a connection once installed.
const CACHE = 'game-space-v12';
const SHELL = ['./', './index.html', './manifest.webmanifest', './icons/icon-192.png', './icons/icon-512.png', './icons/apple-touch-icon.png', './config.js', './vendor/supabase.js', './vendor/qrcode.js'];
// Every game picture, so all games look right offline (on a plane), not just the ones already opened.
// When you add or rename a file in img/, add it here too (and bump CACHE).
const IMGS = ["./img/ca-bear.webp", "./img/ca-elk.webp", "./img/ca-forest.webp", "./img/ca-fox.webp", "./img/ca-hawk.webp", "./img/ca-mountains.webp", "./img/ca-prairie.webp", "./img/ca-river.webp", "./img/ca-salmon.webp", "./img/ca-wetland.webp", "./img/cc-city-anim.webp", "./img/cc-city.webp", "./img/cc-farmer-anim.webp", "./img/cc-farmer.webp", "./img/cc-house-anim.webp", "./img/cc-house.webp", "./img/cc-knight-anim.webp", "./img/cc-knight.webp", "./img/cc-monastery-anim.webp", "./img/cc-monastery.webp", "./img/cc-monk-anim.webp", "./img/cc-monk.webp", "./img/cc-river-R1.webp", "./img/cc-river-R10.webp", "./img/cc-river-R2.webp", "./img/cc-river-R3.webp", "./img/cc-river-R4.webp", "./img/cc-river-R5.webp", "./img/cc-river-R6.webp", "./img/cc-river-R7.webp", "./img/cc-river-R8.webp", "./img/cc-river-R9.webp", "./img/cc-thief-anim.webp", "./img/cc-thief.webp", "./img/cc-tile-A.webp", "./img/cc-tile-B.webp", "./img/cc-tile-C.webp", "./img/cc-tile-D.webp", "./img/cc-tile-E.webp", "./img/cc-tile-F.webp", "./img/cc-tile-G.webp", "./img/cc-tile-H.webp", "./img/cc-tile-I.webp", "./img/cc-tile-J.webp", "./img/cc-tile-K.webp", "./img/cc-tile-L.webp", "./img/cc-tile-M.webp", "./img/cc-tile-N.webp", "./img/cc-tile-O.webp", "./img/cc-tile-P.webp", "./img/cc-tile-Q.webp", "./img/cc-tile-R.webp", "./img/cc-tile-S.webp", "./img/cc-tile-T.webp", "./img/cc-tile-U.webp", "./img/cc-tile-V.webp", "./img/cc-tile-W.webp", "./img/cc-tile-X.webp", "./img/sw-blue-cards.webp", "./img/sw-clay.webp", "./img/sw-cloth.webp", "./img/sw-giza.webp", "./img/sw-glass.webp", "./img/sw-green-cards.webp", "./img/sw-ore.webp", "./img/sw-papyrus.webp", "./img/sw-parthenon.webp", "./img/sw-purple-cards.webp", "./img/sw-red-cards.webp", "./img/sw-stone.webp", "./img/sw-wonder-colossus-of-rhodes.webp", "./img/sw-wonder-lighthouse-of-alexandria.webp", "./img/sw-wonder-mausoleum-halicarnassus.webp", "./img/sw-wonder-pyramids-of-egypt.webp", "./img/sw-wonder-statue-of-zeus.webp", "./img/sw-wonder-temple-of-artemis.webp", "./img/sw-wonder-walls-of-babylon.webp", "./img/sw-wood.webp", "./img/sw-yellow-cards.webp"];
self.addEventListener('install', e => e.waitUntil(caches.open(CACHE).then(c => c.addAll(SHELL).then(() => Promise.all(IMGS.map(u => c.add(u).catch(() => {})))).then(() => c.add('https://fonts.googleapis.com/css2?family=Alegreya:wght@700;800&family=Nunito:wght@400;600;700;800&family=Inter:wght@500;700&family=Space+Grotesk:wght@500;700&display=swap').catch(() => {}))).then(() => self.skipWaiting())));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim())));
self.addEventListener('fetch', e => {
  if (e.request.method !== 'GET' || e.request.url.includes('supabase.co')) return;
  const isPage = e.request.mode === 'navigate' || /\/(index\.html)?$/.test(new URL(e.request.url).pathname);
  if (isPage) { // always try the newest app first, fall back to the saved copy when offline
    e.respondWith(fetch(e.request, { cache: 'no-cache' }).then(res => { const copy = res.clone(); caches.open(CACHE).then(c => c.put('./index.html', copy)); return res; }).catch(() => caches.match('./index.html')));
    return;
  }
  e.respondWith(caches.match(e.request).then(hit => hit || fetch(e.request).then(res => {
    if (res.ok && (new URL(e.request.url).origin === location.origin || e.request.url.includes('fonts.g'))) {
      const copy = res.clone(); caches.open(CACHE).then(c => c.put(e.request, copy));
    }
    return res;
  }).catch(() => caches.match('./index.html'))));
});

// Tapping a 'the team replied' notification opens Game Space
self.addEventListener('notificationclick', e => {
  e.notification.close();
  e.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then(cs => {
    for (const c of cs) { if ('focus' in c) return c.focus(); }
    return self.clients.openWindow('./');
  }));
});
