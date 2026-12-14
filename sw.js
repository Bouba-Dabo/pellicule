// Pellicule : service worker. L'app s'ouvre même sans réseau ;
// les photos prises hors ligne attendent dans IndexedDB (voir index.html).
const CACHE = 'pellicule-v2';
const IMG_CACHE = 'pellicule-img';
const SHELL = [
  './', './index.html', './config.js',
  'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.min.js',
  'https://cdnjs.cloudflare.com/ajax/libs/qrcodejs/1.0.0/qrcode.min.js',
  'https://cdnjs.cloudflare.com/ajax/libs/jszip/3.10.1/jszip.min.js',
];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(CACHE).then((c) => Promise.allSettled(SHELL.map((u) => c.add(u)))));
  self.skipWaiting();
});

self.addEventListener('activate', (e) => {
  e.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE && k !== IMG_CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

const cacheFirst = (cacheName, req) => caches.open(cacheName).then((c) =>
  c.match(req).then((hit) => hit || fetch(req).then((res) => { if (res.ok) c.put(req, res.clone()); return res; })));

self.addEventListener('fetch', (e) => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);

  // Le site lui-même : réseau d'abord (toujours la dernière version), cache en secours.
  if (url.origin === self.location.origin) {
    e.respondWith(
      fetch(req)
        .then((res) => {
          if (res.ok) {
            const copy = res.clone();
            caches.open(CACHE).then((c) => c.put(req.mode === 'navigate' ? './index.html' : req, copy));
          }
          return res;
        })
        .catch(() => caches.match(req, { ignoreSearch: true }).then((hit) => hit || caches.match('./index.html')))
    );
    return;
  }

  // Bibliothèques et polices : cache d'abord.
  if (SHELL.includes(req.url) || url.hostname === 'fonts.googleapis.com' || url.hostname === 'fonts.gstatic.com') {
    e.respondWith(cacheFirst(CACHE, req));
    return;
  }

  // Photos publiques Supabase : un chemin = un fichier qui ne change jamais.
  if (url.pathname.includes('/storage/v1/object/public/photos/')) {
    e.respondWith(cacheFirst(IMG_CACHE, req));
  }
});
