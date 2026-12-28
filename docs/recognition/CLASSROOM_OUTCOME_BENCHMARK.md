# Classroom outcome benchmark

Exact recognition and correct study outcomes are different requirements. A
recognizer can produce a valid equation that is not what the teacher wrote.
Conversely, replacing Bangla digits with Latin digits can preserve the
calculation without preserving the exact transcription.

Run the synthetic gold-case gate locally:

```sh
flutter test test/features/integration/classroom_outcome_test.dart
```

The independent expectations in this test exercise the actual text-to-visualize
composer and worksheet screens. The accepted cases check rendered answers,
worksheet kind, formula scene (when relevant), selected values and lossless
saved source; separate example-bank checks specify expected and excluded
example IDs. Blocked cases must never enable Visualize. The candidate-selection
case demonstrates that addition and subtraction are both valid requests, but
only the latter is the reviewed writing; an equivalent Latin-digit candidate
does not earn exact-transcription credit. The practice prompt is not ground
truth. The example browser still offers related examples, not solutions to
arbitrary prose.

This is a synthetic downstream regression gate, not a measured OCR score,
training corpus, device test, or claim of arbitrary teacher-writing
understanding. No handwriting is collected or sent anywhere. For future
consented device measurements, keep separate counts for exact transcription,
correct worksheet/operands/result, related example retrieval, unsupported or
invalid input correctly blocked, and wrong-but-valid outcomes. Report
recognition failures separately from supported-model coverage.
