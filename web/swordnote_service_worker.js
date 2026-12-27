const CACHE_PREFIX = 'swordnote-static-';
const CACHE_NAME = `${CACHE_PREFIX}v5`;
const APP_SHELL = [
  './',
  './index.html',
  './manifest.json',
  './flutter_bootstrap.js',
  './flutter.js',
  './main.dart.js',
  './version.json',
  './assets/AssetManifest.bin',
  './assets/AssetManifest.bin.json',
  './assets/FontManifest.json',
  './assets/.env',
  './assets/NOTICES',
  './assets/assets/images/biology_krebs_cycle.png',
  './assets/assets/images/biology_mitochondrion.png',
  './assets/docs/recognition/third_party/BHMSDS_LICENSE.txt',
  './assets/docs/recognition/third_party/FEMNIST_LEAF_LICENSE.txt',
  './assets/fonts/MaterialIcons-Regular.otf',
  './assets/assets/fonts/NotoSans-Regular.ttf',
  './assets/assets/fonts/NotoSansMath-Regular.ttf',
  './assets/assets/fonts/NotoSansBengali-Regular.ttf',
  './assets/assets/fonts/NotoSansTamil-Regular.ttf',
  './assets/packages/cupertino_icons/assets/CupertinoIcons.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_AMS-Regular.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Caligraphic-Bold.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Caligraphic-Regular.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Fraktur-Bold.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Fraktur-Regular.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Main-Bold.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Main-BoldItalic.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Main-Italic.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Main-Regular.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Math-BoldItalic.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Math-Italic.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_SansSerif-Bold.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_SansSerif-Italic.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_SansSerif-Regular.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Script-Regular.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Size1-Regular.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Size2-Regular.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Size3-Regular.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Size4-Regular.ttf',
  './assets/packages/flutter_math_fork/lib/katex_fonts/fonts/KaTeX_Typewriter-Regular.ttf',
  './assets/packages/material_ui/shaders/ink_sparkle.frag',
  './assets/packages/pdfrx/assets/pdfium.wasm',
  './assets/packages/pdfrx/assets/pdfium_client.js',
  './assets/packages/pdfrx/assets/pdfium_worker.js',
  './assets/shaders/ink_sparkle.frag',
  './assets/shaders/stretch_effect.frag',
  './canvaskit/canvaskit.js',
  './canvaskit/canvaskit.wasm',
  './canvaskit/webparagraph/canvaskit.js',
  './canvaskit/webparagraph/canvaskit.wasm',
  './canvaskit/chromium/canvaskit.js',
  './canvaskit/chromium/canvaskit.wasm',
  './sqflite_sw.js',
  './sqlite3.wasm',
  './swordnote_service_worker.js',
  './icons/Icon-192.png',
  './icons/Icon-512.png',
  './icons/Icon-maskable-192.png',
  './icons/Icon-maskable-512.png',
  './favicon.png',
];

// Only known bundled resources may enter this cache. Authenticated API
// responses and arbitrary URLs must never be persisted by this worker.
const STATIC_URLS = new Set(APP_SHELL.map((path) => new URL(path, self.registration.scope).href));

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then(async (cache) => {
      // An incomplete offline shell must not replace the previous worker.
      // Wait for every write before removing a failed installation's cache.
      const results = await Promise.allSettled(
        APP_SHELL.map(async (url) => {
          const response = await fetch(url, { cache: 'no-cache' });
          if (!response.ok) throw new Error('Missing SwordNote asset: ' + url);
          await cache.put(url, response);
        }),
      );
      if (results.some((result) => result.status === 'rejected')) {
        await caches.delete(CACHE_NAME);
        throw new Error('SwordNote offline shell is incomplete');
      }
      await self.skipWaiting();
    }),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then(async (keys) => {
      await Promise.all(
        keys
          .filter((key) => key.startsWith(CACHE_PREFIX) && key !== CACHE_NAME)
          .map((key) => caches.delete(key)),
      );
      await self.clients.claim();
    }),
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== 'GET' || url.origin !== self.location.origin) return;
  const isStatic = STATIC_URLS.has(url.href);
  const isAppNavigation = request.mode === 'navigate' && (
    url.pathname === new URL('./', self.registration.scope).pathname
      || url.pathname === new URL('./index.html', self.registration.scope).pathname
  );
  if (!isStatic && !isAppNavigation) return;

  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE_NAME);
      try {
        const response = await fetch(request);
        if (response.ok && isStatic) {
          try { await cache.put(request, response.clone()); } catch (_) {
            // Storage pressure must not turn an online response into a failure.
          }
        }
        return response;
      } catch (_) {
        const cached = isStatic ? await cache.match(request) : undefined;
        if (cached) return cached;
        if (isAppNavigation) {
          const appShell = await cache.match('./index.html');
          if (appShell) return appShell;
        }
        return new Response('This SwordNote resource is not available offline.', {
          status: 503,
          headers: { 'Content-Type': 'text/plain; charset=utf-8' },
        });
      }
    })(),
  );
});
