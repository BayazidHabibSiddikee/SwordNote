# RealMath HMER Stage 198 GPU model card

## Intended use

Experimental offline image-to-token candidate for short handwritten
mathematical expressions. It is not integrated in SwordNote. The current app
model remains the Stage 192 v2 candidate. This checkpoint has not been run on
live canvas strokes.

## Training and evaluation

- Kaggle kernel: [Stage 198 GPU](https://www.kaggle.com/code/pretakumarbinda/swordnote-realmath-hmer-stage-198-gpu)
- Dataset: RealMath transcription subset, 10,265 expression images.
- Split: 8,213 train / 1,026 validation / 1,026 test; seeded expression split.
- Writer IDs are unavailable; this split is not writer-disjoint.
- Architecture: 96 px input height, 256-dimensional three-layer encoder and decoder.
- Training: 50 Kaggle GPU epochs with augmentation, cosine schedule, and validation checkpoint selection.
- Best epoch: 50; validation loss: 0.669161.
- Held-out exact match: 58.28% (598/1,026).
- Held-out token error rate: 22.09%.
- Stage 197 same-split baseline: 50.88% exact match / 31.61% token error.
- Bundled v2 same-split baseline: 47.17% exact match / 36.09% token error.
- App promotion eligibility: no; live canvas evaluation is still required.

These metrics are for the random expression split only. They do not establish
accuracy on unseen writers, the SwordNote canvas capture pipeline, arbitrary
formulas, or mathematical correctness.

## Data attribution and terms

Training data: RealMath - Transcription Subset, by Valmir Macario and Nics04,
licensed CC BY 4.0. Source: [valmirmacario/realmath](https://github.com/valmirf/realmath).
Attribution is required. The checkpoint is not promoted into client builds.

## Integrity

Checkpoint SHA-256:
`70f9575048f8c2cebf5e2d05d3ce14f65081453340a96d97130ed27e11919e91`.
The complete epoch history is stored beside this card.
