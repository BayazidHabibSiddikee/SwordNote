# Stage 205: screen2tex student benchmark

This Kaggle CPU benchmark evaluates the 20.9M-parameter INT8 screen2tex student on Google's complete MathWriting 2024 normalized test split. It performs inference only; no training occurs. The exact Hugging Face revision and SHA-256 values are pinned in the script.

## Result

- 7,644 / 7,644 expressions evaluated; zero runtime or parsing errors.
- Exact match: 54.49%.
- LaTeX-token error rate: 7.93%.
- Mean CPU inference time: 0.222 seconds per expression in this Kaggle run.

These results measure rendered MathWriting strokes. They do not establish quality on the live SwordNote canvas. The publisher reports 67.05% MathWriting ExpRate from a different evaluation harness; that number is not directly comparable to this run.

## License and attribution

The model weights are licensed CC BY-NC-SA 4.0. The model was trained using MathWriting, CROHME, HME100K and other data, so its weights retain the model card's attribution, non-commercial and share-alike conditions. Review those conditions before including the weights in a redistributed app.

Model: [wei2hu0/screen2tex-student](https://huggingface.co/wei2hu0/screen2tex-student), by Wei Zhuo. Paper: [Small First, Large on Demand: Real-Time Formula Recognition with a Multimodal LLM Cascade](https://arxiv.org/abs/2612.32425).

Dataset: [Google Research MathWriting](https://github.com/google-research/google-research/tree/master/mathwriting), CC BY-NC-SA 4.0.
