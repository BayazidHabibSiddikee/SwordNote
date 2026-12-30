# Cross platform and offline first roadmap

Audit baseline: branch `ui/155-circuit-exam-practice`, commit
`0cbf536ebfc9f97a6a697b4dde70f4d5be38c771` (fetched from `origin`). This is a
source audit, not a runtime certification. Platform entry point directories are
present, but their existence and successful compilation do not prove that the
student workflow runs on a platform.

## Compatibility audit

| Area | Current evidence | Gap and required direction |
| --- | --- | --- |
| Flutter targets | Android, iOS, macOS, Linux, Windows and `web/` runner files are checked in. | Retain one Flutter app and verify each real entry point on its supported host. The current machine is Linux; no Apple or Windows host is available here. |
| Notebook database | `CanvasRepository` opens `swordnote.db` through `sqflite`, schema version 11. Upgrade callbacks 2–11 are additive and existing repository APIs depend on sqflite `Database`/`Transaction`. | Linux, Windows and browser need a compatible database factory. Put database location/opening behind one adapter while retaining the v11 schema and executing the same upgrade chain. Verify old-database upgrades and archive round trips before changing storage. |
| Portable archive | `StudyArchive` validates a bounded JSON archive and `StudyArchiveRepository` copies notes and related study rows transactionally. `ArchiveFiles` already branches for Android, Apple and desktop; `canSave` is false on web. | Add browser file selection/download behavior and keep all platform file access behind an adapter. Prove imports never overwrite and preserve ink, studies, images and relationships. |
| File import/export | `file_selector`, `android_file_picker` and `file_picker_darwin` are directly imported by feature data code. `path_provider` is a shared dependency. | Centralize platform-specific choosing/saving and storage paths. Keep unsupported operations explicit; test cancellation and large-file bounds per platform. |
| PDF | `pdfrx` is called directly by PDF source code. The reader can add a rendered page image as a notebook visual, then the existing canvas ink tools can mark it. The image is embedded in the notebook and portable archive; the complete original PDF still needs a bookshelf copy. | Verify rendering, text extraction, page-image insertion, ink overlay, and archive round trip on each target. Keep local PDF import optional and explain that a page image is not a full-document backup. |
| Handwriting and OCR | `google_mlkit_digital_ink_recognition` is imported directly by the shared model service. The repository also contains local math recognition code and ML Kit feature/diagnostic screens. | Hide ML Kit behind a capability adapter with Android/iOS implementation and truthful unsupported fallbacks. Keep local math recognition independent and available where its pure-Dart path works. Do not present ML Kit as available on web or desktop. |
| Graph and STEM study | `math_expressions` and `fl_chart` are local dependencies; the visual preview and circuit practice live in the source tree. | Keep equation entry, graph evaluation and authored offline examples local. Verify graph → equation → explanation on compact and wide layouts and persist/reopen actual work. |
| Web content | `webview_flutter` is used for the optional Desmos view, with an existing local `fl_chart` fallback. | Treat the embedded web view as optional. Local graphing must remain functional if a host has no supported web view or no network. |
| Authentication and cloud | Supabase is initialized only with validated public config, and its provider can be null. Secure storage is used for account session storage. | Keep account/sync features disabled without configuration, preserve offline guest notebooks, and ensure no service role key or other privileged secret enters client assets. Avoid paid API dependencies in core flows. |
| PWA | `web/manifest.json` declares standalone display and icons. | Replace starter metadata, verify installability and offline reload from a production-style served build, and test browser persistence and file import/export. A manifest alone is not PWA or offline evidence. |
| Desktop and accessibility | Linux/Windows/macOS runner scaffolding exists; no complete responsive/accessibility evidence was found in this source audit. | Verify keyboard focus and shortcuts, mouse and stylus interaction, scaling, semantics, touch targets, and narrow/wide layouts on real runners. |
| CI and services | The repository contains a GitHub Actions workflow and optional backend/service code. | This roadmap does not depend on Actions or paid services. Do not invoke Actions as evidence; use local host tools and real target devices. Optional services stay disabled when not configured. |

## Ordered work and evidence gates

1. **Compatibility and roadmap (this stage).** Record dependency/platform gaps and
   host evidence. No target is called supported solely from runner scaffolding.
2. **Shared offline storage and adapters.** Introduce storage, file, PDF,
   handwriting and authentication capability interfaces; retain schema v11 and
   every existing migration. Add cross-platform database and archive fixtures,
   including upgrade from existing schema versions and independent-copy restore.
3. **Android, Linux and web/PWA.** On Android, verify a device/emulator workflow.
   On Linux, launch the desktop runner. On web, install and reload the PWA. For
   each, create a notebook, write and type an equation, run local OCR where
   available, graph it, complete circuit exam practice, close/reopen, and
   import/export a portable archive. Record exact device/browser/OS and results.
4. **Windows, macOS and iOS/iPadOS.** Build and launch on the appropriate host
   and verify the same student workflow. A compile-only result is recorded as a
   build check, not runtime verification. This Linux host cannot certify Apple
   or Windows runtime behavior.
5. **Release regressions.** Run security, accessibility, responsiveness,
   performance, clean-install and upgrade checks on each available host. Record
   unsupported capabilities and every evidence source. Do not publish binaries
   or production releases during these stages.

## Baseline and evidence ledger

The shared storage factory, file import/export adapter and platform capability model now exist. Digital Ink is constructed only on Android/iOS; local math OCR is independent. Archive, source import, text export and diagnostics use the shared file adapter. Authentication remains behind the existing optional, nullable Supabase configuration rather than a new injectable auth adapter, and PDF engine coverage still needs host verification.

Stage 168 adds an explicit PDF reader action that inserts the current rendered page into the open notebook as an embedded diagram image. It reuses the canvas ink tools and the existing notebook/archive visual serialization. The insertion is limited to 3 MiB of PNG data to remain within the archive's 4 MiB base64 image bound. Widget evidence covers passing the reader preview to the insertion action; actual canvas persistence and cross-platform archive round trips still need runtime verification.

The dependencies requiring adapter review are declared in `pubspec.yaml`:
`sqflite`, `path_provider`, `shared_preferences`, `flutter_secure_storage`,
`file_selector`, `android_file_picker`, `file_picker_darwin`, `pdfrx`,
`google_mlkit_digital_ink_recognition`, and `webview_flutter`. Their presence in
the lockfile does not establish a supported backend on every target.

| Target | Source files present | Runtime evidence collected | Status |
| --- | --- | --- | --- |
| Android | Yes | Accepted all eight SDK package licenses and installed command-line tools, platform tools, Android 35/36 platforms, build tools, NDK 28.2.13676358, CMake 3.22.1, emulator and API 36 ARM64 Google APIs image. A clean `flutter build apk --debug` passed. AVD tooling could not create the ARM64 device because the image lacks `devices.xml`; a manually configured emulator reports ARM64 is unsupported by QEMU2 on this x86_64 host. App ABI remains arm64-only. | Debug build checked; actual Android device/runtime, persistence, file picker, ML Kit and JNI remain unverified. Requires an ARM64 Android device or suitable host. |
| Linux | Yes | Debug bundle built and launched in a temporary isolated data home. Created a notebook, drew an ink stroke and saved it; after closing and relaunching, the note appeared and reopening it showed the stroke. Entered `y=sin(x)` in the actual desktop UI and saw the graph, equation and explanation. Opened a generated one-page PDF through the GTK file picker, rendered it, searched its extracted text offline, saved a local copy, cold-restarted and reopened the saved copy. The real offline physics practice route opened the kinetic-energy example and displayed its first progressive hint. Selected hand-drawn `x=2+3` and invoked the built-in local math OCR: top candidate was `X=Z+3`; one retained alternative was `X=2+3`; lowercase exact `x=2+3` was not retained. SQLite FFI schema migration/archive test passed on Linux. | Runner, local SQLite note and saved PDF persistence after cold restart, ink reopen, graph/equation/explanation, PDF render/text search, physics hint, and one local math OCR interaction are runtime-checked. The OCR sample contains a digit substitution and case mismatch, so it does not establish useful accuracy. Archive chooser/round trip and the full student workflow remain unverified. The native GTK chooser emitted two GTK critical diagnostics during the session after use; the selected file and app workflows completed. |
| Web/PWA | Yes | Chromium service worker v4 controlled real app pages and served offline. IndexedDB notebook/ink persistence and reopen were checked in the prior stage. At 390×844, the equation entry screen rendered responsively. Offline `y=sin(x)` produced the graph, equation and explanation; Science Lab rendered its projectile simulation; circuit practice showed a progressive hint, accepted `6`, and showed the worked solution. A locally generated one-page PDF was selected through the browser file chooser and PDFium rendered and extracted its text. The built-in math OCR ran offline on a manually drawn `x=2+3` sample. It returned `X=2+3` as top candidate and retained the exact lowercase `x=2+3` as a review alternative (top exact 0/1, any retained exact 1/1). This verifies one supported real-browser case, not general writer accuracy. In a separate browser profile, an ink note was exported offline, imported through the file chooser, restored as a copy, then reopened with its ink after an offline reload. | Browser storage, drawing, graph/explanation, physics animation, circuit practice, PDF render/text extraction, archive export/import, and offline launch are runtime-checked. One independent archive restore retained ink through offline reload/reopen. PWA installation and the full workflow remain unverified. OCR has one positive retained real-browser sample; general accuracy is unverified. |
| Windows | Yes | Not collected; this Linux host is not a Windows runtime | Unverified |
| macOS | Yes | Not collected; requires macOS | Unverified |
| iOS/iPadOS | Yes | Not collected; requires macOS and an iOS/iPadOS runtime | Unverified |

This baseline is updated only when a real check produces evidence. In
particular, host SQL tests, Flutter widget tests, and successful builds must be
named as such and must not be presented as native persistence or runtime proof.
For stage 2, a Linux SQLite FFI test created a v11 notebook, simulated a v10
database missing its v11 table, reopened and migrated it, then archived and
restored the notebook into an independent database. The full Flutter suite
passed with 1,255 tests on the storage stage. On the adapter stage, all 1,258
tests passed; `flutter analyze` reported 1,181 informational lints and no errors
or warnings (the command exits nonzero on informational lints). On Dec 28, HeadlessChrome 159 on Linux additionally verified the equation→graph→explanation layout, projectile animation, circuit practice hint/check/worked solution, PDF import/render/text extraction, and responsive entry screen at 390×844 while offline. Noto math/Bengali/Tamil font assets and the empty optional config are cached. The first web OCR attempt used a raised equals sign and declined it. A correctly baselined redraw then retained the intended lowercase `x=2+3` as an alternative to the uppercase top candidate; this is one sample, not an accuracy result. A separate Chromium profile exported an ink note, imported and restored it as a copy, then reloaded offline and reopened the stroke; that clean pass had zero console errors. Linux runtime additionally saved and reopened an ink note after cold restart, rendered an offline `y=sin(x)` graph with its equation and explanation, imported and rendered a one-page PDF through the desktop chooser, searched its extracted text, and saved/reopened that local PDF copy after cold restart. Linux's local math OCR ran on a hand-drawn `x=2+3` selection; it returned `X=Z+3` first and retained `X=2+3` but not lowercase exact `x=2+3`. This confirms one local path only and exposes a digit substitution/case mismatch; it is not an accuracy result. The native GTK chooser emitted two GTK critical diagnostics during the session after use, though the workflows succeeded. Linux archive file chooser remains unverified. Android's eight SDK package licenses were accepted and a clean debug APK build passed. The API 36 ARM64 emulator image cannot run on this x86_64 host; `avdmanager` also rejects the image because `devices.xml` is missing. Android runtime, PWA installation and broader cross-platform workflows remain unverified.
