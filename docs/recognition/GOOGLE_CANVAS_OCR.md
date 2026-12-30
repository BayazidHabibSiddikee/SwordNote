# Google canvas recognition

For English writing on Android/iOS, the normal canvas result leads with Google's
stroke-aware ML Kit Digital Ink when its on-device handwriting model is ready.
Google ML Kit Text Recognition over a render of the ink remains an editable
fallback and comparison candidate for ordinary Latin text. Both run on device.
Digital Ink's free language model must be downloaded once; a missing model
never causes an automatic network download during notebook analysis. Settings
provides the explicit setup action.

For English recognition, the canvas also renders the submitted ink region and
sends that image to Google ML Kit Text Recognition on Android and iOS. Its text
is an editable hypothesis intended to read ordinary Latin text. Whole-selection
and linewise readings remain separate, and Digital Ink stays available for
comparison. When the handwriting model is ready, the stroke-based Digital Ink
result is listed first in the general handwriting flow.
The image renderer uses each capture's writing-area dimensions. For ink with
clearly separated writing rows, SwordNote splits the canvas into padded lines
and recognizes each line independently before joining the text with newlines.
This keeps multi-line letters larger in the OCR input. A single handwritten
line keeps its readable aspect ratio, and Digital Ink still receives the
timestamped stroke captures.
Both the whole-selection OCR result and, for multi-row writing, the linewise
OCR result are retained as separate editable candidates in the explicit Google
OCR action and the normal canvas recognition flow. The adapter does not run for
Bangla recognition because this configuration uses ML Kit's Latin recognizer.
It is not an equation parser and does not guarantee handwritten or
two-dimensional math recognition.

When the general canvas path contains clearly separated rows, SwordNote groups
strokes by vertical position for both image OCR and Digital Ink. Digital Ink
receives recent recognized text as pre-context for the next row, then keeps the
original whole-region result as another candidate. This grouping is heuristic;
the line-wise path has not been runtime verified and does not establish better
accuracy. Explicit math-region recognition keeps its existing whole-selection
behavior.
The bundled RealMath image model and bounded symbol classifier remain other
review candidates. Original strokes stay in the notebook.

On Android the plugin bundles Google's Latin text model. On iOS the app includes
`LatinOCRResources.bundle` from `d-date/google-mlkit-swiftpm` release `9.0.3` in
the Runner resources, and links `-ObjC -all_load` as required by the plugin.
The iOS bundle is 0.75 MB. The plugin supports iOS Latin OCR only; its other
platforms are unavailable. Windows, Linux, macOS and web do not instantiate the
native text recognizer.

No Google Cloud project, API key, billing account, or network image upload is
used by these recognition calls. Google ML Kit runs the image and stroke
recognizers locally. Model setup for Digital Ink is an explicit one-time
download.

For scanned PDF pages, the ordinary reader preview remains capped at a 1000 px
long edge. The explicit OCR action asks the local PDF renderer for a separate
2000 px page image and passes those original pixel dimensions to ML Kit. This
retains more small-print detail for OCR without changing the saved PDF or the
normal reading preview. If the larger render fails, OCR falls back to the
existing preview image.

## Evidence and limits

- Code path: `ModelService.recognizeContent` combines Digital Ink output and
  image text OCR as editable candidates, listing Digital Ink first when the
  handwriting model is ready. Math recognition keeps its explicit candidate
  ordering and adds both Google paths alongside local symbol and formula
  hypotheses.
- The Android API 36 x86_64 AVD launched the ARM64 debug APK through its ARM
  translation layer and reached Flutter's first-frame and dependency-ready
  callbacks. This was an entrypoint check only; neither native OCR call was
  invoked. iOS runtime behavior remains unverified on this host.
- ML Kit Text Recognition is optimized for image text and its handwritten
  equation quality is not established here. Do not describe it as reliable math
  OCR.
- The iOS SPM resource packaging and linker flags follow the plugin's 1.0.3
  setup documentation, but require a macOS/Xcode build to validate.
