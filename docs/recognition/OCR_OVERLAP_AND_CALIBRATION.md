# Stage 175: prevent lost operators from adjacent handwritten symbols

The previous x-projection grouping could merge neighboring strokes into
one glyph even when the strokes did not actually touch. The original
recognizer then sometimes confidently returned a wrong expression:
on the existing synthetic `x=2+3` fixture, moving the plus closer to 2
could produce `X=z3`, and moving the equals bars toward x could produce
`m2+3`. These were not merely declined readings.

The retry searches for only one unique geometrically supported partition
of a merged group. Both subglyphs must be suitably sized, baseline aligned
and have very small horizontal overlap; bounded segment-distance and
intersection checks reject touching/crossing marks. The existing learned
classifier thresholds remain unchanged. If the recovered complete equality
differs from an accepted old reading, the separated reading is shown first
with the old reading as an explicit alternative for student review.

When an embedded plus/equals shape indicates a merged operator but it
cannot be safely separated, the recognizer does not silently return the
flattened expression. On compatible inputs the review-only draft contains
□ for the entire obscured group; the strict reader declines. Native prose
recognition cannot bypass a detected layout conflict. The solver already
blocks □ until the student corrects the input. This is deliberately not
general touching-character separation or full expression OCR; narrow
geometry and unsupported layouts still decline.

## Verification

- Close, non-touching plus and equals variants recover the original
  case-sensitive candidate `x=2+3`. Touching marks that previously lost the
  plus now produce a review-required failure or partial draft, not a
  guessed answer.
- Standalone crossed x strokes, normal equals, decimal/exponent review,
  existing PDF problem workflow, and invalid ink preserve their guards.
- All 198 prior synthetic slope/slant/scale variants match the previous
  decisions (98 exact top, 141 retained, 43 declined, 14 wrong accepted).
  These are transformed copies of one equation, not independent handwriting.
- See regression tests in `test/services/model/math_ocr_overlap_test.dart`
  and `test/services/model/selected_ink_recognition_test.dart`.

## CNN gate calibration result

Following Stage174, an a priori probability/margin grid was searched on the
validation partitions only; both validation sets had to meet baseline
accepted-exact precision and coverage. Three gate settings met that rule.
Maximum summed validation coverage selected probability 0.75, margin 1.25.
Then the already established held-out test partitions were scored with
that fixed selection (not an additional unseen test corpus).

| Dataset | Baseline accepted exact | Calibrated CNN + v3 | Baseline coverage | Calibrated coverage |
|---|---:|---:|---:|---:|
| FEMNIST | 90.39% | 91.78% | 45.64% | 46.94% |
| BHMSDS expanded | 96.96% | 96.18% | 71.19% | 75.54% |

The calibrated candidate still introduces 156 wrong accepted expanded
BHMSDS glyphs versus 117 for the shipped raw-score gate. The no-regression
promotion criterion is not met; no threshold or weights in the app have
been changed. A raw glyph gate is a proxy, not complete handwritten
equation accuracy. The script and actual aggregate output are included
for reproducibility: `tools/calibrate_math_symbol_cnn_v4.py` and
[calibration report](math-symbol-cnn-v4-calibration.json).
