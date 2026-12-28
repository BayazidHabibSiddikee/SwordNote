# Prepare a private handwriting dataset (Stage 79)

This is an offline developer/research tool, not a released or trained OCR
model. It uses only the consenting adult practice samples explicitly saved
through [Private handwriting samples](PRIVATE_INK_COLLECTION.md). Do not
collect other people's handwriting, signatures, student records or classroom
images without authorization. Do not put private files in Git, a public
release or a synced/shared directory.

## Create and verify a package locally

Use Python 3.10+ from the SwordNote repository. Choose an **existing private
directory outside Git** and a new archive filename. It is not encrypted.
Inspect the destination permissions; the tool cannot establish that a
directory is not shared or backed up elsewhere.

```sh
python tools/ink_dataset_package.py prepare \
  --output /private/swordnote-private-ink-dataset-v1.zip \
  /private/writer-a-ink.json /private/writer-b-ink.json

python tools/ink_dataset_package.py verify \
  /private/swordnote-private-ink-dataset-v1.zip
```

Replace the example paths with your explicitly exported files. The command
validates source format/version, consent self-attestation, declared script,
sample IDs and coordinate/time bounds. It never modifies the original files.
Identical sample IDs, including repeated exports, are rejected. The same
writer code always maps to the existing SHA-256 train/validation/test split.
Exactly identical pen trajectories (including stroke boundaries and relative
times) under different IDs across splits are also rejected rather than
silently leaking data or changing a writer assignment. This is a conservative
exact-duplicate check, not a guarantee against near-duplicates or the same
person using multiple codes.

Only declared Latin and Bangla samples are included. Mixed/unknown samples
are counted by their writer split but excluded from training records, with
original source files untouched. A package may be generated for a limited
smoke test even with empty splits. Its summary **never** establishes training
readiness. If no eligible samples exist, preparation fails.

The archive is staged with restrictive file permissions, validated, then
published via a same-filesystem atomic no-overwrite hard link. Existing
destinations are never replaced. If the filesystem cannot support this
operation, preparation fails safely. POSIX files use owner-only permissions;
Windows privacy depends on the chosen directory's ACL. Temporary staged
archives are removed after success/failure. No network or external dataset
download occurs.

## Dataset schema 1

A deterministic, uncompressed ZIP contains five members in stable order:

| File | Contents |
| --- | --- |
| `manifest.json` | Format, consent version, source/coordinate format, writer split, aggregate counts, SHA-256 and byte count for all four other members |
| `train.jsonl` | Eligible samples from training writers |
| `validation.jsonl` | Eligible samples from independent validation writer codes |
| `test.jsonl` | Eligible samples from held-out test writer codes |
| `vocabulary.json` | Per-lane sorted Unicode scalar values from training labels only; blank ID 0, unknown ID 1, symbols numbered from 2 |

Each JSONL row retains pseudonymous writer and sample codes, prompt ID,
declared script, **exact reviewed transcription**, stroke arrays
`[x, y, relativeMilliseconds]` on the original 320×180 logical canvas, and
the corresponding `labelIds` sequence. Stroke order, dot strokes, point
positions, relative timing, whitespace, signs, scripts, superscripts,
subscripts and combining marks are preserved. Model-specific resampling and
feature standardization remain future work. The displayed practice prompt
is metadata, never a target. For example, if the prompt is `১/৩ + ১/৪` but the
reviewed ink says `১/৩ − ১/৪`, the training label is the subtraction exactly
as reviewed. No inferred worksheet or answer labels are generated. A
separate classroom-outcome benchmark can check those labels later.

Vocabulary is frozen from each training lane only. Held-out unknown code
points get token ID 1 while retaining the original transcription for honest
evaluation; they are counted, not inserted into the training vocabulary.
Blank ID 0 is reserved and never appears in a target sequence. A lane with
no training labels has zero learned symbols. Code-point IDs are not a
grapheme segmentation or math expression parser. This contract is compatible
with preparing sequence recognition experiments without selecting or
running a particular model.

Training code should consume **only** `train.jsonl` and that lane's vocabulary
for fitting. Only validation should be used for model selection; the test
split stays held out until a fixed model is evaluated. The full archive is
private; do not publicly distribute it or rely on the ZIP to restrict
researchers' access to held-out data.

## Verification and limits

The verifier never extracts the archive. It checks exact expected member
names, no duplicates/extra files, bounds, ZIP CRC, SHA-256/size, versioned
schema, writer splits, sample uniqueness, cross-split identical ink,
training-only vocabulary, exact token encoding, deterministic row ordering
and recomputed manifest metrics. The omitted mixed/unknown counts are
bounded declarations from preparation, not independently reconstructed
by verification. Checksums detect corruption and consistency problems,
not signatures, authenticity, consent or model quality.

The fixed limits are 128 raw source files, 64 MiB aggregate input, 2,560
source samples, 1 million points and 96 MiB uncompressed package contents.
The original Stage 74 per-batch/per-sample limits also apply. Preparation
and verification print only aggregate script/split counts and unknown-token
counts. No code-point inventory, raw coordinates, sample/writer IDs,
transcripts or private path is printed. Output bytes are reproducible for
identical validated input records regardless of input file ordering.

Production-like fixtures remain synthetic. The actual Dart export format is
checked across the Python dataset tool; tests cover train-only vocabulary,
unchanged labels, writer assignment, raw validation, tampered/rehashed
members, path safety and no-overwrite behavior. Real device measurement,
independent consented writers, suitable data coverage and the selected
model remain prerequisites to actual training. Public handwriting datasets
or classroom board photographs need separate permissions, modality and
evaluation.
