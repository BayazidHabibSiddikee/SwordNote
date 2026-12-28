import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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
  setUp(() => model = ModelService());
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
    expect(failed.error, contains('set up handwriting'));
    expect(calls.length, 1);
    expect(calls.single.arguments['task'], 'check');
    expect(await model.load(), true);
    expect(calls.last.arguments['task'], 'download');
    expect(calls.last.arguments['wifi'], true);
  });

  test('concurrent setup calls share the same Wi-Fi download', () async {
    final pending = Completer<String>();
    var downloads = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.arguments['task'] == 'download') {
        downloads++;
        expect(call.arguments['wifi'], true);
        return pending.future;
      }
      return false;
    });
    final first = model.load();
    final second = model.load();
    expect(identical(first, second), true);
    await Future<void>.delayed(Duration.zero);
    expect(downloads, 1);
    pending.complete('success');
    expect(await first, true);
    expect(await second, true);
  });

  test(
    'unsupported desktop native handwriting does not invoke the plugin',
    () async {
      final previous = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      final desktop = ModelService();
      var calls = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls++;
        throw StateError('Native ink plugin must not be invoked on desktop.');
      });
      try {
        expect(await desktop.isModelReady(), isFalse);
        expect(await desktop.load(), isFalse);
        final result = await desktop.recognizeContent(
          strokes,
          writingWidth: 100,
          writingHeight: 50,
        );
        expect(result.needsModelSetup, isFalse);
        expect(result.error, contains('Android and iOS'));
        expect(calls, 0);
      } finally {
        await desktop.unload();
        debugDefaultTargetPlatformOverride = previous;
      }
    },
  );

  test(
    'closing during the readiness check does not start a download',
    () async {
      final check = Completer<bool>();
      var downloads = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.arguments['task'] == 'check') return check.future;
        if (call.arguments['task'] == 'download') downloads++;
        return null;
      });
      final setup = model.load();
      await Future<void>.delayed(Duration.zero);
      await model.unload();
      check.complete(false);
      expect(await setup, isFalse);
      expect(downloads, 0);
    },
  );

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
