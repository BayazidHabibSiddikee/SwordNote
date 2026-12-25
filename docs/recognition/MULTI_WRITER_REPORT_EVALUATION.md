# Private multi-writer benchmark evaluation (Stage 78)

The free local Python 3 evaluator combines **already measured** private
Stage 75 fixed-area and Stage 77 paired-area reports. It is for the research
workflow, not a new student-facing feature, native recognizer or training
system. Do not run it on private classroom/student material without the
necessary consent. Do not commit private reports, raw ink or linked
identifiers to GitHub.

## Use locally

From the SwordNote repository with Python 3.10+:

```sh
python tools/ink_report_summary.py /private/writer-a-fixed.json /private/writer-b-paired.json
```

If the consented raw batches from which the reports were generated are also
available locally, explicitly link each raw file (repeat `--raw`):

```sh
python tools/ink_report_summary.py /private/writer-a-paired.json /private/writer-b-paired.json \
  --raw /private/writer-a-ink.json --raw /private/writer-b-ink.json
```

Replace the example paths with your private files, not public repository
paths. The command reads only the explicitly supplied files. It writes an
aggregate JSON summary to stdout and does not modify or upload any inputs.
If saving the output, redirect stdout to a private file. Validation failures
exit nonzero without a partial summary or a private record printed.

## Why separate metrics?

- Legacy fixed 320×180 reports (build/model revision unspecified) remain
  distinct from paired fixed and paired notebook results. A paired report
  requires the Stage 77 declared build and exact two-mode schema. One sample
  may appear in one legacy and one paired report; duplicate measurements
  within either cohort and conflicting sample IDs/labels/writers are rejected.
- The evaluator recomputes exact top-one/top-five and Unicode code-point edit
  distance from candidate strings. It rejects inconsistent supplied scores,
  invalid bounds/metadata, duplicate candidate/JSON keys, unsupported modes
  and invalid availability. It never converts Bangla digits, operators,
  superscripts or spaces when scoring. Missing recognition is reported
  separately; it is not a fabricated transcript.
- Every cohort is grouped by English/Bangla and the same fixed SHA-256
  writer-code train/validation/test split used by the raw manifest. The
  summary includes attempts, writer codes, usable results, unavailable
  attempts, exact counts/rates on usable attempts, micro code-point error
  rate, median usable latency and writer-equal mean exact rates, which help
  show when one prolific writer dominates sample rates.
- Paired comparisons count gains/losses only among two-usable-result pairs;
  fixed-only, notebook-only and both-unavailable counts are separate.
  Comparable-pair edit-rate difference uses a common reference denominator.
  Writer-equal exact-first differences and order-stratified gain/loss counts
  are included; alternating order alone does not establish causality.
- Optional raw linkage validates batch schema, writer/sample ID, reviewed
  transcription, prompt/script, declared batch counts, whole measured-lane
  completeness/order, and notebook dimensions calculated from the original
  raw strokes. It does not prove that the recognizer actually processed them.

The tool does not print writer codes, sample identifiers, references,
candidates or file paths. Only descriptive aggregate counts and metrics are
emitted. Input bounds are 128 reports and 128 raw files, 16 MiB for each
report, 64 MiB total input, at most 20 samples per source batch, and a bounded
edit-distance work allowance. Invalid input is rejected without changing
data. Writer codes are self-attested and not verified unique people.
Nonempty groups, especially with just a few writers, do **not** establish
training readiness. Actual dataset consent, independent writer coverage,
native model provenance and physical-device measurements remain required.
The report explicitly says training readiness is not established. No training
or native accuracy claim is made.

## Verification

Python unit tests exercise exact Unicode, failures, writer-equal weighting,
cohort overlap, strict schemas, duplicate/conflicting identity, optional raw
linkage, paired-order and derived crop verification, and aggregate-only CLI
output. A synthetic Dart test can also generate actual Stage 75/77 format
fixtures in an explicitly supplied temporary directory, enabling cross-runtime
compatibility checks. Those fixtures are invented, not real measurements.
