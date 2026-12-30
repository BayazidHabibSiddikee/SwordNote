import 'package:flutter/foundation.dart';

import '../../core/platform/digital_ink_adapter.dart';
import '../../core/platform/platform_capabilities.dart';
import '../../core/platform/text_image_ocr_adapter.dart';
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
    DigitalInkAdapter? digitalInk,
    TextImageOcrAdapter? textImageOcr,
  }) : _languageCode = _validatedLanguage(languageCode),
       _formulaOcr = formulaOcr ?? RealMathFormulaOcr(),
       _digitalInk =
           digitalInk ??
           DigitalInkAdapterFactory.create(
             languageCode: _validatedLanguage(languageCode),
             capabilities: PlatformCapabilities.current(),
           ),
       _textImageOcr = textImageOcr ?? TextImageOcrAdapterFactory.create();

  static bool get supportsNativeHandwriting =>
      PlatformCapabilities.current().nativeDigitalInk;

  static String _validatedLanguage(String code) {
    if (code != 'en' && code != 'bn') {
      throw ArgumentError.value(code, 'languageCode', 'Unsupported ink model');
    }
    return code;
  }

  final String _languageCode;
  final FormulaImageCandidateRecognizer _formulaOcr;
  final DigitalInkAdapter _digitalInk;
  final TextImageOcrAdapter _textImageOcr;

  bool _closed = false;
  String? _errorMessage;

  String? get errorMessage => _errorMessage;

  Future<bool> isModelReady() async {
    if (_closed) return false;
    if (!_digitalInk.available) {
      _errorMessage = PlatformCapabilities.current().handwritingFallback;
      return false;
    }
    try {
      return await _digitalInk.isModelReady();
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
    if (!_digitalInk.available) {
      _errorMessage = PlatformCapabilities.current().handwritingFallback;
      return false;
    }
    _errorMessage = null;
    try {
      if (await _digitalInk.isModelReady()) return true;
      final downloaded = await _digitalInk.prepareModel();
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
    String? digitalInkText;
    List<String> digitalInkAlternatives = const [];
    String? recognitionError;
    var needsModelSetup = false;
    try {
      // Automatic ink analysis must not start a network download. Settings
      // provides an explicit one-time setup action instead.
      if (_digitalInk.available) {
        final modelReady = await isModelReady();
        needsModelSetup = !modelReady;
        if (modelReady) {
          final result = await _digitalInk.recognize(
            strokes,
            writingWidth: writingWidth,
            writingHeight: writingHeight,
            preContext: preContext,
          );
          if (result.isNotEmpty) {
            digitalInkText = result.first;
            digitalInkAlternatives = result.skip(1).toList(growable: false);
          }
        }
      }
    } catch (error, stackTrace) {
      debugPrint('Digital Ink recognition failed: $error\n$stackTrace');
      _errorMessage = 'Handwriting recognition failed: $error';
      recognitionError = 'Handwriting recognition failed. Try again.';
    }

    String? imageText;
    if (_languageCode == 'en' && _textImageOcr.available) {
      try {
        imageText = await _textImageOcr.recognize(
          strokes,
          writingWidth: writingWidth,
          writingHeight: writingHeight,
        );
      } catch (error) {
        debugPrint('ML Kit image text OCR failed: $error');
      }
    }
    final candidates = RecognitionResult.fromCandidates([
      ?digitalInkText,
      ?imageText,
      ...digitalInkAlternatives,
    ], needsModelSetup: needsModelSetup);
    if (candidates.error == null) return candidates;
    if (needsModelSetup) {
      final message = imageText == null
          ? 'Google handwriting model is not set up yet. Connect once over Wi-Fi to download it.'
          : 'Google handwriting model is not set up yet. Connect once over Wi-Fi to download it, or review the ML Kit text OCR candidate.';
      return RecognitionResult.failure(
        message,
        needsModelSetup: true,
      );
    }
    if (recognitionError != null) {
      return RecognitionResult.failure(recognitionError);
    }
    return RecognitionResult.failure(
      PlatformCapabilities.current().handwritingFallback,
    );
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
    // Preserve Google Digital Ink's stroke-aware ranking first, then add
    // image-based Google OCR as an independent editable hypothesis. The local
    // symbol and formula models remain fallbacks and never replace source ink.
    final local = await compute(_recognizeMathSymbols, (
      strokes: strokes,
      expanded: expanded,
    ));
    List<String> nativeCandidates = const [];
    if (_digitalInk.available) {
      try {
        if (await isModelReady()) {
          nativeCandidates = await _digitalInk.recognize(
            strokes,
            writingWidth: writingWidth,
            writingHeight: writingHeight,
            preContext: '',
          );
        }
      } catch (error) {
        debugPrint('Digital Ink math recognition failed: $error');
      }
    }
    String? textOcr;
    if (_languageCode == 'en' && _textImageOcr.available) {
      try {
        textOcr = await _textImageOcr.recognize(
          strokes,
          writingWidth: writingWidth,
          writingHeight: writingHeight,
        );
      } catch (error) {
        debugPrint('ML Kit image text OCR unavailable: $error');
      }
    }
    List<String> imageCandidates = const [];
    try {
      imageCandidates = await _formulaOcr.recognize(strokes) ?? const [];
    } catch (error) {
      debugPrint('Experimental formula OCR unavailable: $error');
    }
    return RecognitionResult.fromCandidates([
      ...nativeCandidates,
      ?textOcr,
      if (local.error == null) local.text,
      ...imageCandidates,
      if (local.error == null) ...local.alternatives,
    ]);
  }

  Future<void> unload() async {
    if (_closed) return;
    _closed = true;
    await _digitalInk.close();
    await _textImageOcr.close();
    await _formulaOcr.close();
  }
}

RecognitionResult _recognizeMathSymbols(
  ({List<List<InkSample>> strokes, bool expanded}) request,
) => const MathSymbolOcr().recognize(
  request.strokes,
  expanded: request.expanded,
);
