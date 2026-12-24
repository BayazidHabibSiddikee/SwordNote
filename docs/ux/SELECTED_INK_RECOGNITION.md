# Recognize one handwritten equation

1. Write several lines on the canvas using the pen.
2. Open **Study tools → Recognize selected ink**.
3. Drag a rectangle around the complete equation, including dots and signs.
4. Tap **Recognize selection**. Review the exact recognized text and any
   alternative interpretations before visualizing or editing it.
5. Save the visualization if useful. The original page and its overall
   recognition transcript remain unchanged.

The selection uses original timestamped stroke samples, in writing order,
translated to a padded local writing area. A region that cuts a stroke or
contains no ink is rejected rather than silently cropping the symbol. The
original coordinates, pressure, timestamps, brush and note are not mutated.

This is free, local Digital Ink recognition using the existing English model.
Model installation is an explicit Wi-Fi setup; selection does not initiate a
download, call a paid OCR service, or upload the stroke data. If recognition
is unavailable, cancel the selection and use the existing manual text workflow.
Canceled or stale recognition cannot open a late result or replace the note.

The selection and recognition-to-visualization workflow is covered using
synthetic gestures and injected recognizer responses. Native device accuracy,
especially mathematical notation, still requires the separate recognition
benchmark on real handwriting. No accuracy or model-training claim is made.
