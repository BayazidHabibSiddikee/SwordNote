import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/model/math_symbol_ocr.dart';
import 'package:swordnote/services/model/models.dart';

import 'math_ocr_synthetic_fixtures.dart' as f;

List<InkSample> move(List<InkSample> s, double x, double y, double scale) => [
  for (final p in s) InkSample(p.x * scale + x, p.y * scale + y, p.timestamp),
];
List<List<InkSample>> decimal({
  bool ambiguous = false,
  double dotY = 11,
  double dotX = 41,
}) {
  final e = f.equation();
  return [
    ...e.take(4),
    if (ambiguous) e[4] else move(e[7], -26, 0, 1),
    [InkSample(dotX, dotY, 0)],
    move(e[7], -11, 0, 1),
  ];
}

List<List<InkSample>> power({
  bool ambiguous = false,
  double raisedX = 12,
  double raisedY = 3,
}) {
  final e = f.equation();
  return [
    ...f.glyphX(y: 10),
    if (ambiguous)
      move(e[4], raisedX - 30 * .55, raisedY, .55)
    else
      move(e[7], raisedX - 56 * .5, raisedY, .5),
    move(e[2], 10, 10, 1),
    move(e[3], 10, 10, 1),
    move(e[7], -17, 10, 1),
  ];
}

void main() {
  const ocr = MathSymbolOcr();
  test('a compact decimal mark between confident digits is not discarded', () {
    final r = ocr.recognize(decimal());
    expect(r.error, isNull);
    expect([r.text, ...r.alternatives], contains('x=3.3'));
    expect(r.symbolAlternatives[0], contains('x'));
  });
  test(
    'uncertain numeral beside decimal remains an explicit unfilled symbol',
    () {
      final strict = ocr.recognize(decimal(ambiguous: true));
      expect(strict.error, isNotNull);
      final r = ocr.recognize(decimal(ambiguous: true), allowPartial: true);
      expect(r.text, 'X=□.3');
      expect(r.symbolAlternatives[2], containsAll(['2', 'Z', 'z']));
    },
  );
  test(
    'raised single numeral is preserved as an exponent, not baseline ink',
    () {
      final r = ocr.recognize(power());
      expect(r.error, isNull);
      expect([r.text, ...r.alternatives], contains('x^3=3'));
    },
  );
  test(
    'uncertain raised 2 retains exact alternatives for explicit correction',
    () {
      expect(ocr.recognize(power(ambiguous: true)).error, isNotNull);
      final draft = ocr.recognize(power(ambiguous: true), allowPartial: true);
      expect(draft.text, 'X^□=3');
      expect(draft.symbolAlternatives[2], contains('2'));
      expect(draft.symbolAlternatives[2], contains('Z'));
    },
  );
  test('midline dot, displaced dot and detached upper row do not become decimals or exponents', () {
    for (final sample in [
      decimal(dotY: 6),
      decimal(dotY: 20),
      decimal(dotX: 43, dotY: 0),
      power(
        raisedX: 19,
        raisedY: 0,
      ), // overlaps or detached rather than valid superscript
      power(raisedY: -18),
    ]) {
      final r = ocr.recognize(sample, allowPartial: true);
      expect(
        r.error,
        isNotNull,
        reason: 'must decline rather than invent layout: ${r.text}',
      );
    }
  });
  test('right-hand exponent is preserved without implying multiplication', () {
    final e = f.equation();
    final r = ocr.recognize([
      ...e.take(4),
      move(e[7], -26, 0, 1),
      move(e[7], 42 - 56 * .5, -7, .5),
    ]);
    expect(r.error, isNull, reason: r.error);
    expect([r.text, ...r.alternatives], contains('x=3^3'));
  });
}
