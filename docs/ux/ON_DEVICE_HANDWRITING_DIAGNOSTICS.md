# Local handwriting diagnostics

Open **Settings → Handwriting diagnostics** on Android or iOS after explicitly
setting up the downloaded English Digital Ink model. Disconnect internet access
and confirm that condition in the screen. This is a user attestation, not a
network probe. No model download, remote OCR, paid service, or automatic upload
is triggered here.

Eight prompts for each of three anonymous writer slots match the existing
`tools/recognition_benchmark.py` matrix. The two mixed-content prompts support
a second selected-equation run against the same frozen, timestamped strokes.
A selected rectangle refuses crossing strokes. A canceled raw pointer gesture
does not commit a stroke. Candidate strings retain their ranking; the visual
model is not assessed here and is explicitly marked not attempted.

Each run records elapsed time, native recognizer status, up to five distinct
candidates, and an optional human correction assessment. An unavailable model
is a recorded failure, not a fabricated result. Only the supported mobile
platforms may run measurements. Switching a prompt discards its drawing but
retains measured rows; restarting a case explicitly replaces its old results.
Leaving the screen discards the in-memory session.

**Review & export JSON** previews the actual diagnostic rows before an explicit
OS file picker. It includes anonymous writer slots, generic platform, local
model/build identifier, timing and candidate text. No raw ink, notebook text,
account details or device serial numbers are collected. Use only the supplied
test prompts and invented surrounding words. The export has all 30 rows; those
not run remain pending. The existing Python scorer accepts the same schema and
compares whole-page and selected-line runs with matching ink IDs.

Automated widget tests use an injected fake recognizer and file writer to
exercise the UI; they are not native handwriting measurements or evidence of
model accuracy. Real Android/iOS recognition, storage picker and measured
accuracy require a physical device. No model training is performed.
