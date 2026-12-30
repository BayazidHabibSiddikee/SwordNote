import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart';

import 'platform_capabilities.dart';
import '../../services/model/models.dart';

/// Platform boundary for timestamped handwriting recognition.
///
/// The ML Kit implementation is created only on Android and iOS. Its model
/// must be installed once before recognition; calls after setup are local.
abstract interface class DigitalInkAdapter {
  bool get available;

  Future<bool> isModelReady();

  Future<bool> prepareModel();

  Future<List<String>> recognize(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    required String preContext,
  });

  Future<void> close();
}

class DigitalInkAdapterFactory {
  const DigitalInkAdapterFactory._();

  static DigitalInkAdapter create({
    required String languageCode,
    required PlatformCapabilities capabilities,
  }) => capabilities.nativeDigitalInk
      ? MlKitDigitalInkAdapter(languageCode: languageCode)
      : const UnavailableDigitalInkAdapter();
}

/// Honest capability fallback for web and desktop platforms.
class UnavailableDigitalInkAdapter implements DigitalInkAdapter {
  const UnavailableDigitalInkAdapter();

  @override
  bool get available => false;

  @override
  Future<bool> isModelReady() async => false;

  @override
  Future<bool> prepareModel() async => false;

  @override
  Future<List<String>> recognize(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    required String preContext,
  }) => Future.error(UnsupportedError('Digital Ink is unavailable here.'));

  @override
  Future<void> close() async {}
}

/// Google's on-device Digital Ink recognizer for Android and iOS.
class MlKitDigitalInkAdapter implements DigitalInkAdapter {
  MlKitDigitalInkAdapter({required String languageCode})
    : _languageCode = languageCode,
      _modelManager = DigitalInkRecognizerModelManager(),
      _recognizer = DigitalInkRecognizer(languageCode: languageCode);

  final String _languageCode;
  final DigitalInkRecognizerModelManager _modelManager;
  final DigitalInkRecognizer _recognizer;

  @override
  bool get available => true;

  @override
  Future<bool> isModelReady() => _modelManager.isModelDownloaded(_languageCode);

  @override
  Future<bool> prepareModel() =>
      _modelManager.downloadModel(_languageCode, isWifiRequired: true);

  @override
  Future<List<String>> recognize(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    required String preContext,
  }) async {
    final ink = Ink();
    ink.strokes = strokes
        .where((stroke) => stroke.isNotEmpty)
        .map((samples) {
          final stroke = Stroke();
          stroke.points = samples
              .map(
                (sample) =>
                    StrokePoint(x: sample.x, y: sample.y, t: sample.timestamp),
              )
              .toList(growable: false);
          return stroke;
        })
        .toList(growable: false);

    final context = DigitalInkRecognitionContext(
      preContext: preContext,
      writingArea: WritingArea(width: writingWidth, height: writingHeight),
    );
    final candidates = await _recognizer.recognize(ink, context: context);
    return candidates.map((candidate) => candidate.text).toList();
  }

  @override
  Future<void> close() => _recognizer.close();
}
