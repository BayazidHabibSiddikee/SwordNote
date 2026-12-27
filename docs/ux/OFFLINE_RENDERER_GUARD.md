# Stage 165: offline renderer and static cache guard

Based on Stage 164's combined platform/study candidate.

## Findings
The built JavaScript used Flutter's default renderer loader, which can choose a
Google CDN unless configured to use its local CanvasKit directory. The offline
shell listed Chromium CanvasKit only, although the release build also contains
full and webparagraph CanvasKit. Its list referenced a fallback Roboto file
that was absent. A partially fetched shell could nevertheless activate.
The worker also cached arbitrary same-origin GET responses, including URLs
outside the intended bundled static shell.

## Changes
- Resolve the CanvasKit directory against document.baseURI; no CDN fallback
  is required for this renderer, including apps served beneath a subpath.
- Precache the three locally bundled CanvasKit variants and remove the absent
  fallback font entry. Retain the SQLite, PDF and bundled study/font assets.
- Version the cache to v5. Require the full shell to be written before
  skipWaiting; remove a failed new cache without deleting the old cache.
- Only explicitly listed static resources are cached. Arbitrary URLs and APIs
  bypass the worker; root/index navigation can use the offline shell.
- An online static response remains usable when a cache write fails.

## Verification
Run `node --test test/web/offline_shell.test.cjs` (Node's built-in runner,
no packages required). Five executable mocked-worker/loader checks cover local
subpath resolution, offline assets, failed install, cache scope and cache quota.
All 62 shell entries were present in the Stage 164 release build.
These tests are not real-browser or WebKit runtime evidence. The cloud browser
could not reach the local server; no physical device or PWA install was tested.
No APK, release, deployment, or paid service is involved.
