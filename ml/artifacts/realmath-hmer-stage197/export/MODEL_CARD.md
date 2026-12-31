# RealMath HMER Stage 197 model card

## Intended use

Experimental offline image-to-token candidate for short handwritten
mathematical expressions. Use only as editable review output for
explicitly selected canvas ink. It does not replace source ink,
automatically trigger calculations, read whole pages, or reliably parse
arbitrary two-dimensional mathematical layouts.

## Training and evaluation

- Architecture: 96 px image height, 256-wide three-layer Transformer
  encoder and decoder, with a two-dimensional convolutional encoder.
- Training kernel: [SwordNote Stage 197 HMER](https://www.kaggle.com/code/bayazidhs/swordnote-realmath-hmer-stage197).
- Training variant: Stage 197: 96px input height, 256-dim 3-layer encoder and decoder, cosine schedule, geometric/contrast/brightness/ink-width/blur augmentation; same seeded expression split
- Dataset: RealMath - Transcription Subset, 10,265 expression images.
- Split: 8,213 train / 1,026 validation / 1,026 test, seeded by expression.
- Split seed: 1702026.
- Writer IDs are unavailable; this split is not writer-disjoint.
- Best checkpoint epoch: 19.
- Best validation loss: 0.712192.
- Training device: cpu.
- Held-out exact match: 50.88%
- Held-out token error rate: 31.61%
- Same-split comparison with v2: This candidate improves exact match and token error rate over v2 on the same held-out split.
- App promotion eligibility: no; real canvas evaluation is still needed.

These dataset metrics do not establish accuracy on unseen writers, live
canvas strokes, other scripts, arbitrary formulas, whole pages, or
mathematical correctness. A candidate needs better same-split metrics
and real canvas evaluation before replacing v2 in the app.

## Data attribution and model terms

Training data: RealMath - Transcription Subset, by Valmir Macario and
Nics04, licensed CC BY 4.0. Source: [valmirf/realmath](https://github.com/valmirf/realmath).
The checkpoint and derived ONNX files are released under CC BY 4.0.
Attribution to the dataset authors and source is required.

## Artifact integrity

- Packaged checkpoint SHA-256: `68d35b1d9511b8ce420614c4b0c64f7e95f6f6790c83eb33aa32b0a09f14074e`.
- Encoder ONNX SHA-256: `4521e672797077ec437235b48e3f56ac1c5bef342dce9c5f7c339e9f594a0d2d`.
- Decoder ONNX SHA-256: `453b0924d33e30069251c80d9d238a42adf2b3c68f186d4592fed73ce8be2c3b`.
- Maximum absolute PyTorch/ONNX parity error: `3.2186508e-06`.
- Parity checks verify export consistency, not recognition accuracy.
