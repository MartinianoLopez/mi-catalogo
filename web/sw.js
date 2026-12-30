'use strict';

const CACHE_PREFIX = 'mi-catalogo-pwa-';
const CACHE_NAME = CACHE_PREFIX + 'v4';

const CORE_FILES = [
  './',
  'index.html',
  'manifest.json',
  'flutter_bootstrap.js',
  'main.dart.js',
  'assets/FontManifest.json',
  'assets/assets/fonts/Roboto.woff2',
  'fonts_fallback/s/notosanssymbols/v47/rP2up3q65FkAtHfwd-eIS2brbDN6gxP34F9jRRCe4W3gfQ8gb_VFRkzrbQ.woff2',
  'favicon.png',
  'icons/Icon-180.png',
  'icons/Icon-192.png',
  'icons/Icon-512.png',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(CORE_FILES))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) => Promise.all(
      keys.filter((key) => key.startsWith(CACHE_PREFIX) && key !== CACHE_NAME)
        .map((key) => caches.delete(key))
    )).then(() => self.clients.claim())
  );
});

function isFreshNetworkFirst(url) {
  return url.pathname.endsWith('/') ||
    url.pathname.endsWith('index.html') ||
    url.pathname.endsWith('flutter_bootstrap.js') ||
    url.pathname.endsWith('main.dart.js') ||
    url.pathname.endsWith('manifest.json') ||
    url.pathname.endsWith('version.json');
}

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;

  const url = new URL(req.url);
  // Solo se cachean recursos propios de la app. La cotización del dólar
  // (otro origen) sale directo a internet y nunca se cachea.
  if (url.origin !== self.location.origin) return;

  if (isFreshNetworkFirst(url)) {
    event.respondWith(
      fetch(req).then((res) => {
        if (res && res.ok) {
          const copy = res.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(req, copy));
        }
        return res;
      }).catch(async () => {
        const cached = await caches.match(req);
        if (cached) return cached;
        if (req.mode === 'navigate') {
          const indexCached = await caches.match('./');
          if (indexCached) return indexCached;
        }
        return Response.error();
      })
    );
    return;
  }

  event.respondWith(
    caches.match(req).then((cached) => {
      if (cached) return cached;
      return fetch(req).then((res) => {
        if (res && res.ok) {
          const copy = res.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(req, copy));
        }
        return res;
      });
    })
  );
});
