# RealMath Kaggle OCR training

Stage 170 trains a compact 2-D CNN and Transformer image-to-token recognizer
on Kaggle using the public [RealMath transcription subset](https://www.kaggle.com/datasets/valmirmacario/realmath-transcription-subset).
Kaggle dataset metadata declares CC BY 4.0. The original RealMath project
describes anonymized child handwriting collected during Brazilian public-school
activities and an approved ethics protocol. The training code reads the data
from Kaggle's input mount; it does not copy source images or labels to this
repository or kernel output.

The fixed seeded split is 80% train, 10% validation and 10% test at the
expression level. The dataset does not expose writer IDs, so the split is not
writer-disjoint and the test result cannot establish performance on unseen
writers. Reported token error and exact match cover this image dataset only;
they do not measure native digital-ink input, arbitrary page OCR, or full
mathematical correctness. Predictions must remain editable and reviewed.

The script writes only a state-dict checkpoint, vocabulary/configuration,
aggregate metrics and training history under `/kaggle/working`. Stage 170's
checkpoint did not establish an app integration; Stage 192 has since produced
the bundled v2 candidate described below. Actual target runtime verification
and real-canvas accuracy evidence for v2 remain outstanding.

## Stage 192 trained candidate

The Stage 192 augmentation run completed on Kaggle CPU. It used the same
seeded split and architecture with mild rotation, translation, contrast and
brightness augmentation. On 1,026 held-out expressions it reached **47.17%
exact match** and **36.09% token error rate**, compared with Stage 170's 33.14%
and 48.42%. The Stage 192 checkpoint is exported as ONNX and bundled by the app
as `assets/models/realmath-hmer-v2/`. PyTorch/ONNX maximum absolute parity
error was `7.87e-6` for the export smoke inputs.

The better score is still an image-dataset result on a random expression split.
It does not prove writer-independent or live-canvas accuracy. The app keeps
the model output as an editable suggestion. Actual target runtime checks for
the v2 assets remain outstanding.

On Linux, Flutter 3.50.4 built a release bundle containing all three v2 model
assets, and the bundled app launched through its first-frame callback. The
app then loaded the v2 graph for a drawn `x = 2 + 3` selection. It suggested
`x2+3` and included `2 + 3` as an editable alternative, but missed the full
equation. The test note and ink persisted after closing and reopening the app.
This one host sample confirms runtime execution and persistence only; it does
not establish reliable equation recognition.

## Attribution

Dataset: RealMath - Transcription Subset, by Valmir Macario and Nics04,
CC BY 4.0. Source project: [valmirf/realmath](https://github.com/valmirf/realmath).
Any model weights released from this run must carry this attribution and the
CC BY 4.0 terms unless a later legal review establishes otherwise.

## Completed Stage 170 baseline run

Kaggle kernel [`bayazidhs/swordnote-realmath-ocr-stage170`](https://www.kaggle.com/code/bayazidhs/swordnote-realmath-ocr-stage170)
completed on 2026-12-30 using CPU because the account's weekly GPU quota was
exhausted. It trained for 15 epochs with early stopping and retained epoch 10
as the best validation checkpoint. The seeded split contained 8,213 train,
1,026 validation and 1,026 test examples. Test exact sequence match was
33.14%; token error rate was 48.42%. These are expression-level random-split
metrics, not writer-disjoint metrics. The data has no writer IDs, and the
checkpoint has not been evaluated against canvas stroke renders. It must be
shown as a review candidate and must not replace the source ink or auto-run a
calculation.

The checkpoint is [realmath-hmer-v1.pt](../../ml/artifacts/realmath-hmer-v1.pt)
(913,355 parameters, SHA-256
`292d7741921c13fe0cad863c0e6a62d57b28edd3fec71d4daa1b1e24145b4f1c`). Its
aggregate metrics are in
[realmath-hmer-v1-metrics.json](../../ml/artifacts/realmath-hmer-v1-metrics.json).
The PyTorch checkpoint is not yet an app runtime asset: ONNX export, exact
preprocessing parity, offline inference, phone/desktop latency, cross-writer
validation and actual target-platform checks remain outstanding.

## Reproduce on Kaggle

Use the adjacent `kernel-metadata.json` and `realmath_ocr_train.py` with Kaggle's
notebook service. The current run used CPU because the account's weekly GPU
quota was exhausted. The kernel is private and internet access is disabled.
No cloud credentials, third-party paid APIs, or client secrets are used.

Stage 192's reproducible source is in `ml/kaggle/stage192/`; its private Kaggle
kernel completed on CPU and wrote the v2 checkpoint, metrics and history to its
output.

Stage 197's TPU request hit the account's single active TPU-session limit. The
replacement CPU run is currently active as the private Kaggle kernel
[`pretakumarbinda/swordnote-realmath-hmer-stage197-pb`](https://www.kaggle.com/code/pretakumarbinda/swordnote-realmath-hmer-stage197-pb).
It uses the same 256-dimensional higher-capacity model and fixed Stage 170
split for 20 epochs with early stopping. The app has no new checkpoint until
that run completes and the exported model is integrated.

The exact CPU source and private kernel metadata are in
[`ml/kaggle/stage197_cpu/`](../../ml/kaggle/stage197_cpu/). The API key remains
outside the repository. This CPU fallback was submitted because the second
account's TPU session was occupied; it does not change the data license or
the limits of the random expression split.

The Stage 197 ONNX exporter writes a model card with checkpoint and ONNX
hashes, measured export parity, available held-out metrics, intended use, and
CC BY 4.0 attribution. It packages the original checkpoint and copies the
metrics JSON beside the exported graphs when that file is supplied. This
handoff has source coverage only until a Kaggle checkpoint is available and
the exporter is run. Its model card compares exact match and token error rate
with Stage 192 on the same held-out split. Even if both improve, real canvas
evaluation is still required before changing the app's v2 model selection.
The `model_evaluation.json` handoff records whether the split matches, both
versions' available metrics, the split seed, and the outstanding
app-promotion blocker. The generated card also preserves the training variant,
best validation loss, and execution device when those metrics are available.

## Stage 197 live training progress

Kaggle's live session log reports CPU training over 10,265 examples: 8,213
train, 1,026 validation, and 1,026 test. At elapsed time 3,599 seconds, epoch
4 completed. Validation loss fell each epoch: 1.2045, 1.0888, 1.0066, then
0.9330; training loss at epoch 4 was 0.9699. The session still reports
`RUNNING`; no checkpoint artifact or held-out test metrics are available yet.
These are optimization signals on an expression-random split with no writer
IDs, not evidence of live-canvas accuracy.

## Stage 197 run under the supplied Kaggle account

The supplied key authenticates as `bayazidhs` and cannot read the separate
private Stage 197 notebook owned by `pretakumarbinda`. No matching Stage 197
kernel was listed under `bayazidhs`, so the same source was submitted there as
[`bayazidhs/swordnote-realmath-hmer-stage197`](https://www.kaggle.com/code/bayazidhs/swordnote-realmath-hmer-stage197).
Kaggle accepted the submission and reported `RUNNING` on 2026-12-31. The
reproducible source and metadata are in
[`ml/kaggle/stage197_bayazidhs/`](../../ml/kaggle/stage197_bayazidhs/). This is
a separate cloud run; its checkpoint, test metrics, and any real-canvas
accuracy evidence are not available yet. The account mismatch prevents
checking or stopping the other private notebook with this key.

The supplied-account live log later reported epoch 1 at 1,003 seconds:
training loss `1.4516`, validation loss `1.2045`. Kaggle still reports
`RUNNING`; no test metrics or downloadable checkpoint are available. This is
training progress only and does not establish better canvas recognition.
The next live record completed epoch 2 at 1,873 seconds with training loss
`1.1500` and validation loss `1.0888`. Validation loss improved again; held-out
test metrics and checkpoint output are still unavailable.
Epoch 3 completed at 2,765 seconds with training loss `1.0445` and validation
loss `1.0066`. Validation loss continues to fall; no held-out test result or
downloadable checkpoint is available while the kernel remains active.

## Corrected Kaggle account and Stage 197 results

The preceding account notes were based on a cached Kaggle OAuth access token,
which took precedence over `~/Downloads/kaggle.json`. The key file identifies
the alternate account `pretakumarbinda`. Isolating the CLI with a temporary
home/config directory and removing inherited `KAGGLE_*` environment values
made the CLI use that file. Its private Stage 197 kernel,
[`pretakumarbinda/swordnote-realmath-hmer-stage197-pb`](https://www.kaggle.com/code/pretakumarbinda/swordnote-realmath-hmer-stage197-pb),
completed and returned its checkpoint and metrics.

Stage 197 used the same 10,265-image RealMath split (8,213 train, 1,026
validation, 1,026 test), with no writer-disjoint grouping. The best checkpoint
was epoch 19, with validation loss `0.7122`; held-out exact match was **50.88%**
and token error rate was **31.61%**. Training used CPU and took about 18,099
seconds. This improves the expression-random image benchmark over Stage 192,
but does not establish unseen-writer or canvas-stroke accuracy.

Stage 199 fine-tuned that checkpoint on the same split on Kaggle CPU for ten
epochs before patience-10 early stopping. It retained the Stage 197 checkpoint
because validation loss never improved on the baseline. Held-out RealMath exact
match remained **50.88%**; token error was **31.61%** for both baseline and
candidate (the small numeric difference is below 0.001 percentage point). This
run does not establish writer-disjoint or canvas-stroke accuracy. Complete
counts and epoch history are in
[`realmath-stage199-evaluation.json`](realmath-stage199-evaluation.json).
The private kernel is
[`pretakumarbinda/swordnote-realmath-hmer-stage199-tpu`](https://www.kaggle.com/code/pretakumarbinda/swordnote-realmath-hmer-stage199-tpu).
The first TPU submission failed because Kaggle lacked `torch_xla`; a later CPU
submission failed because the checkpoint locator was too restrictive. The
successful CPU run used an unrestricted `model.pt` lookup. No app build or test
was run for this training handoff.

## Stage 198 GPU follow-up

The Stage 198 TPU submission also could not start because Kaggle's runtime did
not include `torch_xla`. The GPU-compatible fallback
([kernel](https://www.kaggle.com/code/pretakumarbinda/swordnote-realmath-hmer-stage-198-gpu))
completed 50 epochs on Kaggle CUDA in 1,228 seconds. On the same 1,026-item
held-out RealMath expression split, it reached **58.28% exact match** (598
expressions) and **22.09% token error**, improving over Stage 197's 50.88%
exact match and 31.61% token error. Full epoch metrics, checkpoint, model card,
and comparison gate are in
[`ml/artifacts/realmath-hmer-stage198-gpu`](../../ml/artifacts/realmath-hmer-stage198-gpu/).

The dataset has no writer IDs, and the random expression split is not
writer-disjoint. These results do not establish accuracy on live canvas ink.
The 20 MB checkpoint has not been exported to ONNX or integrated into the app.
No SwordNote app was launched, built, or tested for this training stage.

## Stage 201 pretrained-model comparison

The private [Stage 201 Kaggle run](https://www.kaggle.com/code/pretakumarbinda/swordnote-texlet-realmath-stage201)
evaluated TeXlet's published int8 ONNX graph on the same seeded 1,026-example
RealMath test split used by Stage 197. The candidate reached **20.27% exact
match**, **79.92% token error**, and 307 ms mean CPU inference per formula.
Stage 197 reached 50.88% exact match and 31.61% token error. TeXlet is therefore
rejected for this corpus and was not integrated. This result is image-to-formula
OCR on an expression-random split, not live canvas or unseen-writer evidence.
The reproducible Kaggle source is in
[`ml/kaggle/stage201_texlet/`](../../ml/kaggle/stage201_texlet/), and full
aggregate metrics are in
[`texlet-stage201-evaluation.json`](texlet-stage201-evaluation.json).

The model card declares AGPL-3.0-only code and weights and lists HME100K among
its training data. Those terms add independent integration and data-rights
constraints. The Stage 201 run downloaded the public ONNX graph for private
benchmarking only; no model files were added to SwordNote.

## Stage 203 official SAM comparison

The private [Stage 203 Kaggle run](https://www.kaggle.com/code/pretakumarbinda/swordnote-official-realmath-sam-stage203)
evaluated the official RealMath SAM horizontal checkpoint on the same seeded
1,026-expression test split. It reached **93.18% exact match**, **3.50% token
error**, and 229 ms mean CPU inference per formula. SwordNote Stage 197 reached
50.88% exact match and 31.61% token error. This result is a promising same-corpus
image-to-formula benchmark, but the official checkpoint's example-level split
is unpublished and may overlap the test records. RealMath has no writer IDs, so
this does not prove unseen-writer or canvas-stroke accuracy.

The upstream repository declares GPL-3.0. Stage 203 ran privately and did not
copy its model or upstream implementation into the app. Its Kaggle source is in
[`ml/kaggle/stage203_official_realmath_sam/`](../../ml/kaggle/stage203_official_realmath_sam/);
aggregate metrics are in
[`official-realmath-sam-stage203-evaluation.json`](official-realmath-sam-stage203-evaluation.json).

## Stage 202 stroke-recognizer screen

The [Stage 202 Kaggle kernel](https://www.kaggle.com/code/pretakumarbinda/swordnote-mathnote-strokes-stage202)
screened MathNote OCR 0.2.1 on a seeded 100-expression sample from synthetic
MathWriting InkML. It completed 96 samples and recorded four inference errors
or timeouts. Exact match was **0%**, character error rate **101.66%**, and mean
CPU inference time was 1.55 seconds per valid sample. The result rejects this
candidate for integration. This is not an app or real-writer evaluation.
Kaggle's dataset mirror reports an unknown license, so the source and output
remain private. The package is Apache-2.0, but the bundled weights' training
data provenance is unresolved. See
[`mathnote-stage202-evaluation.json`](mathnote-stage202-evaluation.json) and
[`ml/kaggle/stage202_mathnote_strokes/`](../../ml/kaggle/stage202_mathnote_strokes/).
