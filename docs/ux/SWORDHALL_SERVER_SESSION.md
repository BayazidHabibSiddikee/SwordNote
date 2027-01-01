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
