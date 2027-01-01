const CACHE_PREFIX = 'swordnote-static-';
const CACHE_NAME = `${CACHE_PREFIX}v11`;
const REQUIRED_APP_SHELL = [
  './',
  './index.html',
  './flutter_bootstrap.js',
  './flutter.js',
  './main.dart.js',
  './version.json',
];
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
  './assets/NOTICES',
  './assets/assets/images/biology_krebs_cycle.png',
  './assets/assets/images/biology_mitochondrion.png',
  './assets/docs/recognition/third_party/BHMSDS_LICENSE.txt',
  './assets/docs/recognition/third_party/FEMNIST_LEAF_LICENSE.txt',
  './assets/fonts/MaterialIcons-Regular.otf',
  './assets/fonts/fallback/Roboto-Regular.ttf',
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
  './canvaskit/chromium/canvaskit.js',
  './canvaskit/chromium/canvaskit.wasm',
  './sqflite_sw.js',
  './sqlite3.wasm',
  './swordnote_service_worker.js',
  './vendor/onnxruntime-web/ort.min.js',
  './vendor/onnxruntime-web/LICENSE',
  './vendor/onnxruntime-web/ort-wasm-simd-threaded.mjs',
  './vendor/onnxruntime-web/ort-wasm-simd-threaded.wasm',
  './vendor/onnxruntime-web/ort-wasm-simd-threaded.jsep.mjs',
  './vendor/onnxruntime-web/ort-wasm-simd-threaded.jsep.wasm',
  './assets/assets/models/realmath-hmer-v2/encoder.onnx',
  './assets/assets/models/realmath-hmer-v2/decoder.onnx',
  './assets/assets/models/realmath-hmer-v2/vocabulary.json',
  './assets/assets/models/realmath-hmer-stage198-onnx/encoder.onnx',
  './assets/assets/models/realmath-hmer-stage198-onnx/decoder.onnx',
  './assets/assets/models/realmath-hmer-stage198-onnx/vocabulary.json',
  './icons/Icon-192.png',
  './icons/Icon-512.png',
  './icons/Icon-maskable-192.png',
  './icons/Icon-maskable-512.png',
  './favicon.png',
];

async function cacheResponse(cache, request, response) {
  const isWasm = new URL(request.url).pathname.endsWith('.wasm');
  // Chromium can reject Cache.put on a large streamed WASM response.
  const stored = isWasm
    ? new Response(await response.clone().arrayBuffer(), {
        status: response.status,
        statusText: response.statusText,
        headers: response.headers,
      })
    : response.clone();
  await cache.put(request, stored);
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then(async (cache) => {
      await Promise.all(
        APP_SHELL.map(async (url) => {
          try {
            const request = new Request(new URL(url, self.registration.scope), {
              cache: 'no-store',
            });
            const response = await fetch(request);
            if (response.ok) {
              await cacheResponse(cache, request, response);
            } else if (REQUIRED_APP_SHELL.includes(url)) {
              throw new Error(`Required offline app resource failed: ${url}`);
            }
          } catch (_) {
            if (REQUIRED_APP_SHELL.includes(url)) {
              throw new Error(`Required offline app resource failed: ${url}`);
            }
            // A missing optional engine asset must not block installation.
          }
        }),
      );
      const missing = await Promise.all(
        REQUIRED_APP_SHELL.map(async (url) => {
          const cached = await cache.match(
            new Request(new URL(url, self.registration.scope)),
          );
          return cached ? null : url;
        }),
      );
      const requiredMisses = missing.filter((url) => url !== null);
      if (requiredMisses.length > 0) {
        throw new Error(`Offline app shell incomplete: ${requiredMisses.join(', ')}`);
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

  event.respondWith(
    (async () => {
      let cache;
      try {
        cache = await caches.open(CACHE_NAME);
      } catch (_) {
        cache = null;
      }

      let response;
      try {
        response = await fetch(request);
      } catch (_) {
        if (cache) {
          try {
            const cached = await cache.match(request);
            if (cached) return cached;
            if (request.mode === 'navigate') {
              const appShell = await cache.match('./index.html');
              if (appShell) return appShell;
            }
          } catch (_) {
            // Cache reads can fail under storage pressure too; preserve the
            // ordinary offline fallback instead of rejecting the fetch event.
          }
        }
        return new Response('This SwordNote resource is not available offline.', {
          status: 503,
          headers: { 'Content-Type': 'text/plain; charset=utf-8' },
        });
      }

      if (response.ok && cache) {
        try {
          await cacheResponse(cache, request, response);
        } catch (_) {
          // A successful network response remains usable if the browser
          // refuses to cache it, for example because its quota is full.
        }
      }
      return response;
    })(),
  );
});
