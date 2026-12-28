# Stage 139: accessibility and real-device readiness

## Source-level changes

A cross-notebook search result is now one semantic button with the study kind, actual study title, notebook name, excerpt, position/count and action. Identical titles are distinguishable by notebook, evidence and ordinal; the original pin ID still controls navigation. A second activation cannot create a concurrent navigation. Search errors and result counts are live regions.

Testing at a simulated 320 × 640 dp with 200% text exposed a canvas study-tray overflow and two saved-library selector overflows. The compact tray now wraps its controls, and subject/sort selectors use constrained full-width rows. Ink color swatches expose spoken names and selected state, with keyboard/pointer and semantic activation; the clear-canvas control has a label. The duplicate-title regression uses semantic tap on the second study, verifies the exact saved vector inputs and excludes a third notebook owned by a different account.

## Physical-device acceptance protocol (not yet executed)

Use a local or authorized tester build only when packaging is agreed. Do not upload real student notes, screenshots, or handwriting data without opt-in. Use synthetic fixtures first. Document device class, OS, app commit, display size, text scale, input method and network status for each observation.

| Area | Repeatable check | Acceptance |
| --- | --- | --- |
| Install and offline startup | Start in airplane mode, create/load notes, open formula and ML worksheets, save and reopen | No unnecessary network requirement; supported offline functions remain usable |
| Writing | A dense 15,000-point note, 30 seconds of new pen input, stationary decimal dot, pressure changes, cancel a drag | No missing/extra ink; expected dots, pressure and timing retained. Record UI/raster frame timing and visible stalls separately; do not equate source repaint counts with device FPS |
| Pan, zoom, tools | Pan/zoom dense ink; undo/redo, eraser, paper/grid, brush color, collapse/expand study tools | Original coordinates unchanged where applicable; no duplicate or missing rendering; controls usable |
| Save/recovery | Save, background mid-edit, reopen after process restart; export and restore synthetic archive | Latest committed ink, typed sections and saved studies recovered, with data isolation intact |
| Search/library | 100+ notes, duplicate visualization titles, large preview placeholder, search and open second result | Exact correct notebook and study; no previous-owner text or preview after account switch |
| Accessibility | TalkBack linear navigation, activate each search result, adjust font to 200%, small phone and tablet, keyboard focus where supported | Each result has one understandable actionable announcement; selected color, save errors and counts are announced; no clipped essential actions |
| Recognition | Existing English/Bangla pen benchmark with consented and writer-separated samples; include dots, fractions and math symbols | Report exact match, character error and latency by script/device, including failed attempts; no claim of fine-tuned OCR until a held-out comparison is actually run |

Record pass/fail/not-run for every row with reproduction steps and observed evidence. Fix failures before release claims. The widget tests do not certify TalkBack behavior, physical pressure calibration, rendering latency, low-memory stability, or real handwriting accuracy. Stage 140 addresses offline refresh and optional HTTPS configuration in OFFLINE_RELEASE_READINESS.md. No APK, paid services or main-branch merge.
