# Stage 197: higher-capacity handwritten math OCR

Stage 197 prepares a Kaggle TPU experiment to improve on the Stage 170 scratch
recognizer. It keeps the seeded RealMath expression split so its exact-match
result can be compared directly with the existing 33.14% baseline.

The candidate uses 96-pixel input height, a 256-dimensional visual encoder and
decoder with three Transformer layers each, cosine learning-rate decay, and
moderate geometric, contrast, ink-width, and blur augmentation. It supports
Kaggle GPU and TPU execution and rejects CPU-only training. It writes model
weights and aggregate metrics only to Kaggle's output directory.

## Cloud status

The source and private Kaggle kernel metadata are prepared under
[`ml/kaggle/stage197`](../../ml/kaggle/stage197/). Kaggle rejected submission
to GPU execution with `Maximum weekly GPU quota of 30.00 hours reached`. The
same kernel was then submitted with Kaggle TPU enabled and GPU disabled; it is
currently queued. No local training was started. Compare exact match and token
error rate on the fixed test split before considering app integration.

The training data remains the RealMath transcription subset under CC BY 4.0.
The split is expression-random and has no writer IDs, so it cannot establish
writer-independent accuracy or performance on arbitrary SwordNote canvas
strokes.
