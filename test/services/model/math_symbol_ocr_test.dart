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

  test('dense stylus samples preserve a recognizable equation', () {
    final original = equation();
    final dense = [
      for (final stroke in original)
        [
          for (var i = 1; i < stroke.length; i++)
            for (var j = 0; j < 240; j++)
              InkSample(
                stroke[i - 1].x + (stroke[i].x - stroke[i - 1].x) * j / 240,
                stroke[i - 1].y + (stroke[i].y - stroke[i - 1].y) * j / 240,
                i * 240 + j,
              ),
          stroke.last,
        ],
    ];
    final pointCount = dense.fold<int>(0, (n, stroke) => n + stroke.length);
    expect(pointCount, greaterThan(MathSymbolOcr.maxPoints));
    for (final expanded in [false, true]) {
      final baseline = const MathSymbolOcr().recognize(
        original,
        expanded: expanded,
      );
      final result = const MathSymbolOcr().recognize(dense, expanded: expanded);
      expect(result.error, isNull);
      expect(result.text, baseline.text);
      expect(result.alternatives, baseline.alternatives);
    }
    expect(dense.fold<int>(0, (n, stroke) => n + stroke.length), pointCount);
  });

  test('raw input ceiling still rejects unreasonable ink', () {
    final excessive = [
      List.filled(MathSymbolOcr.maxRawPoints + 1, const InkSample(1, 1, 0)),
    ];
    expect(const MathSymbolOcr().recognize(excessive).error, isNotNull);
  });

  test(
    'partial draft recovers readable symbols without guessing the unknown',
    () {
      final strict = const MathSymbolOcr().recognize(physicsEquation());
      expect(strict.error, isNotNull);
      final draft = const MathSymbolOcr().recognize(
        physicsEquation(),
        allowPartial: true,
      );
      expect(draft.text, 'F=m□');
      expect(draft.error, isNull);
      expect(draft.symbolAlternatives[0], contains('f'));
      expect(draft.symbolAlternatives[2], contains('M'));
      expect(
        const MathSymbolOcr().recognize(const [], allowPartial: true).error,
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
