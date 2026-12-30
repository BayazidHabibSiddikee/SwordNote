import 'package:flutter/foundation.dart';
import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart';

import '../../core/platform/platform_capabilities.dart';
import 'math_symbol_ocr.dart';
import 'models.dart';
import 'realmath_formula_ocr.dart';

/// Offline handwriting recognition backed by Google's Digital Ink model.
///
/// English is the default; a separate explicit benchmark can use Bangla.
/// Model setup uses Wi-Fi; recognition runs locally on timestamped strokes.
class ModelService {
  ModelService({
    String languageCode = 'en',
    FormulaImageCandidateRecognizer? formulaOcr,
  }) : _languageCode = _validatedLanguage(languageCode),
       _formulaOcr = formulaOcr ?? RealMathFormulaOcr() {
    if (supportsNativeHandwriting) {
      _modelManager = DigitalInkRecognizerModelManager();
      _recognizer = DigitalInkRecognizer(languageCode: _languageCode);
    }
  }

  static bool get supportsNativeHandwriting =>
      PlatformCapabilities.current().nativeDigitalInk;

  DigitalInkRecognizerModelManager? _modelManager;
  DigitalInkRecognizer? _recognizer;

  static String _validatedLanguage(String code) {
    if (code != 'en' && code != 'bn') {
      throw ArgumentError.value(code, 'languageCode', 'Unsupported ink model');
    }
    return code;
  }

  final String _languageCode;
  final FormulaImageCandidateRecognizer _formulaOcr;

  bool _closed = false;
  String? _errorMessage;

  String? get errorMessage => _errorMessage;

  Future<bool> isModelReady() async {
    if (_closed) return false;
    if (!supportsNativeHandwriting) {
      _errorMessage = PlatformCapabilities.current().handwritingFallback;
      return false;
    }
    try {
      return await _modelManager!.isModelDownloaded(_languageCode);
    } catch (error) {
      _errorMessage = 'Could not check handwriting model: $error';
      return false;
    }
  }

  /// Ensure the selected free language model is available, downloading it when needed.
  Future<bool> load() async {
    if (_closed) {
      _errorMessage = 'Handwriting recognizer is closed.';
      return false;
    }
    if (!supportsNativeHandwriting) {
      _errorMessage = PlatformCapabilities.current().handwritingFallback;
      return false;
    }
    _errorMessage = null;
    try {
      if (await _modelManager!.isModelDownloaded(_languageCode)) return true;
      final downloaded = await _modelManager!.downloadModel(
        _languageCode,
        isWifiRequired: true,
      );
      if (!downloaded) {
        _errorMessage =
            'Could not download the $_languageCode handwriting model.';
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
      return const RecognitionResult.failure(
        'Handwriting recognizer is closed.',
      );
    }
    if (strokes.isEmpty || strokes.every((stroke) => stroke.isEmpty)) {
      return const RecognitionResult.failure(
        'Write something before analyzing.',
      );
    }
    if (!supportsNativeHandwriting) {
      return RecognitionResult.failure(
        PlatformCapabilities.current().handwritingFallback,
      );
    }

    try {
      // Automatic ink analysis must not start a network download. Settings
      // provides an explicit one-time setup action instead.
      if (!await isModelReady()) {
        return const RecognitionResult.failure(
          'Handwriting model unavailable. Please set up handwriting on Wi-Fi once; your ink stays here.',
          needsModelSetup: true,
        );
      }

      final ink = Ink();
      ink.strokes = strokes
          .where((stroke) => stroke.isNotEmpty)
          .map((samples) {
            final stroke = Stroke();
            stroke.points = samples
                .map(
                  (sample) => StrokePoint(
                    x: sample.x,
                    y: sample.y,
                    t: sample.timestamp,
                  ),
                )
                .toList(growable: false);
            return stroke;
          })
          .toList(growable: false);

      final context = DigitalInkRecognitionContext(
        preContext: preContext,
        writingArea: WritingArea(width: writingWidth, height: writingHeight),
      );
      final candidates = await _recognizer!.recognize(ink, context: context);
      return RecognitionResult.fromCandidates(
        candidates.map((candidate) => candidate.text),
      );
    } catch (error, stackTrace) {
      debugPrint('Digital Ink recognition failed: $error\n$stackTrace');
      _errorMessage = 'Handwriting recognition failed: $error';
      return const RecognitionResult.failure(
        'Handwriting recognition failed. Try again or enter the text manually.',
      );
    }
  }

  /// Explicit, lightweight maths OCR. Never used for full-page notes or
  /// automatic prose recognition, and needs no separately downloaded model.
  Future<RecognitionResult> recognizeMathSymbols(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
    bool expanded = true,
  }) async {
    if (_closed) {
      return const RecognitionResult.failure(
        'Handwriting recognizer is closed.',
      );
    }
    if (!writingWidth.isFinite ||
        !writingHeight.isFinite ||
        writingWidth <= 0 ||
        writingHeight <= 0) {
      return const RecognitionResult.failure(
        'Select a valid handwriting region.',
      );
    }
    // Keep the bounded classifier first. ML Kit is supplementary on Android/
    // iOS, and the bundled RealMath image model is a review-only candidate on
    // all targets. None of these paths replaces the source strokes.
    final local = await compute(_recognizeMathSymbols, (
      strokes: strokes,
      expanded: expanded,
    ));
    RecognitionResult? native;
    if (supportsNativeHandwriting) {
      final result = await recognizeContent(
        strokes,
        writingWidth: writingWidth,
        writingHeight: writingHeight,
      );
      if (result.error == null) native = result;
    }
    List<String> imageCandidates = const [];
    try {
      imageCandidates = await _formulaOcr.recognize(strokes) ?? const [];
    } catch (error) {
      debugPrint('Experimental formula OCR unavailable: $error');
    }
    return RecognitionResult.fromCandidates([
      if (local.error == null) local.text,
      ?native?.text,
      ...imageCandidates,
      if (local.error == null) ...local.alternatives,
      ...?native?.alternatives,
    ]);
  }

  Future<void> unload() async {
    if (_closed) return;
    _closed = true;
    await _recognizer?.close();
    await _formulaOcr.close();
  }
}

RecognitionResult _recognizeMathSymbols(
  ({List<List<InkSample>> strokes, bool expanded}) request,
) => const MathSymbolOcr().recognize(
  request.strokes,
  expanded: request.expanded,
);
