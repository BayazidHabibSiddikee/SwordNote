# Stage 169 — stronger bundled math glyph recognizers

Reproduced Stage 168's pinned training run with 166,667 training glyphs
from FEMNIST (writer-separated) and BHMSDS (historical file-ID split);
raw images and writer IDs are not packaged. The validation-only selection
picked epoch 22 of 24. The trained 192-hidden-unit INT8 v3 model has
62,082 learned parameters and 62,856 bytes of packed weights/biases.
The original 31,560-byte v2 weights are retained. Basic mode runs v3
only and keeps the original restricted 18-class vocabulary.
Expanded mode averages the two models' raw logits (fixed equal weighting)
and retains all 66 classes and the existing ambiguity/decline logic.
Total packed weights and biases are 94,416 bytes, not a download or cloud call.

## Fixed held-out results (quantized weights)

| Task | Prior v2 | Selected runtime | Prior / new top-3 |
| --- | ---: | ---: | ---: |
| FEMNIST exact, unseen writers (30,286 glyphs) | 67.05% | 70.06% ensemble | 92.93% / 94.41% |
| BHMSDS expanded (5,400 file-held-out glyphs) | 84.31% | 86.31% ensemble | 97.20% / 98.26% |
| BHMSDS Basic vocabulary | 94.52% | 95.65% v3 | 99.35% / 99.61% |

Raw single-class acceptance score gate (not full expression confidence):
on FEMNIST, v2 accepted 43.73% of glyphs at 88.12% accepted accuracy;
ensemble accepted 45.64% at 90.39%. On Basic test, v3 accepted 92.37%
at 98.02% accepted accuracy versus 90.80% at 97.70% for v2.

V3 alone was stronger on glyph images but poorer on the synthetic tilted
expanded expression set (35/99 exact retained vs 39/99 with v2). The
fixed ensemble instead retained 42/99, with 14/99 wrong accepted vs
17/99 in v2; declines stayed 43/99. Basic retained 99/99 on that same
synthetic set. These are geometric variants of one expression, not an
independent-writer expression accuracy result. Retained-case selection,
structural guards and refusal of the ambiguous F=mg synthetic example
remain intact. This model is still a single-line glyph recognizer, not
arbitrary mathematical handwriting/2D OCR.

Thirteen focused Flutter tests passed, covering classifier and local service,
sloped Basic equations, unsafe layout declines, performance and 200% text
symbol correction. The core compiled to JavaScript and ran in Node with
the same expected candidate/decline behavior; this is not a browser or
phone runtime test. No paid API, APK, cloud deployment or user data.

Full reproducible reports:
- [V3 only comparison](math-symbol-evaluation-v3.json)
- [Ensemble comparison](math-symbol-ensemble-evaluation-v3.json)

The training scripts and data provenance are in
[Stage 168](STROKE_ROBUSTNESS_V3.md) and the [v2 model documentation](math-symbol-model-v2.md).
`tools/evaluate_math_symbol_ensemble.py` reevaluates the fixed exports on
the same pinned partitions. Physical handwriting samples are required to
measure whole-equation accuracy and diagnose the user's reported failures.
