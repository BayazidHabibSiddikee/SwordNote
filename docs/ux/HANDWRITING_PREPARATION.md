# Stage 156: handwriting preparation

The bundled tiny Dart maths OCR is already shipped with the application and
works independently of Google ML Kit. The English prose recognizer is a
mobile ML Kit digital-ink model provided through its native model manager.
It is not bundled or redistributed by this change. On other platforms the
settings card accurately describes the limitation.

Settings offers an explicit device-local option to prepare the English model
automatically on Wi-Fi. The default is off; opting in saves the preference
and starts preparation immediately, without blocking the workspace. Later
app sessions make at most one automatic preparation attempt; the model
manager uses Wi-Fi and skips downloads when the model is already installed.
Manual setup is still available. Concurrent setup calls on the shared model
service coalesce; ink recognition never triggers a download itself. Turning
the setting off prevents subsequent automatic attempts, not an SDK download
already underway. No note text, pen strokes or private data are uploaded.

No APK or installer is created. Physical-device recognition latency, model
download duration and handwriting accuracy are separate measurements; these
changes do not claim to improve recognition accuracy.

## Short landscape notebook

At widths greater than heights and heights under 500 logical pixels, expanding
one tool tray closes the other. Rotating with both previously expanded keeps
the study tray visible and makes writing controls compact. The study tray
keeps its existing scrollable content within a smaller vertical bound, and an
inline smart-visual preview is temporarily hidden while writing options are
expanded (the preview state and ink are not erased).

A portrait-to-720×360 landscape widget regression draws ink before rotation,
opens both sets of controls and tests usable canvas area and saved ink. This is
a simulated viewport test, not a physical-phone certification.
