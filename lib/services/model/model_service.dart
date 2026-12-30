import 'package:flutter/foundation.dart';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../core/platform/digital_ink_adapter.dart';
import '../../core/platform/platform_capabilities.dart';
import '../../core/platform/text_image_ocr_adapter.dart';
import 'math_symbol_ocr.dart';
import 'models.dart';
import 'realmath_formula_ocr.dart';

const _maxDigitalInkLinesPerRequest = 12;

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

  bool get supportsPageImageOcr => !_closed && _textImageOcr.available;

  /// Whether this host can run Google's local image-text recognizer.
  /// This path is separate from timestamped Digital Ink and does not parse
  /// mathematical layout.
  bool get supportsImageTextOcr =>
      !_closed && _languageCode == 'en' && _textImageOcr.available;

  /// Run image-text recognition alone so students can inspect Google's OCR
  /// hypothesis independently from stroke-aware handwriting candidates.
  Future<RecognitionResult> recognizeImageText(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
  }) async {
    if (_closed) {
      return const RecognitionResult.failure('Text recognizer is closed.');
    }
    if (strokes.isEmpty || strokes.every((stroke) => stroke.isEmpty)) {
      return const RecognitionResult.failure(
        'Write something before running Google OCR.',
      );
    }
    if (!supportsImageTextOcr) {
      return const RecognitionResult.failure(
        'Google image-text OCR is available for English on Android and iOS.',
      );
    }
    try {
      final text = await _textImageOcr.recognize(
        strokes,
        writingWidth: writingWidth,
        writingHeight: writingHeight,
      );
      if (text == null || text.trim().isEmpty) {
        return const RecognitionResult.failure(
          'Google OCR did not find readable text. Try a clearer or smaller selection.',
        );
      }
      return RecognitionResult.fromCandidates(
        [text],
        source: 'Google ML Kit Text Recognition',
      );
    } catch (error) {
      debugPrint('Google image-text OCR failed: $error');
      return const RecognitionResult.failure(
        'Google image-text OCR failed. Try a clearer or smaller selection.',
      );
    }
  }

  /// Return an editable OCR hypothesis for a rendered PDF page image.
  /// This does not create a saved text source or claim handwriting accuracy.
  Future<String?> recognizePageImage(Uint8List encodedImage) async {
    if (!supportsPageImageOcr || _textImageOcr is! PageImageOcrAdapter) {
      return null;
    }
    return (_textImageOcr as PageImageOcrAdapter).recognizePageImage(
      encodedImage,
    );
  }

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
          final lines = _captureInkLines(strokes, writingHeight);
          String? lineCandidate;
          if (lines.length > 1 &&
              lines.length <= _maxDigitalInkLinesPerRequest) {
            final recognizedLines = <String>[];
            var lineContext = preContext;
            for (final line in lines) {
              try {
                final result = await _digitalInk.recognize(
                  line.strokes,
                  writingWidth: line.width,
                  writingHeight: line.height,
                  preContext: _lastRecognitionContext(lineContext),
                );
                if (result.isEmpty || result.first.trim().isEmpty) break;
                recognizedLines.add(result.first.trim());
                lineContext = '$lineContext${result.first.trim()} ';
              } catch (error) {
                debugPrint('Digital Ink line recognition failed: $error');
                break;
              }
            }
            if (recognizedLines.length == lines.length) {
              lineCandidate = recognizedLines.join('\n');
            }
          }
          try {
            final wholeRegion = await _digitalInk.recognize(
              strokes,
              writingWidth: writingWidth,
              writingHeight: writingHeight,
              preContext: preContext,
            );
            if (lineCandidate != null) {
              digitalInkText = lineCandidate;
              digitalInkAlternatives = wholeRegion;
            } else if (wholeRegion.isNotEmpty) {
              digitalInkText = wholeRegion.first;
              digitalInkAlternatives = wholeRegion.skip(1).toList(
                growable: false,
              );
            }
          } catch (error, stackTrace) {
            debugPrint('Digital Ink recognition failed: $error\n$stackTrace');
            if (lineCandidate != null) {
              digitalInkText = lineCandidate;
            } else {
              _errorMessage = 'Handwriting recognition failed: $error';
              recognitionError = 'Handwriting recognition failed. Try again.';
            }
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
    // Prefer Digital Ink because it recognizes the user's actual timestamped
    // strokes. Image text recognition is a useful independent fallback, but
    // is primarily intended for printed text and can misread handwriting.
    final candidates = RecognitionResult.fromCandidates([
      ?digitalInkText,
      ...digitalInkAlternatives,
      ?imageText,
    ],
      needsModelSetup: needsModelSetup,
      source: digitalInkText != null
          ? 'Google ML Kit Digital Ink'
          : imageText != null
          ? 'Google ML Kit Text Recognition'
          : null,
    );
    if (candidates.error == null) return candidates;
    if (needsModelSetup) {
      final message = imageText == null
          ? 'Google handwriting model is not set up yet. Connect once over Wi-Fi to download it.'
          : 'Google handwriting model is not set up yet. Connect once over Wi-Fi to download it, or review the image-text OCR fallback.';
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
    final source = _firstMathCandidateSource(
      nativeCandidates: nativeCandidates,
      textOcr: textOcr,
      local: local,
      imageCandidates: imageCandidates,
    );
    return RecognitionResult.fromCandidates([
      ...nativeCandidates,
      ?textOcr,
      if (local.error == null) local.text,
      ...imageCandidates,
      if (local.error == null) ...local.alternatives,
    ], source: source);
  }

  String? _firstMathCandidateSource({
    required List<String> nativeCandidates,
    required String? textOcr,
    required RecognitionResult local,
    required List<String> imageCandidates,
  }) {
    if (nativeCandidates.any((candidate) => candidate.trim().isNotEmpty)) {
      return 'Google ML Kit Digital Ink';
    }
    if (textOcr?.trim().isNotEmpty == true) {
      return 'Google ML Kit Text Recognition';
    }
    if (local.error == null && local.text.trim().isNotEmpty) {
      return 'Local symbol OCR';
    }
    if (imageCandidates.any((candidate) => candidate.trim().isNotEmpty)) {
      return 'Bundled RealMath model';
    }
    return null;
  }

  Future<void> unload() async {
    if (_closed) return;
    _closed = true;
    await _digitalInk.close();
    await _textImageOcr.close();
    await _formulaOcr.close();
  }
}

class _InkLineCapture {
  const _InkLineCapture(this.strokes, this.width, this.height);

  final List<List<InkSample>> strokes;
  final double width;
  final double height;
}

/// Split clearly separated writing rows so Digital Ink receives a one-line
/// writing area. The whole-region result is still retained as an alternative.
List<_InkLineCapture> _captureInkLines(
  List<List<InkSample>> strokes,
  double writingHeight,
) {
  final rows = <_InkStrokeRow>[];
  final strokeHeights = <double>[];
  for (var i = 0; i < strokes.length; i++) {
    final stroke = strokes[i];
    if (stroke.isEmpty) continue;
    var top = stroke.first.y;
    var bottom = top;
    for (final point in stroke.skip(1)) {
      if (point.y < top) top = point.y;
      if (point.y > bottom) bottom = point.y;
    }
    final height = bottom - top;
    if (height > 1) strokeHeights.add(height);
    rows.add(_InkStrokeRow(i, top, bottom, (top + bottom) / 2));
  }
  if (rows.isEmpty) return const [];
  if (rows.length == 1) {
    return [_captureInkLine([rows.single], strokes)];
  }
  strokeHeights.sort();
  final typicalStrokeHeight = strokeHeights.isEmpty
      ? writingHeight * 0.15
      : strokeHeights[strokeHeights.length ~/ 2];
  final centerTolerance = math.max(8.0, typicalStrokeHeight);
  rows.sort((a, b) => a.center.compareTo(b.center));
  final grouped = <List<_InkStrokeRow>>[];
  for (final row in rows) {
    if (grouped.isEmpty) {
      grouped.add([row]);
      continue;
    }
    final current = grouped.last;
    final center = current.map((item) => item.center).reduce((a, b) => a + b) /
        current.length;
    if ((row.center - center).abs() <= centerTolerance) {
      current.add(row);
    } else {
      grouped.add([row]);
    }
  }
  grouped.sort((a, b) {
    final topA = a.map((row) => row.top).reduce(_minDouble);
    final topB = b.map((row) => row.top).reduce(_minDouble);
    return topA.compareTo(topB);
  });
  return [for (final group in grouped) _captureInkLine(group, strokes)];
}

_InkLineCapture _captureInkLine(
  List<_InkStrokeRow> rows,
  List<List<InkSample>> allStrokes,
) {
  final indices = rows.map((row) => row.index).toSet();
  final lineStrokes = [
    for (var i = 0; i < allStrokes.length; i++)
      if (indices.contains(i)) allStrokes[i],
  ];
  final points = lineStrokes.expand((stroke) => stroke).toList();
  final left = points.map((point) => point.x).reduce(_minDouble);
  final right = points.map((point) => point.x).reduce(_maxDouble);
  final top = points.map((point) => point.y).reduce(_minDouble);
  final bottom = points.map((point) => point.y).reduce(_maxDouble);
  const padding = 24.0;
  return _InkLineCapture(
    [
      for (final stroke in lineStrokes)
        [
          for (final point in stroke)
            InkSample(
              point.x - left + padding,
              point.y - top + padding,
              point.timestamp,
            ),
        ],
    ],
    right - left + padding * 2,
    bottom - top + padding * 2,
  );
}

double _minDouble(double a, double b) => a < b ? a : b;

double _maxDouble(double a, double b) => a > b ? a : b;

String _lastRecognitionContext(String context) => context.length <= 20
    ? context
    : context.substring(context.length - 20);

class _InkStrokeRow {
  const _InkStrokeRow(this.index, this.top, this.bottom, this.center);

  final int index;
  final double top;
  final double bottom;
  final double center;
}

RecognitionResult _recognizeMathSymbols(
  ({List<List<InkSample>> strokes, bool expanded}) request,
) => const MathSymbolOcr().recognize(
  request.strokes,
  expanded: request.expanded,
);
