# Stage 198 RealMath GPU follow-up

This Kaggle-only run trains the 96 px, 256-dimension HMER candidate for up to
50 epochs on the same seeded RealMath expression split as Stage 197. It keeps
the geometric and image augmentation, cosine schedule, validation early
stopping, and held-out test evaluation. The data is licensed CC BY 4.0; writer
IDs are unavailable, so the split is not writer-disjoint.

The original Stage 198 TPU submission could not start because Kaggle's
runtime did not provide `torch_xla`. This copy uses Kaggle GPU and refuses to
train unless CUDA is present. It completed all 50 epochs. Held-out exact match
was 58.28% (598/1,026) and token error was 22.09%, improving both measures
over Stage 197 on the same split. This remains image benchmark evidence, not
live-canvas accuracy, and does not qualify the model for app promotion. See
[`metrics.json`](../../artifacts/realmath-hmer-stage198-gpu/metrics.json) and
the [model card](../../artifacts/realmath-hmer-stage198-gpu/MODEL_CARD.md).
