# Compact landscape ink selection (Stage 163)

In a short landscape viewport, the selected-ink overlay previously wrapped
every control and its full instructions over the writing. Expanded writing
options could compete for the same vertical space.

For landscape viewports shorter than 500 logical pixels, selection now
temporarily collapses writing options. The overlay has a one-line status
and a Cancel action, with a horizontally scrollable row of recognition
actions. The overlay is capped at 55% of the actual canvas height; an
extremely short viewport can scroll the panel vertically as well. Full
error details remain available via an information button. Text is not
rendered smaller to fit. The portrait panel keeps its prior explanation,
buttons and layout.

Selection, clipped-stroke checks, Basic maths and Expanded OCR choice,
optional text-model setup, manual entry, cancellation and CAD selection
retain the same actions. No automatic OCR, network request or change to
the underlying saved handwriting is introduced.

The new Flutter widget test covers a 720×360 landscape layout at 200%
text, expanded writing options, partial selection with no model call,
full error details, corrected selection, actual bundled Basic maths
recognition of x=2+3, selected-ink review and unchanged saved strokes.
Physical-device ergonomics and wider handwriting accuracy are not implied.
