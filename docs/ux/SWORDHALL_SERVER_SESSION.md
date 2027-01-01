# Sword Hall server-session product candidate

Base: Stage 393 (`dc79d6ec5eabebf357f784de36acc28e420b9555`). This branch is isolated from the current OCR and UI branches.

- Account panel in Settings → Notes is enabled only for a web build with
  `--dart-define=SWORDHALL_PRODUCT_SESSION=true` on the exact private
  `https://hall-note-staging.swordhall.tech` origin.
- Google login opens the already verified private server-session route in
  its own tab, without passing any local notebook data or credentials. Return
  to Settings and select Check access. Status and sign-out use the exact
  first-party API and explicit JSON marker. No token is stored or exposed.
- The UI is informational only. Local notebook ownership, existing Supabase
  sign-in, sync, billing and offline study behavior are unchanged.
- The private origin never serves a response through the SwordNote cache.
  Activation removes only old SwordNote static caches, without touching
  notebook databases. Public caching accepts exact known static URLs, rejects
  authenticated/range/query requests, omits cookies when retrieving static
  assets, and does not cache redirects/private/no-store or cookie-varying
  responses. Unknown API, auth and document routes get no offline fallback.
- Public offline shell and model precache remain unchanged in scope. Any
  required static response that refuses safe caching prevents installation.

## Verification

```sh
node --test test/web/hall_session_cache.test.mjs
# Set PLAYWRIGHT_MODULE and CHROMIUM if using externally installed Chromium.
node test/web/hall_session_cache_browser.mjs
flutter analyze
flutter test test/features/auth/hall_session_panel_test.dart
flutter build web --dart-define=SWORDHALL_PRODUCT_SESSION=true
```

Four Node cache tests and an actual Chromium service-worker fixture passed.
The browser checked that static requests omit cookies, static assets remain
available offline, and account/API/callback responses are never replayed.
The Dart SDK is not installed on the test computer; Flutter compile, widget
tests, exact private product deployment, real browser UI and controller
enforcement in the full app remain release gates. Do not claim this is a
production sign-in migration or turn on billing. Stage 393 and production
remain untouched.

## Free-plan OCR runtime adjustment

Cloudflare Workers Static Assets enforce a 25 MiB per-file limit
(https://developers.cloudflare.com/workers/platform/limits/#static-assets).
The existing universal ONNX Runtime Web 1.30.0 bundle requests its 28 MiB
JSEP WASM even with the CPU execution provider, so it cannot be uploaded as-is.
The official MIT-licensed `ort.wasm.min.js` from the exact same npm release
uses the already vendored, byte-identical 14 MiB CPU-only WASM and module.
No weights or OCR preprocessing were changed. Removed only the unused
universal and JSEP variants from this candidate web bundle; native apps are
unaffected.

Verified in Chromium: both runtimes executed the Stage 198 encoder and
decoder on the same deterministic ink fixture, producing shapes
`[1,576,256]` and `[1,1,39]`, with maximum absolute logit difference 0.
The new runtime never requested JSEP. This proves the tested CPU inference
path, not real-classroom OCR accuracy. The MIT notice is retained.
SHA-256 of official `ort.wasm.min.js`:
`faece07e84faa9001f5104bbe4e5c70861d06cb2376a0dea1fa0ad33a67adc81`.
The public offline cache is bumped to v13, while the private host bypasses
all service-worker caching.

Full build assets must still be checked individually against the hosting
limit. Do not delete or substitute any required model to make a deployment fit.
