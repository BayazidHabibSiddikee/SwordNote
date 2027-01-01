# RealMath HMER Stage 198 ONNX candidate

## Intended use

Offline image-to-token candidate for short handwritten mathematical
expressions. SwordNote uses these ONNX graphs first in explicit math OCR; the
smaller Stage 192 v2 remains available as an alternate candidate. Results are
editable hypotheses and never replace source ink. The Stage 198 path has not
been checked against live canvas strokes or target platforms, so its dataset
benchmark does not establish real-phone handwriting accuracy.

## Training and benchmark source

- Training kernel: `pretakumarbinda/swordnote-realmath-hmer-stage-198-gpu`
- Export kernel: `pretakumarbinda/swordnote-realmath-hmer-stage198-onnx-export`
- Source checkpoint epoch: 50
- Input: 96 × 768 grayscale canvas, ink normalized to 1
- Output vocabulary: 39 tokens, with up to 190 generated tokens
- RealMath held-out random expression split: 58.28% exact match and 22.09%
  token error (598/1,026 exact matches)
- Stage 197 same-split comparison: 50.88% exact match and 31.61% token error
- Stage 192 v2 same-split comparison: 47.17% exact match and 36.09% token error
- PyTorch/ONNX Runtime maximum absolute parity difference: `2.002716e-5`
  across decoder lengths 1, 3, and 12
- Exported graphs: 9,612,667-byte encoder and 11,860,957-byte decoder

This is an expression-level random split, not a writer-disjoint evaluation.
RealMath provides no writer IDs. Results do not establish unseen-writer,
live-canvas, arbitrary-formula, or mathematical correctness. ONNX parity only
checks that export preserved the tested PyTorch computations.

## Data attribution and terms

Training data: RealMath - Transcription Subset by Valmir Macario and Nics04,
licensed CC BY 4.0. Source: <https://github.com/valmirf/realmath>.
Attribution is required. SwordNote labels the larger model experimental and
requires an explicit user action to run it.

## Integrity

Combined encoder + decoder SHA-256: `07a62ae9e4b398d0eaca4452fd9c54786c6a704aa4efe2106872dc56fa99fe9e`.
The per-file byte counts, source checkpoint, parity result, and token lengths
are in [`export_metrics.json`](export_metrics.json). Training metrics and the
checkpoint are in
[`../realmath-hmer-stage198-gpu`](../realmath-hmer-stage198-gpu/).
