# Stage 176 — mark a question on the rendered PDF

The existing PDF reader's extracted-text selection remains available. For an
eligible text-backed PDF page, the user can now enable **Mark question**, drag
over the visible question, see the whole-line highlight, and choose **Review
marked question**. The top toolbar stays available while scrolling the page;
finish marking to scroll normally. Page navigation clears temporary marks and
returns to the top of the next page.

The geometry comes from the same raw PDFium text object that generates the
immutable, normalized source text. Character rectangles are converted from
bottom-left PDF coordinates into normalized top-left coordinates and bound to
both the source digest and its physical-page provenance. Only bounded,
unrotated, geometrically coherent, left-to-right page layouts are eligible.
No guessed text order: discontinuous selections, large gaps, overlapping or
reordered lines, mismatched text/geometry, and overlong excerpts decline
conservatively. Geometry is not saved or generated during full-document text
search. Scanned, blank, rotated, or ambiguous pages fall back to the existing
text review when extractable text exists.

The explicit exact-quote review and existing supported offline solver remain
separate steps. Neither the original PDF nor the stored source is changed.
This is not image OCR, arbitrary PDF annotation editing, or general question
understanding; the original source can still be added to a notebook for saved
line annotations.

## Verification
- Parent Stage 175: 1,319 full Flutter tests previously passed.
- Stage 176: all 26 source/PDF tests passed, including actual PDFium rendering
  and extraction of an original two-question PDF, a 390x844 widget drag on
  the first equation, exact quote and fingerprint, explicit review and
  checked root x=4, plus a 720x360 landscape toolbar drag on a lower
  question. Page navigation clears the mark. CRLF, invalid/rotated geometry,
  stale source, blank page and fallback checks passed.
- Focused analyzer: zero errors/warnings; 13 informational diagnostics.
- Production web build passed (315.9 s), 62/62 offline shell assets present;
  five cache tests passed. No actual browser or handset run; no APK built.
- Full Stage 176 suite is not claimed. No new dependencies, model weights,
  API calls, deployment or paid services.
