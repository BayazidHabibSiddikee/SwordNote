# Platform + study candidate (Stage 164)

This separate integration candidate combines two pinned source histories:
- Platform/portable archive: fcb0c673525d2f260a683e25125ebdc52a070c5c
  (ui/162-offline-independent-archive-restore).
- Study/OCR/workspace: 088614be420e2b3afbd7b88bda67034c6833e106
  (ui/163-landscape-ink-selection).

The common ancestor is Stage 155, 0cbf536ebfc9f97a6a697b4dde70f4d5be38c771.
Neither development branch is replaced. The merge preserves the platform
database adapters, offline fonts, browser archive work, actual math OCR,
opt-in Wi-Fi model preparation, recognition responsiveness, fresh/inverse
circuit practice, distant ink recovery and compact landscape recognition.
Two overlapping files required manual resolution: Settings and ModelService.
The Settings coordinator now consumes the shared platform capability
predicate, and the native ink service preserves lazy plugin construction,
coalesced setup and the close-before-download guard.

Verification on this combined source:
- Locked dependency resolution succeeded; no package versions were upgraded.
- 43 targeted checks passed (platform capabilities, actual Linux database
  v10-to-v11 upgrade and restore, archives, typography, handwriting setup,
  native fallbacks, OCR, compact review, circuit practice).
- 8 notebook entry-point checks passed (landscape, distant ink recovery,
  autosave, typed notes, search/reopen, Smart Visual, built-in OCR).
- Static analysis of the conflict resolution and new tests found no errors
  or warnings; two preexisting informational findings remain.

- Local release web compilation succeeded (`flutter build web --no-pub --release --no-wasm-dry-run`). The output includes the SQLite WASM, service workers and four bundled fonts; SQLite and the offline service worker match their source bytes. No browser session was exercised on this combined build.

The original platform branch has separate browser-run evidence; that is not
a runtime certification of this merged candidate. No APK, store release,
production deployment or paid service is included.
