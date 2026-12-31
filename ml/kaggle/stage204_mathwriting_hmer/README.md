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

## Archive-based follow-up

The source in `mathwriting_hmer_train.py` uses the official archive for all
three splits and renders train, validation, and test InkML through the same
`render_ink` implementation. It is prepared as the next run. Kaggle has not
accepted it yet because both earlier Stage 204 GPU sessions still count toward
the account's two-session limit. Training remains cloud-only.

MathWriting is licensed CC BY-NC-SA 4.0. The data and resulting weights must
retain attribution and share-alike terms and are restricted to non-commercial
use. This run has no model weights suitable for app integration.
