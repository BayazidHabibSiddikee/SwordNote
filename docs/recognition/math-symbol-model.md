# Stage 150 — tiny offline math-glyph recognizer

The existing ML Kit Digital Ink service still recognizes ordinary text from
timestamped strokes, and is not described as a specialized equation OCR.
This stage introduces a second, opt-in, on-device model for a limited set of
mathematical symbols. It does not require ML Kit's model download, credentials,
cameras, remote inference, or an extra mobile ML runtime.

## Learned weights and provenance

* The [Basic Handwritten Math Symbols Dataset (BHMSDS)](https://github.com/wblachowski/bhmsds)
  at commit `07d208e41923b061e338c241e59daacdd2752d53` contains 27,000 real
  28×28 handwritten-symbol images, 1,500 of each of 18 classes. It is released
  under MIT, as expressly stated by its authors for the dataset. Copyright
  (c) 2019 wblachowski. The original license is included in
  [third_party/BHMSDS_LICENSE.txt](third_party/BHMSDS_LICENSE.txt).
* No input images, user ink, raw dataset or private samples are committed.
* The trainable feedforward classifier has a 256 input (16×16 grayscale),
  48 ReLU hidden, 18 logit architecture: 13,218 learned parameters
  (weights and biases), packed as int8 matrices and floating-point biases.
  Packed learned values total 13,416 bytes before base64 encoding.
* Training uses a fixed random seed, 24 maximum Adam iterations, batch size
  128, and 0.002 initial learning rate. Input images are centered and
  aspect-ratio-preserved after cropping their non-background pixels. The model
  uses actual learned weights, not a list of canned equation examples.

## Evaluation (quantized classifier)

The fixed split uses the original numerical file IDs separately for each class:
0–1049 training, 1050–1199 validation, 1200–1499 test. There are no writer IDs
in the source, and the authors disclose that a small number of people made the
samples. File-ID separation is not writer separation.

| Split | Samples | Top-1 accuracy |
| --- | ---: | ---: |
| Train | 18,900 | 97.78% |
| Validation | 2,700 | 90.93% |
| Test | 5,400 | 93.78% |

The quantized model's held-out top-3 accuracy is 98.81%. The fixed per-glyph
model-score gate accepts 92.09% of held-out glyphs and reaches 96.96% accuracy
among accepted glyphs (validation gate acceptance 88.70%, accuracy 95.78%).
The gate is a conservative threshold, not a calibrated confidence or an
out-of-distribution detector. The per-class test breakdown and exact values are
in [math-symbol-evaluation.json](math-symbol-evaluation.json).
The weakest reported glyph class is z (79% before the gate). These metrics are
for independently cropped images from one dataset, not segmentation, full
equation recognition, or real users' handwriting. Input from phone strokes
uses a different rasterizer. No accuracy figure for physical-device
handwriting is claimed.

## App behavior and limitations

The explicit `ModelService.recognizeMathSymbols` entry point groups selected
ink by horizontal projection, renders each candidate to a bounded 16×16
grayscale feature grid and runs the learned model outside the main UI isolate.
It accepts a short, single-line expression containing digits, +, -, / and
w, x, y, z, and recognizes a tightly bounded two-horizontal-stroke equality
mark using geometry, not a learned equals class. The source includes a dot
glyph, but decimal points and multiplication dots are intentionally not guessed.
Ordinary text and unrecognized math can still use the existing native
recognizer or manual entry. The original strokes stay unchanged and the
predicted text must be reviewed before use.

Inputs with excessive stroke counts, nonfinite coordinates, low model scores,
unsupported dot interpretations and visibly displaced glyphs are declined.
The layout heuristic cannot determine arbitrary 2D mathematical structure;
it does not safely handle exponents, subscripts, stacked fractions, letters
outside the model alphabet, parentheses, trigonometric names, matrices,
touching glyphs or full pages. These cases may produce a wrong but
high-scoring interpretation, so never auto-execute or silently replace ink.
Synthetic exact-stroke fixtures prove the actual Dart implementation can
recognize a line such as x=2+3, that a selected region needs no native model,
and that the tested displaced superscript and invalid requests are refused.

## Reproduce

Obtain the public source dataset into a separate local directory at the exact
commit (the script refuses a different commit), and use Python with NumPy,
Pillow and scikit-learn:

```sh
OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 python tools/train_math_symbol_model.py \
  /path/to/bhmsds --out lib/services/model/math_symbol_weights.dart \
  --report docs/recognition/math-symbol-evaluation.json
dart format lib/services/model/math_symbol_weights.dart
flutter test test/services/model/math_symbol_ocr_test.dart
```

The source model and exact quantized values were reproduced in the same
environment. The model does not train on-device.

## Larger model options reviewed, not added

* [Google ML Kit Digital Ink documentation](https://developers.google.com/ml-kit/vision/digital-ink-recognition/)
  documents language, gesture and symbol recognition models, not a complete
  handwritten two-dimensional math-to-LaTeX recognizer.
* [ink-on / CoMER INT8](https://github.com/kimseungdae/ink-on) is a promising
  small expression-level export (about 7 MB, reported 36.41% exact expression
  rate on CROHME 2014). The wrapper is Apache-2.0, but that does not establish
  redistribution rights for the trained upstream weights. The official
  [CoMER source](https://github.com/Green-Wood/CoMER) does not list a license,
  and [CROHME 2016](https://tc11.cvc.uab.es/datasets/ICFHR-CROHME-2016_1) lists
  non-commercial share-alike terms. No weights downloaded.
* [screen2tex students](https://huggingface.co/wei2hu0/screen2tex-student)
  explicitly license their quantized weights under CC BY-NC-SA 4.0. The 20.9M
  model scored 54.49% exact match on the complete MathWriting test split in the
  SwordNote Kaggle harness; the 104.4M model scored 61.21% and was 2.59 times
  slower. Those image results do not establish live-canvas performance. Do not
  bundle weights until their non-commercial and share-alike restrictions are
  confirmed for the app. See the [pretrained OCR audit](PRETRAINED_MATH_OCR_AUDIT.md).
* [Google MathWriting](https://github.com/google-research/google-research/blob/master/mathwriting/README.md)
  explicitly licenses its expression dataset non-commercial share-alike; its
  Apache-licensed loader is not permission to relicense that data.
* [MathNote OCR](https://pypi.org/project/mathnote-ocr/) describes a promising
  1.2M-parameter stroke-to-LaTeX architecture. The Python package uses PyTorch;
  before using its weights, establish the training data provenance and
  mobile inference integration, and benchmark on held-out writers. No claim
  of a working phone integration is made.

A durable expression-OCR path requires a properly licensed 2D expression
model, label/schema conversion preserving fractions/exponents/relations, and
held-out writer evaluation from the opt-in teacher/student handwriting
collection. Compare both symbol recognition and entire expression accuracy
before expanding beyond this first baseline model.
