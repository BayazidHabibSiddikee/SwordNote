# Stage 101 — tiny learned next-hint model

## What is actually learned?

SwordNote now includes a small, supervised neural classifier (12 input
features → 16 ReLU hidden units → 6 output logits). The 310 trained
parameters are exported as signed 8-bit-range integer values with two
layer scale factors. The packed parameter values would occupy 310 bytes
plus scales; the generated Dart source is approximately 2 KB. This is
**not** the measured memory footprint or app binary size. Inference has
no external dependency, network connection, or model download.

The six strategies are signs, exchanged fields, reciprocal/fraction
orientation, missed scale factor, precision, and recalculation. The input
is the relationship between a checked numeric submission and the exact
step's verified target: magnitude, sign, relative difference, possible
cross-field correspondence, and similar bounded numerical features.
It does not receive raw notebook prose, handwriting, files, or account
identifiers. No learner data is retained by the classifier.

When the student explicitly requests a hint for a checked incorrect answer,
the model can choose an additional mistake-focused suggestion. The existing
principle and field-specific hints remain intact. A low logit-ranking
margin, unsupported choice/unordered-root input, invalid or correct
submission, or failed mathematical consistency guard falls back to the
existing tutor. The model cannot approve an answer, create a new
scientific solution, expose a correct answer, or change a note. The
same exact rational checks, solver bounds, and explicit reveal behavior
continue to govern every step.

## Training and evaluation

The reproducible training script is `tools/train_hint_model.py` (NumPy
is used only for training). The deterministic synthetic corpus generates
original numeric mistake examples: negated coefficients, transposed
quantities, inverted fractions, missing factors, small perturbations,
and general arithmetic errors. No real learner records or textbooks
were used. The splits use distinct seeds and number-generation families:
6,600 training, 1,440 validation, 1,800 held-out test. The validation
set chooses the checkpoint; the held-out set is not used to update
weights or select it. Some ambiguous injected causes naturally overlap.

`HINT_MODEL_EVALUATION.json` records the quantized model's measured
synthetic held-out confusion matrix: 1,791 / 1,800 correct (99.5%),
balanced-majority baseline 16.7%. The fixed ranking-margin gate accepts
1,795 samples, of which 1,789 are correct; this is a synthetic
classification result, **not** confidence calibration, measured learning
improvement, or the end-to-end rate of hints after exact safety guards.

The regression suite independently recomputes deployed-weight evaluation
using Python standard library, checks Dart/Python forward-pass parity,
and sends actual algebra and physics questions through the real tutoring
entry point. Stronger advice is conditionally checked against exact
fractions, including real swapped fields, sign inversions and reciprocal
or factor relationships. The UI also verifies edited answers clear
stale model advice before grading continues.

Reproduce locally (NumPy present in the training environment):

```sh
OPENBLAS_NUM_THREADS=1 python tools/train_hint_model.py --verify
python -m unittest discover -s test/tools -p 'test_hint_model.py'
flutter test test/features/science_lab/hint_model_test.dart
```

Training is local CPU-only. It is not a general-purpose LLM and cannot
teach unsupported equations or arbitrary prose. The present data is
synthetic; validating effect on human learning and collecting consented
anonymous mistake data are separate future studies. No handwriting OCR
training or external model credentials are involved.
