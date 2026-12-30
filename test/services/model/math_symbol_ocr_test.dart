import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/model/math_symbol_ocr.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';
import 'package:swordnote/services/model/realmath_formula_ocr.dart';

class _NoFormulaOcr implements FormulaImageCandidateRecognizer {
  @override
  Future<List<String>?> recognize(List<List<InkSample>> strokes) async => null;

  @override
  Future<void> close() async {}
}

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

List<List<InkSample>> physicsEquation() => [
  stroke([(0, 0), (0, 6), (0, 13)]),
  stroke([(0, 0), (5, 0), (9, 0)]),
  stroke([(0, 6), (4, 6), (7, 6)]),
  stroke([(0, 0), (5, 0), (10, 0)], x: 15, y: 3),
  stroke([(0, 0), (5, 0), (10, 0)], x: 15, y: 7),
  stroke(
    [
      (0, 0),
      (0, 9),
      (0, 0),
      (2, 0),
      (4, 2),
      (4, 9),
      (4, 2),
      (6, 0),
      (8, 1),
      (9, 3),
      (9, 9),
    ],
    x: 31,
    y: 2,
  ),
  stroke(
    [
      (8, 0),
      (6, 0),
      (3, 1),
      (1, 3),
      (1, 6),
      (3, 8),
      (6, 8),
      (8, 6),
      (8, 0),
      (8, 9),
      (7, 13),
      (4, 14),
      (1, 12),
    ],
    x: 45,
    y: 1,
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  test(
    'local math recognition stays available without native model setup',
    () async {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
      final service = ModelService(formulaOcr: _NoFormulaOcr());
      addTearDown(service.unload);
      final result = await service.recognizeMathSymbols(
        equation(),
        writingWidth: 100,
        writingHeight: 30,
        expanded: false,
      );
      expect(result.text, 'x=2+3');
      expect(result.needsModelSetup, isFalse);
      final invalid = await service.recognizeMathSymbols(
        equation(),
        writingWidth: 0,
        writingHeight: 30,
      );
      expect(invalid.error, isNotNull);
    },
  );

  test(
    'downloaded Android ML Kit model adds a reviewable math candidate',
    () async {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
      const channel = MethodChannel('google_mlkit_digital_ink_recognizer');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'vision#manageInkModels') return true;
        if (call.method == 'vision#closeDigitalInkRecognizer') return null;
        if (call.method == 'vision#startDigitalInkRecognizer') {
          return [
            {'text': 'X=2+3', 'score': 0.0},
          ];
        }
        return null;
      });

      final service = ModelService(formulaOcr: _NoFormulaOcr());
      final result = await service.recognizeMathSymbols(
        equation(),
        writingWidth: 100,
        writingHeight: 30,
        expanded: false,
      );

      expect(result.text, 'x=2+3');
      expect(result.alternatives, contains('X=2+3'));
      await service.unload();
    },
  );
}
