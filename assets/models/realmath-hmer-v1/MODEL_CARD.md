# RealMath HMER v1 model card

## Intended use

An experimental, offline image-to-token candidate for short handwritten
mathematical expressions. SwordNote bundles it as a secondary candidate for
explicitly selected pen-stroke regions. Its output is shown for review and
does not replace the source ink or trigger a calculation. It is not a general
page OCR model or a reliable two-dimensional mathematical layout parser.

## Training and evaluation

- Architecture: 2-D CNN encoder with a Transformer encoder and autoregressive
  Transformer decoder.
- Parameters: 913,355.
- Dataset: 10,265 RealMath expression images with tokenized LaTeX labels.
- Split: seeded expression-level random split, 8,213 train / 1,026 validation /
  1,026 test. Writer IDs are unavailable, so the split is not writer-disjoint.
- Kaggle kernel: [SwordNote RealMath OCR stage 170](https://www.kaggle.com/code/bayazidhs/swordnote-realmath-ocr-stage170).
- Best checkpoint: epoch 10 of 15; validation loss 0.9001.
- Held-out exact sequence match: 33.14%.
- Held-out token error rate: 48.42%.
- The test data is from the same published image dataset. These results do not
  establish performance on unseen writers, live canvas strokes, other scripts,
  general pages or mathematical correctness.

## Data attribution and model terms

Training data: RealMath - Transcription Subset, by Valmir Macario and Nics04,
licensed CC BY 4.0. The underlying RealMath project describes anonymized child
handwriting collected during Brazilian public-school activities under an
approved ethics protocol. Source: [valmirf/realmath](https://github.com/valmirf/realmath).

This project releases the checkpoint under **CC BY 4.0**. Attribution to the
dataset authors and source is required. The license does not imply that the
model has classroom-level accuracy or that its outputs are safe to calculate
without review.

## Artifact integrity

`realmath-hmer-v1.pt` SHA-256:
`292d7741921c13fe0cad863c0e6a62d57b28edd3fec71d4daa1b1e24145b4f1c`.

The checkpoint contains model state, vocabulary and basic input configuration.
SwordNote packages derived encoder and decoder ONNX graphs. The app's
Android selected-region OCR path has one recorded interactive sample, with an
incorrect result. Web has only a blank-tensor ONNX smoke check so far. Real
canvas OCR and every other target still need runtime verification before any
platform-support or accuracy claim. The input and model output remain
experimental and must be reviewed.
