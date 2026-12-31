# Stage 197: higher-capacity handwritten math OCR

Stage 197 prepares a higher-capacity Kaggle experiment to improve on the Stage
170 scratch recognizer. It keeps the seeded RealMath expression split so its
exact-match result can be compared directly with the existing 33.14% baseline.

The candidate uses 96-pixel input height, a 256-dimensional visual encoder and
decoder with three Transformer layers each, cosine learning-rate decay, and
moderate geometric, contrast, ink-width, and blur augmentation. It supports
Kaggle GPU and TPU execution and rejects CPU-only training. It writes model
weights and aggregate metrics only to Kaggle's output directory.

## Cloud status

The first submission under `ml/kaggle/stage197/` was rejected because the
account had exhausted its weekly GPU quota. Its TPU submission could not start
because that account already had an active TPU session. A CPU fallback was
then submitted from [`ml/kaggle/stage197_cpu/`](../../ml/kaggle/stage197_cpu/)
to the private kernel
[`pretakumarbinda/swordnote-realmath-hmer-stage197-pb`](https://www.kaggle.com/code/pretakumarbinda/swordnote-realmath-hmer-stage197-pb)
using the user's alternate Kaggle account. Kaggle currently reports `RUNNING`
and no artifacts are available. Its live log has completed five CPU epochs;
validation loss has decreased from 1.20454 at epoch 1 to 0.88864 at epoch 5
over 4,454 seconds. The fixed 1,026-expression test set has not been evaluated
and no checkpoint is downloadable yet. No local training was started. Compare
exact match and token error rate on the fixed test split before considering
app integration.

The training data remains the RealMath transcription subset under CC BY 4.0.
The split is expression-random and has no writer IDs, so it cannot establish
writer-independent accuracy or performance on arbitrary SwordNote canvas
strokes.
