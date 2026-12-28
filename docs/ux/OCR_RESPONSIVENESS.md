# Stage 157: OCR responsiveness and selected-ink review

## Shorter review, same trust boundary

A one-line selected-ink recognition now shows the original ink, editable
reading and retained alternate readings in one card. It omits the duplicated
line picker. Tapping an alternate switches the unchanged recognized draft in
one tap; changing a custom draft (including clearing it) requires confirmation.
Multiline/whole-notebook interpretations still use the line-selection workflow.
Changing the reading is not acceptance of a graph; the explicit Preview in
notebook / Visualize action is still required. Original ink and the notebook
transcript are not edited by the review.

## Reproducible performance checks

The existing six-equation Settings benchmark now measures the model-service
round trip and the tap-to-first-completed-Flutter-review-frame separately.
The latter is a framework frame callback, not a physical-display timestamp.
No prompt is supplied to the recognizer. First attempts are still counted;
the copied summary includes runtime/build mode and timing, not raw ink.

Run:

```sh
flutter test test/services/model/math_ocr_performance_test.dart --reporter expanded
flutter test --platform chrome test/services/model/math_ocr_performance_test.dart --reporter expanded
dart run tools/benchmark_math_ocr_core.dart
dart compile js -O2 -o /tmp/swordnote-math-ocr.js tools/benchmark_math_ocr_core.dart
node -e 'global.self=global; require(process.argv[1])' /tmp/swordnote-math-ocr.js
```

The Flutter harness uses the actual bundled classifier and its public
ModelService; compares each returned reading, all alternatives and decline
reason against direct inference; tests 15 repeated runs per case, including
a 3,200-point selection. The timer gap is a rough event-loop delay indicator
across the whole mixed direct/service workload, not a frame or isolated
worker trace. No timing threshold is asserted. The pure Dart harness
runs 25 repeats per case in direct inference, also compiling to JavaScript.

## Measured boundaries (Linux cloud, 2026-12-27)

In one debug Flutter test run, first service call took 311 ms. Median
subsequent service round trips (15 each) were 20.1 ms (basic), 6.1 ms
(expanded), 2.8 ms (ambiguous/declined), and 11.2 ms (3,200 points). These
were synthetic fixtures under a concurrently loaded development environment
and can vary significantly. A second run on the final fixture split measured
601 ms first call and median round trips of 21.2, 27.8, 9.4, and 22.8 ms for
the same cases. They are not production/phone latency.

The direct core test in the Dart VM and optimized JavaScript under Node
produced exactly the same top reading, alternate ordering, and decline flag
for all three fixtures. Warm Node medians were 6, 4 and 2 ms on this run;
coarse JS clock resolution and host contention limit interpretation. Node
does not exercise a browser or Flutter UI. The real Chromium Flutter test
could not start: the installed Chromium launcher had no executable, and
the Playwright headless-shell download received HTTP 403. No browser timing,
profile-mode frame trace, or Infinix hardware accuracy/speed is claimed.

Native Flutter compute runs in another isolate; on web it runs on the current
event loop. Profile trace on a working browser and a real phone remains the
gate before choosing more invasive scheduling or persistent workers.

## Integration

Stage 156 cross-platform roadmap branch (7af615c6) contained only documentation
when checked. Carry the verified Stage 156 handwriting-readiness and Stage 157
changes into the platform integration branch at an explicit merge point;
this stage does not edit the storage/platform adapters or publish an APK.
