# RealMath HMER v2 model card

## Intended use

Offline image-to-token candidate for short handwritten mathematical
expressions, shown as editable review output for explicitly selected canvas
ink. It does not replace source ink, automatically calculate from OCR, read
whole pages, or reliably parse arbitrary two-dimensional layouts.

## Training and evaluation

- Architecture: compact 2-D CNN plus Transformer encoder and autoregressive
  Transformer decoder; same parameter shape as v1.
- Training: Kaggle Stage 192, 20 epochs, moderate rotation, translation,
  contrast, and brightness augmentation.
- Dataset: 10,265 RealMath expression images with tokenized LaTeX labels.
- Split: seeded expression-level random split, 8,213 train / 1,026 validation /
  1,026 test. Writer IDs are unavailable, so it is not writer-disjoint.
- Best checkpoint: epoch 19; validation loss 0.7495.
- Held-out exact sequence match: 47.17% (484 of 1,026 expressions).
- Held-out token error rate: 36.09%.
- v1 on the same split: 33.14% exact match and 48.42% token error rate.
- Kaggle run: [SwordNote RealMath augmentation Stage 192](https://www.kaggle.com/code/bayazidhs/swordnote-realmath-aug-stage192).

The improvement is measured on RealMath images from a random expression split.
It does not establish unseen-writer performance or accuracy on live SwordNote
canvas strokes, arbitrary formulas, other scripts, or whole pages.

## Data attribution and model terms

Training data: RealMath - Transcription Subset, by Valmir Macario and Nics04,
licensed CC BY 4.0. Source: [valmirf/realmath](https://github.com/valmirf/realmath).
The Stage 192 checkpoint and derived ONNX files are released under CC BY 4.0.
Attribution to the dataset authors and source is required.

## Artifact integrity

`realmath-hmer-v2.pt` SHA-256:
`4c7f8ce855a7b9bdaf1d111752f2fe7c5d6ca2007963ad84e1ec2d6134c1f3b9`.

The ONNX encoder and decoder were exported from that checkpoint. The exporter
measured a maximum absolute PyTorch/ONNX parity difference of `7.87e-6` across
tested token lengths 1, 3, and 12. This checks export parity, not handwriting
accuracy on the app canvas.

## Linux canvas observation

The Linux release app loaded the v2 graph on a drawn `x = 2 + 3` selection.
It suggested `x2+3`; its editable alternatives included `2 + 3` but did not
include the correct full expression. After relaunch, the test note and its ink
were still present. This single host sample confirms inference and persistence,
not reliable equation recognition.
