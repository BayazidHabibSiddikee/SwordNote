# BACKLOG.md — SwordNote Task Board

> Ordered by priority within each section. AI agents: pick from **Now** first.
> When done: move item to **Done**, add entry to `SESSIONS.md`.

---

## 🔴 NOW (Active Sprint)

- [ ] **[PLAT-02]** Add shared offline database and platform capability adapters; preserve v11 notebooks/migrations and verify Android, Linux and installed web/PWA persistence, writing, OCR fallback, PDF, graphs, circuit practice, and archive import/export at runtime. Follow `docs/ux/CROSS_PLATFORM_ROADMAP.md`; keep each platform's evidence explicit.
- [ ] **[AI-02]** Apply migrations 002/003 and verify the OpenAI endpoint in a configured environment, including saved-note retrieval and failed-query refunds with real accounts (server-side reservation/refund implementation and tests are in place).

---

## 🟡 NEXT (Queued)

- [ ] **[MATH-03]** Finish Pro math OCR: wire canvas image capture to `MathpixService`, provide the authenticated backend proxy, and verify server-side entitlement before Mathpix requests. The Flutter canvas flow captures ink as PNG, calls the Pro-gated client, and displays LaTeX; FastAPI verifies Supabase entitlements before using server-only Mathpix credentials. Live deployment/configuration verification remains pending.
- [x] **[MATH-06]** Pro symbolic equation solving — parse bounded plain-text/Mathpix equations with a restricted AST and solve over the reals with SymPy; expose an authenticated endpoint and canvas solution action.
- [x] **[SAVE-01]** Canvas persistence — serialize canvas strokes to JSON in SQLite via `CanvasRepository`; auto-save every 30s and save on back.
- [x] **[SAVE-02]** Saved notes screen — list saved canvases with stroke preview, title, and update date.
- [ ] **[AUTH-01]** Verify email + Google OAuth and secure session persistence against a configured Supabase project; implementation, deep links, and unconfigured UI are in place.
- [ ] **[BILL-02]** Configure the Stripe monthly Price, HTTPS success/cancel/portal URLs, webhook destination, and Supabase service role key; verify a real test-mode subscription lifecycle.
- [ ] **[SYNC-02]** Apply the cloud-state migration to configured Supabase and verify two-device sync and RLS access with test accounts.


---

## 🔵 LATER (Backlog)

- [ ] **[CAD-01]** Finish Sketch → CAD — verify authenticated model generation and STEP export against a configured server (selected canvas-region capture, multi-view photo client, Pro backend gate, CadQuery export endpoint, and Android save picker are implemented).
- [x] **[CHEM-04]** Pro-gated 3D molecule rendering — show PubChem 3D SDF conformers in a touch-enabled `3Dmol.js` WebView for Pro users; free users keep the PubChem 2D structure image and can place it on the canvas.
- [x] **[CHEM-06]** Pro handwritten molecule recognition — convert drawn chemical structures to SMILES with the authenticated Mathpix proxy, then resolve structure details through PubChem.
- [x] **[BIO-01]** Biology keyword trigger — detect Krebs/citric-acid cycle and mitochondria terms; offer bundled, attributed diagrams that can be placed and annotated on the canvas.
- [ ] **[MATH-04]** Desmos API integration — Pro WebView and local graph fallback are implemented; add a Desmos API key and verify interactive rendering at runtime.
- [x] **[SYNC-01]** Cloud sync — serialize canvas JSON → Supabase `canvas_states` table. Conflict resolution: last-write-wins.
- [x] **[AI-01]** RAG AI study assistant — answer note-specific questions and generate locally persisted flashcards from recognized text using ranked, account-owned saved notes; live deployment remains in AI-02.
- [x] **[UX-01]** Onboarding flow — persisted 3-screen intro covers the canvas, contextual STEM tools, free allowance, and Pro features.
- [x] **[UX-02]** Haptic feedback — selection clicks on pen/eraser/pan and brush changes; heavy impact when adding a molecular structure.
- [x] **[CANVAS-05]** Stroke undo/redo — restore pen strokes and eraser edits with a capped in-memory history; recompute recognition after restoring ink.
- [x] **[CANVAS-06]** Eraser sweep — erase strokes along the full pointer path and group each drag into one undoable edit.
- [x] **[CANVAS-07]** Brush controls — set stroke width from 0.5 to 30 px and adjust watercolor/airbrush opacity; persist opacity on local and cloud note strokes.
- [x] **[CANVAS-08]** Canvas grid toggle — show or hide the background grid from the style controls while preserving the default visible grid.
- [x] **[CANVAS-09]** Stylus pressure — use normalized pointer pressure for variable stroke width and persist pressure samples through local/cloud note JSON.
- [x] **[CANVAS-10]** Canvas visual tokens — use the specified near-black canvas with a toggleable 32 px subtle dot grid.
- [x] **[ARCH-01]** Move canvas, saved-note, and CAD screens into feature presentation folders; keep UI-path re-exports for existing callers.
- [x] **[PERF-01]** Stroke rendering optimization — index strokes in a 1024 px spatial grid, query only visible cells, and repaint only when canvas paint data changes.
- [x] **[CI-01]** GitHub Actions — Flutter analysis/tests, Android debug APK build, and Python backend unit tests run on pushes and pull requests.
- [ ] **[RELEASE-01]** Store setup — added the branded Android launcher icon and SwordNote display name on Android/iOS; store listing, screenshots, privacy policy, and iOS icon remain.

---

## ✅ DONE

- [x] **[PLAT-01]** Fetched and checked out the requested `ui/155-circuit-exam-practice` baseline, audited platform/dependency boundaries, and wrote the ordered cross-platform evidence roadmap (Dec 27 2026).
- [x] **[SUB-01]** Added Supabase `app_metadata` based Pro status and server-enforced five-query free monthly budget for canvas AI (Dec 22 2026)
- [x] **[BILL-01]** Added authenticated Stripe Checkout and customer portal endpoints, raw-body webhook signature checks, event-ordered Pro entitlement updates, and Account screen upgrade/manage/refresh actions (Dec 22 2026)
- [x] **[SYNC-01]** Added Pro-only manual Supabase sync, per-account local note ownership, paginated cloud reads, conflict resolution by last-write-wins timestamps, and RLS migration policies (Dec 22 2026)
- [x] **[AI-01]** Added authenticated AI study assistant with offline, account-owned saved-note retrieval, question answering, validated and locally/cloud-persisted flashcard generation, server-only OpenAI Responses API proxy, Pro unlimited access, and atomic five-per-month free query enforcement (Dec 22 2026; configured deployment remains open)
- [x] **[UX-01]** Added a persisted three-page first-run introduction for canvas input, contextual tools, free AI allowance, and Pro features (Dec 22 2026)
- [x] **[PERF-01]** Added spatial stroke lookup for viewport painting and explicit canvas paint revisions; covered index ordering, oversized strokes, removal, reindexing, and clearing (Dec 22 2026)
- [x] **[MATH-04]** Added the Desmos Graphing Calculator WebView for recognized Pro functions, escaped expression embedding, optional `.env` key setup, and offline `fl_chart` fallback; live API verification remains pending a Desmos key (Dec 22 2026)
- [x] **[UX-02]** Added selection haptics for canvas mode and brush changes and a heavy impact when placing a molecular structure (Dec 22 2026)
- [x] **[CI-01]** Added push/PR Flutter analysis, full tests, Android debug APK build, and backend unit tests; verified green on GitHub Actions (Dec 22 2026)

- [x] **[CANVAS-01]** Added brush chips with icons selected from the `BrushType` enum inside `build()` (Dec 22 2026)
- [x] **[CANVAS-02]** Implemented pen, pencil, marker, watercolor, airbrush, and eraser rendering and tool switching (Dec 22 2026)
- [x] **[CANVAS-03]** Verified brush UI and stroke style serialization with `flutter test` (Dec 22 2026)
- [x] **[ML-01]** Integrated offline Google ML Kit Digital Ink Recognition with timestamped canvas strokes (Dec 22 2026)
- [x] **[MATH-05]** Debounced local handwriting recognition after canvas edits so equation graphs and contextual results refresh as the user writes (Dec 22 2026)
- [x] **[CHEM-05]** Add PubChem 2D structure images to the canvas and embed image data in note JSON for offline reopening (Dec 22 2026)
- [x] **[CHEM-06]** Added Pro-only handwritten molecule recognition through Mathpix SMILES output and PubChem structure lookup (Dec 22 2026)
- [x] **[CHEM-04]** Restrict 3D conformer fetching and rendering to Pro while keeping 2D molecule details available to free users (Dec 22 2026)
- [x] **[CANVAS-05]** Added canvas stroke undo and redo controls for pen and eraser edits with a 100-step history and recognition refresh after restore (Dec 22 2026)
- [x] **[CANVAS-06]** Eraser now samples the full drag path, saves one history checkpoint per erase gesture, and refreshes recognition once the gesture ends (Dec 22 2026)
- [x] **[CANVAS-07]** Added a 0.5–30 px width control, watercolor/airbrush opacity slider, and backward-compatible opacity storage in local/cloud stroke JSON (Dec 22 2026)
- [x] **[ARCH-01]** Moved canvas and saved-note screens under `features/canvas/presentation`, CAD screen/widgets under `features/cad/presentation`, and updated app routing imports (Dec 22 2026)
- [x] **[CANVAS-08]** Added a canvas grid visibility toggle and widget coverage for hiding and restoring the grid (Dec 22 2026)
- [x] **[CANVAS-09]** Added pressure-aware stroke rendering with 0.5×–2× clamping, persistence compatibility, and spatial bounds that include pressure-expanded brush widths (Dec 22 2026)
- [x] **[MATH-06]** Added a Pro-gated SymPy solve route, a restricted equation parser, a canvas solve action, and auth/parser/widget tests (Dec 22 2026)
- [x] **[CANVAS-10]** Matched the canvas background and dot-grid color/spacing to DESIGN.md; added pixel-level painter tests for enabled and disabled grid rendering (Dec 22 2026)

- [x] **[CHEM-01]** Added chemistry triggers for common names and explicit `Compound:`/`Molecule:` labels in recognized text (Dec 22 2026)
- [x] **[CHEM-02]** Added a timeout-bound PubChem PUG REST client returning CID, formula, SMILES, and IUPAC name (Dec 22 2026)
- [x] **[CHEM-03]** Added a contextual molecule panel with PubChem 2D structure image and compound details (Dec 22 2026)
- [x] **[MATH-01]** Added local function recognition and graphing with Pro-only graph controls; free users keep offline handwriting recognition (Dec 22 2026)
- [x] **[MATH-02]** Sampled recognized functions with `math_expressions` and displayed the graph inline with `fl_chart` (Dec 22 2026)
- [x] **[CANVAS-04]** Implemented large zoomable canvas board with world-coordinate strokes, grid rendering, pinch zoom, and dedicated pan tool (Dec 22 2026)
- [x] Project scaffold — Flutter + Riverpod + `pubspec.yaml` deps (Nov 21 2026)
- [x] Basic `CanvasScreen` with `CustomPainter` stroke rendering (Nov 21 2026)
- [x] `ToolMode` enum + tool selection UI scaffolding (Nov 21 2026)
- [x] Dark engineering theme (`lib/core/theme/`) (Nov 21 2026)
- [x] `BrushType` enum definition (Nov 21 2026)
- [x] README, PRD, Plan, Schema, UI_Spec, TRD docs (Nov 21 2026)
- [x] llama.cpp JNI bridge scaffolded (`android/app/src/main/cpp/swordnote/`) (Nov 21 2026)
- [ ] **[PLAT-02]** Capability and file adapters are implemented for current shared paths; PDFium is runtime-verified offline in Chromium. Finish authentication/storage audit and remaining platform runtime workflows before marking adapters complete (Dec 28 2026).
- [ ] **[PLAT-03]** Verify Android, Linux and installable web/PWA student workflows. Chromium offline verifies graph/explanation, physics, circuit hints/answer/solution, PDF render/text extraction, responsive entry, one retained OCR review alternative, and independent archive restore retaining ink after reload. Linux runtime verifies ink-note and saved-PDF persistence after cold restart, `y=sin(x)` graph/equation/explanation, PDF import/render/text search through the desktop picker, an offline physics hint, and one local OCR run. Linux OCR returned `X=Z+3` first and `X=2+3` as an alternative for drawn `x=2+3`; lowercase exact text was absent, so accuracy remains unproven. Linux archive chooser remains unverified; GTK emitted critical diagnostics after chooser use. Android licenses are accepted and a clean debug APK builds, but this ARM64-only app cannot run on the available x86_64 emulator host; Android runtime remains outstanding. PWA installation and the complete student workflow remain outstanding (Dec 28 2026).
- [ ] **[PLAT-04]** Verify Windows, macOS and iOS/iPadOS builds and real runtime workflows on appropriate hosts; record unsupported features and security/accessibility/performance/upgrade evidence.
