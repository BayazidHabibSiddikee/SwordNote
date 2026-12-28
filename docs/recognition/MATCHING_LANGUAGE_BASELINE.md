# Matching-language digital ink baseline (Stage 75)

Settings → Private ink baseline imports a single deliberately saved Stage 74
private sample JSON (maximum 8 MiB). It strictly validates the original schema.
This is a research/test tool, not notebook recognition or image OCR. Only use
adult, self-authored, explicitly reviewed samples. No account or network upload
is required. Do not publish raw samples or measurement reports.

* Latin / English → pretrained ML Kit digital ink `en`.
* Bangla script → pretrained ML Kit digital ink `bn`, **not** `bn-Latn`.
* Mixed/unknown → excluded; no guessed fallback. A declared language is not
  proof that the handwriting fits that language.

Source: [ML Kit base model language registry](https://developers.google.com/ml-kit/vision/digital-ink-recognition/base-models).

On Android/iOS: prepare each model explicitly on Wi-Fi; do not start a
measurement until disconnected from networking. Confirm the offline checkbox
(self-report, not network detection). Already-installed model packs can be used
directly. The run checks readiness, never downloads missing packs, preserves
stroke order, coordinates, dot strokes and relative timestamp deltas (rebased
to current epoch for the recognizer), and uses the same 320×180 writing area
without label or prompt context. Ordinary English notebook recognition is
unchanged; language choice is local to this screen.

By language, review exact top-one and top-five counts, unavailable attempts and
Unicode code-point edit rate (sum of edits / sum of reference code points,
usable attempts only). This is strict transcription: differences in spacing,
digits, combining marks, signs or superscripts count. No normalization or
worksheet matching is performed. A correct Bengali transcript may still be
unsupported by the formula router. Failed/no-candidate attempts are reported
separately, never fabricated as correct or wrong strings. Timing includes the
local model readiness check and recognizer call, not model download.
Candidate ranking is not a confidence percentage. A replacement run replaces
results for only that lane. Reports include attempts, sample/writer codes,
reference and candidate texts, latency and self-reported offline status; no
strokes or timestamps. Review before explicit private JSON export. Exiting or
replacing the batch with unsaved results prompts for discard. File preview is
available without native recognition on supported desktop platforms.

## Verification boundary
Unit/widget tests replay synthetic stroke samples through fake recognizers,
verify routing, timing deltas and exact scoring, import validation, no implicit
download, and export. No live native accuracy results are claimed. Collect
multiple consenting real writers, keep train/validation/test writer groups
separate, and measure both language baselines on a real phone before choosing
whether to fine-tune. Whiteboard photo OCR requires a separate image benchmark.
