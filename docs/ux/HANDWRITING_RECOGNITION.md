# Handwriting recognition and review (stage 42)

SwordNote offers Google's Android/iOS ML Kit Text Recognition over a render of the selected canvas ink and Google's pretrained ML Kit Digital Ink English model over the original x/y samples and timestamps. When its English model is installed, Digital Ink leads the general handwriting candidates because it is designed to recognize strokes from a digital surface. Google image-text OCR remains an editable fallback and comparison candidate for ordinary Latin text; it may misread handwriting and math. Candidate order is not a confidence score. The adapter rebases saved wall-clock point times to elapsed times for the recognition request and keeps them increasing. Digital Ink setup is explicit via Settings, on Wi-Fi. Subsequent recognition uses the downloaded on-device model; automatic canvas analysis never downloads it. Both recognition paths run locally.

The first nonempty bounded candidate is shown in the canvas result with its recognizer name, and up to four other unique candidates are retained temporarily. Candidate order is not a confidence score. Open Visualize recognized text, expand Other handwriting interpretations, and explicitly accept an alternative or edit the text. These choices stay in the temporary composer until **Save reviewed text to notebook** is used; that explicit action stores the selected or corrected transcript in the note. The original ink remains unchanged. The supported model parser independently validates the selected equation before creating the visualization. This is not general handwritten mathematical layout reconstruction: ambiguous symbols, subscripts, fractions, multi-line notation and non-English scripts may need correction. Failure states are not persisted as recognized note text; manual entry remains available.

Selected-region math OCR always runs the local bounded symbol recognizer. On
Android/iOS, if the user already set up the English ML Kit Digital Ink model,
its ranked candidates are appended for review. This path does not download a
model while recognizing. Other targets keep the local candidate path and show
the existing capability fallback for general ML Kit handwriting. The merged
math results remain hypotheses, not confidence-calibrated formula parses.

Google image OCR on Android/iOS now retains two separate readings when the
selection contains multiple writing rows: ML Kit's whole-selection result and
an independently rasterized line-by-line result. The whole-selection result
keeps relationships between rows; the line-by-line result gives smaller
writing more pixels. Both remain editable hypotheses. This is still ML Kit
Text Recognition over pixels, not a trained mathematical-layout model, and no
accuracy claim is made for these alternatives.

Stage 171 adds a bundled RealMath image-to-LaTeX candidate on all six native
targets and web. Selected vector ink is rendered to the model's fixed 64×512
input and evaluated locally through ONNX Runtime. The model's held-out exact
sequence match was 33.14% on a random expression split without writer IDs; it
has not been measured on live canvas strokes. The candidate remains editable,
never replaces source ink, and never triggers calculation by itself. The PWA
bundles its ONNX Runtime Web JavaScript and WASM files locally for offline use.
This runtime requires iOS 16 and macOS 14; those deployment minimums are set in
the Xcode projects.

Next recognition work: gather consented, labelled real handwriting examples and measure exact transcription and valid equation recovery for different writers, notation and languages; check actual Android/iOS download and recognition on-device before claiming accuracy. Separately evaluate printed/scanned PDF OCR and math-layout recognition. Do not train on private student notes without consent or silently upload them. No training dataset, recognizer weights or measured native accuracy is included here. Tests use the platform-channel interface and simulated SDK outputs.
