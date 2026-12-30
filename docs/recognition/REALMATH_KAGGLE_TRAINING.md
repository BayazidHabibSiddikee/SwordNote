# RealMath Kaggle OCR training

Stage 170 trains a compact 2-D CNN and Transformer image-to-token recognizer
on Kaggle using the public [RealMath transcription subset](https://www.kaggle.com/datasets/valmirmacario/realmath-transcription-subset).
Kaggle dataset metadata declares CC BY 4.0. The original RealMath project
describes anonymized child handwriting collected during Brazilian public-school
activities and an approved ethics protocol. The training code reads the data
from Kaggle's input mount; it does not copy source images or labels to this
repository or kernel output.

The fixed seeded split is 80% train, 10% validation and 10% test at the
expression level. The dataset does not expose writer IDs, so the split is not
writer-disjoint and the test result cannot establish performance on unseen
writers. Reported token error and exact match cover this image dataset only;
they do not measure native digital-ink input, arbitrary page OCR, or full
mathematical correctness. Predictions must remain editable and reviewed.

The script writes only a state-dict checkpoint, vocabulary/configuration,
aggregate metrics and training history under `/kaggle/working`. A successful
training run is not yet an app integration: deployment still needs a pinned
runtime conversion, matching preprocessing, model attribution/license, size
and latency measurements, and actual offline inference verification on target
platforms. Until that work is verified, the current local symbol recognizer
and optional Android/iOS ML Kit candidates remain the app paths.

## Attribution

Dataset: RealMath - Transcription Subset, by Valmir Macario and Nics04,
CC BY 4.0. Source project: [valmirf/realmath](https://github.com/valmirf/realmath).
Any model weights released from this run must carry this attribution and the
CC BY 4.0 terms unless a later legal review establishes otherwise.

## Completed run

Kaggle kernel [`bayazidhs/swordnote-realmath-ocr-stage170`](https://www.kaggle.com/code/bayazidhs/swordnote-realmath-ocr-stage170)
completed on 2026-12-30 using CPU because the account's weekly GPU quota was
exhausted. It trained for 15 epochs with early stopping and retained epoch 10
as the best validation checkpoint. The seeded split contained 8,213 train,
1,026 validation and 1,026 test examples. Test exact sequence match was
33.14%; token error rate was 48.42%. These are expression-level random-split
metrics, not writer-disjoint metrics. The data has no writer IDs, and the
checkpoint has not been evaluated against canvas stroke renders. It must be
shown as a review candidate and must not replace the source ink or auto-run a
calculation.

The checkpoint is [realmath-hmer-v1.pt](../../ml/artifacts/realmath-hmer-v1.pt)
(913,355 parameters, SHA-256
`292d7741921c13fe0cad863c0e6a62d57b28edd3fec71d4daa1b1e24145b4f1c`). Its
aggregate metrics are in
[realmath-hmer-v1-metrics.json](../../ml/artifacts/realmath-hmer-v1-metrics.json).
The PyTorch checkpoint is not yet an app runtime asset: ONNX export, exact
preprocessing parity, offline inference, phone/desktop latency, cross-writer
validation and actual target-platform checks remain outstanding.

## Reproduce on Kaggle

Use the adjacent `kernel-metadata.json` and `realmath_ocr_train.py` with Kaggle's
notebook service. The current run used CPU because the account's weekly GPU
quota was exhausted. The kernel is private and internet access is disabled.
No cloud credentials, third-party paid APIs, or client secrets are used.
