import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/model/math_symbol_ocr.dart';
import 'package:swordnote/services/model/models.dart';

import 'math_ocr_synthetic_fixtures.dart' as f;

List<List<InkSample>> shifted(Set<int> indices, double shift) {
  final original = f.equation();
  return [
    for (var i = 0; i < original.length; i++)
      [
        for (final p in original[i])
          InkSample(p.x + (indices.contains(i) ? shift : 0), p.y, p.timestamp),
      ],
  ];
}

void main() {
  const ocr = MathSymbolOcr();
  test(
    'close but non-touching plus is not swallowed into the preceding number',
    () {
      for (final offset in [-4.3, -4.5, -5.0]) {
        final result = ocr.recognize(shifted({5, 6}, offset));
        expect(result.error, isNull, reason: 'offset $offset');
        expect([result.text, ...result.alternatives], contains('x=2+3'));
        expect(result.text, contains('+'));
        expect(result.requiresLayoutReview, isFalse);
      }
    },
  );
  test(
    'nearby equals bars remain a distinct symbol even when projections overlap',
    () {
      for (final offset in [-6.0, -6.3, -6.5, -7.0]) {
        final result = ocr.recognize(shifted({2, 3}, offset));
        expect(result.error, isNull, reason: 'offset $offset');
        expect([result.text, ...result.alternatives], contains('x=2+3'));
        expect(result.text, contains('='));
      }
    },
  );
  test(
    'touching marks that hide a plus are review-only, never a guessed equation',
    () {
      for (final offset in [-5.5, -6.0, -7.0]) {
        final ink = shifted({5, 6}, offset);
        final strict = ocr.recognize(ink);
        expect(strict.error, isNotNull);
        expect(strict.requiresLayoutReview, isTrue);
        final draft = ocr.recognize(ink, allowPartial: true);
        expect(draft.error, isNull);
        expect(draft.text, contains('□'));
        expect(draft.requiresLayoutReview, isTrue);
        expect(draft.alternatives, isEmpty);
      }
    },
  );
  test('crossed x and valid equals are not fragmented by the retry', () {
    final x = ocr.recognize(f.glyphX(), expanded: false);
    expect(x.text, 'x');
    final result = ocr.recognize(f.equation());
    expect([result.text, ...result.alternatives], contains('x=2+3'));
    expect(result.requiresLayoutReview, isFalse);
  });
  test('larger overlap that cannot be partitioned does not invent equals', () {
    for (final offset in [-7.5, -8.0]) {
      final result = ocr.recognize(shifted({2, 3}, offset));
      expect(result.error, isNotNull);
    }
  });
}
