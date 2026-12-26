# Stage 151 — more real handwriting and an expanded OCR beta

The Stage 150 model supported 18 classes from a small math-glyph dataset.
Stage 151 trains a new quantized model on a much larger, writer-labeled
handwriting corpus while retaining original arithmetic operators. It remains
a symbol recognizer, not a 2D expression or camera OCR engine.

## Sources and provenance

1. [Flower Labs FEMNIST dataset on Hugging Face](https://huggingface.co/datasets/flwrlabs/femnist) explicitly declares **BSD-2-Clause** for the actual dataset. It provides 28×28 isolated handwriting images, case-sensitive character labels and writer IDs. We downloaded the pinned
   revision `df739a2b09df2b5cc1ec93107659b9a9a8566487`, file
   `data/train-00000-of-00001.parquet` (200,734,290 bytes). Verified
   SHA-256:
   `cdb389c8d41d5facab79a4a8d452724c30d9c629a1c1e0b1e9ae9de2c633522b`.
   We loaded Parquet records directly without executing remote dataset code;
   the actual pinned shard contained 814,277 rows, 62 visual classes and
   writer IDs. Flower Labs credits the [LEAF benchmark](https://github.com/TalwalkarLab/leaf),
   whose [BSD-2-Clause license notice](third_party/FEMNIST_LEAF_LICENSE.txt)
   is retained here (Copyright 2018 TalwalkarLab). Cite Caldas et al.,
   *LEAF: A Benchmark for Federated Settings* (2018),
   https://arxiv.org/abs/1812.01097, Flower Labs' dataset card and the primary
   [NIST Special Database 19](https://www.nist.gov/srd/nist-special-database-19),
   NIST's handprinted forms and character corpus.
2. Continue the [MIT-licensed BHMSDS corpus](https://github.com/wblachowski/bhmsds),
   pinned to `07d208e41923b061e338c241e59daacdd2752d53`; original 27,000 images
   and split documented in [math-symbol-model.md](math-symbol-model.md).
   [MIT license notice](third_party/BHMSDS_LICENSE.txt), Copyright 2019
   wblachowski.

No raw samples, writer IDs, user handwriting, or datasets are packaged.
Training and verification run on the CPU. The new model is original learned
weights; an external pretrained model was not imported.

## Split and model

FEMNIST writers are split by a fixed SHA-256-based deterministic partition
before selecting glyphs, with targets 70/15/15% for training/validation/test.
Training selects up to 2,500, validation up to 400 and test up to 500
samples per class, then checks exact writer ID separation across splits. Six
validation/test rows with identical normalized features to training were
removed; no expected labels are given to the phone recognition method.
Source BHMSDS uses its identical historical file-ID ranges; it does not include
writer IDs and is not represented as writer-independent.

| Corpus | Training | Validation | Test |
| --- | ---: | ---: | ---: |
| FEMNIST | 147,767 | 24,708 | 30,286 |
| BHMSDS | 18,900 | 2,700 | 5,400 |
| Combined | **166,667** | 27,408 | 35,686 |

FEMNIST selected writers by split: **2,518 / 535 / 543**, with no writer
ID overlap. All 62 case-sensitive Latin/digit classes appear in each split.
The BHMSDS partition remains independent by file ID, not by writer.

The 16×16 crop normalization is the same as Stage 150, with 96 ReLU hidden
units and 66 output logits (digits, 26 uppercase and 26 lowercase Latin letters,
dot, minus, plus and slash). The model has **31,074 learned parameters**
and **31,560 bytes** of packed quantized weights and biases. It has no
native runtime or online inference dependency. A fixed-seed 20-iteration
Adam run with batch size 256 and initial learning rate 0.002 was used,
with inverse class-frequency sample weights to preserve operators and
less frequent letters.

## Honest validation and same-test comparison

These results are computed from the actual exported quantized model. The
historical Stage 150 artifact is checksum-verified before comparison. Raw
case-sensitive exact accuracy counts case mismatches as errors.

| Fixed evaluation | Exact top-1 | Top-3 | Case-insensitive top-1 |
| --- | ---: | ---: | ---: |
| FEMNIST validation, unseen writer IDs | 67.20% | 93.10% | 81.32% |
| FEMNIST test, unseen writer IDs | 67.05% | 92.93% | 80.96% |
| BHMSDS test, expanded 66 classes | 84.31% | 97.20% | 90.61% |
| BHMSDS test, **Basic Maths 18-class explicit mask** | **94.52%** | 99.35% | 94.52% |
| BHMSDS exact same test, Stage 150 model | 93.78% | 98.81% | 93.78% |

The broad model is harder because many cases and digit-letter shapes
are visually identical. It regresses exact BHMSDS full-vocabulary top-1
versus the narrow baseline; this is why the narrow mask remains an explicit
choice. The narrow mask uses the new weights, not an automatic fallback
after a broad failure, and its corresponding masked scores are not the
expanded model's accuracy. No case-sensitive accuracy is inflated by
merging cases. On writer-separated FEMNIST, individual glyph exact top-1
examples are F 67.8%, m 76.8%, g 38.2% and v 74.6%; these are not
sufficient for reliable unattended physics transcription.

The unchanged raw single-class score gate (probability ≥ .75, logit margin
≥ 1.2) accepts 43.73% of FEMNIST test glyphs at 88.12% accuracy among
accepted images. In Basic Maths test it accepts 90.80% at 97.70%
accepted accuracy. The runtime also has a separate bounded candidate
review path for known visual lookalike groups; these raw glyph statistics
do not measure that path, segmentation, native stroke-raster performance,
whole equations, or actual Android handwriting. Full results, per-class
scores and writer counts:
[math-symbol-evaluation-v2.json](math-symbol-evaluation-v2.json).

## User-selected scopes and ambiguity

* **Basic Maths** selects only the historical 18 classes in the expanded
  model. It works for supported single-line digits, w,x,y,z and arithmetic
  symbols, and cannot recognize arbitrary Latin text.
* **Letters + Maths (beta)** selects all 66 classes and produces explicit
  alternate interpretations for strongly supported case/digit/operator
  lookalikes. It does not silently switch to Basic Maths when uncertain.
  The original strokes remain unchanged. Review the result and alternatives,
  especially apparent upper/lowercase variants or 0/O, 1/I/l, and +/t.
  Excessive ambiguity or unsupported geometry declines rather than choosing
  without evidence. The original 18-class x=2+3 regression works in Basic
  Maths; expanded mode returns both X=2+3 and x=2+3 as reviewable candidates
  for the same synthetic drawn input. A separately drawn F=mg fixture
  is **declined** by the expanded gate because m/M is not sufficiently
  separated from other glyphs; this deliberate decline is retained as a
  regression and shows why additional handwriting validation is essential.

Single baseline, non-touching glyph segmentation is still a heuristic.
Equals remains a geometric two-bar rule, not a learned class. Dot is
trained but rejected rather than guessing decimal versus multiplication;
stacked fractions, superscripts, matrix structure, punctuation/parentheses,
non-Latin math and arbitrary pages are not supported. Models can still
misread out-of-distribution shapes confidently; manual review is required,
not automatic execution.

## Reproduce

Download and SHA-256-verify the STEM glyph corpora described above. Obtain
the historical Stage 150 formatted model source from its release or rerun
the exact [Stage 150 script](../../tools/train_math_symbol_model.py), then
format it. Its expected SHA-256:
`81e6a180bfbc82606aa0ae76698768728afbb9eef1c0e1034e018d221ebc24ea`.
The v2 script verifies that baseline, the pinned FEMNIST SHA and BHMSDS
commit. Example invocation with Python 3.12, NumPy, Pillow, PyArrow,
scikit-learn 1.8 and local paths:

```sh
OPENBLAS_NUM_THREADS=2 OMP_NUM_THREADS=2 python tools/train_math_symbol_model_v2.py \
  /local/bhmsds /local/femnist/train.parquet \
  --baseline /local/stage150-model.dart \
  --out lib/services/model/math_symbol_weights.dart \
  --report docs/recognition/math-symbol-evaluation-v2.json
dart format lib/services/model/math_symbol_weights.dart
flutter test test/services/model/math_symbol_ocr_test.dart
```

No training takes place on the phone and no paid inference service is used.
Future expression-level work should verify the underlying licenses of
Hugging Face math datasets and pretrained weights, not trust wrapper licenses.
Google MathWriting and CROHME-derived models are non-commercial;
[HASYv2](https://zenodo.org/records/259444) offers isolated Greek and other
math symbols under ODbL 1.0 and could be reviewed for a later produced-work
and attribution decision. Native phone tests and genuine opt-in held-out
teacher/student writing are still needed.
