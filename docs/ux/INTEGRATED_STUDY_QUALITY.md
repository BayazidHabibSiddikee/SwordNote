# Integrated study-workflow quality gate

The supported-model catalog is an executable capability list, not chapters or
promises about arbitrary OCR input. The regression suite exercises every
catalog entry at a compact 360 × 760 logical-pixel viewport using the actual
notebook visual-study library and composer. It checks the expected specialized
screen (or equation workbench) rather than merely accepting text validation.
Each saveable example must save valid typed state, retain the exact original
source, be indexed under the same subject as the catalog, generate a report,
reopen in the correct screen, and save the unchanged state identically. The
report is explicitly appended using the real report UI and a test persistence
callback. The five legacy animation-only examples remain non-saveable and do
not masquerade as notebook experiments. Widget callbacks stand in for repository
writes in this compact UI sweep; it does not simulate a physical touchscreen,
handwriting recognition quality, or native sensors. A second gate exercises
one representative from each of the seven catalog subjects at 360 × 760 and
800 × 1000 logical pixels with 130% text scaling. It reproduced a shared
composer validation-header horizontal overflow on compact screens; the label
now wraps within available space instead of overflowing.

The complementary mixed-subject host SQLite test uses real repository and
archive implementations with all current saved model shapes in one notebook:
formula, vector, composition, dilution, diffusion, data CSV, spring, RC,
ideal gas, pH, binomial, integral, kinetics, enzyme, thermal, waves, unit
conversion and uncertainty. A second unit conversion provides a compatible
same-quantity comparison. Individual reports and the comparison report fill
the 20-section capacity; an extra report must fail without overwriting data.
The test verifies cross-profile isolation, source-aware search, exact payload
and report recovery, unchanged ink, preservation of an unrelated existing
notebook, and whole-archive rejection when a single model payload is corrupt.

Run locally from the repository:

```sh
flutter test --no-pub --reporter expanded test/features/integration/catalog_workflow_test.dart test/features/integration/mixed_subject_archive_test.dart
flutter test --no-pub --reporter expanded
python -m unittest discover -s test/storage -p 'test_*.py'
python -m unittest discover -s test/tools -p 'test_*.py'
```

This is a source-level quality gate. It does not claim an Android or iOS
physical device run, actual pretrained handwriting model accuracy (native
benchmark measurements are still pending), native file-picker or camera
validation, performance on low-memory hardware, accessibility testing with a
physical screen reader, or production release readiness. No APK is built,
no deployment or main merge is performed, and no paid API call is required.
