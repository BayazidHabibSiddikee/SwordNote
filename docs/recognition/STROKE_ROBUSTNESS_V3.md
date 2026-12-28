# Stage 168 — fix coherent sloped ink; train a stronger candidate

A student reported repeated OCR failures. We reproduced a concrete defect
in the actual built-in classifier: strict horizontal layout rejection could
decline otherwise recognizable single-line handwriting tilted across a page.
The updated Basic Maths pipeline performs a bounded second recognition pass
only after the original result declines. It uses a robust median slope
estimated from at least three separated glyph-sized anchors in at least four
groups. A vertical shear is applied to a copy of the strokes, only when
the line is coherent and slope is at most .25 (~14 degrees). The same
classifier/thresholds, structural and baseline checks are applied again.
Existing successful readings remain unchanged. Superscripts, two rows and
steep diagonal writing continue to decline in the regression tests.

## Measured synthetic stroke test
`tools/benchmark_math_ocr_strokes.dart` applies a deterministic grid of
11 slopes, three slants, and three height scales to one independently
specified stroke fixture in each vocabulary mode (198 runs). These are
geometric variants of one equation, **not** 198 independent writers.

| Mode | Retained exact | Declined | Accepted without exact candidate |
| --- | ---: | ---: | ---: |
| Previous Basic | 57/99 | 42/99 | 0/99 |
| New Basic | 99/99 | 0/99 | 0/99 |
| Previous Expanded | 39/99 | 43/99 | 17/99 |
| New Expanded | 39/99 | 43/99 | 17/99 |

We tested broad-vocabulary deskew and consensus recovery, but it also exposed
additional incorrect accepted readings. That experiment is **not shipped**.
Retain the previous Expanded safety behavior until a better model is measured.
An independent second equation `y=2-3` and negative layout fixtures passed.
All eleven classifier, service, geometry and performance checks passed.
No actual phone or arbitrary expression accuracy claim is made.

## Retraining (candidate only)
`tools/train_math_symbol_model_v3.py` uses the same checksum-pinned FEMNIST
(BSD-2-Clause, writer-separated) and BHMSDS (MIT, file-ID-separated) corpora
as Stage 151. Both sources were verified; raw data stays local. The candidate
uses 192 hidden units (approximately 62k parameters) and training-only
moderate affine and thickness perturbations. It picks a checkpoint on the
validation splits only, evaluates the quantized export against the pinned v2
weights on the fixed test splits, and writes a separate candidate artifact.
No new weights are promoted in Stage 168.

Example:

```sh
OPENBLAS_NUM_THREADS=3 OMP_NUM_THREADS=3 python tools/train_math_symbol_model_v3.py \
  /local/bhmsds /local/femnist.parquet \
  --baseline lib/services/model/math_symbol_weights.dart \
  --out /local/v3-candidate.dart --report /local/v3-evaluation.json
```

Before promotion, check writer-separated exact/top-3 accuracy, raw score-gate
precision/coverage, old Basic arithmetic, actual Dart stroke regressions, and
model latency. A glyph benchmark is not classroom expression accuracy. Real
failed ink samples and physical-device testing remain needed.
