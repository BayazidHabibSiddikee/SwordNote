# Stage 207 MathWriting HMER capacity experiment

Stage 207 is a Kaggle GPU experiment using the official MathWriting 2024
train, validation, and test splits, rendered with the same pipeline. It keeps
the Stage 204 v3 image resolution and augmentation while increasing the
encoder/decoder width from 256 to 384, both transformer stacks from three to
four layers, and the decoder limit to 300 tokens. The seed is independent.
Early stopping selects by validation loss; the official test split is used
once for the final report.

This is an experiment, not an app candidate. The data and derived weights are
subject to MathWriting's CC BY-NC-SA 4.0 terms. Results measure rendered
MathWriting expressions, not live SwordNote canvas recognition. The script
refuses to train without a Kaggle GPU and does not use local training.

The first submission under the user's `bayazidhs` Kaggle account was rejected
before execution because the account had reached its 30-hour weekly GPU
quota. A retry on 2027-01-02 was also rejected before execution with Kaggle's
`Maximum weekly GPU quota of 30.00 hours reached` response. No Stage 207
training or evaluation has run.
