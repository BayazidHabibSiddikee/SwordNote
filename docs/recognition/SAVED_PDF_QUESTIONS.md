# Stage 177 — keep a reviewed PDF question for exam revision

In Reading Sources, reopen a PDF page already saved in this notebook. Choose
Study a question (or Study marked question from a saved annotation), review
the original quote, edit the solver draft if necessary, and tap **Save question
to notebook**. An unsaved page preview intentionally has no save action;
add the page as a durable notebook source first.

The repository validates the actual stored source, notebook owner, source
digest/origin/line range and exact quote, and appends the record atomically
to the latest typed study content. Repeating the exact save does not create
a duplicate. Changing the draft and explicitly saving it creates a new
snapshot. A failed save retains the reviewed input for retry.

Typed notes & subjects shows a read-only saved PDF question card with
**Practice or solve question**. It reopens the reviewed draft and original
quote separately, without displaying a worked answer until requested. The
supported offline solver and hint routes remain unchanged. The source PDF
and annotations are not changed.

The versioned snapshot includes source title, physical page/PDF fingerprint,
extracted text digest, line range, original excerpt and reviewed draft. It
does not store a temporary or archive-remapped source ID. Text exports retain
the readable citation and draft. Existing ordinary typed content remains
version 1; only content containing a question uses version 2, with validation
of the canonical text and metadata. Older clients cannot safely edit version
2 content and should be updated before accessing it. The usual 20-section,
40,000-total-character notebook bounds apply. No database-schema change or
new dependencies are required.

## Verification
- All 50 focused source, typed-content, archive and integration tests passed.
- Two additional actual CanvasScreen navigation tests passed: save/reopen
  and reject a profile change before persistence. Eight source-question
  retests passed after additional checks for the temporary preview and
  preservation on an unrelated typed-section edit.
- Real PDFium extracted one of two equations. A real disk-backed SQLite
  test closed and reopened the repository, then restored a portable archive
  under another profile. Original quote, reviewed draft, page/fingerprint,
  digest, and earlier section remained intact. Wrong profile, other
  notebook, temporary source, unresolved placeholder and duplicate retry
  were checked.
- A widget test verified failed-save retry, corrected draft separate from
  the immutable original, no pre-revealed answer on reopen, and explicit
  solve to x=4.
- Focused analyzer: no errors/warnings, 80 informational diagnostics.
- Web release build passed (543.8 s); 62/62 offline shell assets present,
  all five cache tests passed.
- No claim of full Stage 177 regression, real browser or phone validation.
  No APK, deployment, training, API or paid services.
