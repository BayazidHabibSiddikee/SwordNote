# BACKLOG.md — SwordNote Task Board

> Ordered by priority within each section. AI agents: pick from **Now** first.
> When done: move item to **Done**, add entry to `SESSIONS.md`.

---

## 🔴 NOW (Active Sprint)

- [ ] **[CANVAS-01]** Fix `_BrushTypeChip` — remove `iconData` param, compute icon inside `build()` via `switch` on `BrushType` enum. `flutter analyze` must pass 0 errors.
- [ ] **[CANVAS-02]** Verify all 6 brush types (`pen, pencil, marker, watercolor, airbrush, eraser`) render correct icons and switch tool mode correctly.
- [ ] **[CANVAS-03]** Run `flutter test` — all 2 existing canvas tests must pass after brush chip rewrite.
- [ ] **[ML-01]** Integrate Google ML Kit Digital Ink Recognition — free tier HTR on `PointerEvent` strokes. Returns text string to `InkRecognitionProvider`.

---

## 🟡 NEXT (Queued)

- [ ] **[MATH-01]** Implement `MathFeatureProvider` — detects LaTeX-like patterns in recognized text; triggers "Graph?" contextual button via `ContextualToolbarNotifier`.
- [ ] **[MATH-02]** Integrate `fl_chart` — render `y = f(x)` expressions using `math_expressions` parser. Display inline on canvas as a `ChartOverlayWidget`.
- [ ] **[MATH-03]** (Pro) Integrate Mathpix API client in `lib/services/api/mathpix_service.dart` — sends stroke image, returns LaTeX. Gate behind `SubscriptionProvider.isPro`.
- [ ] **[CHEM-01]** Implement chemistry NLP trigger — scan recognized text for IUPAC/common chemical names; trigger PubChem lookup via `ChemistryProvider`.
- [ ] **[CHEM-02]** PubChem REST client — query `/rest/pug/compound/name/{name}/property/CanonicalSMILES/JSON` → returns SMILES string.
- [ ] **[CHEM-03]** Molecule 2D renderer — render SMILES as 2D structure in sidebar `MoleculeSidebarWidget` (using SmilesDrawer WebView or custom canvas painter).
- [ ] **[SAVE-01]** Canvas persistence — serialize `List<Stroke>` to JSON → store in SQLite via `CanvasRepository`. Auto-save every 30s.
- [ ] **[SAVE-02]** Note list screen — display saved canvases with thumbnail preview, title, date.
- [ ] **[AUTH-01]** Supabase auth integration — email + Google OAuth. Store JWT in `flutter_secure_storage`.
- [ ] **[SUB-01]** `SubscriptionProvider` — check Pro status from Supabase. Free tier: cap AI queries at 5/month via `QueryBudgetRepository`.

---

## 🔵 LATER (Backlog)

- [ ] **[CAD-01]** Sketch → CAD pipeline — capture canvas region, send to `Zero-To-CAD-Qwen3-VL-2B` backend, return STEP file download link.
- [ ] **[CHEM-04]** 3D molecule rendering — integrate `3Dmol.js` in a `WebViewWidget`; pass RDKit-generated 3D coordinates from backend.
- [ ] **[BIO-01]** Biology keyword trigger — detect "Krebs Cycle", "mitochondria" etc.; auto-import medically-accurate SVG diagrams for annotation.
- [ ] **[MATH-04]** Desmos API integration — render interactive graphs via WebView for Pro tier.
- [ ] **[SYNC-01]** Cloud sync — serialize canvas JSON → Supabase `canvas_states` table. Conflict resolution: last-write-wins.
- [ ] **[AI-01]** RAG AI assistant — index canvas text chunks; answer student questions about their own notes (OpenAI/Gemini, Pro tier).
- [ ] **[UX-01]** Onboarding flow — 3-screen intro explaining contextual UI, subscription tiers, stylus setup.
- [ ] **[UX-02]** Haptic feedback — `HapticFeedback.selectionClick()` on tool activation, `heavyImpact()` on molecule trigger.
- [ ] **[PERF-01]** Stroke rendering optimization — partition strokes by viewport quadrant; only repaint visible strokes in `CustomPainter`.
- [ ] **[CI-01]** GitHub Actions — `flutter analyze`, `flutter test`, `flutter build apk` on every PR.
- [ ] **[RELEASE-01]** Play Store setup — app icon, store listing, screenshots, privacy policy.

---

## ✅ DONE

- [x] **[CANVAS-04]** Implemented large zoomable canvas board with world-coordinate strokes, grid rendering, pinch zoom, and dedicated pan tool (Dec 22 2026)
- [x] Project scaffold — Flutter + Riverpod + `pubspec.yaml` deps (Nov 21 2026)
- [x] Basic `CanvasScreen` with `CustomPainter` stroke rendering (Nov 21 2026)
- [x] `ToolMode` enum + tool selection UI scaffolding (Nov 21 2026)
- [x] Dark engineering theme (`lib/core/theme/`) (Nov 21 2026)
- [x] `BrushType` enum definition (Nov 21 2026)
- [x] README, PRD, Plan, Schema, UI_Spec, TRD docs (Nov 21 2026)
- [x] llama.cpp JNI bridge scaffolded (`android/app/src/main/cpp/swordnote/`) (Nov 21 2026)
