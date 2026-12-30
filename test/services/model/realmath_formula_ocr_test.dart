import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';
import 'package:swordnote/services/model/realmath_formula_ocr.dart';

class _CandidateRecognizer implements FormulaImageCandidateRecognizer {
  _CandidateRecognizer(this.candidate);

  final List<String>? candidate;
  bool called = false;
  bool closed = false;

  @override
  Future<List<String>?> recognize(List<List<InkSample>> strokes) async {
    called = true;
    return candidate;
  }

  @override
  Future<void> close() async {
    closed = true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('rasterizes nonempty vector ink into the model input shape', () async {
    const rasterizer = FormulaInkRasterizer();
    final result = await rasterizer.rasterize([
      const [InkSample(0, 0, 1), InkSample(30, 10, 2)],
      const [InkSample(40, 5, 3), InkSample(50, 15, 4)],
    ]);

    expect(result, isNotNull);
    expect(
      result,
      hasLength(FormulaInkRasterizer.width * FormulaInkRasterizer.height),
    );
    expect(result!.any((value) => value > 0), isTrue);
    expect(result.every((value) => value >= 0 && value <= 1), isTrue);
  });

  test('does not rasterize an empty or nonfinite capture', () async {
    const rasterizer = FormulaInkRasterizer();

    expect(await rasterizer.rasterize(const []), isNull);
    expect(
      await rasterizer.rasterize([
        const [InkSample(double.nan, 3, 1)],
      ]),
      isNull,
    );
  });

  test(
    'adds the offline image hypothesis as an editable math candidate',
    () async {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
      final model = _CandidateRecognizer(['12 + 3 = 15']);
      final service = ModelService(formulaOcr: model);

      final result = await service.recognizeMathSymbols(
        [
          [const InkSample(1, 1, 1), const InkSample(20, 1, 2)],
        ],
        writingWidth: 100,
        writingHeight: 60,
      );

      expect(model.called, isTrue);
      expect(result.text, '12 + 3 = 15');
      await service.unload();
      expect(model.closed, isTrue);
    },
  );

  test('keeps three ranked editable formula hypotheses', () async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
    final model = _CandidateRecognizer(['x = 2 + 3', 'x = 2 - 3', 'x = 2 + 5']);
    final service = ModelService(formulaOcr: model);

    final result = await service.recognizeMathSymbols(
      [
        [const InkSample(1, 1, 1), const InkSample(20, 1, 2)],
      ],
      writingWidth: 100,
      writingHeight: 60,
    );

    expect(result.text, 'x = 2 + 3');
    expect(result.alternatives, ['x = 2 - 3', 'x = 2 + 5']);
    await service.unload();
  });

  test(
    'keeps the local failure when the image recognizer is unavailable',
    () async {
      final previousPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
      final model = _CandidateRecognizer(null);
      final service = ModelService(formulaOcr: model);

      final result = await service.recognizeMathSymbols(
        [
          [const InkSample(1, 1, 1), const InkSample(20, 1, 2)],
        ],
        writingWidth: 100,
        writingHeight: 60,
      );

      expect(result.error, isNotNull);
    },
  );
}
