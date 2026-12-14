// Offline cache. Bump VERSION whenever any file changes.
const VERSION = 'tasbih-v2';
const FILES = [
  './', 'index.html', 'manifest.webmanifest', 'fonts.css',
  'icons/icon.svg', 'icons/icon-192.png', 'icons/icon-512.png', 'icons/apple-touch-icon.png',
  'fonts/Amiri-400-arabic.woff2', 'fonts/Amiri-400-latin.woff2',
  'fonts/HindSiliguri-400-bengali.woff2', 'fonts/HindSiliguri-400-latin.woff2',
  'fonts/HindSiliguri-500-bengali.woff2', 'fonts/HindSiliguri-500-latin.woff2',
  'fonts/TiroBangla-400-bengali.woff2', 'fonts/TiroBangla-400-latin.woff2'
];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(VERSION).then((c) => c.addAll(FILES)).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (e) => {
  e.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== VERSION).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (e) => {
  const req = e.request;
  if (req.method !== 'GET' || new URL(req.url).origin !== location.origin) return;
  e.respondWith(
    caches.match(req, { ignoreSearch: true }).then((hit) => {
      if (hit) return hit;
      return fetch(req).catch(() => (req.mode === 'navigate' ? caches.match('index.html') : Response.error()));
    })
  );
});

