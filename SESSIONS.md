## 2026-12-22 — Connect canvas to Pro math OCR

**Done:** Added canvas ink cropping/PNG rendering, contextual Pro-only Mathpix action, and LaTeX result display. The action uses the authenticated FastAPI proxy added earlier. Added widget coverage for the client-to-result UI flow.

**Verification:** Full Flutter tests pass; backend proxy unit tests and Python compilation pass.

**Pending:** Configure/deploy the proxy and verify a live OCR request using user-owned Supabase and Mathpix credentials.

## 2026-12-22 — Add Stripe Pro subscriptions

**Done:** Added authenticated Stripe subscription checkout and customer portal endpoints, raw-body webhook signature verification, stale-event protection, and Supabase `app_metadata` updates for active/expired subscriptions. Added Account screen upgrade, manage, and session refresh actions.

**Verification:** Full Flutter suite passed (24 tests); ten backend proxy/billing tests and Python compilation passed. `flutter analyze` reports no errors; existing infos and three warnings remain.

**Pending:** Configure a Stripe monthly Price and webhook plus Supabase server credentials, then verify a test-mode purchase/cancellation lifecycle.

## 2026-12-22 — Add Pro cloud note sync

**Done:** Added local note account ownership, a versioned SQLite migration, Supabase sync with paginated reads and timestamp conflict resolution, and a manual Pro-only sync action. Added a database migration with RLS checks for user ownership and active Pro entitlement.

**Verification:** Cloud merge/serialization and widget tests pass; analyzer reports no errors.

**Pending:** Apply the migration to a configured Supabase project and verify two-device behavior and RLS with test accounts.

## 2026-12-22 — Authenticated Mathpix backend proxy

**Done:** Added a lightweight FastAPI proxy that validates bearer tokens with Supabase Auth, checks verified server-controlled Pro metadata and expiry, limits image format/size, and calls Mathpix with backend-only credentials. Added standalone deployment instructions and unit tests.

**Verification:** Four backend proxy unit tests and Python compilation passed.

**Pending:** Connect the canvas selection/capture flow to produce a cropped PNG for this endpoint.

## 2026-12-22 — Pro math OCR proxy client

**Done:** Added `MathpixService` calling a configurable SwordNote proxy with the signed-in Supabase token. Pro and sign-in checks happen before requests; the Mathpix secret stays off device. Added fail-closed tests and setup notes.

**Verification:** Focused Mathpix client tests passed (2); `flutter analyze` reported no errors (existing infos and warnings remain).

**Pending:** Connect canvas image capture and deploy a server proxy that verifies Supabase Pro entitlement.

## 2026-12-22 — Subscription allowance

**Done:** Added Supabase-backed Pro entitlement parsing and a serialized five-query monthly local budget with rollover and account scoping. Added entitlement and budget tests.

**Verification:** `flutter test --reporter expanded` passed (17 tests); `flutter analyze` reported no errors (existing infos and three warnings remain).

**Pending:** Enforce the allowance in the server endpoint when paid AI services are introduced; client-side storage alone cannot protect API spend.

# SESSIONS.md — SwordNote Session Log

> Running notes, decisions, bugs, and pending items between coding sessions.
> AI agents: append a dated entry after every session. Humans: scan this for context.

## 2026-12-22 — Move screens into feature presentation folders

**Done:** Moved the canvas, saved notes, and CAD screens into their owning feature presentation folders, moved CAD widgets with the CAD screen, and kept re-export files at the previous UI paths.

**Validation:** All 48 Flutter tests passed. Flutter analysis found no errors and reported 60 existing infos/warnings.

## 2026-12-22 — Add adjustable brush width and opacity

**Done:** Expanded width control to 0.5–30 px and added a watercolor/airbrush opacity slider. Opacity now renders with live ink and round-trips through SQLite and cloud stroke JSON; older strokes default to full opacity.

**Validation:** All 48 Flutter tests passed. Flutter analysis found no errors and reported 60 existing infos/warnings; model/widget coverage checks slider range, opacity persistence, and legacy defaults.

## 2026-12-22 — Add SwordNote Android launcher branding

**Done:** Replaced the default Android launcher mark with a cyan-on-dark notebook and graph vector, added an adaptive icon for Android 8+, and standardized the app display name to SwordNote on Android and iOS.

**Validation:** Android XML and iOS plist syntax checks passed. GitHub Actions run 50958190152 passed backend tests, Flutter analysis/tests, and Android APK build.

## 2026-12-22 — Erase along the full canvas gesture

**Done:** The eraser now samples the pointer path so fast drags do not leave gaps. A drag creates one undo checkpoint and schedules one recognition refresh at the end.

**Validation:** All 48 Flutter tests passed, including erasing and undoing an eraser edit. Flutter analysis found no errors and reported 60 existing infos/warnings.

## 2026-12-22 — Correct README architecture and feature descriptions

**Done:** Updated the README to describe the active ML Kit recognizer, current Flutter features, configured backend routes, and the unused JNI bridge scaffold accurately.

**Validation:** Documentation-only change; `git diff --check` passed.

## 2026-12-22 — Add undo and redo for canvas strokes

**Done:** Added undo/redo controls for drawing and eraser edits, capped history at 100 edits, and refresh handwriting recognition after restoring ink. Clear remains an explicit operation that clears the history.

**Validation:** All 47 Flutter tests passed, including undo/redo widget coverage. Flutter analysis found no errors and reported 60 existing infos/warnings.

---

## Session Template
```
### YYYY-MM-DD — [Session goal]
**Done:** ...
**Decided:** ...
**Bugs found:** ...
**Pending:** ...
```

## 2026-12-22 — Optimize canvas stroke painting

**Done:** Added a spatial grid index for stroke bounds, visible-clip lookup in the canvas painter, explicit paint revisions, and index lifecycle updates for loading, drawing, erasing, and clearing.

**Validation:** Focused spatial index tests and the full Flutter suite pass (37 tests). `flutter analyze` reports no errors, with 60 existing project infos/warnings.

## 2026-12-22 — Add interactive Pro graphing

**Done:** Connected recognized Pro functions to an interactive Desmos WebView. Kept the local graph for offline use and added safe expression embedding and optional API key configuration.

**Pending:** Configure a Desmos API key and verify the live WebView loads and plots against Desmos.

## 2026-12-22 — Add contextual canvas haptics

**Done:** Added selection feedback when switching canvas modes or brushes and a heavy impact when placing a 2D molecule structure.

**Validation:** Full Flutter suite passed (39 tests). `flutter analyze` reported no errors and 60 existing project infos/warnings.

## 2026-12-22 — Add Flutter CI workflow

**Done:** Added a GitHub Actions workflow for Flutter analysis, the complete test suite, and an Android debug APK on pushes and pull requests. The workflow creates a blank `.env` from the example so the ignored local config is not required.

**Validation:** The first hosted run caught and led to a fix for `MainActivity` using an Activity Result API unavailable on `FlutterActivity`. A subsequent run hit a corrupt NDK download; explicit NDK/CMake setup with retries fixed that environment issue. GitHub Actions run 50944322262 passed analysis, all tests, and Android debug APK build. The local APK build remains blocked by the unaccepted local Android NDK license.

## 2026-12-22 — Refund failed free AI requests

**Done:** Added a Supabase reservation/refund migration and refund handling for OpenAI transport, HTTP, malformed, and empty responses. The refund is scoped to the UTC month originally reserved.

**Validation:** All 20 backend `unittest` cases passed and Python compilation succeeded. The separate legacy `backend/test_backend.py` integration suite requires pytest plus a running Phase-2 server and was not run. Live migration verification still requires configured Supabase credentials.

## 2026-12-22 — Graph Mathpix LaTeX output

**Done:** The graph feature now normalizes common Mathpix LaTeX into expressions it can plot, including braced powers, fractions, square roots, and common trig/log functions.

**Validation:** Added focused graph tests; all 42 Flutter tests passed. Flutter analysis reported 60 existing infos/warnings and no errors. Live Mathpix verification remains pending configured service credentials.

## 2026-12-22 — Generate study flashcards from saved notes

**Done:** Added a canvas AI action that generates six expandable question/answer flashcards from recognized current and relevant saved-note text. Requests use the existing authenticated endpoint and free-query budget; the Responses API is constrained by a strict JSON schema, and empty context is rejected before reservation.

**Validation:** All 44 Flutter tests passed, including a canvas dialog test that requests flashcards and expands a card to reveal its answer. Flutter analysis found no errors and reported 60 existing infos/warnings. All 23 backend unit tests passed, and Python compilation succeeded. Live OpenAI/Supabase verification remains pending configured credentials.

## 2026-12-22 — Gate 3D molecule viewing to Pro

**Done:** Free users retain PubChem 2D molecule details and can place the 2D structure on canvas. The app fetches and renders PubChem 3D SDF conformers only for Pro users, and explains the gate in the molecule panel.

**Validation:** All 45 Flutter tests passed, including explicit free-versus-Pro conformer-fetch checks. Flutter analysis found no errors and reported 60 existing infos/warnings.

## 2026-12-22 — Run backend unit tests in CI

**Done:** Added a separate Python 3.12 GitHub Actions job with lightweight backend test dependencies, the AI/billing/CAD/Mathpix unit suites, and Python bytecode compilation.

**Validation:** All 23 backend unit tests and compilation passed in a clean local virtual environment. GitHub Actions run 50952172521 passed the backend job and the Flutter analysis, test, and Android APK jobs.

## 2026-12-22 — Persist generated flashcards with notes

**Done:** Added flashcards to canvas note serialization, SQLite schema version 4, and cloud-state sync. Generated cards are saved immediately and remain visible when the AI dialog is reopened.

**Validation:** All 46 Flutter tests passed, including UI generation/reopen and local/cloud model round trips. Flutter analysis found no errors and reported 60 existing infos/warnings.

## 2026-12-22 — Place 2D molecular structures on the canvas

**Done:** Added a contextual “Add 2D structure to canvas” action to the molecule panel. PubChem PNG data is embedded in the saved diagram JSON, displayed from memory on the canvas, and shown as the saved-note thumbnail so existing notes reopen offline.

**Validation:** Added widget coverage for recognizing a molecule and placing its 2D structure with a fake PubChem service. `flutter test` passes.

## 2026-12-22 — Add Supabase account access

**Done:** Added email sign-in/account creation, Google OAuth, secure persisted Supabase sessions, Android/iOS callback schemes, and a clear offline-first setup state. Added `.env.example`; real client config stays in ignored `.env`.

**Validation:** `flutter test` passes all 11 tests; `flutter analyze` reports no errors with existing lint warnings and infos. The Android build reaches SDK setup but is blocked because the installed NDK 28.2.13676358 license has not been accepted. No Supabase project credentials are present here, so live email/Google exchange and refresh persistence still need verification against a configured project.

## 2026-12-22 — Refresh STEM context after handwriting edits

**Done:** Added a 900 ms pause debounce to rerun on-device handwriting recognition after a new stroke or an erasure. Graph and STEM context now follow edits, stale recognition responses are discarded, and clearing the final stroke removes stale results. Added a widget test using a fake recognizer.

**Validation:** `flutter test` passes all six tests. `flutter analyze` reports no errors; existing lint warnings and infos remain.

## 2026-12-22 — Add persistent canvas brushes

**Done:** Added six brush choices with distinct rendering, persisted each stroke's brush type in SQLite JSON, and preserved compatibility by defaulting older strokes to pen. Added serialization, legacy-loading, brush label/icon, and selection tests.

**Validation:** `flutter test` passes all five tests. `flutter analyze` reports zero errors with existing lint warnings and infos.

**Pending:** Continue through the PDF plan after checking the remaining implementation against it.

## 2026-12-22 — Repair Android model bridge boundary

**Done:** Connected the Flutter model service to an Android MethodChannel that loads the GGUF through the existing JNI `initModel` method. Added GGUF header validation and an explicit message for unsupported image recognition.

**Decided:** Keep raster recognition disabled until an OCR or vision model is integrated; the bundled Qwen text model cannot analyze canvas images.

**Bugs found:** The bundled model asset is currently a 148-byte placeholder. Flutter and Dart are not installed in this environment; Gradle compilation is blocked because `android/settings.gradle.kts` points to missing `/home/sword/flutter`.

**Pending:** Provide a real GGUF model and wire the planned offline handwriting recognizer before enabling Analyze.

## 2026-12-22 — Persist canvas notes

**Done:** Added SQLite note storage, 30-second autosave, save-on-back, editable titles, stroke previews, and a saved notes screen. Clearing canvas ink now asks for confirmation.

**Bugs found:** Flutter and Dart tooling are unavailable in this environment, so analyzer and test commands cannot run here.

**Pending:** Validate on a Flutter-equipped environment and add note deletion/thumbnail image export in a later increment.

## 2026-12-22 — Render interactive 3D molecules

**Done:** Added PubChem 3D SDF retrieval and a touch-enabled 3Dmol.js viewer in the contextual molecule panel, with the existing 2D structure image as a fallback.

**Bugs found:** Flutter and Dart tooling are unavailable in this environment, so analyzer, formatter, and tests cannot run here.

**Pending:** Validate the WebView on Android and iOS in a Flutter-equipped environment.

## 2026-12-22 — Add biology diagrams to the canvas

**Done:** Added contextual detection for Krebs/citric-acid cycle and mitochondria terms. Bundled attributed diagrams work offline, can be inserted under the ink layer, persist with notes, and show in saved-note previews.

**Bugs found:** Flutter and Dart tooling are unavailable in this environment, so analyzer, formatter, and tests cannot run here.

**Pending:** Validate diagram insertion, annotation, and note reload on a Flutter-equipped environment.

## 2026-12-22 — Implement offline handwriting recognition

**Done:** Added Google ML Kit Digital Ink Recognition to the canvas flow. Canvas strokes now keep monotonic timestamps and are passed as digital ink; the English language model is downloaded on first analysis and then used on device. Updated the home status to describe the actual handwriting model.

**Decided:** Use stroke recognition for handwriting instead of sending a raster image to the text-only GGUF model.

**Bugs found:** Flutter and Dart are absent, so dependency resolution, formatting, analysis, and tests could not run. The ML Kit package dependency is in `pubspec.yaml` but `pubspec.lock` could not be regenerated.

**Pending:** Install/configure Flutter, run `flutter pub get`, analyze and test, and finish iOS ML Kit resource bundle setup.

## 2026-12-22 — Expand the canvas workspace

**Done:** Added a large zoomable board with a world-space grid, a dedicated hand-tool pan mode, pinch zoom, timestamped world-coordinate strokes, and recognition bounds normalized to the written content. Improved eraser hit testing across stroke segments.

**Decided:** Keep drawing and navigation as separate tools so one-finger pen input remains unambiguous.

**Bugs found:** Flutter is still unavailable, so gesture behavior and rendering have not been exercised on an emulator or device.

**Pending:** Install Flutter and validate drawing, erasing, panning, zooming, and handwriting recognition on Android.

## 2026-12-22 — Connect recognized functions to graphs

**Done:** Added a math feature service that normalizes common handwriting output, recognizes supported single-variable functions, samples finite values, and returns chart data. The canvas now displays an inline chart and exposes the graph dialog only when a function can be evaluated.

**Decided:** Keep equation detection and sampling in the math feature rather than in the canvas widget.

**Bugs found:** Flutter is still unavailable, so the parser integration and graph rendering have not been compiled or exercised.

**Pending:** Validate examples such as `y = x²`, `f(x) = 2x + 1`, division gaps, and ordinary text after restoring the Flutter SDK.

## 2026-12-22 — Add compound lookup and structure preview

**Done:** Added a chemistry trigger for common names and explicit compound labels, a PubChem PUG REST client for compound properties, and a contextual molecule panel with the PubChem 2D structure image. Added the Android release internet permission. Verified the caffeine property and PNG endpoints against PubChem.

**Decided:** Use PubChem’s 2D structure PNG for the first renderer while retaining SMILES in the compound model for future interactive rendering.

**Bugs found:** Flutter is unavailable, so the Dart client and screen changes have not been compiled or exercised. Chemistry name detection currently handles a common-name set and explicit labels; broad name extraction remains future work.

**Pending:** Verify compound lookup in the app, expand supported compound detection, and add interactive 3D molecule rendering.

---

## 2026-11-22 — Agent framework setup + project planning

**Done:**
- Converted `blank.pdf` (Gemini design conversation) to markdown.
- Built complete agent framework: `AGENTS.md`, `PLAN.md`, `BACKLOG.md`, `SESSIONS.md`, `DESIGN.md`, `SCHEMA.md`, `SKILL.md`.
- Identified project is a Flutter app targeting Android/iOS with Riverpod state management.
- Existing canvas screen has `BrushTypeChip` bug (iconData param redundancy) — tracked as CANVAS-01.

**Decided:**
- **Target STEM students only** (not artists) — competing with Procreate is a losing battle; STEM niche has no strong competitor.
- **Infinite canvas > fixed pages** — this is the key differentiator from GoodNotes/Notability.
- **Contextual UI** — blank canvas by default; STEM tools appear only when AI detects relevant content.
- **Free tier HTR = Google ML Kit** (offline, free). **Pro tier OCR = Mathpix** (paid, STEM-grade).
- **Backend stack:** FastAPI + SymPy + RDKit + PostgreSQL + Supabase + Stripe.
- **No custom ML training** — use pre-trained SDKs (ML Kit, Mathpix, RDKit, Zero-To-CAD).

**Key insight from blank.pdf:** "You aren't selling a notepad; you are selling an interactive technical notebook that happens to use a pen as the primary input device." The moat = treating ink as *computable data*.

**Bugs found:**
- `_BrushTypeChip` has redundant `iconData` parameter that should be computed internally (CANVAS-01).

**Pending:**
- Fix CANVAS-01 → CANVAS-02 → CANVAS-03 (brush chip rewrite + test validation).
- Then begin ML-01 (Google ML Kit integration).

---

## 2026-11-21 — Initial scaffold

**Done:**
- Flutter project created (`flutter create swordnote`).
- Riverpod, fl_chart, math_expressions, sqflite, google_fonts added to `pubspec.yaml`.
- `CanvasScreen` with `CustomPainter` and `ToolMode` enum built.
- llama.cpp JNI bridge scaffolded (mirrors CupCake pattern).
- Dark engineering theme set up.
- Initial docs: `README.md`, `PRD.md`, `Plan.md`, `Schema.md`, `UI_Spec.md`, `TRD.md`.

**Decided:**
- Use Flutter over Android-native for cross-platform canvas (iOS stylus support matters).
- Mirror CupCake's llama.cpp JNI bridge rather than re-implement.
- `ink` package for pen pressure input.

**Pending:** BrushType chip implementation (discovered iconData param issue).

## 2026-12-22 — Gate equation graphs to Pro

**Done:** Matched the PDF tier split: local handwriting recognition remains available to free users, while graph generation and controls only appear for Pro. Added widget assertions for both tiers.

**Verification:** Widget tests pass.

## 2026-12-22 — Add canvas AI tutor

**Done:** Added the authenticated `/ai/ask` Responses API proxy and canvas question dialog. Free requests use an atomic five-per-UTC-month Supabase counter; Pro requests bypass the free counter. Requests contain recognized note text and title, not raw ink.

**Verification:** 27 Flutter tests and 13 backend router tests pass; Python compilation passes. Flutter analysis reports no errors, with existing warnings/infos. Supabase migration and live OpenAI configuration remain pending.

## 2026-12-22 — Gate CAD and export STEP models

**Done:** Protected CAD load, generation, validation, and STEP export with verified Pro entitlements. Added a CadQuery expression allowlist, binary STEP response validation, authenticated Flutter calls, and Android's system save picker. The existing multi-view photo UI now exposes **Export STEP**.

**Verification:** All 28 Flutter tests and all 17 backend router/CAD tests pass. Flutter analysis has no errors and existing warnings; Android Kotlin compilation is blocked before compilation because the installed NDK license is not accepted. The Pro canvas action captures all current ink into a white-background image and preloads it in the CAD ISO slot. Selected-region capture and live Supabase/model server export remain pending.

## 2026-12-22 — Retrieve saved notes for AI questions

**Done:** Persisted recognized text in SQLite and cloud note state, invalidated the text when ink changes, and added offline keyword retrieval over notes owned by the signed-in account. The AI request now includes relevant saved-note snippets plus the current note, never raw ink.

**Verification:** 30 Flutter tests pass, including retrieval relevance, context size limits, and cloud JSON round-trip. Configured-account and live OpenAI verification remain pending.

## 2026-12-22 — Select canvas regions for CAD

**Done:** Added a visible rectangle selection mode on the canvas. It crops the chosen area to a bounded white-background image and passes it to CAD as the ISO view; the student can add more views before generating.

**Verification:** All 31 Flutter tests pass, including selection bounds and image handoff. Flutter analysis found no errors but retains existing warnings and infos. Live model-server export remains pending.

## 2026-12-22 — Add persisted first-run onboarding

**Done:** Added a three-page intro for handwriting, contextual STEM tools, and free/Pro access. Completion persists in the existing preferences store, skip is available, and returning users go directly to Home.

**Verification:** All 34 Flutter tests pass. Widget tests cover all three pages, skip, completion, and return to Home; a repository test verifies persisted completion. Flutter analysis has no errors but still reports warnings and infos.
## 2026-12-22 — Add canvas grid toggle

**Done:** Added a style-bar control to hide and restore the canvas background grid. The grid remains visible by default.

**Verification:** Added widget coverage for both toggle states. Local Flutter tooling is unavailable in this environment, so analyzer and test execution could not run; CI will verify the pushed change.
## 2026-12-22 — Add stylus pressure support

**Done:** Canvas pointer pressure now scales each stroke segment between 0.5× and 2×. Pressure samples persist in local and cloud note data, and old notes load with neutral pressure.

**Verification:** Added local and cloud JSON round-trip assertions plus legacy JSON coverage. Flutter and Dart are unavailable in this shell; run analysis, all tests, and the Android build in pushed CI.
## 2026-12-22 — Add symbolic equation solving

**Done:** Added a Supabase-verified Pro `/math/solve` endpoint backed by SymPy, with a restricted arithmetic/function parser and support for simple Mathpix LaTeX. Pro canvas users can solve recognized equations and see real solutions.

**Verification:** Eight solver backend tests cover linear/polynomial solving, no-real-solution output, invalid Python rejection, request validation, and Pro authorization. All 31 backend tests pass. Flutter analysis has no errors, all 49 Flutter tests pass, and the Android debug APK builds successfully in CI run 50966677994.
## 2026-12-22 — Match canvas background and grid design

**Done:** Switched to the specified #0D0D0D background and subtle #2A2A2A 1 px dot grid at 32 px spacing. The visibility toggle still controls the dots.

**Verification:** Added pixel-render tests for exact background color, dot placement, spacing, and the hidden-grid state. CI run 50968252304 passed analysis with no errors, all 51 Flutter tests, backend tests, and the Android debug APK build.

## 2026-12-22 — Recognize hand-drawn molecule structures

**Done:** Added Pro-only canvas molecule OCR through the authenticated Mathpix proxy. Mathpix SMILES output now resolves through PubChem into the existing molecule details and 3D panel. Added backend auth/OCR tests and a Flutter widget test.

**Verification:** CI run 50972182696 passed Flutter analysis, all 52 Flutter tests, the backend suite, and the Android debug APK build. Six Mathpix backend tests also pass locally.

## 2026-12-22 — Keep contextual panels usable on compact screens

**Done:** Bounded the canvas result and molecule panels to the available screen height and made their contents scrollable. The Pro molecule OCR widget test runs at the standard 390 × 844 phone viewport, including the recognized structure panel.

**Verification:** CI run 51012732834 passed Flutter analysis, all 52 Flutter tests, backend tests, and the Android debug APK build.
## 2026-12-27 — Start the cross-platform offline-first roadmap

**Done:** Fetched `origin` and based the work on `ui/155-circuit-exam-practice` at `0cbf536ebfc9f97a6a697b4dde70f4d5be38c771`. Audited database, file, PDF, ML Kit, WebView, auth and PWA boundaries and added `docs/ux/CROSS_PLATFORM_ROADMAP.md` with ordered implementation and runtime evidence gates. Queued PLAT-02 for shared offline storage and capability adapters.

**Verification:** Source-level audit and `git diff --check` passed. Runner directories exist for all requested targets; no Android device is attached. Linux and Chromium are available. Windows, macOS and iOS/iPadOS runtime evidence remains unavailable on this host. Flutter SDK initialization is currently fetching tags, so no Flutter command has completed yet.

## 2026-12-27 — Add shared offline database backends

**Done:** Added one database-opening adapter that preserves the existing Android/Apple SQLite path, uses SQLite FFI on Linux/Windows, and uses SQLite WASM with IndexedDB on web. Kept schema version 11 and all upgrade callbacks. Added isolated migration/archive coverage and fixed portable note IDs for JavaScript. Corrected Linux bundle installation to stay in the build directory.

**Verification:** Linux debug app launched and reached its first frame. A real Chromium session created, drew, saved, reloaded and reopened a notebook from IndexedDB. The Linux SQLite test upgraded a v10 database and round-tripped an independent archive. Flutter's full suite passed (1,255 tests); analyzer reported no errors (repository-wide informational lints remain). Android, Apple and Windows runtime checks remain unavailable. PWA installation/offline reload still needs a non-deprecated service worker.

## 2026-12-27 — Add platform capability and file adapters

**Done:** Added shared capability and file access adapters for Android, Apple, desktop, and browser paths. ML Kit digital ink is constructed only on Android/iOS and unsupported platforms receive an explicit local fallback; local math recognition remains available. Updated local text/PDF/archive/diagnostic export paths, redesigned the backup screen responsively, and added a custom PWA app shell cache. Created the Figma phone and desktop backup/restore designs: https://www.figma.com/design/vRkp6UklhYm78aLE2ZMiit

**Verification:** Focused adapter/archive/model/storage tests passed (18 checks). Web and Linux debug builds succeeded. Linux runner launched. Chromium verified offline IndexedDB notes, ink save/reopen, browser archive download and restore preview, and an offline reload screenshot served under the app service worker. Full `flutter test` passed all 1,258 tests. `flutter analyze` reported 1,181 informational lints and no errors or warnings; the command exits nonzero on those infos. Web/Linux debug builds succeeded and the Linux runner launched. Android runtime, PWA install prompt, PDF workflows, full STEM workflows, and Windows/macOS/iOS runtime remain unverified.

## 2026-12-28 — Keep mathematical and multilingual text available offline

**Done:** Bundled SIL OFL Noto Sans, math, Bengali and Tamil fonts as local app assets and made them the app's offline typography/fallback families. Updated the PWA shell cache to v4 to include fonts and the optional configuration asset. The web client config was empty and passed `tools/check_client_config.py`.

**Verification:** Chromium 159 on Linux, with the service worker controlling the page and network disabled, rendered equation→graph→explanation, the physics projectile simulation, circuit exam hint/answer/worked-solution flow, and an imported synthetic PDF preview plus extracted text. The offline app had no console errors or warnings. A manually drawn `x=2+3` math OCR trial returned no candidate; the unit classifier fixture passes, but positive real-browser recognition remains unverified. Responsive web entry was checked at 390×844. Linux debug build and runner reached first frame/app dependencies. Full Flutter tests pass (1,259); analysis reports 1,181 informational lints, zero errors and zero warnings. Android AVD/SDK tooling and a device are unavailable; Windows/macOS/iOS runtime remains unverified.

## 2026-12-28 — Verify the PWA archive workflow offline

**Done:** On the offline Chromium PWA at a 390×844 viewport, opened Backup & restore, generated and downloaded a portable backup, selected that file through the browser chooser, and reached the restore preview. Discarded the preview, leaving the notebook database unchanged.

**Verification:** The downloaded archive parsed with one notebook and schema 1. The service worker served the UI and local storage with network disabled; the browser reported zero console errors and warnings. This verifies offline export and import preview, not an actual independent-copy restore. Android runtime and install-prompt evidence remain outstanding.

## 2026-12-28 — Verify a positive offline math OCR path

**Done:** Repeated the browser math OCR check with the displayed equation's baseline matched. In the offline PWA, the local recognizer returned uppercase `X=2+3` first and retained the exact lowercase `x=2+3` as an explicit review alternative. The earlier raised-baseline sample correctly declined recognition.

**Verification:** HeadlessChrome 159 on Linux, with service worker active and network disabled; top exact match 0/1, any retained exact match 1/1, no-candidate count 0/1, zero console errors/warnings. This proves one retained handwriting candidate only; it does not establish real-writer accuracy or broad equation coverage.

## 2026-12-28 — Verify independent offline archive restore

**Done:** In an isolated source profile, created and drew on a note, exported its schema 1 archive while the service worker controlled the app offline, and imported it with the browser file chooser into a separate clean profile. Confirmed restore as copies, reloaded the destination offline, and reopened the note with its ink stroke intact.

**Verification:** Headless Chromium on Linux; archive preview listed one notebook, the independent destination listed the restored note after reload, and the stroke remained visible on reopen. The clean single-chooser run reported zero console errors. The source profile and generated archive were temporary test data and were removed. This verifies one portable ink-note archive round trip; it does not establish all-record coverage or PWA installation.

## 2026-12-28 — Route CAD image import through the shared file adapter

**Done:** Replaced the CAD screen's `image_picker` dependency with the shared `PlatformFileAdapter` image chooser and explicit empty-file handling. Removed unused `image_picker`, `google_fonts`, and `get_it` dependencies and their now-unused transitive packages.

**Verification:** `flutter pub get`, formatting, all 1,259 Flutter tests, web and Linux debug builds passed. `flutter analyze` reported 1,181 informational lints and zero errors or warnings. Linux runtime created and saved an ink note; after a cold restart the note reopened with its stroke intact. The offline physics practice route showed the first progressive hint. Android SDK licenses were accepted; after cleaning stale generated metadata from an old `/home/sword` checkout path, `flutter build apk --debug` passed. Android runtime is still unverified: the app is ARM64-only and the ARM64 API 36 emulator image cannot run on this x86_64 host; `avdmanager` also reports the system image's missing `devices.xml`. Windows, Apple runtimes, Linux PDF/OCR/archive chooser, and PWA install evidence remain outstanding.

## 2026-12-28 — Verify Linux graph and PDF study workflows

**Done:** On the built Linux desktop runner, entered `y=sin(x)` through the text-to-visualize screen and confirmed the graph, equation, and explanation. Used the native GTK picker to import an isolated generated one-page PDF, rendered its page, and searched `Offline Linux` in extracted text. Saved the PDF into the temporary local bookshelf, closed and relaunched the app with the same isolated data home, then reopened the saved PDF. The previously saved notebook and ink stroke also remained present after restart. Opened the offline kinetic-energy physics example and displayed its progressive hint.

**Verification:** `flutter build linux --debug` succeeded. Runtime was the actual Linux bundle at 1280×720. Local note, ink, and saved PDF copy reopened after cold restart. The PDF page preview displayed `Offline Linux PDF import check`; search returned one matching line on page 1. The native GTK picker emitted two GTK critical diagnostics during the session after chooser interaction, while the selected-file and saved-PDF workflows completed. Also selected a hand-drawn `x=2+3` region and ran built-in local math OCR: `X=Z+3` was first and `X=2+3` was retained as an alternative; lowercase exact `x=2+3` was not retained. This verifies one local OCR invocation and review path, not handwriting accuracy. Linux archive chooser remains unverified. The app and generated PDF live under `/tmp` verification data, separate from existing user notebooks.

## 2026-12-28 — Make the first notebook action obvious

**Done:** Put the New Note action inside the first notebook card so new students can start writing from the explanation. The home screen shows only the secondary Text to visualize action beneath that card; returning students retain Continue Note, New Note, and Text to visualize.

## 2026-12-28 — Put offline chemistry, algebra and quick review on Home

Students can open Chemistry or Math Solver from Home. The chemistry screen links four rotatable models to composition worksheets and accepts custom formulas for molar mass. Plain equations support exact steps and guided practice where available. The graph shows the selected interval separately from exact algebraic results.

Home also reuses the Visualize tab’s draft, lists the latest note once and starts a review of up to five due cards through the planner’s profile checks. The README includes Flutter widget previews at 360 × 760.

Verification covered 1,266 passing Flutter tests, then 71 passing tests after lint cleanup. Flutter analysis reported informational findings only. The phone previews use Flutter widget rendering. Physical Android hardware remains unverified.

## 2026-12-31 — Refresh OCR and platform evidence

**Done:** Updated the Stage 197 and pretrained-model audit to reflect the current alternate-account Kaggle CPU run. Direct Kaggle API status is `RUNNING`; no artifacts are available. Reconciled PLAT-03 with the existing Chromium install/persistence and Linux archive evidence while preserving the outstanding standalone-window, complete-workflow, and OCR accuracy gaps.

**Verification:** Read-only Kaggle status and artifact query; documentation review. No Flutter app, build, or test command was run. Changes are on `ui/288-refresh-ocr-and-platform-evidence`.

## 2026-12-31 — Announce PDF markup state

**Done:** PDF reading controls now include the active pen/highlighter and selected ink color in their accessible tooltip labels. The rendered page description announces the number of saved page marks.

**Verification:** Source inspection and `git diff --check`. No Flutter app, build, or test command was run. Figma MCP remains unavailable because the connected Starter plan has reached its tool-call rate limit. Changes are on `ui/289-accessible-pdf-markup-controls`.

## 2026-12-31 — Audit a compact alternative math recognizer

**Done:** Reviewed TeXlet as an alternative offline formula OCR model. Its 21.6 MB int8 ONNX asset and published HWE score make it a candidate for later evaluation, but the score is not comparable with RealMath. The model is AGPL-3.0-only, the project has no declared license, and HME100K source-data terms remain uncertain. Documented it as unbundled pending licensing review and a compatible evaluation.

**Verification:** Reviewed the model card and upstream MathWriting license. No model was downloaded or run; no Flutter app, build, or test command was run. The last Stage 197 Kaggle status query returned `RUNNING` with no artifacts. Changes are on `ui/290-audit-alternative-offline-hmer`.

## 2026-12-31 — Verify HME100K license metadata

**Done:** Queried Kaggle's dataset API for `cutedeadu/hme100k`; official metadata returns `licenseName: Unknown`. Updated the OCR audit to distinguish this from a Hugging Face conversion's Apache label, which does not prove the original dataset's license. TeXlet remains unbundled.

**Verification:** Authenticated Kaggle metadata query with the user's alternate account; no dataset files were downloaded. No training, app, build, or test command was run. Changes are on `ui/291-verify-hme100k-license-provenance`.

## 2026-12-31 — Track Kaggle OCR training progress

**Done:** Read the live Kaggle log stream for the active Stage 197 CPU run. It has completed four epochs; validation loss decreased from 1.2045 to 0.9330. The expected train/validation/test counts are 8,213/1,026/1,026.

**Verification:** Kaggle reports `RUNNING`; no checkpoint artifact or test metrics are available. The random expression split has no writer IDs and is not canvas-accuracy evidence. No local training, app, build, or test command was run. Changes are on `ui/292-track-kaggle-training-progress`.

## 2026-12-31 — Make formula graph probing keyboard accessible

**Done:** Added left/right arrow stepping to the interactive equation graph and exposed the current x/y value with screen-reader increase/decrease actions. Pointer and touch probing remains available.

**Verification:** `git diff --check` only. Keyboard and screen-reader interaction was not run in a target app. No build or test was run. Changes are on `ui/293-keyboard-accessible-formula-graphs`.

## 2026-12-31 — Declare the PWA mobile viewport

**Done:** Added an explicit device-width, initial-scale and viewport-fit declaration for mobile web and advanced the service-worker cache to v10 so installed clients refresh the changed entry HTML.

**Verification:** Source diff review and `git diff --check`. PWA installation and safe-area behavior were not run in a browser. No build or test was run. Changes are on `ui/294-pwa-mobile-viewport`.
