import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/core/platform/digital_ink_adapter.dart';
import 'package:swordnote/core/platform/text_image_ocr_adapter.dart';
import 'package:swordnote/services/model/model_service.dart';
import 'package:swordnote/services/model/models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('google_mlkit_digital_ink_recognizer');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const strokes = [
    [InkSample(2, 3, 100), InkSample(4, 5, 120)],
  ];
  late ModelService model;
  setUp(() => model = ModelService(textImageOcr: _UnavailableTextImageOcr()));
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'retains ranked exact alternatives from plugin, forwards stroke timestamps',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'vision#manageInkModels') return true;
        if (call.method == 'vision#startDigitalInkRecognizer')
          return [
            for (final candidate in [
              'F = rn g',
              'F = mg',
              'F = mg',
              '',
              'W = ½mv²',
              'y = x²',
              'PV = nRT',
              'extra',
            ])
              {'text': candidate, 'score': 0.0},
          ];
        return null;
      });
      final result = await model.recognizeContent(
        strokes,
        writingWidth: 100,
        writingHeight: 50,
      );
      expect(result.text, 'F = rn g');
      expect(result.alternatives, ['F = mg', 'W = ½mv²', 'y = x²', 'PV = nRT']);
      expect(result.error, isNull);
      expect(() => result.alternatives.add('oops'), throwsUnsupportedError);
      expect(calls.map((c) => c.method), [
        'vision#manageInkModels',
        'vision#startDigitalInkRecognizer',
      ]);
      expect(calls.first.arguments['task'], 'check');
      expect(calls.last.arguments['model'], 'en');
      expect(calls.last.arguments['ink']['strokes'][0]['points'][1], {
        'x': 4.0,
        'y': 5.0,
        't': 120,
      });
      expect(calls.last.arguments['context']['writingArea'], {
        'width': 100.0,
        'height': 50.0,
      });
      await model.unload();
    },
  );

  test('missing model is not downloaded during recognition; explicit setup uses Wi-Fi', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.arguments['task'] == 'download' ? 'success' : false;
    });
    final failed = await model.recognizeContent(
      strokes,
      writingWidth: 100,
      writingHeight: 50,
    );
    expect(failed.text, isEmpty);
    expect(failed.error, contains('not set up yet'));
    expect(calls.length, 1);
    expect(calls.single.arguments['task'], 'check');
    expect(await model.load(), true);
    expect(calls.last.arguments['task'], 'download');
    expect(calls.last.arguments['wifi'], true);
  });

  test('keeps image OCR candidate while asking for the stroke model setup', () async {
    final ink = _NotReadyDigitalInk();
    final image = _TextImageOcr('Image OCR candidate');
    final service = ModelService(digitalInk: ink, textImageOcr: image);

    final result = await service.recognizeContent(
      strokes,
      writingWidth: 100,
      writingHeight: 50,
    );

    expect(result.text, 'Image OCR candidate');
    expect(result.needsModelSetup, isTrue);
    expect(image.calls, 1);
    expect(ink.recognitionCalls, 0);
    await service.unload();
  });

  test('empty/oversize recognition and native failure are separate errors, not text', () async {
    final empty = RecognitionResult.fromCandidates([' ', 'x' * 12001]);
    expect(empty.text, isEmpty);
    expect(empty.error, isNotNull);
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'vision#manageInkModels') return true;
      throw PlatformException(code: 'failed');
    });
    final error = await model.recognizeContent(
      strokes,
      writingWidth: 100,
      writingHeight: 50,
    );
    expect(error.text, isEmpty);
    expect(error.error, contains('Try again'));
  });
}

class _NotReadyDigitalInk implements DigitalInkAdapter {
  int recognitionCalls = 0;

  @override
  bool get available => true;

  @override
  Future<void> close() async {}

  @override
  Future<bool> isModelReady() async => false;

  @override
  Future<bool> prepareModel() async => true;

  @override
  Future<List<String>> recognize(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    required String preContext,
  }) async {
    recognitionCalls++;
    return const [];
  }
}

class _TextImageOcr implements TextImageOcrAdapter {
  _TextImageOcr(this.text);

  final String text;
  int calls = 0;

  @override
  bool get available => true;

  @override
  Future<void> close() async {}

  @override
  Future<String?> recognize(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
  }) async {
    calls++;
    return text;
  }
}

class _UnavailableTextImageOcr implements TextImageOcrAdapter {
  @override
  bool get available => false;

  @override
  Future<void> close() async {}

  @override
  Future<String?> recognize(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
  }) async => null;
}
