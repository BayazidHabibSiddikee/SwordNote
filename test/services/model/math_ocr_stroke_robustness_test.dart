import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/model/math_symbol_ocr.dart';
import 'package:swordnote/services/model/models.dart';

import '../../../tools/benchmark_math_ocr_strokes.dart' show transform;
import 'math_ocr_synthetic_fixtures.dart' as f;

List<List<InkSample>> secondEquation() => [
  f.stroke([(0, 0), (3, 4), (6, 7)]),
  f.stroke([(9, 0), (7, 5), (5, 10), (2, 13)], y: 0),
  f.stroke([(0, 0), (5, 0), (10, 0)], x: 15, y: 3),
  f.stroke([(0, 0), (5, 0), (10, 0)], x: 15, y: 7),
  f.stroke([
    (0, 2),
    (2, 0),
    (5, 0),
    (8, 2),
    (8, 4),
    (6, 6),
    (4, 8),
    (0, 12),
    (9, 12),
  ], x: 30),
  f.stroke([(0, 0), (4, 0), (8, 0)], x: 43, y: 6),
  f.stroke([
    (0, 1),
    (4, 0),
    (8, 2),
    (6, 5),
    (3, 6),
    (7, 7),
    (9, 9),
    (7, 12),
    (3, 13),
    (0, 12),
  ], x: 56),
];

void main() {
  const ocr = MathSymbolOcr();

  test('Basic local OCR recovers a coherent tilted handwritten equation', () {
    for (final slope in [-.20, -.16, .16, .20]) {
      final ink = transform(f.equation(), slope: slope);
      final original = ink
          .map((s) => s.map((p) => (p.x, p.y, p.timestamp)).toList())
          .toList();
      final out = ocr.recognize(ink, expanded: false);
      expect(out.error, isNull, reason: 'slope $slope: ${out.error}');
      expect(out.text, 'x=2+3', reason: 'slope $slope');
      expect(
        ink.map((s) => s.map((p) => (p.x, p.y, p.timestamp)).toList()).toList(),
        original,
      );
    }
  });

  test('tilted second equation uses the same geometry correction', () {
    final sample = secondEquation();
    final flat = ocr.recognize(sample, expanded: false);
    expect(flat.error, isNull, reason: flat.error);
    expect(flat.text, 'y=2-3');
    for (final slope in [-.16, .16]) {
      final out = ocr.recognize(
        transform(sample, slope: slope),
        expanded: false,
      );
      expect(out.error, isNull, reason: out.error);
      expect(out.text, 'y=2-3');
    }
  });

  test('does not flatten superscripts, two rows or steep diagonal writing', () {
    final a = f.equation();
    final shifted = [
      ...a.take(a.length - 1),
      [
        for (final p in a.last)
          InkSample(56 + (p.x - 56) * .55, p.y * .55 - 11, p.timestamp),
      ],
    ];
    final multiline = [
      ...a.take(a.length - 3),
      for (final line in a.skip(a.length - 3))
        [for (final p in line) InkSample(p.x, p.y + 24, p.timestamp)],
    ];
    expect(ocr.recognize(shifted, expanded: false).error, isNotNull);
    expect(ocr.recognize(multiline, expanded: false).error, isNotNull);
    expect(
      ocr.recognize(transform(a, slope: .5), expanded: false).error,
      isNotNull,
    );
  });

  test('expanded mode does not promote a declined sloped result', () {
    expect(ocr.recognize(transform(f.equation(), slope: .2)).error, isNotNull);
    expect(ocr.recognize(f.physicsEquation()).error, isNotNull);
  });
}
