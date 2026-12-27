import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/model/math_symbol_ocr.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';

import 'math_ocr_synthetic_fixtures.dart';
export 'math_ocr_synthetic_fixtures.dart';

void main() {
  test(
    'trained classifier decodes a drawn x and is translation/scale invariant',
    () {
      const ocr = MathSymbolOcr();
      final a = ocr.recognize(glyphX(), expanded: false);
      expect(a.error, isNull, reason: a.error);
      expect(a.text, 'x');
      final b = ocr.recognize(
        glyphX(x: 500, y: 200, scale: 11),
        expanded: false,
      );
      expect(b.text, 'x');
    },
  );

  test('learned glyph classifier and bounded equality layout decode a baseline equation', () {
    final result = const MathSymbolOcr().recognize(equation(), expanded: false);
    expect(result.error, isNull, reason: result.error);
    expect(result.text, 'x=2+3');
    expect(result.needsModelSetup, isFalse);
  });

  test('expanded mode returns explicit case and lookalike alternatives', () {
    final reading = const MathSymbolOcr().recognize(equation());
    expect(reading.error, isNull, reason: reading.error);
    expect([reading.text, ...reading.alternatives], contains('x=2+3'));
    expect([reading.text, ...reading.alternatives], contains('X=2+3'));
    expect(reading.alternatives.length, lessThanOrEqualTo(4));
    expect(
      reading.symbolAlternatives[0],
      contains(reading.text[0] == 'x' ? 'X' : 'x'),
    );
    expect(
      () => reading.symbolAlternatives[0]!.add('Q'),
      throwsUnsupportedError,
    );
    expect(() => reading.symbolAlternatives[1] = ['Q'], throwsUnsupportedError);
  });

  test(
    'expanded mode declines an ambiguous F=mg drawing instead of guessing',
    () {
      final result = const MathSymbolOcr().recognize(physicsEquation());
      expect(result.error, isNotNull);
      expect(result.text, isEmpty);
      expect(result.alternatives, isEmpty);
      expect(result.needsModelSetup, isFalse);
    },
  );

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
      expanded: false,
    );
    expect(result.text, 'x=2+3');
    expect(result.needsModelSetup, isFalse);
    final expanded = await service.recognizeMathSymbols(
      equation(),
      writingWidth: 100,
      writingHeight: 30,
      expanded: true,
    );
    expect(expanded.symbolAlternatives[0], isNotEmpty);
    final invalid = await service.recognizeMathSymbols(
      equation(),
      writingWidth: 0,
      writingHeight: 30,
    );
    expect(invalid.error, isNotNull);
  });
}
