# Handwriting recognition and review (stage 42)

SwordNote uses Google's pretrained Android/iOS ML Kit Digital Ink English model. It receives the original x/y samples and timestamps of pen strokes, normalized into the drawing bounds. This is online handwriting recognition (stroke sequences), not OCR on a scanned page, and there is no model training in this branch. Model setup is explicit via Settings, on Wi-Fi. Subsequent recognition uses the downloaded on-device model; automatic canvas analysis never downloads it.

The SDK's first nonempty, bounded hypothesis remains the recognized note text. Up to four other unique exact hypotheses are retained temporarily in SDK order, without treating SDK scores as confidence percentages. Open Visualize recognized text, expand Other handwriting interpretations, and explicitly accept an alternative or edit the text. Only the temporary composer changes; ink and original recognition remain unchanged. The supported model parser independently validates the selected equation before creating the visualization. This is not general handwritten mathematical layout reconstruction: ambiguous symbols, subscripts, fractions, multi-line notation and non-English scripts may need correction. Failure states are not persisted as recognized note text; manual entry remains available.

Selected-region math OCR always runs the local bounded symbol recognizer. On
Android/iOS, if the user already set up the English ML Kit Digital Ink model,
its ranked candidates are appended for review. This path does not download a
model while recognizing. Other targets keep the local candidate path and show
the existing capability fallback for general ML Kit handwriting. The merged
math results remain hypotheses, not confidence-calibrated formula parses.

Next recognition work: gather consented, labelled real handwriting examples and measure exact transcription and valid equation recovery for different writers, notation and languages; check actual Android/iOS download and recognition on-device before claiming accuracy. Separately evaluate printed/scanned PDF OCR and math-layout recognition. Do not train on private student notes without consent or silently upload them. No training dataset, recognizer weights or measured native accuracy is included here. Tests use the platform-channel interface and simulated SDK outputs.
