# Stage 135: integrated learning-workflow quality

## Verified behavior

- Home study search labels each validated saved visualization with its actual model title.
- Selecting a result opens its containing notebook and focuses the exact saved pin ID in the visualization library. Multiple saved studies with the same title remain distinct. Clearing filters returns to the full library. A missing or removed pin does not substitute a different experiment.
- Search excerpts retain original Unicode math glyphs and locate normalized matches (e.g. searching `x^2 - 4` finds and displays `x² − 4` even late in the text).
- The six recent ML worksheet types (ridge, calibration, logistic training, ROC/PR, binary classification, and gradient descent) are exercised through actual SQLite pin saves, search, reports, account isolation, and archive restoration. Restored pin IDs are mapped independently of the original notebook, and the original encoded model state is preserved.
- The existing full catalog workflow and curriculum tests are run unchanged as regressions, including earlier math/physics, large-vector, and control-system study cases.

## Boundaries and remaining work

The classroom learning loop is not the same as a trained general handwriting or prose interpreter. Supported requests have deterministic calculations; unfamiliar handwriting and ambiguous questions still require review. No real teacher handwriting samples have been collected, no OCR model has been fine-tuned, and no real-device writing/stylus or classroom usability test has been performed.

Stage 136 improves bounded cross-notebook search and narrow-screen readability (LARGE_NOTEBOOK_SEARCH.md). Continue with the broader notebook library and real-device readiness checks. Keep any handwriting data local and consented, with writer-separated held-out evaluation; keep the hint model tiny and offline. Do not claim real-world accuracy from synthetic tests or publish an APK before the study-app workflow is ready.
