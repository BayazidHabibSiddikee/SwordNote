# Teacher and student writing recognition: measured path

No new OCR model is trained in this stage. The current digital-ink recognizer uses pretrained English stroke recognition
locally after the model download. Capture of teacher writing from a
photo or whiteboard is a separate image-recognition task, not covered by that
recognizer. Recognition should suggest editable text; validated calculations and
visualizations must remain deterministic.

1. Start with the existing [on-device diagnostics](../ux/ON_DEVICE_HANDWRITING_DIAGNOSTICS.md) and [handwriting benchmark](../ux/HANDWRITING_BENCHMARK.md). Gather consented handwritten
   lines from different writers, with the exact transcription and intended
   worksheet operation. Include equations, decimal points, signs, Greek letters,
   subscripts, superscripts, and Bangla/English separately where appropriate.
   Do not collect names, private notes, or classroom photos with other people
   without permission. Store examples separately from the public repository.
2. Measure baseline exact equation recognition, character error rate, correct
   worksheet routing, and false confident interpretations. Split by writer,
   not by random individual strokes, to avoid leakage. Reserve a held-out test
   set before tuning. The existing diagnostics export only anonymous candidates,
   not raw ink; a separate, opt-in capture/export path is necessary for actual
   trainable examples. Test both full pages and selected lines.
3. Review the largest error groups. If deterministic symbol normalization and
   corrected alternatives can solve the gap, prefer that lighter method. If
   not, compare small trainable recognition models with compatible data and
   licenses. Evaluate model size, offline latency, memory, and battery use on
   the target phone. Image/board OCR needs its own labeled image benchmark.
4. Fine-tune only using material we have permission to use and a no-cost
   training path. Gate integration on improvement over the baseline on the
   fixed held-out writers; reject regressions in signs and decimal placement.
   Never silently turn uncertain text into a valid but wrong equation.
5. Keep the original strokes/image, show recognition alternatives and allow
   manual correction before calculating. Unknown operation remains unsupported.

Curriculum cards provide original examples and expected mathematics, not real
handwriting training data. Generated handwriting is useful for augmentation
but cannot replace held-out real writers. APK packaging comes after source
quality and physical-device verification.

## Stage 74: sample capture foundation

The [private collection workflow](PRIVATE_INK_COLLECTION.md) adds a bounded,
explicitly consented adult-volunteer practice capture and local export, with
script labels and exact reviewed transcripts. It does not download or run a
recognizer. An offline manifest validator assigns entire writer codes to
train/validation/test groups. The existing English model is unchanged; Google's
Bangla-script bn baseline can be tested later if Bangla samples are in scope.
No native accuracy measurements or model fine-tuning have occurred.

## Stage 75: matching-language baseline

[Private ink baseline](MATCHING_LANGUAGE_BASELINE.md) replays reviewed,
explicitly imported Stage 74 stroke batches through English `en` or Bangla
`bn` models selected by declared script. Mixed/unknown samples are excluded.
Exact candidate and code-point scoring are separate from scientific routing.
The device must perform actual recognition to obtain measurements. No training
or ordinary notebook recognition changes have occurred.

## Stage 76: Bangla numerals in reviewed math

[Digit routing](BANGLA_NUMERAL_ROUTING.md) adds an explicit calculation copy
for supported math worksheets and curriculum search. Original source and
recognized text stay unchanged; exact recognition scoring remains separate.
Before choosing a fine-tune, compare the fixed-area Stage 75 replay against
the actual notebook's padded bounding-box preprocessing using identical
reviewed strokes, installed model and device. Verify whole-page versus
selected-line preprocessing separately.

## Stage 77: paired writing-area replay

[Paired replay](PAIRED_WRITING_AREA_BASELINE.md) uses both fixed 320×180 and
the production padded notebook crop on identical frozen strokes, keeping
raw transcription and failed attempts separate. Fixed-area Stage 75 reports
remain independent. Actual model accuracy still requires physical-device
measurements and writer-disjoint samples; do not infer training improvement
from simulated candidates or source tests.

## Stage 78: multi-writer report validation

[Local report evaluator](MULTI_WRITER_REPORT_EVALUATION.md) combines
private fixed/paired reports, rechecks exact raw transcription scores,
keeps cohorts and writer splits separate, and optionally verifies source
batch identity and crop geometry. It emits aggregate metrics only and
does not establish training readiness. Use independent real writers and
actual native device measurements before making model-selection decisions.

## Stage 79: private dataset packaging

[Private dataset package](PRIVATE_DATASET_PACKAGE.md) converts explicitly
reviewed raw stroke batches into reproducible writer-separated JSONL
splits, with the original label (not the prompt) and a training-only
per-script code-point vocabulary. Held-out unknowns are counted, not
silently normalized or added to the training vocabulary. A separate
classroom-outcome evaluation must later check expected worksheet operation
and result, not merely transcript accuracy. Actual model training remains
blocked on meaningful, consented independent writer data.
