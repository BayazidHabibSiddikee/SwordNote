# Private digital-ink collection (Stage 74)

**Settings → Private handwriting samples** is a separate, optional collection
activity. It is not the Settings handwriting diagnostics or the notebook.
No model is downloaded or queried, no training happens, and nothing is uploaded
or automatically stored. The initial pilot is for consenting adult volunteers
writing their own invented prompts. Do not collect student records, signatures,
real homework pages, or other people's writing.

1. Read and opt into the local collection consent. The code is a random 128-bit
   writer identifier, not an account. Reuse it for subsequent batches from the
   same participant, and use a different code for a different participant.
2. Choose one practice prompt. Copy it into the fixed-ratio writing area. Dot
   strokes are retained, canceled gestures and out-of-bounds strokes discarded.
3. Explicitly select the actual script (Latin, Bangla, mixed, or unsure).
   Enter exactly what was written, preserving digits, punctuation, and signs.
   Confirm review before adding. A prompt is not automatically a correct label.
4. Review the samples, their visible stroke shapes, labels and metadata. Save
   the private JSON through the OS file picker only if desired. Cancel or failed
   save retains samples. Removing a sample or withdrawing consent discards
   the corresponding in-memory data, never an already exported file. Leaving
   with unsaved data requires explicit discard confirmation.

Raw handwriting can identify a person even when a random writer code is used.
Keep exported JSON outside public repositories and only share with permission.
There is no assumption that dropping in-memory references securely erases disk
or previously exported files. The pilot batch is bounded to 20 samples and
50,000 points, with 100 strokes and 5,000 points per sample. There is no automatic
recovery if the screen/process closes.

## Version 1 data

Kind: swordnote-ink-training, modality: touchscreen-strokes, canvas
320×180 logical coordinates, consent attestation, random writer ID, and reviewed
samples with random sample ID, prompt ID, script, exact transcription, and ordered
stroke arrays of [x, y, relativeMilliseconds]. Time begins at the first retained
point and never stores a date or absolute time. No account ID, device serial,
network data, notebook content, recognition score or inferred language.
The consent field records the user's self-attestation; it does not verify age
or legal permission.

Validate explicitly exported private files with:

    python tools/ink_training_manifest.py /path/to/private-batch1.json /path/to/private-batch2.json

The offline script rejects invalid fields, duplicate samples, bounds violations
and inconsistent times. It prints aggregate counts only (no labels or raw ink),
assigning an entire writer to a stable 80/10/10 train/validation/test split
using a versioned hash. Reexported overlapping batches must not both be included.
Same-writer leakage is prevented only if the same volunteer uses the same random
code across batches. Nonempty splits are not proof that enough distinct writers
or script examples have been gathered. No model is trained by this command.

## Evaluation before fine-tuning

- Benchmark the existing English digital-ink model on English samples. If
  Bangla is in scope, use the official [Bangla-script model bn](https://developers.google.com/ml-kit/vision/digital-ink-recognition/base-models)
  as a separate future native baseline. The app still uses en; this branch
  records script metadata but does not change the recognizer or install bn.
- Score exact verbatim transcription, character errors, narrow normalization,
  and actual worksheet routing separately. A correctly transcribed Bengali
  numeral or stacked fraction may still be unsupported by the parser.
- Evaluate writer-separated held-out samples on real devices. Do not claim
  measured accuracy from simulated widget tests or synthetic fixtures.
- Camera images of classroom boards are a different modality and need a
  separately consented dataset and benchmark.
