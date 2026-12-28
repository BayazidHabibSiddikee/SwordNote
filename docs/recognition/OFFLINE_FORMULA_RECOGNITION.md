# Offline formula recognition

From a raster-only PDF page, choose Mark image question and select one printed
equation. Recognize equation runs the bundled Math1D v2 specialist locally.
The review screen shows the original crop and raw model text. A narrow,
checked converter creates an editable solving draft when the syntax is
supported. Unsupported output leaves the draft empty for manual entry.
Solving still requires a separate action. No recognized text is saved as a
verified PDF quotation.

The specialist is intended for a tight formula crop. It can misread
characters, signs, superscripts and fractions, and it can hallucinate text on
textured blank regions. A uniformly white selection is refused, but this is
not a general blank detector. Students should check the entire equation
against the image. Browser use continues to offer manual entry.

The pinned MIT-licensed model and checksums are listed in
`assets/models/math_ocr/README.md`. The two ONNX models total about 20 MB.
Image preparation follows the specialist's grayscale, Otsu ink bounds,
four-pixel padding, 96-pixel height and cubic upscaling. Inference runs with
one CPU thread and has a 320-token limit. Assets and inference are local.

## Evidence and remaining device work

A Linux Flutter application ran the real bundled model on four synthetic
printed formulas. The raw outputs matched the pinned reference implementation
for a quadratic, decimal balance, negative balance and fraction balance.
A separate sans-serif x = 4 sample was misread by both the reference and the
app. This is evidence that the review remains necessary, not an accuracy
estimate. A generated image and reference-resize image are included as test
fixtures.

The Linux integration test exercises repeated real inference, a blank image,
and the recognition button through image and editable-text review. PDFium
widget tests separately exercise actual raster PDF crops and review behavior,
including unsupported model text. These tests do not establish performance,
memory use, accuracy or behavior on Android devices.

No Android APK was built for this change. When a physical Android device is
available, run the integration test on that device after resolving the
project's native packaging prerequisites. Verify responsiveness, repeated
runs, offline behavior and scanned questions from multiple sources before
making a distributable APK.

The Android ONNX plugin Kotlin compilation succeeded. Flutter emitted a
future Kotlin Gradle plugin compatibility warning. This check produced no APK
and does not verify Android inference.
