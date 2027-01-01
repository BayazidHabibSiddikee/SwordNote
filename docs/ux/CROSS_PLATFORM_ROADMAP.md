# Cross platform and offline first roadmap

Audit baseline: branch `ui/155-circuit-exam-practice`, commit
`0cbf536ebfc9f97a6a697b4dde70f4d5be38c771` (fetched from `origin`). This is a
source audit, not a runtime certification. Platform entry point directories are
present, but their existence and successful compilation do not prove that the
student workflow runs on a platform.

## Compatibility audit

| Area | Current evidence | Gap and required direction |
| --- | --- | --- |
| Flutter targets | One Flutter source tree includes Android, iOS, macOS, Linux, Windows and web runners. Linux and web release builds and an ARM64 Android debug build succeeded on this host; prior Android emulator, Linux desktop and Chromium runtime evidence is listed below. | Native iOS/iPadOS, macOS and Windows runtime behavior remains unverified because this host cannot run those targets. Build evidence alone does not certify them. |
| Notebook database | `openLocalDatabase` dispatches to sqflite on Android/iOS/macOS, SQLite FFI on Linux/Windows and SQLite FFI WASM in the browser. `CanvasRepository` uses schema v13 with additive migrations 2–13; v13 adds per-page marks for saved PDFs. Linux and browser persistence and Android emulator cold reopen have earlier runtime evidence below. Stage 297 adds a genuine v11 table fixture for the v11→v12 source-column upgrade; it has not been run. `test/core/storage/local_database_test.dart` now adds a v12→v13 fixture; it has not been run. | The v11→v12 and v12→v13 upgrades and clean-install behavior have not been checked. Repeat upgrade and real persistence checks on each available native host; Windows, macOS and iOS/iPadOS still require their own hosts. |
| Portable archive | Schema 4 includes notebooks, ink, embedded diagrams, saved PDF bytes, reading position, PDF page marks and reviewed-text recognizer source; schema 1–3 JSON remain readable with empty source metadata/marks. Transactional copy restore and actual Linux, browser and Android emulator picker flows have evidence in Stages 182–187 for schema 2. Stages 295 and 302 add unrun host-SQLite repository round-trip coverage for schema 3 PDF bytes, multi-chunk reconstruction, reading position and OCR provenance. `test/features/archive/study_archive_test.dart` and `test/features/sources/pdf_bookshelf_test.dart` now add schema 3 compatibility and schema 4 mark round-trip cases; they have not been run. | Physical Android file-picker behavior, cancellation and larger-file limits remain separate checks. Windows, macOS and iOS/iPadOS picker flows are not verified here. |
| File import/export | `PlatformFileAdapter` uses `file_selector`, `android_file_picker` and `file_picker_darwin`; archive, PDF/source import, text export and diagnostics use this boundary. GTK, browser and Android emulator paths have runtime evidence. | Keep unsupported operations explicit; exercise cancellation, large files and each native save/open dialog on Windows, macOS and iOS/iPadOS when those hosts are available. |
| PDF | The local `pdfrx` adapter renders and extracts text; a per-notebook bookshelf stores source PDF bytes, reading position, and per-page pen/highlighter marks. Students can add a rendered page image to the notebook canvas and mark it with the existing ink tools. Android, Linux and web PDF flows and prior archive preservation have evidence below; the new persisted PDF-mark path has not been runtime checked. | Fresh native iOS/macOS/Windows PDF entry-point checks, page-mark reopen/archive round trip and large-document performance remain open. |
| Handwriting and OCR | `DigitalInkAdapter` selects Google ML Kit Digital Ink on Android/iOS. `TextImageOcrAdapter` adds ML Kit Latin image-text candidates on Android/iOS. When Digital Ink is not installed, the candidate remains editable and the canvas offers explicit model setup. Local symbol OCR and the Stage 198 RealMath model remain offline on all configured targets; Stage 198 leads explicit math OCR and Stage 192 remains available as a compact alternate. | Native Text Recognition runtime is not verified yet. Digital Ink and ML Kit image text do not establish reliable two-dimensional math OCR; Stage 198 live-canvas accuracy and platform runtime are unverified; web/desktop handwriting-to-text is not offered. |
| Graph and STEM study | `math_expressions`, local visualization models and `fl_chart` support offline equations, graphs, examples and circuit practice. Prior Android, Linux and PWA runtime evidence covers parts of these flows. | Verify complete student workflows on compact and wide layouts, persist/reopen each study result, and keep unsupported inputs explicit. |
| Web content | `webview_flutter` is used for the optional 3D molecule viewer. Graph visualization uses local `fl_chart` on every platform and does not need a web view or network. | Keep the molecule viewer optional and show an explicit fallback when its online library is unavailable. |
| Optional chemistry lookup | PubChem compound and structure lookup remains an online enrichment feature. `PubChemService` now uses Dio instead of `dart:io` `HttpClient`, allowing the default platform HTTP adapter to serve native and browser clients. | Browser CORS, offline failure messaging, and lookup behavior still need runtime evidence. The offline chemistry lessons and locally entered structures must remain usable without PubChem. |
| Authentication and cloud | Supabase is initialized only with validated public config, and its provider can be null. The UI-facing authentication contract exposes an app-owned account value rather than a Supabase `User`. Secure storage is used for account session storage. | Keep account/sync features disabled without configuration, preserve offline guest notebooks, and ensure no service role key or other privileged secret enters client assets. Avoid paid API dependencies in core flows. |
| PWA | Chromium install prompt and offline notebook/ink/archive persistence were verified in Stage 193; v9 now also cold-starts offline without the `.env` asset. | Standalone-window launch, screen-reader behavior, browser permission/file-picker coverage and a post-v9 full notebook workflow still need evidence. |
| Desktop and accessibility | Linux desktop runner has persistence, graph and PDF runtime evidence. Compact diagrams and short-window onboarding have source changes; the web onboarding layout was viewed at 780×438. Canvas undo/redo keyboard shortcuts have focused widget-event coverage. | Full keyboard-only, screen-reader, high-contrast, scaling, stylus, touch-target and desktop runtime checks remain open. Windows/macOS require their hosts. |
| CI and services | Optional backend/service code remains in the repository. No GitHub Actions workflow is tracked. | This roadmap does not depend on Actions or paid services. Use local host tools and real target devices for evidence. Optional services stay disabled when not configured. |

## Ordered work and evidence gates

1. **Compatibility and roadmap (this stage).** Record dependency/platform gaps and
   host evidence. No target is called supported solely from runner scaffolding.
2. **Shared offline storage and adapters.** Introduce storage, file, PDF,
   handwriting and authentication capability interfaces; retain current schema
   v13 and every existing migration. Add cross-platform database and archive
   fixtures, including upgrade from existing schema versions and independent-
   copy restore.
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

The shared storage factory, file import/export adapter and platform capability model now exist. Digital Ink is constructed only on Android/iOS; local math OCR is independent. Archive, source import, text export and diagnostics use the shared file adapter. Authentication now has an injectable adapter whose default remains unconfigured when Supabase is absent. PDF runtime evidence exists on Android and Linux; the Stage 178 dispatch layer still needs a fresh host run.

Stage 168 adds an explicit PDF reader action that inserts the current rendered page into the open notebook as an embedded diagram image. It reuses the canvas ink tools and the existing notebook/archive visual serialization. The insertion is limited to 3 MiB of PNG data to remain within the archive's 4 MiB base64 image bound. Widget evidence covers passing the reader preview to the insertion action; actual canvas persistence and cross-platform archive round trips still need runtime verification.

Stage 171 adds the Stage 170 RealMath model as a review-only offline candidate.
Its random sample split has 10,265 images (8,213 train, 1,026 validation,
1,026 test), with no writer IDs available. Test exact sequence match is
33.14% and token error rate is 48.42%; this is a modest baseline, not reliable
general handwriting recognition. ONNX export parity against PyTorch was checked
at decoder token lengths 1, 3 and 12. The Linux debug bundle and Android debug
APK both compile and contain the model assets; no Android device was available
for runtime verification.

The release web build was launched in Chromium 157.0.8103.78 on Linux. Its v8
service worker cached both ONNX models and both local WASM runtimes. With the
network disabled and the page controlled by that service worker, the actual
ONNX Runtime Web encoder and decoder completed inference and returned finite
logits of shape `[1, 1, 39]`. The smoke tensor was blank, so this proves offline
runtime execution only, not handwriting accuracy or canvas-to-model accuracy.
The PWA install flow and full notebook workflow were not re-run in this stage.

Stage 172 adds width-3 ONNX beam decoding and exposes up to three ranked image
hypotheses to the existing editable candidate review flow. Kaggle version 2
evaluated the same 1,026-item random test split as Stage 170. Width 3 measured
34.89% exact match and 49.72% token error rate. Width 5 top-k recall was
46.98% for top three and 52.05% for top five, while top-one exact match stayed
at 34.89% and token error rate rose to 50.62%. See
[`realmath-beam-stage172-evaluation.json`](../recognition/realmath-beam-stage172-evaluation.json).
The split has no writer IDs and does not validate real canvas strokes, so these
metrics do not establish general handwriting accuracy. ML Kit remains a
separate Android/iOS timestamped-stroke recognizer; the ONNX path handles
selected-region rendered ink and is available in principle on all bundled
ONNX targets, subject to each platform's runtime verification.

Stage 192 trained an augmented checkpoint on the same RealMath split. Exact
match increased from 33.14% to 47.17%, and token error rate decreased from
48.42% to 36.09%. Stage 198 exports that checkpoint as `realmath-hmer-v2` and
switches the offline candidate and PWA cache list to the new assets. The
exporter's maximum absolute PyTorch/ONNX parity difference is `7.87e-6`.
These results still cover only the random RealMath image split; the v2 app
assets need actual canvas and per-platform runtime checks before making broader
recognition claims. A Flutter 3.50.4 Linux release bundle contained the v2
encoder, decoder and vocabulary, and the app reached its first-frame callback;
the app also ran v2 on a drawn `x = 2 + 3` selection, returning `x2+3` with
`2 + 3` among editable alternatives. The full equation was not recognized.
After app relaunch, the test note and its strokes persisted. This confirms one
Linux runtime path but is not evidence of reliable OCR. A later Stage 198
Kaggle GPU run improved the same RealMath image split; its checkpoint remains
outside the app pending live-canvas evaluation.

Stage 181 screened the public UniMERNet tiny checkpoint on a 256-item prefix
of that seeded test split. It measured 34.38% exact match, 99.08% character
error and 0.68 seconds per image on Kaggle CPU. This is a small screening run;
its character error is not directly comparable with Stage 170–172 token error,
and it does not demonstrate better canvas recognition. The model is not
integrated. See [the Stage 181 evaluation](../recognition/unimernet-stage181-evaluation.json).

Stage 173 moves timestamped-stroke recognition behind `DigitalInkAdapter`.
Android/iOS select the ML Kit adapter; web and desktop select an unavailable
adapter with the existing explicit fallback. The one-time Wi-Fi model setup,
local recognition, writing-area context, timestamps, and ranked candidates are
preserved. The focused platform and OCR tests passed (18 tests), and
`flutter build linux --debug` succeeded. These checks validate interface
selection and Linux compilation. Later on API 36 x86_64 with
`libndk_translation.so`, the ARM64 debug APK installed and launched through the
emulator bridge. A real notebook was created, ink strokes were drawn, the app
was force-stopped, and the saved notebook reopened with the strokes intact.
Selected-region Math OCR ran on a rough hand-drawn sample and returned `5 5`,
so the runtime path executed but did not recognize that sample correctly. The
English ML Kit model was not installed, and native ML Kit recognition was not
verified. Typing `y=sin(x)` in the visualizer displayed its graph, equation,
calculated value and explanation. PDF import and exam-practice interaction
were not checked on Android in this pass. This work is on the sequential
branch `ui/173-handwriting-capability-adapter`.

Stage 174 caps shared study chart frames at 220 logical pixels when the
available width is below 600 logical pixels, while retaining the 300-pixel
maximum on wider layouts. The graph-first widget test checks both the narrow
and wide constraints; the graph-first test file (7 tests) and Smart Visual
card test file (2 tests) passed. `flutter analyze` reported informational
deprecation lints only. The updated ARM64 debug APK built and installed on the
API 36 emulator and returned to the saved-notebook home screen after launch.
The compact chart was not separately captured in the Android UI, so this stage
has widget-test evidence for sizing and launch evidence for Android, not an
Android visual acceptance check. This work is on the sequential branch
`ui/174-textbook-sized-study-visuals`.

Stage 175 used the running Android app and Android document picker to import a
local one-page PDF into Reading Sources. The PDF reader rendered its page, and
offline extracted-text search for `kinetic` found the matching text on page 1.
The physics practice examples screen also opened from the visualizer; choosing
the kinetic-energy example populated the supported local solving form. This
does not verify a complete exam attempt or its progressive hint flow. These
checks cover PDF import, render, and extracted-text search on this Android
emulator only; PDF annotation, save/reopen, and export/import remain open.
This work is on the sequential branch `ui/175-android-pdf-reading-evidence`.

Stage 176 completed a real Android emulator interaction with Circuit exam
practice. The first series-resistor question accepted the correct answer and
showed its worked solution. The second parallel-resistor question displayed
its first progressive hint and its worked solution after reveal. This verifies
the Android entry point, answer checking, hint display, and solution reveal;
it does not cover all six questions, saved-attempt persistence, or a physical
device. This work is on the sequential branch
`ui/176-android-exam-practice-evidence`.

Stage 177 fits a rendered PDF page image to 88% of the canvas width and 82% of
its height on compact viewports, while retaining 560×760 logical-pixel caps on
wider canvases. The proportional fit keeps the whole printed page in view
before the student writes over it. Two sizing tests cover phone and wide
viewports, and the existing PDF page visual handoff test passed. A Linux debug
build succeeded. On the Android emulator, adding a PDF page image and drawing
a pen mark over the white page worked before this sizing correction; the
updated compact fit has test and Linux build evidence only, not a second
Android runtime check. This stage is on the sequential branch
`ui/177-fit-pdf-pages-to-canvas`.

Stage 178 adds `PdfRenderingAdapterFactory` around the existing pdfrx-backed
session. Android, iOS, Linux, macOS, Windows, and web select the local pdfrx
implementation under current capability declarations; Fuchsia receives an
explicit unsupported implementation. The adapter tests cover those selections
and the unsupported failure. The adapter, PDF importer, and text-search tests
passed, and Linux debug plus Android ARM64 debug builds succeeded. Native PDF
runtime was previously exercised on Android and Linux, but the new dispatch
layer has not been re-run on either device entry point. This stage is on the
sequential branch `ui/178-pdf-rendering-adapter`.

Stage 179 introduces `AuthenticationAdapter` as the UI-facing contract and
provides the existing optional Supabase service through that contract. With no
Supabase client configured, the provider stays offline and sign-out reports an
explicit `AuthNotConfiguredException`. Focused auth and subscription tests and
host builds are recorded with the branch commit. No configured account
provider or authenticated runtime was available for verification. This stage
is on the sequential branch `ui/179-authentication-adapter`.

Stage 180 adds an integration check that saves an embedded PDF-page image and
handwritten strokes to the local notebook database, reopens them, then restores
an independent archive copy with both the image bytes and marks intact. This
checks notebook and portable archive serialization; it does not exercise a
native PDF renderer or OS file picker. Full bookshelf PDF bytes and reading
position were outside the portable archive format at this stage. This stage is
on the sequential branch `ui/180-pdf-visual-archive-evidence`.

Stage 182 upgrades the portable JSON archive to schema 2 and includes saved PDF
bytes, their SHA-256 digest, document metadata and last page. Import reconstructs
the existing chunked bookshelf rows with fresh document IDs inside the same
restore transaction; schema 1 archives remain importable. Host SQLite tests
exercise PDF bytes and position round trips and rollback when a chunk insert
fails. Android, Linux and web OS file-picker round trips remain unverified. This
stage is on `ui/182-portable-pdf-archive`.

Stage 183 rebuilt the release web entry point and opened it in Chromium
157.0.8103.78 on Linux. In a fresh guest profile, the actual Backup & restore
screen displayed schema 2 and the saved-PDF count; consenting to save an empty
guest archive emitted a browser download with the `.swordnote.json` filename,
and the UI reported success. This verifies the web export control and browser
download path for an empty archive only. It does not verify notebook data,
browser file import, or a PDF-containing archive round trip. The temporary
browser session showed four Chromium WebGL GPU-stall warnings during startup;
there were no JavaScript console errors. The Stage 183 branch is
`ui/183-web-pdf-archive-evidence`.

Stage 184 exercised the schema 2 archive flow in the release PWA in Chromium
157.0.8103.78. The app imported a synthetic one-page PDF through the web file
input change path, rendered it with PDFium, saved it to the notebook, and
prepared an archive showing one notebook and one saved PDF. The browser export
Blob was 1,563 bytes; those exact bytes were selected again through the web
file input, validated as schema 2, and restored as a copy. After the service
worker controlled the page, network access was disabled and the app reloaded;
the restored notebook and saved PDF reopened and the PDF page rendered. No
JavaScript console errors were recorded. The file was supplied as a synthetic
browser `File` in the input `change` path, so the native OS file dialog was not
tested. PWA installation and handwriting are not established by this check.
The Stage 184 branch is `ui/184-web-pdf-archive-roundtrip`.

Stage 185 completed the Linux schema 2 archive round trip through the actual
GTK file chooser. The archive was exported through the Linux save flow in
Stage 182, then selected in the Linux restore flow and restored as copies. In
the isolated SQLite profile, the UI reported that independent copies were
restored; metadata-only checks found two notebook rows, two PDF document rows
with distinct IDs, matching SHA-256 and byte length, both at the archived page
2 of 10, and two chunk rows. The Linux PDF bookshelf reopened the restored
copy in the app at physical page 2 of 10. PDF contents were not inspected.
The current Linux debug build succeeded. The Stage 185 branch is
`ui/185-linux-pdf-archive-roundtrip`.

Stage 186 built and launched the Android debug app on the API 36 x86_64
Google APIs emulator. Using Android's native document picker, it selected the
schema 2 archive produced in Stage 182, previewed one notebook and one saved
PDF, restored it as a copy, opened the restored notebook, and reopened the
copied `blank.pdf` at physical page 2 of 10 from its PDF bookshelf. The app
reported that independent copies were restored. This is Android emulator
evidence for native archive import and PDF copy reopening; Android archive
export, ML Kit recognition/model download and physical-device behavior remain
unverified. The Stage 186 branch is `ui/186-android-pdf-archive-roundtrip`.

Stage 187 exercised Android archive export and reimport end to end on the API
36 x86_64 emulator. The app's native save picker wrote a schema 2 JSON file
to Downloads; the saved file was pulled back and structurally checked as
140,604 bytes with one notebook and one PDF. The app then selected that exact
file through its native open picker, previewed it, restored it as a copy, and
the notes library showed two locally saved notebooks. This verifies Android
native archive export/import and additive restore for the tested notebook/PDF
fixture. The copied PDF had already been reopened in Stage 186. Physical-device
behavior and ML Kit recognition/model download remain unverified. The Stage
187 branch is `ui/187-android-archive-export`.

Stage 189 downloaded the English ML Kit Digital Ink model through the explicit
Wi-Fi setup action on the API 36 x86_64 Google APIs emulator. The installed
model remained available after restarting the app. With Wi-Fi and mobile data
disabled and Android reporting no active default network, the on-device
diagnostic recognized one synthetic `F = mg` sample in 2,139 ms. Its five
reported hypotheses were `FEMA`, `F=MA`, `F=Ma`, `F=M`, and `FMA`; none matched
the expected equation. This proves that model setup and native stroke
recognition ran locally on this emulator, but also records a clear failure on
the sample. It is one authored diagnostic drawing, not an accuracy estimate,
and does not establish physical-device behavior. ML Kit Digital Ink is
timestamped-stroke recognition; it is not scanned-page OCR or mathematical
layout reconstruction. The Stage 189 branch is
`ui/189-android-mlkit-offline-run`.

Stage 190 caps the shared textbook graph frame at 250 px on larger layouts and
190 px on compact layouts, down from 300 px and 220 px. The PDF reader now
opens a separate full-screen page view with accessible page labeling and up to
5× interactive zoom; its existing page-image-to-canvas action remains the
annotation path. Three focused widget suites passed (five tests total), and
`flutter build apk --debug --no-pub` succeeded. On the API 36 x86_64 Google
APIs emulator, the ARM64 debug APK ran through the emulator translation bridge.
A locally generated one-page PDF was selected through Android's document
picker, rendered, opened in the zoom view, added as an image to the notebook
canvas, marked with the pen, saved, and visibly retained with the mark after
leaving and reopening the notebook. This is emulator evidence for a synthetic
PDF and a single saved canvas mark; it is not physical-device evidence. The
Stage 190 branch is `ui/190-book-scale-pdf-reading`.

Stage 191 evaluated the pinned UniMERNet-tiny model on Kaggle CPU against all
1,026 rows of the existing seeded RealMath expression test split. It reached
30.12% exact match, 101.96% character error, and 0.663 seconds mean inference
per image over 901.8 seconds. The matching-split exact match is below the
existing RealMath candidate's 33.14%; the character-error and token-error
figures use different units. This result does not justify replacing the
existing candidate, and neither model has writer-disjoint or representative
canvas accuracy evidence. The Stage 191 branch is
`ui/191-unimernet-full-benchmark`.

Stage 193 served the current release web bundle locally in Chromium 157.0.8103.78.
Chromium showed the SwordNote installation confirmation and, after installation,
the browser toolbar changed to “Open in app”. In a fresh isolated profile, the
manifest declared standalone display and the app registered its service worker
with cache `swordnote-static-v8`. After DevTools network emulation was set to
offline, reloading still rendered the Flutter app. While offline, a new notebook
was created, titled, drawn on with the pen, and saved; the home screen showed it
as locally saved, and reopening it retained the ink. The check used a temporary
browser profile and an authored synthetic stroke. It verifies offline page and
notebook persistence plus install availability; this run did not separately
confirm launch in a standalone window, use the OS file picker, or exercise web
handwriting recognition. The Stage 193 branch is
`ui/193-web-pwa-install-offline`.

Stage 194 makes onboarding text capability-aware. Android/iOS copy describes
the one-time English model setup and warns students to review recognition
suggestions; other targets now say that ML Kit handwriting-to-text is not
available there and direct students to saved ink, typed equations, and local
math recognition. The two startup widget suites passed (seven tests total) on
the Linux host. This is UI copy/test evidence, not a new OCR accuracy result or
Android/iOS runtime check. The Stage 194 branch is `ui/194-honest-ink-onboarding`.

Stage 195 adds a startup regression assertion for the Linux capability fallback
copy. The test pins `defaultTargetPlatform` to Linux and confirms the real app
entry point explains that ML Kit handwriting-to-text is available on Android
and iOS, while the rest of onboarding remains visible. All six tests in the
startup gate suite passed. This checks platform-specific copy selection, not a
Linux desktop runner or an OCR implementation. The Stage 195 branch is
`ui/195-onboarding-fallback-regression`.

Stage 196 fixed Linux release-bundle packaging for the downloaded ONNX Runtime.
The bundle now copies the full `libonnxruntime.so` symlink chain, and the
runtime plugin uses `$ORIGIN` instead of an absolute checkout build path. The
Linux release build succeeded. A copy of the bundle launched from `/tmp`, and
`ldd` resolved ONNX Runtime from that relocated bundle's own `lib/` directory.
In a fresh XDG profile, the native release entry point showed the Linux
handwriting fallback; a locally saved notebook and synthetic pen stroke
survived navigation, app termination, relaunch, and reopening. This verifies
Linux release startup and local ink persistence in an isolated profile. In the
relocated app, selected-ink Basic maths recognition returned `1` with `7` and
`6` alternatives for a deliberately rough synthetic stroke sample. This
confirms that the UI returns local suggestions, but the sample was misread and
does not measure OCR accuracy. Native stroke recognition showed its Android/iOS
unavailable fallback as expected. PDF/file-picker flows in this release build
and other operating systems were not checked here. The Stage 196 branch is
`ui/196-linux-release-cold-persistence`.

After the Stage 172 changes, `flutter build web --release` succeeded. The
release bundle contains both ONNX models, the vocabulary, and the vendored
ONNX Runtime Web files. Chromium 157 loaded the release entry point and
requested the model assets from a local HTTP server. This checks packaging and
startup; this pass did not run OCR from the canvas or verify offline reload.
The complete Flutter test suite then passed with 1,273 tests on this branch.
These are automated regressions and do not certify native ML Kit behavior or
target-device workflows.

The dependencies requiring adapter review are declared in `pubspec.yaml`:
`sqflite`, `path_provider`, `shared_preferences`, `flutter_secure_storage`,
`file_selector`, `android_file_picker`, `file_picker_darwin`, `pdfrx`, `dio`,
`google_mlkit_digital_ink_recognition`, and `webview_flutter`. Their presence in
the lockfile does not establish a supported backend on every target.

| Target | Source files present | Runtime evidence collected | Status |
| --- | --- | --- | --- |
| Android | Yes | API 36 x86_64 Google APIs emulator booted. Earlier checks built and launched the ARM64 debug APK through the translation bridge, created an offline notebook, drew ink, force-stopped and reopened it, exercised a graph, one selected-region OCR sample, PDF import/render/search and page-image annotation, and two circuit practice questions. Stages 186–187 built the x86_64 debug app and exercised schema 2 archive import/export through Android's native document pickers, including restoring the exported file as a copy; the notes library showed two locally saved notebooks. The PDF copy was reopened at physical page 2 of 10 in Stage 186. | Emulator runtime, first-frame startup, SQLite note persistence across force-stop, ink persistence, graph/equation/explanation and the listed PDF/circuit interactions have earlier emulator evidence. Stages 186–187 verify Android native archive import/export and additive restore for a notebook/PDF fixture. The OCR sample returned `5 5`, so it is not an accuracy result. Stage 189 downloaded the English ML Kit Digital Ink model, restarted the app with the model still present, disabled Wi-Fi/mobile data, confirmed Android had no active default network, and recognized a synthetic `F = mg` drawing offline. It returned `FEMA`, `F=MA`, `F=Ma`, `F=M`, and `FMA` in 2,139 ms; none matched the expected equation. This verifies the on-device model download and offline inference path for one diagnostic sample, with an incorrect result. Neither sample establishes useful accuracy. Stage 190 also opened a locally generated one-page PDF through Android’s document picker, rendered it, opened the new 5× zoom view, added its page image to the notebook canvas, drew a mark, saved, and reopened the notebook with the mark still visible. This is synthetic-PDF emulator evidence, not physical-device evidence. |
| Linux | Yes | Debug bundle built and launched in a temporary isolated data home. Created a notebook, drew an ink stroke and saved it; after closing and relaunching, the note appeared and reopening it showed the strokes. Entered `y=sin(x)` in the actual desktop UI and saw the graph, equation and explanation. Opened a generated one-page PDF through the GTK file picker, rendered it, searched its extracted text offline, saved a local copy, cold-restarted and reopened the saved copy. The real offline physics practice route opened the kinetic-energy example and displayed its first progressive hint. Selected hand-drawn `x=2+3` and invoked the built-in local math OCR: top candidate was `X=Z+3`; one retained alternative was `X=2+3`; lowercase exact `x=2+3` was not retained. Stage 182 exported a schema 2 archive through the GTK save flow; Stage 185 selected it through the GTK open flow, restored it as copies, and reopened the copied PDF at physical page 2 of 10. Metadata-only SQLite verification found two notebooks, two fresh PDF IDs, matching digest and byte length, and both chunk rows. | Linux PDF archive export/import, additive restore, chunk reconstruction and resumed reading position have actual GTK/runtime evidence. Notebook/ink cold-reopen, graph/explanation, PDF render/text search, physics hint and one local math OCR interaction are also runtime-checked. The OCR sample has a digit substitution and case mismatch, so it does not establish useful accuracy. The full student workflow remains unverified. Two GTK critical diagnostics were recorded during an earlier chooser session; the workflows completed. |
| Web/PWA | Yes | Prior browser checks covered service worker offline launch, IndexedDB ink persistence, graph/explanation, physics, circuit practice, PDF render/text extraction and archive export/import. Stage 171 release build also ran in Chromium 157.0.8103.78: v8 service worker cached both ONNX models and WASM runtimes, then offline ONNX encoder/decoder inference returned finite logits. Stage 184 imported and rendered a synthetic PDF, exported and restored the same schema 2 notebook/PDF archive through the web file input path, then reopened the copied PDF after disabling network access and reloading the service-worker-controlled app. Stage 193 confirmed Chromium's install prompt, installed SwordNote (toolbar changed to “Open in app”), then, in an isolated Chromium profile, disabled network, reloaded the service-worker-controlled release page, created and saved a local notebook with a pen stroke, navigated away, and reopened it with the stroke retained. | Web schema 2 archive/PDF restore and offline reopening have runtime evidence for a synthetic PDF and browser `File` input change path; native OS picker acceptance is not tested. Stage 171 verifies offline ONNX execution on a blank smoke tensor. Stage 193 verifies PWA installation availability and offline notebook/ink persistence in Chromium; a standalone-window launch was not separately confirmed in that profile. Handwriting recognition remains unverified for web; existing OCR examples do not form an accuracy benchmark. |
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
or warnings (the command exits nonzero on informational lints). On Dec 28, HeadlessChrome 159 on Linux additionally verified the equation→graph→explanation layout, projectile animation, circuit practice hint/check/worked solution, PDF import/render/text extraction, and responsive entry screen at 390×844 while offline. Noto math/Bengali/Tamil font assets and the empty optional config are cached. The first web OCR attempt used a raised equals sign and declined it. A correctly baselined redraw then retained the intended lowercase `x=2+3` as an alternative to the uppercase top candidate; this is one sample, not an accuracy result. A separate Chromium profile exported an ink note, imported and restored it as a copy, then reloaded offline and reopened the stroke; that clean pass had zero console errors. Linux runtime additionally saved and reopened an ink note after cold restart, rendered an offline `y=sin(x)` graph with its equation and explanation, imported and rendered a one-page PDF through the desktop chooser, searched its extracted text, and saved/reopened that local PDF copy after cold restart. Linux's local math OCR ran on a hand-drawn `x=2+3` selection; it returned `X=Z+3` first and retained `X=2+3` but not lowercase exact `x=2+3`. This confirms one local path only and exposes a digit substitution/case mismatch; it is not an accuracy result. The native GTK chooser emitted two GTK critical diagnostics during the session after use, though the workflows succeeded. Linux schema 2 archive export/import and restored PDF reopening have actual GTK evidence in Stages 182 and 185. Android schema 2 archive export/import through both native pickers and additive restore have API 36 x86_64 emulator evidence in Stages 186 and 187; its PDF copy was reopened at physical page 2 of 10. Stage 189 downloaded the free English ML Kit Digital Ink model and ran it with Android reporting no active network; the single `F = mg` diagnostic sample produced only incorrect candidates, so this does not establish useful accuracy. ML Kit Digital Ink recognizes timestamped strokes and does not replace scanned-page or mathematical-layout OCR. Stage 190 reduced the reusable graph-frame height caps and verified Android PDF rendering, zoom-view entry, canvas marking, save, and reopen on a generated one-page fixture. The updated PDF renderer dispatch has compile and widget-test evidence only. PWA installation is not reverified in recent stages. Windows, macOS, and iOS/iPadOS still require their own hosts for runtime claims.

Stage 199 adds Google ML Kit Text Recognition over a high-resolution render of
selected English canvas strokes on Android/iOS, alongside the stroke-aware
Digital Ink result. Latin image-text OCR followed Digital Ink in the original
candidate ranking; every result remains an editable candidate. The image
recognizer is skipped for Bangla because only Latin OCR is configured. The iOS Latin
resource bundle is included in Runner with the linker flags required by the
Flutter plugin. Android/iOS native OCR runtime behavior is not verified here.
Flutter 3.50.4 Linux and web release builds completed after the change; these
are build evidence only, not full Linux notebook acceptance or PWA install and
offline workflow evidence. `flutter build apk --debug` also succeeded with the
ML Kit text plugin included; this was a local build, not a runtime check or
published APK. The Android build emitted upcoming Gradle, Android Gradle Plugin
and Kotlin compatibility warnings that need a separate dependency audit. The
Kaggle Stage 197 TPU kernel is still queued, so no new checkpoint is claimed.
This stage is on `ui/199-google-image-text-recognition`.

Stage 200 reduces shared study-visual frames to 210 px on wider layouts and
160 px on compact layouts, down from 250 px and 190 px. Formula, vector,
comparison and science-lab diagrams that use this shared frame retain their
aspect ratio and remain centered, leaving more room for the worked text around
them. This is a source-level layout change; no visual acceptance check has been
run in this stage. It is on the sequential source branch
`ui/199-google-image-text-recognition`.

Stage 201 removes the ignored `.env` file from Flutter assets and replaces
runtime asset loading with the fixed public `--dart-define` allowlist. The web
service worker cache version advances so the old `.env` shell asset is removed
from an existing PWA cache. The Android APK artifact gate now rejects a bundled
`.env`. Rebuilt Linux and web releases have no `.env` asset, and the web worker
no longer lists that path. A rebuilt ARM64 Android debug APK passed the local
JNI/plugin artifact gate and has no `assets/flutter_assets/.env`. No public
build defines were supplied, and no APK was published. These checks show the
local ignored `.env` file is excluded from generated client bundles; any future
`--dart-define` still ships in the client and must not be a secret. Chromium
157.0.8103.78 loaded the rebuilt release from a local HTTP server, reported the
v9 service worker as the page controller with only the `swordnote-static-v9`
cache, then reloaded with network emulation offline and rendered the onboarding
screen. This verifies offline cold startup after the cache change, not notebook
persistence or the full student workflow. This change is on
`ui/199-google-image-text-recognition`.

Stage 202 makes the onboarding illustration and vertical gaps smaller when the
available window height is below 520 px. The rebuilt web release was opened in
Chromium 157 at a 780×438 viewport; the complete first-page explanation now
fits above the page indicator and Continue button. This is a narrow-window web
visual check, not phone or accessibility certification. Focused analysis found
no errors; two informational lints remain. This change is on
`ui/199-google-image-text-recognition`.

The canvas now supports Ctrl/Cmd+Z for undo, Ctrl/Cmd+Shift+Z for redo, and
Ctrl+Y for redo. Shortcuts are ignored while a text editor has focus, preserving
the editor's own history controls. The focused canvas widget test sends the
keyboard events and verifies the ink history changes; `flutter analyze` reports
no errors, with existing informational lints. This is widget-level keyboard
coverage, not a native desktop keyboard-only or accessibility certification.
The change is on `ui/200-canvas-keyboard-undo-redo`.

Stage 203 keeps an English image-text OCR candidate available when Google's
Digital Ink model is not installed, marks that result as needing model setup,
and shows an explicit canvas action to download the free stroke model over
Wi-Fi. After setup, the canvas reruns recognition locally. Focused model-service
and canvas widget tests pass; these verify setup signaling and UI behavior, not
OCR accuracy or native ML Kit runtime behavior. The change is on
`ui/201-prompt-google-ink-model-setup`.

Follow-up Android runtime evidence on the current source: the API 36 x86_64
Google APIs AVD installed the ARM64 debug APK through `libndk_translation.so`.
The actual launcher opened SwordNote, and Flutter logged both first-frame and
dependency-ready callbacks; the captured screen showed the notebook home. The
existing emulator note was left untouched. This confirms the Android app entry
point only. No handwriting or OCR action was invoked, so native ML Kit runtime
and the setup prompt remain unverified on Android. The evidence update is on
`ui/202-android-entrypoint-evidence`.

Stage 204 passes each capture's writing-area width and height to the Google
image-text OCR adapter. Its rendered bitmap preserves the original canvas
proportions, so a long single line is not flattened into a page-shaped image.
The timestamped stroke path and the RealMath model's separate image format are
unchanged. This source change has not been built or runtime verified; no OCR
accuracy claim is made. It is on `ui/203-google-ocr-writing-proportions`.

Stage 207 adds a line-wise Google Digital Ink candidate for the general canvas
path. It groups clearly separated rows, sends each row with a one-line writing
area, and uses the previous row's recognized text as context. The original
whole-region result remains available as an alternative, and explicit math
region recognition is unchanged. The grouping is heuristic; this code has not
been built or runtime verified and makes no accuracy claim. It is on
`ui/206-linewise-digital-ink-candidates`.

Stage 209 tightens the worked-example and formula-study reading columns,
increases line spacing for question, solution, and explanation text, and lowers
the default study-figure caps to 180 px (150 px on compact layouts). The graph →
equation → explanation order remains intact. Figma design context was
unavailable because the connected Starter plan is rate-limited and the account
has a view seat; this code change uses the existing app theme and the requested
book-readable layout. No visual/runtime checks were run. The source is on
`ui/208-book-readable-study-layout`.

Stage 211 keeps the smaller formula graph but makes its plot region interactive:
tap or drag horizontally to update the selected input variable and recompute
the equation result. The existing shared graph widget now respects a bounded
parent height, so compact study frames do not overflow. This is source work
only; no widget, build, or runtime checks were run. It is on
`ui/210-interactive-formula-graph-probe`.

Stage 213 passes the whole notebook's captured strokes into the OCR review
screen, which already presents a compact source-ink preview and an enlarge
action. Students can compare the recognized text and alternatives with the
original handwriting before using a visualization. Ink remains unchanged. This
source change has no widget or runtime verification. It is on
`ui/212-review-whole-note-ink`.

Stage 215 bounds line-wise Digital Ink work to 12 rows per request. Notes with
more detected rows keep the whole-region recognition path, avoiding an
unbounded sequence of native model calls. This source guard has not been
performance or runtime measured. It is on `ui/214-bound-linewise-recognition-work`.

Stage 216 records the client-configuration source audit: the tracked app
environment template is blank for optional services, the backend template uses
placeholders, and `.env` files are ignored. Startup accepts only HTTPS service
URLs and a Supabase publishable or `anon` key; otherwise the account client
stays null. This is source/config evidence only, not a scan of built client
artifacts or proof against externally supplied build defines. It is on
`ui/216-client-config-source-audit`.

Stage 218 sets extracted PDF page text and search-match excerpts to the theme's
body-large type with book-like line spacing. The rendered page, text selection,
page-source citations and canvas marking flow are unchanged. This source change
has not had a visual or runtime check. It is on `ui/217-readable-pdf-text`.

Stage 220 applies the same book-readable text treatment to saved source lines
and annotations, with a narrower 680 px reading column on wide layouts. Exact
line selection and citation behavior are unchanged. This source change has not
had a visual or runtime check. It is on `ui/219-readable-source-annotations`.

Stage 222 adds a direct path from an extracted PDF page to the notebook's
equation/relationship visualization editor. The student can review page text,
select a supported relationship, and edit it before graphing; scanned pages
without extracted text keep the existing explicit fallback. The source change
has no widget or platform verification. It is on `ui/221-visualize-pdf-text`.

Stage 224 adds an explicit scanned-page OCR action where the native ML Kit
image recognizer is available (Android/iOS). It renders the existing local PDF
page preview into an OCR candidate, labels the candidate unverified, and offers
the same visualization editor. Web and desktop keep a visible capability
fallback. This source change has no OCR, build, or runtime verification; it
does not establish handwriting or math accuracy. It is on
`ui/223-pdf-page-image-ocr`.

Stage 226 ignores stale PDF load/OCR completions after the reader changes pages,
so an older page result cannot be shown under the new page. This async guard is
source-only and has not been widget or runtime verified. It is on
`ui/225-guard-pdf-async-results`.

Stage 227 puts the Google ML Kit image-text candidate first for full canvas
writing. The stroke-aware Digital Ink and local math candidates remain
available as alternatives; recognition does not overwrite source ink. This
changes candidate ordering only and has not been built or checked for OCR
quality. It is on `ui/227-google-ocr-first-canvas-text`.

Stage 228 labels the primary canvas recognition result and carries that label
into the visualization editor, so students can distinguish Google image text
recognition from Google Digital Ink. Candidate strings and original ink remain
unchanged. This source change has not been built or runtime checked. It is on
`ui/228-recognition-source-label`.

Stage 229 raises the bounded Google canvas image-text raster from 768×512 to
1536×1024 so thin strokes reach ML Kit with more pixels. This is a source
change only; no OCR quality, memory, build, or runtime checks were run. The
Stage 197 training documentation now correctly records GPU/TPU support and the
CPU rejection. It is on `ui/229-higher-resolution-canvas-ocr`.

Stage 237 restores Google's stroke-aware Digital Ink hypotheses to the top of
the canvas handwriting candidate list. The image-text recognizer remains an
editable fallback, since it is primarily intended for printed text. This
ranking adjustment has not been built or quality-checked; native runtime
behavior and handwriting accuracy remain unverified. It is on
`ui/237-stroke-first-handwriting-recognition`.

Stage 230 replaces the canvas equation OCR action's Mathpix backend request
with the bundled local math recognizers. It is available for any notebook with
ink, regardless of Pro status or network configuration; equation solving
remains a separate Pro action. The recognized equation and alternatives can be
opened in the editable visualization review. A one-tap canvas toolbar action
opens the result panel when recognition starts. No build, offline runtime, or
OCR-quality check was run. It is on `ui/230-offline-equation-ocr-action`.

Stage 231 changes the PDF page image action to save the page into the current
notebook and return directly to its canvas. The student can immediately write
over the preserved page image with the existing ink and visual tools. This
handoff now waits for the notebook save and stays in the reader if saving
fails. This source change has no navigation or persistence runtime check. It
is on `ui/231-pdf-annotate-handoff`.

Stage 232 makes the optional Pro molecule image-recognition action visible
only when the authenticated Mathpix proxy has a valid HTTPS base URL. Core
equation OCR remains on-device. No cloud request or UI runtime check was run.
It is on `ui/232-hide-unconfigured-cloud-ocr`.

Stage 233 hides canvas AI help, Pro equation solving, CAD and molecule OCR
actions unless their HTTPS service endpoint is configured and the user has an
authenticated session. Local math OCR remains visible and usable without
either. This source change has no UI or network verification. It is on
`ui/233-hide-unconfigured-cloud-actions`.

Stage 234 updates the README to separate the offline student workflows from
optional authenticated cloud tools and document their configuration gates.
This is documentation only; it does not certify that cloud or offline runtime
flows work on every target. It is on `ui/234-document-optional-cloud-features`.

Stage 235 tightens the shared study-figure caps from 180/150 px to 160/132 px
for wide/compact layouts, leaving more room for worked explanations and text.
No visual or responsive check was run. It is on
`ui/235-more-compact-study-figures`.

Stage 236 caps shared worked-result sections at 680 px and centers them within
wider study screens, keeping explanation lines at a readable length. Narrow
layouts use their available width. No responsive or visual check was run. It
is on `ui/236-readable-result-column`.

Stage 238 rebases saved wall-clock canvas point times into elapsed ML Kit ink
times while preserving point intervals and monotonic order. Notebook data is
unchanged. This source change has not been built or validated with OCR samples;
it is on `ui/238-normalize-digital-ink-time`.

Stage 239 reduces the canvas graph preview from 200 px to 160 px and adds a
screen-reader label with its equation and plotted-sample count. The change has
not been visually or assistively verified. It is on
`ui/239-compact-accessible-canvas-graph`.

Stage 240 presents general handwriting results in the app's readable body text
style and makes them selectable; math OCR and equation output remain
monospaced. No visual, accessibility or runtime verification was run. It is
on `ui/240-readable-handwriting-result`.

Stage 241 declares a relative PWA app identity and scope, preserving the
install boundary when SwordNote is hosted below a domain path. Install and
standalone launch were not rechecked. It is on `ui/241-explicit-pwa-scope`.

Stage 242 documents the handwriting capability boundary: native ML Kit Digital
Ink setup and offline use, the separate Latin image-text candidate, and the
web/desktop general-handwriting fallback. No runtime claim was added. It is on
`ui/242-document-handwriting-capabilities`.

Stage 243 labels the source of the leading selected-region math OCR candidate
in the canvas, distinguishing Google recognizers, local symbol OCR and the
bundled RealMath model. Candidate text and source ink remain unchanged. This
source-only change was not tested with recognition samples. It is on
`ui/243-label-math-ocr-source`.

Stage 244 adds the ONNX packaging handoff for the higher-capacity Stage 197
RealMath handwriting model. It exports the encoder, autoregressive decoder and
token vocabulary for offline inference, and the export command includes a
PyTorch/ONNX parity gate before it writes a usable package. No Stage 197
checkpoint has been received because its Kaggle kernel is still queued, so
this exporter has not been run and the app still uses its existing model. It
does not change Google's native ML Kit handwriting and image-text candidates.
It is on `ui/244-stage197-onnx-exporter`.

Stage 245 adds a direct English Google image-text OCR action for the whole
notebook or a complete selected ink region on Android/iOS. Students can
inspect this image-based result separately from Digital Ink stroke
recognition, and the candidate keeps its Google ML Kit Text Recognition source
label. It is still an editable text hypothesis, not a handwritten-math or
layout recognizer. This source change has not been built or runtime checked.
It is on `ui/245-direct-google-image-ocr`.

Stage 246 gives the PDF reader a two-pane layout on wide screens so the
rendered page and selectable text stay visible together; narrow screens keep
the existing stacked flow. The content width expands to use tablet and desktop
space without widening individual prose lines across the full window. No
responsive screenshot or reader runtime check was run. It is on
`ui/246-responsive-pdf-reader`.

Stage 247 lets students save a reviewed on-device OCR result from a scanned
PDF page as a notebook source. The source retains the PDF filename, physical
page, and PDF digest, and labels its text as OCR so later reading annotations
do not present it as embedded PDF text. Saving still goes through the existing
source confirmation step. This source change has not been runtime checked. It
is on `ui/247-save-pdf-ocr-source`.

Stage 248 adds Ctrl+F and Command+F shortcuts for opening PDF search, while
keeping the visible search button for touch and mouse users. This keyboard
path has not been runtime checked. It is on `ui/248-pdf-search-shortcut`.

Stage 249 adds accessible zoom out, reset and zoom in controls with a visible
zoom percentage to the PDF page preview. Mouse users can inspect page details
without a pinch gesture; the existing touch and trackpad zoom remains. No
desktop or touch interaction was run. It is on `ui/249-pdf-zoom-controls`.

Stage 250 makes the local RealMath OCR adapter read raster dimensions and
maximum generated-token count from its model manifest, retaining v2 defaults
for the bundled checkpoint. This gives the Stage 197 exporter format a matching
inference input path when its checkpoint and assets become available. No
Stage 197 weights have been integrated and no model or app inference was run.
It is on `ui/250-manifest-driven-math-ocr`.

Stage 251 documents the separate canvas Google OCR action, selected-region
recognition, scanned PDF OCR saving, and the boundary between image-text,
stroke, and math recognition in the README. No runtime or accuracy claims were
added. It is on `ui/251-document-direct-ocr-workflows`.

Stage 252 makes scanned PDF OCR text editable before it is saved as a notebook
source or sent to visualization. Corrections remain labeled as OCR-derived and
retain the original PDF page and file digest provenance. No OCR sample or
runtime check was run. It is on `ui/252-edit-pdf-ocr-candidate`.

Stage 253 extends Git ignore rules for Kaggle credentials, Android signing
properties, and common private signing-key formats. The tracked path listing
contained no such credential or key files; no credential file contents were
opened. The change has not been checked against a production client artifact.
It is on `ui/253-ignore-training-and-signing-secrets`.

Stage 254 makes the canvas recognition result editable and saves student
corrections to the notebook's existing recognized-text field. The source label
changes to indicate student-corrected text, and the original ink remains
untouched. No transcription sample or persistence runtime check was run. It is
on `ui/254-edit-canvas-transcription`.

Stage 255 removes the repository's GitHub Actions workflow, which automatically
ran Python tests, Flutter tests, analysis and an Android build on main pushes
and pull requests. No workflow remains tracked; source branches stay independent
of Actions. This does not provide replacement CI evidence. It is on
`ui/255-remove-github-actions`.

Stage 256 reuses the canvas's heuristic line grouping for Google ML Kit image
OCR. Clearly separated rows are rasterized and recognized independently, then
joined in reading order, so smaller multi-line writing is not shrunk into one
page-shaped OCR input. The same shared capture helper continues to feed
Digital Ink. This has not been built or checked against real handwriting and
does not establish improved accuracy. It is on
`ui/256-line-aware-google-ocr`.

Stage 258 renames the selected-region action to **Google image OCR**, matching
the separate image-based recognizer used by that button. The wording separates
it from stroke-aware Google Digital Ink and the math OCR choices. No runtime or
recognition-quality check was run. It is on `ui/258-clarify-google-image-ocr`.

Stage 259 adds a short explanation beside selected-region recognition choices:
image OCR reads pixels and may misread handwriting or math, while the Google
Digital Ink path uses captured pen strokes after model setup. It clarifies the
capability boundary without promising accuracy. No runtime or accessibility
check was run. It is on `ui/259-explain-google-ocr-limits`.

Stage 260 applies the shared line grouping to explicit selected-region math
OCR. Digital Ink, the local symbol recognizer, and the bundled formula model
can return joined per-line hypotheses while retaining their whole-selection
results for review. One-line math behavior is unchanged. This has not been
measured on handwriting samples or runtime-checked. It is on
`ui/260-line-aware-math-ocr`.

Stage 261 keeps the leading whole-selection math hypothesis ahead of a joined
per-line candidate. This preserves the default for two-dimensional notation
such as fractions while retaining row-wise alternatives for multi-line work.
No candidate-order or layout sample was checked. It is on
`ui/261-rank-whole-math-first`.

Stage 262 replaces Supabase's `User` type at the authentication interface with
an app-owned `AuthenticatedUser` carrying only id, email and server-controlled
app metadata. The Supabase adapter performs that mapping; providers,
subscription state and screens no longer require the SDK's user class. Auth
and widget test fixtures were migrated to the app model. No tests or platform
builds were run. It is on `ui/262-decouple-auth-user-model`.

Stage 263 reduces fixed plot heights across the STEM study screens from
180–260 px to 140–180 px, depending on the chart. This keeps graph and
explanation content together in a more book-like reading column on phones and
desktops. No screenshot, responsive or accessibility check was run. It is on
`ui/263-compact-stem-plots`.

Stage 264 keeps both the full-selection and line-by-line Google ML Kit Text
Recognition results as editable canvas OCR candidates. The full selection
preserves cross-row context; per-line rasterization gives smaller writing more
pixels. No runtime or recognition-quality check was run, and no accuracy claim
is made. The same stage adds screen-reader descriptions to five compact STEM
plots. It is on `ui/264-accessible-compact-plots`.

Stage 265 connects both Google ML Kit image-text readings to the normal canvas
recognition flow as well as the explicit OCR action. They remain distinct,
editable candidates alongside Digital Ink when its model is available. No
build, runtime or handwriting-quality check was run. It is on
`ui/265-google-ocr-main-canvas-flow`.

Stage 266 reserves review slots for Google's whole-selection and linewise
image-text readings in the five-candidate canvas result, so a full Digital Ink
hypothesis list cannot hide both OCR readings. Digital Ink remains the leading
candidate. No app checks were run. It is on
`ui/266-reserve-google-ocr-candidates`.

Stage 267 carries the recognizer source alongside each canvas alternative and
labels the alternatives in the review screen, so students can distinguish
Google image OCR from Google Digital Ink before accepting or editing text. No
app checks were run. It is on `ui/267-label-recognition-sources`.

Stage 268 carries those source labels through the normal canvas result state
and into its visualization review, in addition to selected-region review. No
app checks were run. It is on `ui/268-canvas-source-label-flow`.

Stage 269 adds an explicit save action to the handwriting review composer.
After choosing an OCR or Digital Ink alternative, students can store the
reviewed text in the notebook; manual edits are saved as student-corrected
text. The current review shows the recognizer source, while the saved note
continues to store its existing recognized-text field. The ink remains
unchanged. No persistence runtime check was run. It is on
`ui/269-save-reviewed-ocr-text`.

Stage 270 updates the handwriting-recognition guide to distinguish temporary
alternative selection from the explicit action that saves a reviewed
transcript into the notebook. It records that the original ink is preserved.
It is on `ui/270-document-reviewed-text-save`.

Stage 271 persists the recognizer label with locally saved reviewed text and
includes it in portable archive schema 3. SQLite v12 adds the column with an
empty default; schema 1 and 2 archives normalize to that default. Cloud sync
continues to exclude this local provenance field so existing conflict digests
and remote schemas stay unchanged. No migration, archive or runtime checks
were run. It is on `ui/271-persist-recognition-source`.

Stage 272 refreshes the current-state compatibility table for SQLite v12 and
archive schema 3, distinguishes historical schema 2 runtime evidence, and
records the unverified v11→v12 migration and schema 3 archive round trip. It is
on `ui/272-refresh-platform-migration-ledger`.

Stage 273 reduces remaining large fixed STEM figures, including the unit-circle
diagram, regression plots, pole plots and matrix/control diagrams. Their plot
heights now range from 150 to 170 logical pixels in these screens, leaving more
room for surrounding explanations on book-like reading pages. No layout or
runtime checks were run. It is on `ui/273-compact-remaining-study-figures`.

Stage 274 makes Google ML Kit Text Recognition the leading English canvas
candidate on Android/iOS, with Digital Ink retained as an editable comparison
candidate. Whole-selection and linewise image readings remain distinct. Other
languages and platforms retain their existing explicit capability paths. No
accuracy or runtime checks were run. It is on `ui/274-image-ocr-first`.

Stage 275 adds a separate 2000 px long-edge PDF page render for the explicit
on-device OCR action. Normal page navigation keeps the 1000 px preview; ML Kit
receives the larger PNG at its native dimensions for scanned-page text. No
OCR quality or platform check was run. It is on
`ui/275-higher-resolution-pdf-ocr`.

Stage 276 labels the scanned-page OCR action and editable candidate as Google
ML Kit Text Recognition in the PDF reader. Unsupported platforms keep the
existing explicit unavailable message. No app checks were run. It is on
`ui/276-label-google-pdf-ocr`.

Stage 277 updates the repository's direct recognized-text write to update the
source label in the same row operation, defaulting generic edits to
student-corrected transcription. This prevents a stale OCR source from
remaining beside replaced text. No data or runtime checks were run. It is on
`ui/277-update-recognition-source-with-text`.

Stage 278 clears the source label whenever canvas edits clear the recognized
transcript, preventing saved v12 metadata from retaining a stale recognizer
beside empty or replaced text. No app checks were run. It is on
`ui/278-clear-stale-recognition-source`.

Stage 279 puts Google's stroke-based Digital Ink result first in general
handwriting recognition when its model is ready. Image Text Recognition remains
available as a separate explicit action and as a fallback/comparison candidate;
this follows the APIs' intended inputs (strokes for handwriting, images for
document text). No app checks or handwriting-accuracy measurements were run.
The original Stage 197 TPU kernel was queued before the user supplied a second
Kaggle account. It is on `ui/279-handwriting-first-candidates`.

Stage 280 starts the higher-capacity RealMath handwriting model on Kaggle CPU
under the supplied account after that account's single TPU session was occupied.
The fixed random expression split and 256-dimensional model are unchanged; the
CPU run is set to 20 epochs with early stopping. Kaggle reports the run as
`RUNNING`, but no checkpoint or metrics are available yet. The reproducible
source and private metadata are in `ml/kaggle/stage197_cpu/`. No app checks or
builds were run. It is on `ui/280-kaggle-cpu-hmer-training`.

Stage 281 makes the canvas recognition selection explain its per-platform
capability. Android/iOS retain handwriting recognition and the optional Google
image OCR action. Web and desktop keep local maths OCR and typed input while
the unavailable handwriting-to-text action and its misleading generic button
are hidden. No app checks were run. It is on
`ui/281-platform-aware-canvas-ocr`.

Stage 282 runs Gitleaks on a snapshot of tracked source: no committed secrets
were reported. A bare-clone history scan checked 483 commits and found no
secrets. A working-tree scan also saw four generic-key matches under the
existing untracked `third_party/llama.cpp` directory; that user-owned directory
was excluded from reviewed findings and left untouched. Trivy's vulnerability
scan of `pubspec.lock` found no package vulnerabilities. Semgrep scanned 631
tracked files and reported 27 findings, including unsafe PyTorch load calls,
training performance hints, and generated Dart regex code. No app or build
checks were run. It is on `ui/282-security-scan-evidence`.

Stage 283 changes all six Kaggle/exporter `torch.load` calls to
`weights_only=True`. This keeps tensor and primitive checkpoint data while
rejecting arbitrary pickle globals during checkpoint loading. The training
scripts still write their own checkpoints with `torch.save`; their own
consumers now use the restricted loader. Semgrep still reports all 11
`torch.save`/`torch.load` call sites because its rule does not distinguish the
restricted loader; it also reports 13 memory-pinning performance hints. Three
JavaScript rules timed out on the generated `web/sqflite_sw.js`. The generated
worker needs a separate focused review. Training and export commands were not
run. It is on `ui/283-safe-hmer-checkpoints`.

Stage 284 removes the paid Mathpix equation and molecule recognition routes,
client service, configuration, and Pro upsell. The local ML Kit Digital Ink
and image/OCR candidate paths remain, with platform capability messaging. Shared
FastAPI authentication and HTTP dependencies were moved out of the deleted
Mathpix module so optional SymPy, billing, AI and CAD routes can still import
them. The Kaggle Stage 197 CPU training job is running under the user's
alternate account; it has not produced a checkpoint or metrics yet. No app,
build, or test checks were run. This is source work only and is on
`ui/284-remove-paid-mathpix`.

Stage 285 adds direct page markup in the in-app PDF reader: pen/highlighter
strokes, three ink colors, per-page undo/clear, and compositing saved marks into
the existing notebook page-image visual. Marks persist while navigating pages
within the current reader session; existing saved PDF and notebook schemas are
unchanged. The compact page surface keeps its source aspect ratio and marks
remain editable as a new page image on the canvas. No runtime/build checks were
run. The available Figma plugin returned its Starter plan tool-call limit while
searching for design assets, so no Figma reference design was completed. This
source stage is on `ui/285-pdf-reader-markup`.

Stage 286 removes the Pro entitlement check from canvas-derived equation
graphing. Local handwriting OCR now feeds the same offline graph parser for
guest and signed-in notebooks; separately hosted SymPy, CAD, and sync features
retain their own configuration and entitlement gates. Account copy now states
that core note-taking, OCR, graphing, labs, and practice stay available
offline. No app, build, or test checks were run. The change is on
`ui/286-offline-graphing-free`.

Stage 287 removes the OpenAI tutor and Stripe checkout/portal/webhook paths,
their client services, server configuration, usage-budget code, and user-facing
upgrade flow. Saved notes, notebook search, and manually authored/reviewed flashcards
remain on device; Supabase account access and local notebook storage remain
separate. Historical Supabase migration files were preserved. The optional
SymPy and CAD server routes are still separately configured and do not call a
paid model provider. No app, build, or test checks were run. This source stage
is on `ui/287-remove-paid-cloud-tutor-billing`.

Stage 288 reconciles the OCR training and platform-workflow summaries with
current evidence. The alternate-account Kaggle CPU kernel for Stage 197 was
queried directly on Dec 31 2026 and reports `RUNNING` with no artifacts; no
checkpoint or evaluation result is available to integrate. The backlog now
distinguishes Chromium install availability and offline persistence from the
still-unconfirmed standalone-window launch and complete student workflow. No
app, build, or test checks were run. This documentation-only stage is on
`ui/288-refresh-ocr-and-platform-evidence`.

Stage 289 improves PDF markup accessibility by announcing the selected pen or
highlighter mode and selected ink color in toolbar tooltips. The rendered page
semantic label also reports the number of saved annotation marks. Figma MCP
remains unavailable on the connected Starter plan because its tool-call rate
limit has been reached, so this change has no plugin reference design. No app,
build, or test checks were run. This source stage is on
`ui/289-accessible-pdf-markup-controls`.

Stage 290 audits TeXlet as a possible stronger offline equation OCR model. Its
small ONNX package and published HWE score are promising, but those results
use a different benchmark; the model is AGPL-3.0-only and the source dataset
terms are not fully established for app redistribution. It remains an
unevaluated candidate and is not bundled. No training, app, build, or test
command was run. The active Stage 197 Kaggle job remains the app's current
training experiment. This source-audit stage is on
`ui/290-audit-alternative-offline-hmer`.

Stage 291 checks HME100K license provenance through Kaggle's authenticated
dataset metadata. Kaggle reports `licenseName: Unknown` for
`cutedeadu/hme100k`; the Hugging Face conversion's Apache label does not
resolve the source dataset terms. TeXlet therefore remains excluded from the
app bundle pending rights review. No training, app, build, or test command was
run. This license-evidence update is on
`ui/291-verify-hme100k-license-provenance`.

Stage 292 reads the Kaggle live log stream for the active Stage 197 CPU run.
The kernel has progressed through four epochs over the expected 8,213/1,026/
1,026 train/validation/test split. Validation loss decreased at each epoch
from 1.2045 to 0.9330. Kaggle still reports `RUNNING`, with no exported
checkpoint or held-out test metrics. This is training progress, not proof of
improved canvas recognition. No local training, app, build, or test command
was run. This evidence update is on `ui/292-track-kaggle-training-progress`.

Stage 293 makes interactive formula graphs keyboard-operable with left/right
arrow keys in 1% domain steps and exposes the current x/y value with
screen-reader increase/decrease semantics actions. Pointer interaction remains
available. This is a source accessibility improvement; keyboard and
screen-reader behavior has not been exercised in a running target. No build or
test was run. It is on `ui/293-keyboard-accessible-formula-graphs`.

Stage 294 adds an explicit device-width viewport with safe-area support to the
web entry and advances the service-worker cache to v10 so installed clients
refresh the changed HTML. Flutter screens continue to own safe-area padding
through their existing `SafeArea` layouts. This is a source packaging change;
PWA installation and notch behavior were not re-run. No build or test was run.
It is on `ui/294-pwa-mobile-viewport`.

Stage 295 adds a focused archive repository test that stores a chunked PDF,
exports it through schema 3, restores it as a copy, and checks the PDF bytes,
reading position and reviewed-text recognizer source. The test uses the
existing host-SQLite bridge and has not been run. This source and test update is
on `ui/295-schema3-archive-pdf-roundtrip-tests`.

Stage 296 preserves the generating recognizer on each math OCR hypothesis.
Digital Ink, ML Kit Text Recognition, the local symbol recognizer and the
bundled RealMath model can all contribute candidates to one result; the
previous result assigned every alternative the first candidate's source.
Candidate provenance is now passed alongside the same ordered candidate list.
No app checks or tests were run. It is on
`ui/296-math-ocr-candidate-provenance`.

Stage 297 corrects the SQLite migration fixture to represent a real v11
database before exercising the additive v11→v12 recognizer-source column. The
fixture preserves note text and confirms that the new provenance field
defaults to empty through archive restore. The test was not run, so migration
and runtime evidence remain open. It is on
`ui/297-genuine-v11-to-v12-migration-fixture`.

Stage 298 reads the live Stage 197 Kaggle log stream. Five CPU epochs have
completed on the 8,213/1,026/1,026 expression split; validation loss decreased
from 1.20454 at epoch 1 to 0.88864 at epoch 5 over 4,454 seconds. The kernel
still reports `RUNNING`, and no checkpoint or held-out test metrics are
available. This is training progress only, not proof of canvas handwriting
accuracy. It is on `ui/298-track-stage197-epoch-five`.

Stage 299 reduces the default inserted Krebs-cycle and mitochondrion diagram
widths from 560–620 to 360 logical pixels and preserves their aspect ratios.
Students can still zoom the canvas for detail; the initial visual now fits a
phone-sized reading column more closely. No app checks were run. It is on
`ui/299-compact-inserted-biology-diagrams`.

Stage 300 sizes the graph dialog to the current viewport instead of requiring
900×620 logical pixels, and reduces its offline preview to a 200-pixel cap.
This keeps the graph action within narrow phone and short desktop windows while
preserving the larger desktop maximum. No app checks were run. It is on
`ui/300-responsive-graph-dialog`.

Stage 301 distinguishes adding extracted PDF text to a notebook from adding a
page image to the canvas. The image action now says when page marks will be
saved with that image. No app checks were run. It is on
`ui/301-clarify-pdf-canvas-save-action`.

Stage 302 expands schema 3 repository archive coverage to a saved PDF spanning
two storage chunks. The test checks exact PDF byte reconstruction and confirms
both chunks exist after copy restore, alongside the existing page position and
OCR-provenance assertions. The test was not run. It is on
`ui/302-multichunk-pdf-archive-roundtrip`.

Stage 303 reads the live Stage 197 Kaggle log stream through epoch 6. On the
same 8,213/1,026/1,026 split, validation loss is 0.87964 at epoch 6, down from
0.88864 at epoch 5, with 5,310 seconds elapsed. Kaggle still reports
`RUNNING`; no checkpoint or held-out test metrics are available. This remains
training progress only. It is on `ui/303-track-stage197-epoch-six`.

Stage 304 exposes other Google and offline OCR hypotheses in an expandable
canvas panel. Students can inspect each candidate's recognizer source and
choose one without leaving the canvas; the previous top candidate remains
available as an alternative after selection. The selected reading is marked
dirty for notebook save. No app checks were run. It is on
`ui/304-review-canvas-ocr-alternatives`.

Stage 305 recomputes local graph, chemistry and biology interpretations when
the student edits recognized text, and clears a solution derived from the
previous text. The canvas visual now follows the corrected equation or term.
No app checks were run. It is on `ui/305-refresh-visuals-after-ocr-edit`.

Stage 306 adds a widget regression case for selecting a canvas OCR alternative,
showing the selected ML Kit source, and saving that text and provenance with
the notebook. The test was not run. It is on
`ui/306-test-canvas-ocr-alternative-save`.

Stage 307 adds a widget regression case proving the displayed graph expression
tracks a student's correction of recognized text and that the corrected text
is saved with the notebook. The test was not run. It is on
`ui/307-test-graph-refresh-after-ocr-edit`.

Stage 308 adds a canvas action to type or edit an equation in the visualization
screen and save its text into the notebook's existing transcription field.
Typed entries receive the `Student-entered text` provenance label; saved input
refreshes its local graph. The widget test was added but not run. It is on
`ui/308-type-equations-in-notebooks`.

Stage 309 submits the existing Stage 197 HMER training source with the supplied
Kaggle key, authenticated as `bayazidhs`. The separate private notebook owned
by `pretakumarbinda` is inaccessible to that account, and no matching Stage
197 kernel was listed under `bayazidhs`. Kaggle accepted the account-specific
run and reported `RUNNING`; no checkpoint or new metrics are available. The
source and metadata are in `ml/kaggle/stage197_bayazidhs/`. This does not
establish better handwriting recognition. It is on
`ui/309-run-stage197-under-supplied-kaggle-account`.

Stage 310 adds `Ctrl+Shift+E` and `Command+Shift+E` shortcuts to open the
canvas equation editor on desktop. The shortcut is ignored while a text field
has focus, preserving normal text editing. A widget regression case was added
but not run. It is on `ui/310-keyboard-shortcut-for-equations`.

Stage 311 exposes the equation-entry shortcut in the canvas action tooltip on
Windows/Linux and macOS, and keeps the mobile tooltip touch-oriented. No app
checks were run. It is on `ui/311-show-equation-shortcut`.

Stage 312 updates the Stage 197 ONNX export handoff to preserve optional
training metrics, write a CC BY 4.0 model card, and record checkpoint/ONNX
SHA-256 hashes and measured parity. The exporter was not run because no
checkpoint artifact is available. It is on `ui/312-stage197-export-provenance`.

Stage 313 packages the source checkpoint beside the Stage 197 ONNX graphs so
the model card's checkpoint hash identifies an artifact in the export. No
checkpoint is available yet, so this source change was not exercised. It is
on `ui/313-package-hmer-checkpoint`.

Stage 314 compares Stage 197 held-out exact match and token error rate with
the bundled v2 metrics and records that app replacement also requires real
canvas evaluation. The exporter remains unrun while the Kaggle checkpoint is
unavailable. It is on `ui/314-gate-hmer-model-promotion`.

Stage 315 writes a machine-readable `model_evaluation.json` with split-match
evidence, candidate/v2 metrics, and the real-canvas promotion blocker. It
cannot mark a model app-eligible from the image benchmark alone. The exporter
was not run. It is on `ui/315-machine-readable-hmer-gate`.

Stage 316 records the seeded split in v2 metrics and derives Stage 197's split
seed from its checkpoint before comparing metrics. This strengthens the
same-split promotion gate; no training or exporter command was run. It is on
`ui/316-record-hmer-split-seed`.

Stage 317 adds training progress records every 50 batches to the Stage 197
GPU, CPU, and supplied-account source variants. The supplied-account kernel
was already running an earlier version, so this observability change applies
to follow-up runs only; it does not restart the active kernel. No training was
started locally. It is on `ui/317-kaggle-training-heartbeats`.

Stage 318 records the first supplied-account Stage 197 epoch from Kaggle's
live log: at 1,003 seconds, training loss was 1.4516 and validation loss was
1.2045. Kaggle still reports `RUNNING`; no test metrics or checkpoint artifact
are available. These losses are not canvas accuracy evidence. It is on
`ui/318-track-supplied-kaggle-epoch-one`.

Stage 319 records the second supplied-account epoch: at 1,873 seconds,
training loss was 1.1500 and validation loss was 1.0888. Validation loss fell
again, but the kernel remains `RUNNING` with no held-out test metrics or
checkpoint artifact. This is not canvas accuracy evidence. It is on
`ui/319-track-supplied-kaggle-epoch-two`.

Stage 321 records epoch 3 at 2,765 seconds: training loss 1.0445 and
validation loss 1.0066. The validation loss continues to decrease, but the
kernel is still `RUNNING` without test metrics or a downloadable checkpoint.
This is training progress, not canvas accuracy evidence. It is on
`ui/321-track-supplied-kaggle-epoch-three`.

Stage 320 adds training variant, best validation loss, and execution device to
the generated Stage 197 model card when metrics are available. The exporter
has not been run yet. It is on `ui/320-document-hmer-training-context`.

Stage 322 persists PDF page annotations with saved bookshelf documents and
includes the marks in portable archive schema 4. Stage 323 adds source-level
coverage for restoring marks and reopening the saved reader. The widget and
archive tests have not been run because Flutter tooling is unavailable in this
workspace. These changes are on `ui/323-persist-pdf-page-marks`.

Stage 324 submits a 50-epoch Stage 198 follow-up to Kaggle TPU on the licensed
RealMath subset. Kaggle rejected the GPU request because the supplied account
had exhausted its weekly GPU quota, then accepted TPU kernel version 1. The
run's status, checkpoint, and metrics have not been collected. This experiment
uses the same random expression split and cannot establish real canvas
handwriting accuracy. No local training, build, or test was run. It is on
`ui/324-submit-kaggle-tpu-hmer`.

Stage 325 serializes PDF page-mark writes and delays reader navigation until
pending writes finish. A failed write leaves the page open with an explicit
retry action, avoiding silent loss when a student closes the reader right
after drawing. A delayed-write widget regression case was added but not run.
The Stage 198 Kaggle TPU kernel remained `QUEUED` at the latest status query.
No build or runtime check was performed. It is on
`ui/325-flush-pdf-mark-saves`.

Stage 326 audits ink-on/CoMER as a compact handwritten equation recognizer.
Its published 36.41% CROHME 2014 expression rate is not comparable with
SwordNote's RealMath split, and the model's training-data redistribution terms
remain unclear against CROHME's non-commercial research restriction. The
weights were not downloaded or integrated. A SwordNote canvas benchmark and
rights evidence are still required before promotion. This documentation-only
stage is on `ui/326-audit-comer-hmer-candidate`.

Stage 327 clears the stale save error after a successful PDF-mark retry and
extends the widget regression source to cover a failed write, a blocked exit,
and a delayed successful retry before exit. The regression remains unrun.
No app build or runtime check was performed. It is on
`ui/327-test-pdf-mark-retry`.

Stage 328 also blocks PDF page changes and search while mark writes are pending
or have failed, so retry always targets the page whose marks remain unsaved.
The widget regression source asserts the next-page control stays disabled
after a failed write. The source test remains unrun. No app build or runtime
check was performed. It is on `ui/328-keep-pdf-mark-retry-page`.

Stage 329 documents the RealMath training subset as 10,265 transcribed samples
of children's handwritten activity sheets, under the upstream CC BY 4.0
dataset terms. This confirms the training source is real handwriting. It does
not close the evaluation gap: the source does not document writer IDs, and the
current random expression split cannot establish unseen-writer or live-canvas
accuracy. Google's ML Kit Digital Ink remains stroke-based text recognition,
and Google's image Text Recognition remains a separate image-text path; neither
is a two-dimensional math parser. Kaggle Stage 198 was still `QUEUED` at the
latest status query, with no checkpoint or results available. No training,
app build, runtime check, or test was run for this documentation update. It is
on `ui/329-document-realmath-provenance`.

Stage 330 lets the PDF reader show mark controls whenever either a persistent
page-mark store or a canvas visual action is available. Temporary readers now
explain that marks are kept by saving the marked page to the canvas; bookshelf
readers explain that marks are stored with the PDF. This avoids claiming
persistence in a route without PDF mark storage. No widget test, build, or
runtime check was run. It is on `ui/330-clarify-pdf-mark-persistence`.

Stage 331 exposes PDF pen/highlighter mode and mark-color selection as
selected, actionable semantic controls. Pointer and keyboard activation still
use the same controls, while visual tooltips remain available. This improves
screen-reader feedback without changing mark data or drawing behavior. No
widget test, build, or assistive-technology runtime check was run. It is on
`ui/331-pdf-mark-accessible-selection`.

Stage 332 narrows the shared graph/equation/explanation result column from
680 px to 600 px on wide layouts, reducing long explanation lines while
keeping phone layouts responsive. Existing compact graph-height caps remain
in place. No widget test or visual runtime check was run. It is on
`ui/332-book-width-study-results`.

Stage 333 sets a 1.5 body line height inside shared study result cards, making
multi-line explanations easier to scan while preserving the theme's font,
color, and explicit equation/title styles. The Figma MCP Starter plan rejected
further file operations at its call limit after an empty file was created, so
this refinement was implemented directly in Flutter. No build or visual check
was run. It is on `ui/333-readable-study-card-text`.

Stage 334 separates service-worker network failures from cache failures. If an
online request succeeds but Cache Storage cannot write the response, the
browser now receives the successful network response. Offline requests still
use the cached resource or app shell when available. No browser runtime check
was run. It is on `ui/334-serve-pwa-response-when-cache-fails`.

Stage 348 records the archive-based Stage 204 MathWriting HMER Kaggle v3
benchmark in the cross-platform evidence ledger. With all official splits
rendered by the same implementation, the compact candidate reached 53.78%
exact match and 8.15% token error on 7,644 held-out expressions. It trails the
existing Stage 205 and Stage 206 screen2tex results, and writer-disjoint
evaluation cannot be established because the dataset publisher withholds
writer IDs. This is image-expression benchmark evidence only: it does not
measure live canvas ink, ML Kit behavior, or any platform runtime. MathWriting
is CC BY-NC-SA 4.0 and these weights are not cleared for app integration. The
full metrics are in
[`mathwriting-hmer-stage204-v3-metrics.json`](../../ml/artifacts/mathwriting-hmer-stage204-v3-metrics.json).
No SwordNote app, build, or test command was run for this documentation update.
It is on `ui/348-record-mathwriting-v3-cross-platform-evidence`.

Stage 349 trains the Stage 198 RealMath follow-up on Kaggle GPU after the TPU
runtime failed to import `torch_xla`. All 50 epochs completed on the same
8,213/1,026/1,026 seeded expression split. Held-out exact match was 58.28%
(598/1,026) and token error was 22.09%, improving over Stage 197's 50.88% and
31.61% on that same split. RealMath has no writer IDs, so these numbers do not
establish unseen-writer or live-canvas accuracy. The 20 MB checkpoint is
stored with its epoch history and CC BY 4.0 attribution under
[`ml/artifacts/realmath-hmer-stage198-gpu`](../../ml/artifacts/realmath-hmer-stage198-gpu/).
It is not exported to ONNX or bundled into SwordNote. No app build, runtime,
or test was run. Stage 352 later exported this checkpoint to an unbundled ONNX
candidate with numerical parity evidence. This stage is on
`ui/349-realmath-hmer-stage198-gpu`.

Stage 350 reshapes phone home, notebook, and PDF reader controls: the home app
bar keeps only search, local status moves into a readable body banner, subject
actions use bounded single-line labels, and notebook recognition/graph actions
move into menus while scan and equation entry stay directly reachable. The PDF
reader pins its page-save and marked-page-to-canvas actions to a phone-only
bottom bar instead of leaving them after the full reading content. Wider
layouts keep their in-flow PDF actions and direct notebook controls. This is
source-only; no app, build, or test was run, so phone layout acceptance remains
unverified. Figma component discovery hit the Starter plan's MCP call limit
after the design file was created; no Figma mockup was completed. It is on
`ui/350-mobile-phone-home-and-canvas`.

Stage 351 replaces the chemistry PubChem service's direct `dart:io`
`HttpClient` calls with the existing Dio dependency. Compound name and SMILES
lookup, 2D PNG, and 3D SDF requests retain their endpoints, status handling,
timeouts, and response parsing while using Dio's platform-selected HTTP
adapter. This is a source-level portability change; no app, build, test, or
live PubChem request was run. Browser CORS and offline failure behavior remain
unverified. It is on `ui/351-cross-platform-pubchem-http`.

Stage 352 exports the Stage 198 GPU checkpoint in a private Kaggle CPU kernel
to the split encoder/decoder ONNX format used by the app candidate interface.
The graphs passed ONNX checking and CPU inference parity at decoder lengths 1,
3, and 12; maximum absolute difference from PyTorch was `2.002716e-5`. The
9.61 MB encoder and 11.86 MB decoder, vocabulary, and export metrics are stored
under [`ml/artifacts/realmath-hmer-stage198-onnx`](../../ml/artifacts/realmath-hmer-stage198-onnx/).
No training occurred in this stage. It is an experimental, unbundled candidate:
no SwordNote build, runtime, live-canvas accuracy check, or platform latency
check was run. It is on `ui/351-cross-platform-pubchem-http`.

Stage 353 bundles the Stage 198 ONNX graphs as a separate, explicitly selected
experimental alternative to the Stage 192 default. Notebook menus expose
“Try larger math OCR (experimental)”; candidate-source labels identify Stage
198 output, and selecting it does not replace source ink. No app build or
runtime was run, so asset loading, inference, latency, and result quality on
canvas and each platform remain unverified. It is on
`ui/352-realmath-stage198-onnx-export`.

Stage 354 makes the experimental OCR fallback visible. If Stage 198 cannot
produce a usable result, the canvas says so and keeps the built-in offline
recognizer available; if another local candidate is shown, its actual source
is named. This is source-only and was not run in SwordNote. It is on
`ui/354-explicit-ocr-fallback`.

Stage 355 adds a one-tap clear search action to the saved-notes list and shows
the filtered count when a search or subject filter is active. Clearing text
preserves the chosen subject filter. This is source-only; phone layout and
interaction remain unverified. It is on `ui/355-mobile-notes-search-controls`.

Stage 356 moves the phone canvas writing controls into a floating surface over
the canvas, giving the page more vertical writing space while keeping the pen,
eraser, undo, redo, pan, and writing options in reach. Wider layouts keep the
toolbar above the canvas. This is a source change only; it was not launched or
built, so touch layout, safe-area behavior, and handwriting use remain
unverified. It is on `ui/356-mobile-canvas-workspace`.

Stage 357 places the main note and visualization actions near the top of the
home screen and keeps them side by side with shorter labels on phones, avoiding
two large stacked buttons below the continue-note card. The empty notebook card
no longer repeats the New Note action. This is source-only; it was not launched
or built, so phone sizing and accessibility scaling remain unverified. It is
on `ui/357-mobile-home-hierarchy`.

Stage 358 adjusts the formula study page for phones: the graph uses a wide,
short frame, the equation uses a smaller display style, and explanations use
body-sized text while preserving graph → equation → explanation order and
scrolling. Wider layouts retain their existing sizing. This is source-only and
was not run or built; phone rendering and text scaling remain unverified. It is
on `ui/358-mobile-study-reading-layout`.

Stage 359 puts the phone PDF reader's extracted-text and page-image actions in
one bottom row, reducing the space the controls take while keeping annotated
page images distinct from extracted text. Tooltips retain the full action
descriptions. This source-only change was not launched or built, so narrow
phone and large-text layouts remain unverified. It is on
`ui/359-mobile-pdf-action-bar`.

Stage 361 keeps phone canvas, home, formula, study-tray, and PDF layouts active
after rotation by selecting them from the viewport's shorter side instead of
its current width. This avoids switching a landscape phone to desktop controls.
It is source-only; no rotated phone runtime or build was checked. It is on
`ui/361-phone-orientation-layout`.

Stage 362 gives the phone study-project list more room for projects by moving
creation into the app bar, replacing the repeated intro with a short profile
scope note, and using a compact empty state. Wider layouts retain the labeled
create button and full explanation. This is source-only and was not launched
or built. It is on `ui/362-mobile-project-list`.

Stage 363 keeps the phone shell on bottom navigation after rotation. The
NavigationRail now requires both a wide viewport and a device short side of at
least 600 logical pixels, so landscape phones do not enter the tablet layout.
This is source-only; orientation behavior remains unverified on-device. It is
on `ui/363-phone-shell-navigation`.

Stage 365 groups optional handwriting diagnostics and private research tools
under a collapsed Recognition lab section in Settings. The offline math OCR
benchmark and device handwriting setup remain directly visible. This reduces
the number of equal-weight cards on phones without removing any destinations.
It is source-only and was not launched or built. It is on
`ui/365-compact-mobile-settings`.

Stage 366 records a static client-configuration audit. Git tracks only
`.env.example` and `backend/.env.example`; `.env` is ignored and untracked, and
there are no tracked GitHub Actions workflows. Startup reads compile-time
client configuration and initializes optional Supabase only for an HTTPS URL
with a publishable or anonymous key. This does not prove that arbitrary build
inputs are secret-free or inspect built artifacts. APK, web, Linux, and other
client artifact scans remain required. It is on
`ui/366-static-client-config-audit`.

Stage 367's source scan found direct `dart:io` confined to the IO-specific
SQLite adapter; shared screens and feature import/export paths use the
platform database and file boundaries. A tracked client-source scan found no
common service-role, live-key, cloud credential, or access-key markers. This
is a bounded static scan, not a proof against unknown secret formats and not a
build-artifact or runtime audit. It is on `ui/367-source-portability-audit`.

Stage 368 constrains the notebook picker, handwriting export reviews, CSV
preview, and enlarged-ink dialogs to the available viewport instead of forcing
420–500 px widths. Dialog content can scroll on short screens. This is
source-only; phone, landscape, and large-text dialog behavior remains
unverified. It is on `ui/368-phone-dialog-widths`.

Stage 369 condenses PDF page annotation controls on phones: marking and undo
stay immediately available, while pen/highlighter, colors, clearing, and save
retry move into a labeled tools menu. Wider layouts keep their full toolbar.
This is source-only; phone touch use, menu accessibility, and annotation
persistence remain unverified. It is on `ui/369-mobile-pdf-mark-tools`.

Stage 370 moves PDF import into the phone bookshelf app bar and shortens the
intro above saved files, so the list starts closer to the top of the screen.
Larger layouts retain the labeled import button and full explanation. This is
source-only; phone sizing, screen-reader labeling, and saved-PDF interactions
remain unverified. It is on `ui/370-mobile-pdf-bookshelf`.

Stage 371 shortens saved-visualization card previews on phones and puts report
creation and removal in one labeled overflow menu, avoiding a separate action
row on every card. Larger layouts keep the visible report button. This is
source-only; menu accessibility and phone interaction remain unverified. It is
on `ui/371-mobile-visualization-cards`.

Stage 372 keeps the worked-example search visible on phones while collapsing
level, subject, and interactive-model filters behind a summary row. It shortens
the introductory copy and example previews so students reach the questions
faster. Larger layouts keep the full filter controls and guidance. This is
source-only; phone scrolling, large-text behavior, and filter interaction
remain unverified. It is on `ui/372-mobile-worked-examples`.

Stage 373 moves New note into the Saved notes app bar on phones, allowing the
count, search, and subject chips to use less vertical space before the note
list. Larger layouts retain the labeled New button. This is source-only; small
phone, landscape, and accessibility-scaled layouts remain unverified. It is on
`ui/373-mobile-saved-notes`.

Stage 374 places the PDF filename in the phone app bar and combines previous,
current, and next page controls into one compact row. The page-jump field and
bottom notebook actions remain available. Larger layouts keep their labeled
navigation buttons. This is source-only; phone reading, search, and annotation
flows remain unverified. It is on `ui/374-mobile-pdf-navigation`.

Stage 375 collapses optional subject editing on phones so typed study sections
are closer to the top. Phone text fields start at three lines and grow as the
student types; wider layouts retain the larger editor. Typed text remains
separate from ink. This is source-only; phone keyboard, save, and large-text
behavior remain unverified. It is on `ui/375-mobile-study-content`.

Stage 376 shortens the visualization-library intro and search label on phones,
and clamps model descriptions and sample inputs to two lines before opening a
model. The complete values remain available after loading the example. Wider
layouts retain the full card text. This is source-only; phone scanning,
truncation, and model loading remain unverified. It is on
`ui/376-mobile-model-catalog`.

Stage 377 applies the compact onboarding hero to phone widths as well as short
screens, reducing the illustration and heading size and using narrower side
margins. Desktop retains the larger welcome layout. This is source-only;
small-screen onboarding, text scaling, and navigation remain unverified. It is
on `ui/377-mobile-onboarding`.

Stage 378 tightens the phone algebra and physics practice reading hierarchy:
the question and step headings use a smaller type scale, the offline/hint/save
guidance is shorter while preserving key caveats, and progressive hint actions
use concise labels. Wider layouts keep their existing copy and sizing. This is
source-only; answer entry, keyboard behavior, and hint progression remain
unverified. It is on `ui/378-mobile-exam-practice`.

Stage 379 shortens the answer tolerance instruction on phones and separates
each revealed circuit-practice hint into a compact labeled surface. Hints still
appear progressively and desktop keeps the inline text treatment. This is
source-only; phone answer entry, hint readability, and practice progression
remain unverified. It is on `ui/379-mobile-circuit-hints`.

Stage 380 adapts Math Solver padding and equation type size to phone widths,
making the natural equation input wider while keeping the field prominent.
Larger layouts retain their previous dimensions. This is source-only; phone
keyboard behavior, long-equation entry, and solver actions remain unverified.
It is on `ui/380-mobile-math-solver`.

Stage 381 adapts the main visualization composer to phone width with tighter
padding, shorter notebook-save labels, and more compact recognized-line
previews. The natural equation entry remains multiline and selectable. Larger
layouts keep the full labels and previews. This is source-only; phone keyboard,
OCR review, and graph launch remain unverified. It is on
`ui/381-mobile-equation-composer`.

Stage 382 isolates Android and Apple native save-panel imports behind a
conditional platform adapter, leaving browser compilation on the file-selector
path. This is source-only; browser export and native save panels remain
unverified. It is on `ui/382-conditional-file-save-adapters`.

Stage 383 gives the phone home screen full-width New note and Visualize
actions, and stacks Math Solver and Chemistry shortcuts so their labels and
tap targets do not compete for half-width columns. Wider layouts keep the
paired controls. This is source-only; phone rendering, accessibility scaling,
and navigation remain unverified. It is on `ui/383-phone-home-actions`.

Stage 384 promotes the bundled Stage 198 image-to-LaTeX model to the first
candidate for explicit offline math recognition and keeps Stage 192 available
as the smaller alternate. On the same RealMath random-expression holdout,
Stage 198 scored 58.28% exact match and 22.09% token error versus Stage 192's
47.17% and 36.09%. These results are not live-phone handwriting evidence;
Google Digital Ink and ML Kit text remain reviewable alternatives. This
source-only change was not run in SwordNote, and platform latency and candidate
quality remain unverified. It is on `ui/384-stage198-default-math-ocr`.

Stage 385 adds pinch zoom to the rendered PDF page preview, caps magnification
at four times, preserves ordinary page scrolling at fit scale, and enables
single-finger panning after zoom. Mark mode keeps drag gestures for pen and
highlighter strokes; a Fit page to screen action resets the view. This is
source-only; zoom, mark-coordinate alignment, and touch scrolling remain
unverified on phones. It is on `ui/385-phone-pdf-zoom`.

Stage 386 keeps the phone reader's normal page scrolling gesture-free at fit
scale by mounting the zoom viewer only after the student taps Zoom. The
explicit zoom mode supports pinch and pan, and exits by fitting the page back
to screen; mark mode continues to use drags for annotation. This is
source-only; phone gesture arbitration and page-mark alignment remain
unverified. It is on `ui/386-phone-pdf-zoom-gesture-mode`.

Stage 387 opens phone canvases on light paper, using the existing display-only
ink contrast adaptation so saved stroke colors remain unchanged and readable.
The writing options still let students switch to dark paper. Tablets and
computers keep the existing dark canvas default. This is source-only; phone
contrast, color choices, and reopened-note appearance remain unverified. It is
on `ui/387-phone-paper-canvas`.

Stage 388 adds a phone Page / Text-OCR switch to the PDF reader, so students
can focus on the rendered page or its extracted text and OCR review without
stacking both full panes in one scroll. Mark controls stay with the page pane;
notebook and visual actions remain in the sticky bottom row. This is
source-only; phone switching, OCR editing, and annotation continuity remain
unverified. It is on `ui/388-phone-pdf-reading-modes`.

Stage 389 stores the canvas light/dark paper choice in local shared
preferences. Phones still default to light paper when no saved choice exists;
existing saved stroke colors continue to use display-only contrast adaptation.
This is source-only; persistence across Android, iOS, desktop, browser restart,
and profile changes remains unverified. It is on
`ui/389-persist-paper-preference`.

Stage 390 lowers the shared phone/tablet study illustration cap from 132 to
120 logical pixels across formula, physics, chemistry, vector, and other
framed plots. Wider layouts keep the 160 px cap. Labels, equations, and
explanations remain in the same graph-first reading order. This is
source-only; phone chart legibility, probe targets, and accessibility scaling
remain unverified. It is on `ui/390-compact-study-illustrations`.

Stage 391 replaces the stacked phone home shortcuts with a compact two-column
action grid for New note, Visualize, Math Solver, and Chemistry. The math and
chemistry shortcuts no longer repeat below the note preview, while desktop
retains its paired primary actions and subject shortcuts. This is source-only;
phone touch sizing, text scaling, and navigation remain unverified. It is on
`ui/391-phone-home-action-grid`.

Stage 392 makes the phone PDF page counter open a page-jump dialog and removes
the always-visible page-number field from the reader body. Previous/next
controls and the jump action remain available, while wider layouts retain the
direct field. The PDF reader widget test was updated for the dialog, but tests
and phone interaction remain unrun. It is on
`ui/392-compact-pdf-page-navigation`.

Stage 393 adds the current default Stage 198 math OCR encoder, decoder, and
vocabulary to the PWA service worker's app-shell cache list and advances the
cache version to v11. The smaller Stage 192 alternate remains cached. The
Stage 198 files are optional cache entries so storage pressure or a missing
asset does not prevent the rest of the PWA from installing. This is source-only;
service-worker installation and offline OCR remain unverified. It is on
`ui/393-cache-stage198-pwa`.

Stage 394 adds a clean-checkout preparation script for the PWA's ignored ONNX
Runtime Web 1.30.0 binaries. It verifies the package's pinned SHA-512 integrity,
checks the package identity, and copies only the five same-origin JS/WASM files
used by the app. The MIT license is tracked and included in the service worker
cache list. The `--check` path verified the current vendor files without
changing them; a clean-checkout web build and offline browser inference remain
unverified. It is on `ui/394-reproducible-pwa-ort-vendor`.

Stage 395 reduces visual density on phone home: the local-save status and
shortcut grid are smaller, the latest notebook is a single continue row, and
revision, recent-note, and project tiles use compact spacing. Desktop keeps its
larger treatment. This is source-only; no phone preview or app check was run.
It is on `ui/395-phone-home-layout`.

Stage 396 removes the client-side Desmos calculator integration and its build
key. Desmos API terms require confidential key handling and place production
end-user use in its commercial tier, which does not fit this project's
no-paid-API and no-client-secrets constraints. The canvas graph action now opens
the existing offline `fl_chart` visualization directly; the molecule viewer's
separate WebView remains. This is source and documentation work only. It has
not been launched or built.

Stage 397 records a second Kaggle submission rejection for the Stage 207
MathWriting GPU experiment. On 2027-01-02 Kaggle again reported the 30-hour
weekly GPU quota was exhausted and rejected the kernel before execution. No
training or evaluation ran, and no local training was attempted. The Kaggle
run remains pending quota availability. It is on
`ml/397-kaggle-quota-recheck`.

Stage 398 keeps study illustrations at the phone size cap after rotation by
selecting the compact frame from the viewport's shorter side. A landscape
phone no longer switches to the wider tablet illustration height solely
because its current width exceeds 600 logical pixels. This is source-only; no
rotated-device preview or runtime check was run. It is on
`ui/398-orientation-aware-study-frames`.

Stage 399 reduces the shared phone study-illustration height cap from 120 to
104 logical pixels so plots leave more vertical room for equations and
explanations on a book-like reading page. The graph remains first, followed by
the equation and explanation; tablet and desktop frames retain their existing
160 px cap. This is source-only; phone chart legibility and text scaling remain
unverified. It is on `ui/399-smaller-phone-study-illustrations`.

Stage 400 exposes the current app-owned user through `AuthenticationAdapter`
and routes canvas ownership and Settings account availability through that
contract. The UI no longer reads Supabase auth state directly for those
decisions; backend-specific cloud clients remain isolated in their data
providers. The adapter test now covers the unconfigured current-user fallback,
but tests were not run. It is on `arch/400-auth-adapter-boundary`.

Stage 401 records a pinned dependency and host-requirement audit.
[`file_selector` 1.1.0](https://pub.dev/packages/file_selector/versions/1.1.0)
lists Android, iOS, Linux, macOS, web, and Windows; the app adds native
Android/Apple save plugins and uses browser downloads on web. The macOS debug
and release sandboxes both grant user-selected read/write access. `pdfrx`
[`pdfrx` 2.13.1](https://pub.dev/packages/pdfrx/versions/2.13.1) lists all six
targets; its documented iOS 15 and macOS 12 minimums are
below the repository's iOS 16 and macOS 14 targets. Its Windows build requires
Developer Mode. [`sqflite_common_ffi_web` 1.3.2](https://pub.dev/packages/sqflite_common_ffi_web/versions/1.3.2)
uses SQLite WASM and IndexedDB;
the required worker and WASM files are tracked and cached by the PWA shell.
[`google_mlkit_text_recognition` 1.0.3](https://pub.dev/packages/google_mlkit_text_recognition/versions/1.0.3)
is Android/iOS only; the native adapter is guarded to those targets and other
platforms retain their local OCR fallback.
The iOS Latin OCR resource bundle is tracked. This is source/configuration
evidence, not runtime verification. No dependencies changed. It is on
`arch/400-auth-adapter-boundary`.
