# Handwriting diagnosis before training

Stage 42 retains the recognizer's alternative hypotheses. It does not measure
recognition accuracy. The current Digital Ink path passes the whole page of
strokes and the whole padded ink height to a text model; multiline pages and
diagrams may therefore obscure an equation. Google's
[writing-area guidance](https://developers.google.com/ml-kit/vision/digital-ink-recognition/android#writing_area)
suggests a single-line writing-height estimate for multiline handwriting.
Measure whole-page vs explicit equation selection before switching models.
Do **not** automatically segment stacked notation such as fractions.

## Run plan and scoring (offline)

Use team-written notes or consented labelled test samples, not student notebooks.
Three anonymous writer slots, eight prompts each (24 cases). The six mixed-page
cases each have a second, paired selected-line run (30 runs total). Same ink ID,
build, device and recognizer model for the paired runs. Capture actual raw
recognition results after Wi-Fi setup with the device offline, with measured
recognizer elapsed time. Native measurement and the region-selection capture UI
are **not implemented or verified by this branch**. Use a private development
capture/replay harness when device testing is authorized; no APK is produced.
Keep raw handwriting/recognition data private and outside the public repo.

```sh
python tools/recognition_benchmark.py matrix
python tools/recognition_benchmark.py template > /tmp/recognition-runs.json
python tools/recognition_benchmark.py score /tmp/recognition-runs.json
python -m unittest discover -s test/tools -p 'test_recognition_benchmark.py'
```

The generated template intentionally contains only pending rows. To enter a native
run, replace that row with these fields (example field names; no measured values
are supplied here):

- case_id, scope (unchanged), status = native
- ink_id (anonymous recording ID), build (commit), device (model, not serial),
  model (recognizer language/version if known), offline = true
- elapsed_ms (actual monotonic timing), candidates (up to five exact unique
  hypotheses in model order; empty on failure), recognition_status = ok,
  unavailable, failed, or no-candidate
- correction_needed (true/false/null if not tested)
- visual_check = not-attempted, not-checked, correct, wrong-but-valid,
  unsupported, or invalid; visual_evidence (actual selected model and
  observed numeric check; required for checked states).

Exact whole-string and exact line recovery are counted separately. Narrow
normalization compares spacing and specified typographic operator forms;
does not fold case, guess letters, erase operators, or silently substitute a
different equation. An equation that parses but selects the wrong mathematical
model is a distinct failure, not recognition success. Report counts and
denominators, not an accuracy claim for a population of students. Pending
rows are not failures; when nothing has been measured, metrics are null.

**Current state:** 0 measured native runs, 30 pending. Unit tests cover only
the scoring logic with simulated results. Do not publish synthetic results as
device accuracy. If correct text is absent even in selected-line candidates,
evaluate math-layout recognition and languages with appropriate labelled
samples; if it is already retained, improve the review UX. Keep manual
correction and protect original ink throughout.
