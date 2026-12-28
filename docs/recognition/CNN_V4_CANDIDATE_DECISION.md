# Stage 174: compact CNN candidate evaluation (not promoted)

The quantized convolutional candidate was trained on the pinned FEMNIST and
BHMSDS corpus with the established writer/file splits. Twelve epochs, CPU
only, checkpoint selected from validation before evaluating the test
partitions. The fixed equal-logit CNN + v3 blend had the best validation
exact accuracy among the evaluated candidates. No new threshold was fitted
to the test set. The candidate weights remain an experiment, not app assets.

## Held-out glyph accuracy

| Dataset / reader | Current | CNN alone | CNN + v3 |
|---|---:|---:|---:|
| FEMNIST 30,286 unseen-writer glyphs | 70.06% | 69.09% | 71.90% |
| BHMSDS 5,400 expanded glyphs | 86.31% | 84.85% | 87.46% |
| BHMSDS basic vocabulary | 95.65% | 95.39% | 96.74% |

The current column uses the shipped equal-logit v2/v3 blend on expanded
glyphs and v3 on the restricted basic alphabet. These are glyph-level
scores, not actual full handwritten equation, Bangla or scanned-page OCR
accuracy.

## Confidence-gate safety proxy

Same fixed probability/margin gate as previous evaluations. This is an
offline raw-score proxy, not the full recognizer's ambiguity logic.

| Dataset | Current accepted exact | CNN + v3 accepted exact | Current coverage | CNN + v3 coverage |
|---|---:|---:|---:|---:|
| FEMNIST | 90.39% | 91.55% | 45.64% | 47.46% |
| BHMSDS expanded | 96.96% | 96.02% | 71.19% | 75.87% |
| BHMSDS basic | 98.02% | 98.58% | 92.37% | 94.22% |

The blend recognizes additional glyphs, but its precision among accepted
expanded BHMSDS predictions declines by 0.94 percentage points. This fails
the no-regression promotion gate; shipping it on the top-1 improvement alone
would risk additional confident misreadings. Keep the existing app reader
and Stage 173 layout/review safeguards unchanged. The candidate was not
integrated into the Dart inference path and was not tested on a phone.
An apparent improvement for restricted basic vocabulary alone is not
sufficient reason to replace the default broad reader.

The next candidate should improve calibration using **validation only** and
measure genuinely independent, consented complete handwritten equations and
question images, not just glyphs. Confirm exact case, digits, operators,
fractions, powers, decline/unknown handling, and end-to-end solver behavior.
Then verify inference parity, latency, and regressions before promotion.

## Reproducibility

- [Training report](math-symbol-cnn-v4-training.json)
- [Comparison report](math-symbol-cnn-v4-comparison.json)
- Training and comparison scripts: `tools/train_math_symbol_cnn_v4.py` and
  `tools/evaluate_math_symbol_cnn_v4.py`, introduced in Stage 173.
- Training used the same original corpus and licensing records already
  documented for v2/v3. No user handwriting, raw dataset records, trained
  candidate weights, or private data are published.
