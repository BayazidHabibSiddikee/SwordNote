# Stage 352 RealMath ONNX export

This Kaggle CPU job exports the completed Stage 198 checkpoint into SwordNote's
split encoder/decoder ONNX format. It does not train or fine-tune. The kernel
loads Stage 198 as a private Kaggle kernel source, checks the graph, and compares
PyTorch and ONNX Runtime outputs at multiple decoder token lengths.

The Kaggle kernel installs `onnx`, `onnxruntime`, and `onnxscript` if the base
image lacks them. The result is an experimental candidate, not an app promotion. Stage 198's
58.28% exact match and 22.09% token error are random-expression-split metrics;
RealMath has no writer IDs, and no live-canvas accuracy is established. The
training data is CC BY 4.0 and requires attribution.
