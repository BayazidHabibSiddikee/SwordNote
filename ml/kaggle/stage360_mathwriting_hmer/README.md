# Stage 360: longer MathWriting training

This private Kaggle GPU run reuses the Stage 204 archive-based training and
rendering pipeline, seed-independent architecture, augmentation, and official
validation/test splits. The only training changes are a new deterministic seed
and a 24-epoch cosine schedule with the existing early-stop rule. Stage 204
validation loss was still improving at epoch 12, so this run checks whether
longer optimization improves held-out expression and token accuracy.

Training is configured to run only on Kaggle GPU; the script rejects CPU/local
training. It uses the official Google MathWriting 2024 archive for train,
validation, and test, and prints loss progress while retaining the best
validation checkpoint. No SwordNote app is launched or built by this stage.

MathWriting is CC BY-NC-SA 4.0. Any resulting weights retain attribution,
share-alike, and non-commercial terms; they are not cleared for redistribution
in the app. Results must be checked against Stage 204 and the screen2tex
benchmarks before any app integration decision.
