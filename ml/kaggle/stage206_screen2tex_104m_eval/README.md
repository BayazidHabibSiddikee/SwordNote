# Stage 206: larger screen2tex benchmark

This Kaggle CPU benchmark compares the publisher's 104.4M-parameter INT8 screen2tex model on the same complete Google MathWriting 2024 normalized test split and with the same preprocessing, tokenizer, and metric implementation as Stage 205. It performs inference only and removes downloaded weights and test InkML files from the kernel output before saving results.

## Result

- 7,644 / 7,644 expressions evaluated; zero runtime or parsing errors.
- Exact match: 61.21% (4,679 exact expressions).
- LaTeX-token error rate: 6.22%.
- Mean CPU inference time: 0.574 seconds per expression in this Kaggle run.
- Runtime ONNX weights used by the benchmark: 170,746,981 bytes (encoder and multi-token decoder; the separate plain decoder is not used). The pinned manifest, vocabulary and license add 29,636 bytes.

The 104M model improved exact match by 6.72 percentage points and reduced token error by 1.71 percentage points compared with Stage 205's 20.9M model on the same local harness. It was about 2.59 times slower. Both results measure rendered MathWriting strokes, not the live SwordNote canvas. The publisher's complete three-model-file repository is about 223.1 MB; the benchmark needs 170.8 MB of model files. The publisher reports 70.07% MathWriting ExpRate in its own harness; that figure is not directly comparable until rendering and metric parity are established.

Metrics are in [the Stage 206 result record](../../artifacts/screen2tex-student-104m-mathwriting-stage206-metrics.json). The Kaggle output contained all 7,644 prediction rows; exact-match and token-error metrics were independently recomputed from those rows and matched the reported metrics.

## License and attribution

The model weights are licensed CC BY-NC-SA 4.0. The model card attributes the training data to MathWriting, CROHME, HME100K, UniMER-1M, arXiv formulas and rendered LaTeX. Review the non-commercial and share-alike conditions before redistributing the weights in SwordNote.

Model: [wei2hu0/screen2tex-student-104m](https://huggingface.co/wei2hu0/screen2tex-student-104m), by Wei Zhuo. Paper: [Small First, Large on Demand: Real-Time Formula Recognition with a Multimodal LLM Cascade](https://arxiv.org/abs/2612.32425).

Dataset: [Google Research MathWriting](https://github.com/google-research/google-research/tree/master/mathwriting), CC BY-NC-SA 4.0.
