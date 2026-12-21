import 'package:flutter/foundation.dart';
import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart';
import 'models.dart';

/// Offline handwriting recognition backed by Google's Digital Ink model.
///
/// ML Kit downloads the English language model on first use. Recognition then
/// runs locally from the original timestamped pen strokes.
class ModelService {
  static const _languageCode = 'en';

  final DigitalInkRecognizerModelManager _modelManager =
      DigitalInkRecognizerModelManager();
  final DigitalInkRecognizer _recognizer =
      DigitalInkRecognizer(languageCode: _languageCode);

  bool _closed = false;
  String? _errorMessage;

  String? get errorMessage => _errorMessage;

  Future<bool> isModelReady() async {
    if (_closed) return false;
    try {
      return await _modelManager.isModelDownloaded(_languageCode);
    } catch (error) {
      _errorMessage = 'Could not check handwriting model: $error';
      return false;
    }
  }

  /// Ensure the free English model is available, downloading it when needed.
  Future<bool> load() async {
    if (_closed) {
      _errorMessage = 'Handwriting recognizer is closed.';
      return false;
    }
    _errorMessage = null;
    try {
      if (await _modelManager.isModelDownloaded(_languageCode)) return true;
      final downloaded = await _modelManager.downloadModel(
        _languageCode,
        isWifiRequired: false,
      );
      if (!downloaded) {
        _errorMessage = 'Could not download the English handwriting model.';
      }
      return downloaded;
    } catch (error) {
      _errorMessage = 'Could not prepare handwriting recognition: $error';
      return false;
    }
  }

  Future<RecognitionResult> recognizeContent(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    String preContext = '',
  }) async {
    if (_closed) {
      return const RecognitionResult(text: 'Handwriting recognizer is closed.');
    }
    if (strokes.isEmpty || strokes.every((stroke) => stroke.isEmpty)) {
      return const RecognitionResult(text: 'Write something before analyzing.');
    }

    try {
      if (!await load()) {
        return RecognitionResult(
          text: _errorMessage ?? 'Handwriting model is unavailable.',
        );
      }

      final ink = Ink();
      ink.strokes = strokes
          .where((stroke) => stroke.isNotEmpty)
          .map((samples) {
            final stroke = Stroke();
            stroke.points = samples
                .map((sample) => StrokePoint(
                      x: sample.x,
                      y: sample.y,
                      t: sample.timestamp,
                    ))
                .toList(growable: false);
            return stroke;
          })
          .toList(growable: false);

      final context = DigitalInkRecognitionContext(
        preContext: preContext,
        writingArea: WritingArea(width: writingWidth, height: writingHeight),
      );
      final candidates = await _recognizer.recognize(ink, context: context);
      if (candidates.isEmpty) {
        return const RecognitionResult(text: 'No handwriting was recognized.');
      }
      return RecognitionResult(text: candidates.first.text);
    } catch (error, stackTrace) {
      debugPrint('Digital Ink recognition failed: $error\n$stackTrace');
      _errorMessage = 'Handwriting recognition failed: $error';
      return RecognitionResult(text: _errorMessage!);
    }
  }

  Future<void> unload() async {
    if (_closed) return;
    _closed = true;
    await _recognizer.close();
  }
}
