import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/model/math_symbol_ocr.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';

List<InkSample> stroke(
  List<(double, double)> coords, {
  double x = 0,
  double y = 0,
  double scale = 1,
}) {
  return [
    for (var i = 0; i < coords.length; i++)
      InkSample(coords[i].$1 * scale + x, coords[i].$2 * scale + y, i * 12),
  ];
}

List<List<InkSample>> glyphX({double x = 0, double y = 0, double scale = 1}) =>
    [
      stroke([(0, 0), (5, 6), (9, 11)], x: x, y: y, scale: scale),
      stroke([(8, 0), (4, 6), (0, 11)], x: x, y: y, scale: scale),
    ];

List<List<InkSample>> equation() => [
  ...glyphX(),
  stroke([(0, 0), (5, 0), (10, 0)], x: 15, y: 3),
  stroke([(0, 0), (5, 0), (10, 0)], x: 15, y: 7),
  stroke([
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
  stroke([(0, 0), (4, 0), (8, 0)], x: 43, y: 6),
  stroke([(0, 0), (0, 5), (0, 10)], x: 47, y: 1),
  stroke([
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
  test(
    'trained classifier decodes a drawn x and is translation/scale invariant',
    () {
      const ocr = MathSymbolOcr();
      final a = ocr.recognize(glyphX());
      expect(a.error, isNull, reason: a.error);
      expect(a.text, 'x');
      final b = ocr.recognize(glyphX(x: 500, y: 200, scale: 11));
      expect(b.text, 'x');
    },
  );

  test('learned glyph classifier and bounded equality layout decode a baseline equation', () {
    final result = const MathSymbolOcr().recognize(equation());
    expect(result.error, isNull, reason: result.error);
    expect(result.text, 'x=2+3');
    expect(result.needsModelSetup, isFalse);
  });

  test(
    'refuses unsupported displaced superscript and excessive/invalid ink',
    () {
      const ocr = MathSymbolOcr();
      final superscript = [
        ...glyphX(y: 10),
        stroke(
          [
            (0, 2),
            (2, 0),
            (5, 0),
            (8, 2),
            (8, 4),
            (6, 6),
            (4, 8),
            (0, 12),
            (9, 12),
          ],
          x: 12,
          y: 0,
          scale: .5,
        ),
      ];
      expect(ocr.recognize(superscript).error, isNotNull);
      expect(ocr.recognize([]).error, isNotNull);
      expect(
        ocr.recognize([
          [const InkSample(double.nan, 0, 0)],
        ]).error,
        isNotNull,
      );
      expect(
        ocr.recognize([
          List.filled(MathSymbolOcr.maxPoints + 1, const InkSample(1, 1, 0)),
        ]).error,
        isNotNull,
      );
    },
  );

  test('public math recognition method uses local weights without native plugin or model download', () async {
    final service = ModelService();
    final result = await service.recognizeMathSymbols(
      equation(),
      writingWidth: 100,
      writingHeight: 30,
    );
    expect(result.text, 'x=2+3');
    expect(result.needsModelSetup, isFalse);
    final invalid = await service.recognizeMathSymbols(
      equation(),
      writingWidth: 0,
      writingHeight: 30,
    );
    expect(invalid.error, isNotNull);
  });
}
