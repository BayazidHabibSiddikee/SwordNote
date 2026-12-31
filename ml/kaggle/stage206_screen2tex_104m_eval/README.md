# Stage 206: larger screen2tex benchmark

This Kaggle CPU benchmark compares the publisher's 104.4M-parameter INT8 screen2tex model on the same complete Google MathWriting 2024 normalized test split and with the same preprocessing, tokenizer, and metric implementation as Stage 205. It performs inference only and removes downloaded weights and test InkML files from the kernel output before saving results.

The model publisher reports 70.07% MathWriting ExpRate in its own harness. That figure is a reference only and is not directly comparable to the SwordNote harness until rendering and metric parity are established.

## License and attribution

The model weights are licensed CC BY-NC-SA 4.0. The model card attributes the training data to MathWriting, CROHME, HME100K, UniMER-1M, arXiv formulas and rendered LaTeX. Review the non-commercial and share-alike conditions before redistributing the weights in SwordNote.

Model: [wei2hu0/screen2tex-student-104m](https://huggingface.co/wei2hu0/screen2tex-student-104m), by Wei Zhuo. Paper: [Small First, Large on Demand: Real-Time Formula Recognition with a Multimodal LLM Cascade](https://arxiv.org/abs/2612.32425).

Dataset: [Google Research MathWriting](https://github.com/google-research/google-research/tree/master/mathwriting), CC BY-NC-SA 4.0.
