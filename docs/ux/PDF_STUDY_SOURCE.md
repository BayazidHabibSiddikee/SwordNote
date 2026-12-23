# Stage 20 — Local PDF page reading and citations

A student chooses a local PDF in Reading sources, sees the original document's
page preview and its extractable page text, moves between physical pages
(1-based, not printed labels), and chooses a single page to save as a study
source. The existing explicit confirmation, notebook-local annotations,
exact-quote line validation, search, and archive restoration then apply.
The source title/origin identifies the bounded filename, physical page number/count
and SHA-256 of the original selected PDF bytes; its separate body digest
identifies the normalized extracted text. No invented page boundaries,
OCR or synthetic text. New page sources reuse the existing immutable source
schema, so no destructive migration. The complete PDF is not duplicated in
SQLite or in the plain archive; the student keeps the original document
and can select it again to import another page. Existing source limits apply.

Local PDFium from pdfrx 2.13.1 / engine 0.9.3 / PDFium package 0.4.3, compatible
with the existing locked native-asset dependencies. Public pub.dev package
archives are checksummed; the package build hook pins and checks its PDFium
native archive SHA-256 (Chromium 8125). Existing native-asset versions were preserved; the Linux host test used installed NDK Clang 19 to compile the library gate. Flutter >=3.47/Dart >=3.13, iOS >=15 and macOS >=12 per the selected native plugin; the source SDK and macOS minimums are aligned. The test toolchain already
uses Flutter 3.50.4 / Dart 3.14.4. No paid library or API.
See [pdfrx package](https://pub.dev/packages/pdfrx/versions/2.13.1) and
[engine API](https://pub.dev/documentation/pdfrx_engine/0.9.3/).

Bound input to 12 MiB, 300 pages, one extracted page at a time; retain only
bounded text (existing 120k characters, 5000 lines) and a rendered preview
limited to 1000 pixels on the longest edge. Reject encrypted/invalid PDF
and out-of-range pages without guessing. Empty/scanned pages can be viewed
but cannot be saved as a quote; real OCR is separate. Layout extraction
is engine-dependent, so show the rendered page and extracted text separately;
line numbers are extracted lines, not printed page line indices. No link
execution, remote fetch, upload, automatic sharing or hidden OCR. Native PDF
parsing is complex; size limits are not a security sandbox.

Source acceptance tests generate an actual small PDF with distinct text on
two pages and a blank third page; exercise PDFium extraction and rendering,
digest and page provenance, exact quote and portable archive survival;
widget tests cover compact-phone page navigation/confirmation/cancel and
blank page handling. The reader uses a capped-width layout; a physical
wide-device layout test remains pending. Physical Android/iOS integration and large
PDF performance still need separate device acceptance. No APK or release.

Verified on Linux host: 165 Flutter tests and 11 additional SQLite checks,
analyzer no errors; nine new package archives checksummed and existing
version locks preserved. Actual PDFium page text/render and database/archive
citation roundtrip pass. The full test suite used the cached verified PDFium
native archive and installed Clang; no Android/iOS/macOS build or native
handset file selection was performed.
