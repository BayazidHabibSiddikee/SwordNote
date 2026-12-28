# Paired writing-area benchmark (Stage 77)

A recognizer can interpret the same pen stroke differently depending on the
writing-area dimensions. Stage 75 used a fixed 320×180 practice canvas; real
notebook recognition uses the tight bounding box of the submitted strokes plus
24 logical pixels on each side. Those are distinct inputs to ML Kit even if
the raw geometry is identical. See the [ML Kit writing-area guidance](https://developers.google.com/ml-kit/vision/digital-ink-recognition/android#writing_area).
This is not a measured accuracy difference.

## Run on a physical Android or iOS device

1. In Settings, import one private, explicitly reviewed adult practice batch
   into **Private ink baseline**. Mixed/unknown-script samples are excluded.
2. Prepare the matching English or Bangla pretrained model on Wi-Fi if needed.
   Disconnect networking; confirm the self-reported offline checkbox. No model
   download starts during a measurement.
3. Choose **Compare both writing areas** for a language. It makes two calls on
   the *same* frozen sample, same recognizer instance and same device, with
   identical relative and rebased absolute stroke timestamps and empty context.
   One call uses the fixed 320×180 area. The other translates into the exact
   production notebook crop, with no resizing/clipping (24 logical pixels
   on each side, a single dot becomes 48×48). Order alternates by the original
   sample index within the lane to make warm-up order visible, not eliminate
   all possible timing bias.
4. Compare exact first/top-five, character edit rate and unavailable attempts
   for both modes. The paired gain/loss counts use only cases with usable
   candidates in both modes; no missing candidate is treated as a measured
   transcription error. Review individual candidates, elapsed time, order and
   writing-area size. Re-running one lane replaces only that lane's paired
   results. The older fixed-area run is independent and remains available.
5. If desired, explicitly export the paired report. It has a distinct filename
   and schema kind, includes writer/sample codes, texts/candidates, per-mode
   sizes, timing and order, and no pen strokes or absolute timestamps. Raw
   sample JSON and prior Stage 75 reports are not changed or overwritten.
   Exporting one report does not mark the other as saved. Text may still be
   identifying: keep it private.

## Production parity

Whole-page and selected-line recognition now call the same pure crop helper,
as does the diagnostic tool. Selected-line recognition still requires all
strokes inside the chosen region; crossing or empty selections remain
invalid. The paired experiment tests writing-area preparation of a *single
frozen sample*, not selecting a line out of a larger classroom page. This
distinction matters when comparing real notebook full-page vs selected-line
accuracy. The normal notebook model is still English by default.

Synthetic unit/widget tests cover exact coordinates, dot strokes, timestamps,
writing dimensions, order, failure isolation, both entry points, and private
separate export. The plugin version is documented in the new report; the
underlying native model revision is not exposed here. No native model
measurement or learning has been performed. A few consenting writers can
establish smoke-test behavior, but do not claim generalization or fine-tuning
readiness without independent held-out writers and per-language evidence.
A correct transcript with unsupported math is a separate routing issue; do
not normalize labels in these raw scores. Whiteboard photo OCR requires a
separate image benchmark.
