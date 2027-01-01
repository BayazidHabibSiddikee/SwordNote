# Pretrained math OCR audit

## Current app paths

- Google ML Kit Digital Ink is already a dependency and is used for timestamped
  Android/iOS pen strokes after its English model is explicitly downloaded.
  Recognition itself is local. It recognizes handwriting text; it is not a
  general two-dimensional equation parser.
- The pure-Dart math recognizer runs on all targets. It recognizes a bounded
  single-line glyph alphabet and uses baseline geometry. It does not handle
  stacked fractions, matrices, arbitrary pages, or reliable superscripts.
- The current canvas flow prioritizes Google Digital Ink candidates, then adds
  ML Kit Text Recognition image candidates on Android/iOS. See
  [Google canvas recognition](GOOGLE_CANVAS_OCR.md) for platform packaging and
  limits. Neither ML Kit API is a two-dimensional equation parser. The local
  symbol classifier and bundled image model remain editable fallback
  hypotheses, not sources of ground truth.
- Stages 170–172 bundle a small RealMath-derived ONNX image recognizer and
  retain ranked beam-search hypotheses as editable alternatives. Its Kaggle
  evaluation is recorded in
  [the Stage 172 metrics](realmath-beam-stage172-evaluation.json). On 1,026
  random expression samples without writer IDs, beam width 3 reached 34.89%
  exact match and 49.72% token error rate. With width 5, the correct expression
  appeared in the top three 46.98% of the time and in the top five 52.05% of
  the time, while top-one exact match did not improve over width 3 and token
  error rate worsened. This is candidate coverage on the dataset split, not
  measured canvas handwriting accuracy.
- Stage 192 trained the same compact model with moderate geometric and image
  augmentation for 20 epochs on Kaggle CPU. On the identical 1,026-expression
  random test split, exact match rose from 33.14% to 47.17% and token error
  rate fell from 48.42% to 36.09%. The new checkpoint and metrics are in
  [`ml/artifacts/realmath-hmer-v2.pt`](../../ml/artifacts/realmath-hmer-v2.pt)
  and [`realmath-hmer-v2-metrics.json`](../../ml/artifacts/realmath-hmer-v2-metrics.json).
  It is now the app's bundled offline candidate under
  [`assets/models/realmath-hmer-v2`](../../assets/models/realmath-hmer-v2/).
  These are RealMath image results, not writer-disjoint or live-canvas
  accuracy. The higher-capacity Stage 197 run completed on Kaggle CPU under
  the supplied account. Its held-out exact match is 50.88% and token error
  rate is 31.61% on the same random expression split. The checkpoint and
  evaluation are packaged under
  [`ml/artifacts/realmath-hmer-stage197/export`](../../ml/artifacts/realmath-hmer-stage197/export/).
  This remains a dataset benchmark, not evidence of real canvas handwriting
  accuracy, and it has not been promoted as a reliable user-facing recognizer.
- Stage 198's Kaggle GPU run completed all 50 epochs on the same seeded
  RealMath split. It reached 58.28% exact match (598/1,026) and 22.09% token
  error, improving on Stage 197's 50.88% and 31.61% on the same split. The
  checkpoint, full epoch history, and promotion gate are in
  [`ml/artifacts/realmath-hmer-stage198-gpu`](../../ml/artifacts/realmath-hmer-stage198-gpu/).
  This is image benchmark evidence only; no live-canvas evaluation has been
  run and the checkpoint is not bundled in the app. Stage 352 exported the
  checkpoint to split encoder/decoder ONNX graphs and measured a maximum
  PyTorch/ONNX Runtime difference of `2.002716e-5` at token lengths 1, 3, and
  12. The export is stored under
  [`ml/artifacts/realmath-hmer-stage198-onnx`](../../ml/artifacts/realmath-hmer-stage198-onnx/).
  Parity is not canvas accuracy or platform runtime evidence. Stage 384 makes
  Stage 198 the first candidate in explicit math recognition and leaves Stage
  192 available as a smaller alternate. Neither model has live-canvas
  handwriting evaluation or target-platform runtime evidence.
- Stage 181 screened the public UniMERNet tiny checkpoint on the first 256
  examples of the same seeded test split. Kaggle version 8 completed 256/256
  examples on CPU with 34.38% exact match, 99.08% character error and 0.68
  seconds mean inference time per image. Exact match is near the Stage 170–172
  results, but character error is not directly comparable to their token error
  metric. This small screen does not support integrating UniMERNet as a better
  recognizer. See [the Stage 181 metrics](unimernet-stage181-evaluation.json).
- Stage 191 evaluated the pinned UniMERNet tiny checkpoint on the complete
  1,026-expression Stage 170 test split, in a private Kaggle CPU kernel. It
  reached 30.12% exact match, 101.96% character error and 0.663 seconds mean
  inference per image (15 minutes wall time). The same-split exact match is
  below the existing RealMath candidate's 33.14%; the edit-error metrics use
  different token/character units and are not directly comparable. The full
  result confirms that this checkpoint is not a better candidate for SwordNote
  integration. The [model card](https://huggingface.co/wanderkid/unimernet_tiny)
  declares Apache-2.0, but its 432 MB checkpoint and heavyweight Python
  runtime are a poor fit for the current small offline cross-platform client.
  See [the Stage 191 metrics](unimernet-stage191-evaluation.json).

## Candidate examined

## RealMath data provenance and what the scores mean

The RealMath transcription subset used by Stages 170–198 contains 10,265
image/LaTeX pairs transcribed from handwritten activity sheets completed by
children in Brazilian public schools. The upstream project labels the dataset
CC BY 4.0 and reports 0.7341 expression recognition rate for its SAM system.
This is relevant real handwriting data, rather than synthetic typeset
equations. The upstream description does not provide writer IDs, however, and
the SwordNote experiments use a seeded random expression split. A single
writer's writing can therefore occur in both training and held-out data.
Those scores measure image-to-LaTeX performance on that split; they do not
establish generalization to unseen writers, live stylus strokes, camera pages,
or the app's canvas capture pipeline. The upstream SAM figure is a separate
system result and is not directly comparable to the SwordNote runs.

Source: [RealMath project, dataset description and license](https://github.com/valmirf/realmath).

## Handwritten prose candidate: Microsoft TrOCR

Microsoft's `trocr-base-handwritten` is MIT-licensed and fine-tuned on IAM,
but its model card describes single-line image OCR and lists 0.3 billion
parameters. A separate small-model INT8 decoder ONNX conversion is still
about 178 MB and is intended for English lines with handwriting similar to
IAM. It does
not recognize two-dimensional math layout, and a full-page notebook would
need a separate line detector. It is therefore not a drop-in replacement for
Digital Ink and is not added to SwordNote's offline bundle.

## Compact formula candidate: TeXlet

[TeXlet](https://huggingface.co/aloudreader/texlet) publishes a 20M-parameter,
21.6 MB int8 ONNX model for CPU and browser inference. Its model card reports
51.7% exact match on the HWE portion of UniMER-Test. Stage 201 evaluated its
published ONNX graph on the same 1,026-expression RealMath test split used by
SwordNote Stage 197. It reached **20.27% exact match** and **79.92% token error
rate**, below the current candidate's **50.88%** and **31.61%**. Mean inference
time was 307 ms per formula on Kaggle CPU. The candidate is rejected; its
weights and inference code are not promoted. This is an image-to-formula
benchmark, not a live canvas stroke score. Full metrics are in
[`texlet-stage201-evaluation.json`](texlet-stage201-evaluation.json).

The model and code are AGPL-3.0-only. Its weights were trained using HME100K
and UniMER-1M; the model card says the source dataset terms continue to apply.
Kaggle's official dataset metadata for
[`cutedeadu/hme100k`](https://www.kaggle.com/datasets/cutedeadu/hme100k)
reports `licenseName: Unknown`. A Hugging Face conversion labels itself Apache
2.0, but its `dataset_info.json` has an empty license field and does not
establish permission for the original data. SwordNote has no declared
repository license. Do not bundle these weights until the project license and
all source-data terms are reviewed. The model has not been evaluated on the
live canvas ink. Stage 201 did evaluate it on SwordNote's RealMath split and
found it substantially worse than the current candidate; neither the published
score nor that dataset result establishes canvas-writing accuracy.

## Official RealMath SAM benchmark

Stage 203 ran the official [RealMath SAM horizontal checkpoint](https://github.com/valmirf/realmath)
on the same seeded 1,026-expression test split used by SwordNote Stage 197.
It reached **93.18% exact match** and **3.50% token error**, compared with
50.88% and 31.61% for Stage 197. Mean inference time was 229 ms per formula
on Kaggle CPU. Full metrics and the exact source commit are in
[`official-realmath-sam-stage203-evaluation.json`](official-realmath-sam-stage203-evaluation.json).

This is promising image-crop evidence, not evidence for live canvas strokes or
unseen writers. RealMath provides no writer IDs, and the official project says
its model collection was trained and evaluated on RealMath without publishing
the checkpoint's example-level split; overlap with this benchmark is unknown.
The repository declares GPL-3.0. No code or weights from this checkpoint are
bundled in SwordNote, and no app integration has been made.

## Stage 202 stroke-recognizer screen

Stage 202 screened the published MathNote OCR 0.2.1 stroke API on 100
seeded synthetic MathWriting traces using Kaggle CPU. Inference completed on
96 inputs; four exceeded the 20-second per-expression timeout or otherwise
failed. The candidate reached **0% exact match** and **101.66% character error
rate**. It is rejected and is not integrated. The 100-item screen is small,
synthetic only, and the Kaggle mirror reports an unknown dataset license; it
does not measure handwriting by students or performance on the SwordNote
canvas. The package is Apache-2.0, but the provenance of its bundled weights
is unresolved. See
[`mathnote-stage202-evaluation.json`](mathnote-stage202-evaluation.json) and
[`ml/kaggle/stage202_mathnote_strokes/`](../../ml/kaggle/stage202_mathnote_strokes/).

Google documents Digital Ink as the offline handwriting path for timestamped
strokes on Android/iOS. Its writing-area guidance assumes a single line. The
canvas now heuristically splits clearly separated rows for general handwriting
and selected math recognition, while retaining whole-region candidates. This
line grouping has not been runtime checked or measured for accuracy. ML Kit
Text Recognition is a separate image-text path; its public feature description
covers script and document text recognition without establishing handwriting
or math accuracy. Keep all outputs as editable candidates and preserve the
original ink.

Sources: [Microsoft TrOCR model card](https://huggingface.co/microsoft/trocr-base-handwritten),
[INT8 ONNX conversion](https://huggingface.co/oguzhandurmaz/trocr-small-handwritten-onnx-int8),
[Google Digital Ink](https://developers.google.com/ml-kit/vision/digital-ink-recognition),
[Google Text Recognition v2](https://developers.google.com/ml-kit/vision/text-recognition/v2).

[Pleias-OCR](https://huggingface.co/PleIAs/Pleias-OCR) declares an MIT model
license and publishes an ONNX math-line decoder plus separate Latin handwriting
recognition modules. Its published math decoder is applied by the page pipeline
only to lines routed as non-handwriting; handwriting is sent to separate
recognizers. This makes its math decoder a weak match for freehand equation
input even before target-runtime integration.

At model revision `62cdc1b3e666d80e03c27183315808670ab22a9c`, CPU inference on the
model's included scientific-math page completed in 1.4 seconds and produced 9
structured elements. This checks that the published Python/ONNX package runs;
it is not a SwordNote benchmark and the included page is printed document
content.

For a handwriting probe, the ONNX math-line decoder was run directly on
rendered InkML traces from the 100-item MathWriting excerpt test split. It
returned 0 exact normalized LaTeX matches and mean normalized edit distance
1.9184. The renderer was a small local smoke-test script, not the model's full
page routing pipeline, so this is not a general quality benchmark. It is
enough to reject this direct decoder integration for the current canvas path.
No model weights or dataset examples were added to the repository.

## Compact handwritten model candidate: ink-on / CoMER

The `kimseungdae/ink-on` project publishes a 7.2 MB INT8 CoMER encoder and
decoder for browser inference and reports 36.41% expression rate on 986
CROHME 2014 test expressions with beam width 3. This is a useful handwritten
math candidate, but its CROHME score cannot be compared with SwordNote's
50.88% exact match on the separate random RealMath expression split. The
project declares Apache-2.0 for its repository and model release, while the
official CROHME page restricts its data and tools to non-commercial research.
The release does not separately document the model weights' training-data
rights. Keep it unevaluated and out of the app bundle until weight provenance
and redistribution terms are established and it is measured on SwordNote's
canvas input path.

Sources: [ink-on repository and benchmark](https://github.com/kimseungdae/ink-on),
[ink-on release](https://github.com/kimseungdae/ink-on/releases/tag/v0.1.0),
[official CROHME data terms](https://www.isical.ac.in/~crohme/CROHME_data.html).

## Stages 205–206: screen2tex MathWriting evaluation

The two revision-pinned screen2tex student sizes were evaluated on all 7,644
expressions in Google's official normalized MathWriting test split using the
same SwordNote harness. Stage 205's 20.9M INT8 model reached 54.49% exact match,
7.93% LaTeX-token error, and 0.222 seconds mean CPU inference per expression.
Stage 206's 104.4M INT8 model reached 61.21% exact match (4,679 expressions),
6.22% token error, and 0.574 seconds mean CPU inference. Recalculation from all
7,644 saved predictions matched the Kaggle metrics. The larger model improved
exact match by 6.72 percentage points and lowered token error by 1.71 points,
at about 2.59 times the latency. Its runtime ONNX weights (encoder and
multi-token decoder) total 170,746,981 bytes; manifest, vocabulary and license
files add 29,636 bytes. The separate plain decoder adds 52,338,947 bytes, for
223,085,928 bytes across all three ONNX files in the model repository.

These are rendered-dataset image results, not live SwordNote-canvas or
writer-disjoint evidence. The model publisher reports 70.07% MathWriting
ExpRate under a different rendering and evaluation harness, so that number is
not directly comparable. The model weights are CC BY-NC-SA 4.0 and the model
card attributes training data to MathWriting, CROHME, HME100K, UniMER-1M,
arXiv formula images, and rendered LaTeX. Do not bundle or distribute the
weights without confirming that the application's use and distribution meet
the non-commercial and share-alike conditions. The model has not been
integrated into SwordNote; current local canvas behavior remains the existing
model candidate path. See the [Stage 205 report](../../ml/kaggle/stage205_screen2tex_eval/README.md),
[Stage 206 report](../../ml/kaggle/stage206_screen2tex_104m_eval/README.md),
and their [metrics](../../ml/artifacts/screen2tex-student-mathwriting-stage205-metrics.json)
and [metrics](../../ml/artifacts/screen2tex-student-104m-mathwriting-stage206-metrics.json).

Model sources: [20.9M screen2tex student](https://huggingface.co/wei2hu0/screen2tex-student),
[104M screen2tex student](https://huggingface.co/wei2hu0/screen2tex-student-104m),
[technical report](https://arxiv.org/abs/2612.32425), and
[Google MathWriting](https://github.com/google-research/google-research/tree/master/mathwriting).

## Stage 204: MathWriting training attempt

Kaggle GPU version 2 trained on 229,864 MathWriting image/label pairs from a
Kaggle mirror and used the official archive's rendered validation/test splits.
The best checkpoint was epoch 1; validation loss worsened from 2.3098 to
2.3468 by epoch 5 while training loss fell to 0.4481. On all 7,644 official
test expressions it reached **0.0523% exact match (4 expressions)** and
**70.96% token error**. The result is not suitable for integration. Full
metrics and caveats are in
[`mathwriting-hmer-stage204-v2-metrics.json`](../../ml/artifacts/mathwriting-hmer-stage204-v2-metrics.json).

The train mirror and official InkML validation/test data had different image
rendering paths, so this run does not distinguish model weakness from input
domain mismatch.

The archive-based Kaggle GPU version 3 rendered all three official splits with
the same implementation. After 12 epochs, it reached 53.78% exact match
(4,111/7,644) and 8.15% token error on the official test split, with the best
validation loss at epoch 12 (0.4139). That is below the Stage 205 screen2tex
result (54.49% exact, 7.93% token error) and Stage 206 result (61.21% exact,
6.23% token error). Matched rendering therefore did not make this compact
candidate competitive with the pretrained models. Full metrics are in
[`mathwriting-hmer-stage204-v3-metrics.json`](../../ml/artifacts/mathwriting-hmer-stage204-v3-metrics.json).

Neither Stage 204 run establishes live-canvas accuracy. MathWriting's
CC BY-NC-SA 4.0 terms apply; no weights from these runs are integrated or
bundled.

## Data and runtime constraints

- Kaggle's `willcsc/mathwriting` metadata declares `CC-BY-SA-4.0`; the original
  MathWriting source declares `CC BY-NC-SA 4.0`. Do not use it to train weights
  for the SwordNote app without resolving the noncommercial/share-alike
  implications.
- Kaggle's `cutedeadu/hme100k` metadata reports `unknown` license. A converted
  Hugging Face copy says Apache-2.0, but that does not establish the rights for
  the original Kaggle images. Do not use it as training data until provenance
  and rights are verified.
- `flutter_onnxruntime` 1.10.0 provides the Stage 171 Android, iOS, Linux,
  macOS, Windows and web adapter. Its ONNX Runtime 1.28 native binaries require
  iOS 16 and macOS 14, so the project deployment minimums were raised from
  iOS 15/macOS 12. The PWA vendors onnxruntime-web 1.30.0 and its SIMD WASM
  runtime on the same origin; it does not use a runtime CDN. ONNX/PyTorch
  parity is measured in the export script. The Stage 171 web release was
  exercised in Chromium with its service worker controlling an offline page;
  both local WASM-backed ONNX sessions completed a blank-tensor smoke inference.
  Actual phone, Linux-native, Windows, macOS and iOS runtime checks remain
  necessary before claiming those targets verified; Linux and Android debug
  builds establish compilation and asset packaging only.

Training readiness remains governed by the existing writer-separated,
consented-data process in [the handwriting roadmap](teacher-writing-roadmap.md).
Model cards and dataset wrapper licenses do not replace an audit of the
underlying training data.

## Additional Kaggle corpus screen

Metadata-only review of additional Kaggle math-expression datasets found one
candidate for a later cloud experiment. The
[`aidapearson/ocr-data` dataset](https://www.kaggle.com/datasets/aidapearson/ocr-data)
describes 100,000 **synthetically generated** handwritten calculus-limit
images with LaTeX ground truth, boxes, and masks. Kaggle metadata labels it
CDLA-Sharing-1.0. The [CDLA FAQ](https://cdla.dev/faq-resources/faq/) says a
trained ML model is normally a computational “Result” and carries no
CDLA-Sharing obligation for the model's use or distribution. The dataset is
large (about 10.8 GB) and focused on limits, so it is a possible supplementary
training source, not a substitute for diverse real student handwriting or a
writer-separated benchmark. Pearson's
[public annotation notebook](https://www.kaggle.com/code/aidapearson/visualizing-ground-truth-jsons)
documents per-example `filename`, `latex`, and `unicode_str` fields inside the
batch JSON files, alongside character boxes and masks. The source has ten
10,000-image batches, with each batch's images and JSON annotations in
separate `background_images/` and `JSON/` directories. A future run can use
the image/LaTeX pairs for training and report a separate held-out synthetic
test score plus the existing RealMath test score. Any improvement on Aida must
not be described as better live-writer accuracy. No Aida samples have been
downloaded or used.

### Stage 200 Aida fine-tune result

The private [Stage 200 Kaggle run](https://www.kaggle.com/code/pretakumarbinda/swordnote-aida-math-ocr-stage200)
fine-tuned the Stage 197 checkpoint for five CUDA epochs using all 8,213
RealMath training examples and 6,000 Aida examples. It held out 1,026
RealMath examples and 1,000 Aida examples using seeded random expression
splits; neither dataset provides a writer-disjoint split. Validation loss
improved from 0.7992 to 0.7613, but the selected checkpoint **regressed on
both test sets**: RealMath exact match fell from 50.88% to 50.19%, and token
error rose from 31.55% to 42.33%; Aida exact match stayed at 0% and token error
rose from 94.59% to 109.19%. The candidate checkpoint is not promoted or
bundled. Full counts and epoch metrics are in
[`realmath-aida-stage200-evaluation.json`](realmath-aida-stage200-evaluation.json).

The failed experiment is evidence against this Aida/RealMath mixture and
selection recipe. It does not establish that the Aida corpus is unusable, nor
does it support any claim of live-canvas handwriting accuracy.

The
[`shgyg99/arabicmath2latex-hme-dataset` PerMath dataset](https://www.kaggle.com/datasets/shgyg99/arabicmath2latex-hme-dataset)
lists 6,960 expressions and four handwriting contributors. Its Kaggle
metadata says CC BY 4.0, but the dataset's own description says CC BY-SA 4.0
and notes separate third-party terms. Do not use it until that license
conflict and upstream material terms are resolved.

The
[`mssjss/fastmathxassumption-2025-handwritten-math-to-latex` dataset](https://www.kaggle.com/datasets/mssjss/fastmathxassumption-2025-handwritten-math-to-latex)
has a Kaggle MIT metadata label and includes handwritten work from a 2025
contest. The [official competition rulebook](https://fastmath.io/files/%E0%B8%AB%E0%B8%99%E0%B8%B1%E0%B8%87%E0%B8%AA%E0%B8%B7%E0%B8%AD%E0%B9%82%E0%B8%84%E0%B8%A3%E0%B8%87%E0%B8%81%E0%B8%B2%E0%B8%A3-Fastmath-x-AC-Championship-2025.pdf)
describes contest participation but does not grant dataset or model-training
rights. The Kaggle metadata alone does not establish the uploader's authority
over participants' handwriting, so this corpus remains unused pending
provenance and reuse-rights evidence.
