# Stage 204 MathWriting HMER

## Version 2 result

Kaggle GPU version 2 trained on 229,864 image/label pairs scanned from the
`willcsc/mathwriting` Kaggle dataset and evaluated against 15,674 official
validation and 7,644 official test examples rendered from Google's
`mathwriting-2024.tgz` archive. The training and held-out image pipelines were
different.

The best validation checkpoint was epoch 1 (validation loss 2.3098). Training
loss fell from 1.2693 to 0.4481 over five epochs while validation loss rose to
2.3468. On the official test split it achieved **4 / 7,644 exact matches
(0.0523%)** and **70.96% token error**. This is not a useful app recognizer and
was not integrated. Full metrics are in
[`ml/artifacts/mathwriting-hmer-stage204-v2-metrics.json`](../../artifacts/mathwriting-hmer-stage204-v2-metrics.json).

The metric is evidence of poor generalization for this run, but the mismatched
rendering paths are a confound: the training images came from a dataset mirror,
while validation/test images were rendered locally from InkML. It does not
isolate model capacity or establish performance on SwordNote canvas ink.

## Version 3 archive-based result

Kaggle GPU version 3 used the official archive for all three splits and
rendered train, validation, and test InkML through the same `render_ink`
implementation. After 12 epochs, the best checkpoint was epoch 12 with
validation loss 0.4139. On all 7,644 official test expressions it achieved
**4,111 exact matches (53.78%)** and **8.15% token error**. This is below the
existing Stage 205 screen2tex result (54.49%, 7.93% token error) and Stage 206
result (61.21%, 6.23% token error). It is not suitable for integration.
Full epoch metrics and caveats are in
[`ml/artifacts/mathwriting-hmer-stage204-v3-metrics.json`](../../artifacts/mathwriting-hmer-stage204-v3-metrics.json).

MathWriting is licensed CC BY-NC-SA 4.0. The data and resulting weights must
retain attribution and share-alike terms and are restricted to non-commercial
use. These weights are not cleared for integration into SwordNote.
