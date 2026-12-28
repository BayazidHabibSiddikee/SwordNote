# Stage 179: scanned PDF question review and OCR gate

A PDF with no extractable text can now be studied without inventing a
text layer. Choose **Mark image question**, drag a rectangle around one
question, review the higher-resolution crop and enter the equation in
the normal local composer. The image retains the physical page, original
PDF digest and marked crop digest. The composer starts empty, does not
call a model and cannot save a fabricated extracted-text citation.
Only an explicit supported solve/visualize action produces a result.
This is temporary image review: it does not yet persist an image question.

The crop is rendered from the original PDF at up to 300 dpi (not enlarged
from the 1,000-pixel page preview), with a 4,096-pixel virtual-page limit
and 1,600-pixel crop dimensions. Normalized bounds, page identity, finite
geometry, session state, returned bitmap dimensions and byte limits are
checked. A strictly all-white crop is declined before the composer.
This is not a general blank/text classifier; colored paper, noise and
partial characters still need human review.

## Recognition evidence (host-only, not shipped)

The prior independent original raster-only exam experiment (22 nonblank
question crops, clean and mildly degraded versions, no hidden text)
gave pinned Pleias 12/22 literal exact and Tesseract fast eng+ben 3/22.
Both returned empty on those two blanks. The Pleias isolated math
specialist had mathematically equivalent LaTeX on 10/10 *oracle-selected*
math-only crops; its automatic router still damaged stacked fractions,
minus signs and mixed Bangla/Latin equations. These synthetic fixtures
are not a natural scan or full handwriting accuracy benchmark.

We then measured the real SwordNote PDFium crop output from the newly
generated image-only PDF fixture (two question regions and one white
region). Both engines read both formulas exactly. Pleias returned **1**
on the entirely white region; Tesseract returned empty. This new
false-positive is why the white-only preflight is included. No crop is
sent to a model automatically and model output cannot be an exact quote.

- Pleias upstream revision `62cdc1b3e666d80e03c27183315808670ab22a9c`,
  verified pinned file hashes, ONNXRuntime 1.23.2 CPU 1 thread,
  OpenCV 4.12.0.88, handwriting=False, auto script;
  model bundle 114,432,735 bytes, prior full-engine peak RSS about 572 MiB.
- Tesseract 5.5.0 fast English+Bengali pinned revision
  `65727574dfcd264acbb0c3e07860e4e9e9b22185`, weights 4,968,929 bytes,
  PSM 6, one thread.
- Score is NFC/whitespace only; case, powers, signs and units are retained.
  The raw result and crop SHA-256 are in `scan-crop-ocr-evaluation.json`.
  Timing is host-only and varies with concurrent load.

Reproduce with the host raster test and the optional
`SWORDNOTE_EXPORT_SCAN_CROPS` environment variable. This exports only the
original synthetic test crops. Then use `tools/benchmark_scan_crops.py`
with the already-verified local pinned model and traineddata folders.
No model downloads or private document uploads are performed by that
script. The tested OCR candidates are not bundled, enabled, or promoted
as production recognition. Better automatic routing, genuinely diverse
printed/handwritten math scans, mobile/desktop/web resource testing and
strict reviewed solver conversion remain necessary.

## Formula boundary (research-only)

A narrow candidate converter accepts the oracle-selected Pleias formula
output grammar (single-variable numeric equations, explicitly grouped
fractions with positive numeric denominators, small integer powers, single
variable `\\text`/`\\mathrm` wrappers). It retains the untouched raw text
and creates a separate editable `solve ...` candidate. Unknown commands,
multiple equations, ambiguous adjacent fractions/mixed numbers, unsupported
domains and em dashes are refused. It never runs a solution automatically,
and is not yet connected to the reader.

In particular, `\\frac{x+1}{3}=5` remains `((x+1)/3)=5`.
Algebraically x=14; the current generic worksheet is bounded to [-10,10],
so its checked solver honestly reports no admissible root **in that
interval**. Flattening to `x+1/3=5` would produce the wrong in-range root
14/3. A within-range fraction `\\frac{x+1}{3}=3` yields x=8. A later
solver-range improvement should remain separate from recognition and
must not silently expand physical-model domains. The formula gate is
candidate validation, not evidence that the image transcription is right.

## Smaller specialist probe

Loading only the formula encoder/decoder and their vocabulary/config
(20,708,799 bytes, approximately 19.75 MiB before runtime) instead of the
whole Pleias pipeline reproduced the ten oracle-selected formula outputs.
Host peak RSS was 126,412 KiB (approximately 123 MiB), init 0.222 s and
individual formula crops 14–45 ms on this CPU; these are not phone
measurements. It is a candidate for smaller optional deployment, not a
complete OCR engine. In the same diagnostic, it emitted nonsensical
LaTeX on Bengali prose and multiple-equation-looking text on mixed
Bengali math, including token scores 0.63–0.65. It therefore cannot be
routed blindly to a solver. The raw output/candidate boundary above
refuses unsupported commands; real routing and confidence calibration
still need independent data. The source-only research scripts
`generate_printed_scan_benchmark.py` and `benchmark_scan_specialist.py`
reproduce the original generated PDF crops and this small-model diagnostic
using already-verified local models. See `scan-formula-specialist-evaluation.json`.

## Verification

- 26 focused PDF/source tests passed on the final raster implementation,
  including real raster-only PDFium crop bounds, strict-white refusal,
  rotated page coordinates, portrait and landscape review and manual solving
  of x=4, existing text-backed marking, search, bookshelf, saved question
  and stale-save protection. No private PDFs were used.
- Three formula gate tests passed: ten actual formula outputs, six actual
  out-of-domain specialist outputs refused, and malformed/ambiguous inputs.
  Both research scripts repeated the recorded raw output exactly (three
  app crops for each engine; sixteen specialist responses).
- Focused analyzer: no errors/warnings, 27 informational diagnostics.
- Web production build passed (527.7 seconds); all 62 offline shell assets
  present; five Node offline-cache tests passed. The web compilation is
  not a real browser or mobile device test. No APK, deployment or paid call.
