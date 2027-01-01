import 'package:flutter/foundation.dart';
import 'dart:typed_data';

import '../../core/platform/digital_ink_adapter.dart';
import '../../core/platform/platform_capabilities.dart';
import '../../core/platform/text_image_ocr_adapter.dart';
import '../../features/canvas/domain/ink_region_capture.dart';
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
    FormulaImageCandidateRecognizer? experimentalFormulaOcr,
    DigitalInkAdapter? digitalInk,
    TextImageOcrAdapter? textImageOcr,
  }) : _languageCode = _validatedLanguage(languageCode),
       _formulaOcr = formulaOcr ?? RealMathFormulaOcr(),
       _experimentalFormulaOcr =
           experimentalFormulaOcr ??
           RealMathFormulaOcr(
             assetRoot: 'assets/models/realmath-hmer-stage198-onnx',
           ),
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
      final List<String> candidates;
      if (_textImageOcr is CandidateTextImageOcrAdapter) {
        candidates = await (_textImageOcr as CandidateTextImageOcrAdapter)
            .recognizeCandidates(
              strokes,
              writingWidth: writingWidth,
              writingHeight: writingHeight,
            );
      } else {
        final text = await _textImageOcr.recognize(
          strokes,
          writingWidth: writingWidth,
          writingHeight: writingHeight,
        );
        candidates = text == null ? const [] : [text];
      }
      if (candidates.isEmpty) {
        return const RecognitionResult.failure(
          'Google OCR did not find readable text. Try a clearer or smaller selection.',
        );
      }
      return RecognitionResult.fromCandidates(
        candidates,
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
  final FormulaImageCandidateRecognizer _experimentalFormulaOcr;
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
          final lines = InkRegionCapture.splitIntoLines(
            strokes,
            writingHeight: writingHeight,
          );
          String? lineCandidate;
          if (lines.length > 1 &&
              lines.length <= _maxDigitalInkLinesPerRequest) {
            final recognizedLines = <String>[];
            var lineContext = preContext;
            for (final line in lines) {
              try {
                final result = await _digitalInk.recognize(
                  line.strokes,
                  writingWidth: line.writingArea.width,
                  writingHeight: line.writingArea.height,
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

    List<String> imageTextCandidates = const [];
    if (_languageCode == 'en' && _textImageOcr.available) {
      try {
        if (_textImageOcr is CandidateTextImageOcrAdapter) {
          imageTextCandidates =
              await (_textImageOcr as CandidateTextImageOcrAdapter)
                  .recognizeCandidates(
                    strokes,
                    writingWidth: writingWidth,
                    writingHeight: writingHeight,
                  );
        } else {
          final text = await _textImageOcr.recognize(
            strokes,
            writingWidth: writingWidth,
            writingHeight: writingHeight,
          );
          if (text != null && text.trim().isNotEmpty) {
            imageTextCandidates = [text];
          }
        }
      } catch (error) {
        debugPrint('ML Kit image text OCR failed: $error');
      }
    }
    // Prefer stroke-aware Digital Ink when its handwriting model is ready.
    // Image Text Recognition is a useful fallback for ordinary Latin text,
    // but Google's API is designed for text in images rather than handwriting
    // on a digital surface. Keep both paths visible as editable hypotheses.
    final orderedCandidates = <String>[];
    final orderedCandidateSources = <String?>[];
    if (digitalInkText != null) {
      orderedCandidates.add(digitalInkText);
      orderedCandidateSources.add('Google ML Kit Digital Ink');
    }
    orderedCandidates.addAll(digitalInkAlternatives);
    orderedCandidateSources.addAll(
      List<String?>.filled(
        digitalInkAlternatives.length,
        'Google ML Kit Digital Ink',
      ),
    );
    orderedCandidates.addAll(imageTextCandidates);
    orderedCandidateSources.addAll(
      List<String?>.filled(
        imageTextCandidates.length,
        'Google ML Kit Text Recognition',
      ),
    );
    final candidates = RecognitionResult.fromCandidates(
      orderedCandidates,
      candidateSources: orderedCandidateSources,
      needsModelSetup: needsModelSetup,
      source: digitalInkText != null
          ? 'Google ML Kit Digital Ink'
          : imageTextCandidates.isNotEmpty
          ? 'Google ML Kit Text Recognition'
          : null,
    );
    if (candidates.error == null) return candidates;
    if (needsModelSetup) {
      final message = imageTextCandidates.isEmpty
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
    bool useExperimentalFormulaModel = false,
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
    // Keep one-line recognition unchanged. For clear multi-line selections,
    // recognize each row with the line-oriented models and retain the original
    // whole-selection hypotheses as alternatives for student review.
    final lines = InkRegionCapture.splitIntoLines(
      strokes,
      writingHeight: writingHeight,
    );
    final splitLines = lines.length > 1 &&
        lines.length <= _maxDigitalInkLinesPerRequest;
    final local = await compute(_recognizeMathSymbols, (
      strokes: strokes,
      expanded: expanded,
    ));
    String? localLineCandidate;
    if (splitLines) {
      final recognizedLines = <String>[];
      for (final line in lines) {
        final result = await compute(_recognizeMathSymbols, (
          strokes: line.strokes,
          expanded: expanded,
        ));
        if (result.error != null || result.text.trim().isEmpty) break;
        recognizedLines.add(result.text.trim());
      }
      if (recognizedLines.length == lines.length) {
        localLineCandidate = recognizedLines.join('\n');
      }
    }
    List<String> nativeCandidates = const [];
    if (_digitalInk.available) {
      try {
        if (await isModelReady()) {
          final wholeRegion = await _digitalInk.recognize(
            strokes,
            writingWidth: writingWidth,
            writingHeight: writingHeight,
            preContext: '',
          );
          nativeCandidates = wholeRegion;
          if (splitLines) {
            final recognizedLines = <String>[];
            var lineContext = '';
            for (final line in lines) {
              final result = await _digitalInk.recognize(
                line.strokes,
                writingWidth: line.writingArea.width,
                writingHeight: line.writingArea.height,
                preContext: _lastRecognitionContext(lineContext),
              );
              if (result.isEmpty || result.first.trim().isEmpty) break;
              recognizedLines.add(result.first.trim());
              lineContext = '$lineContext${result.first.trim()} ';
            }
            if (recognizedLines.length == lines.length) {
              nativeCandidates = [
                if (wholeRegion.isNotEmpty) wholeRegion.first,
                recognizedLines.join('\n'),
                ...wholeRegion.skip(1),
              ];
            }
          }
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
    final formulaOcr = useExperimentalFormulaModel
        ? _experimentalFormulaOcr
        : _formulaOcr;
    final formulaSource = useExperimentalFormulaModel
        ? 'Experimental RealMath Stage 198'
        : 'Bundled RealMath model';
    List<String> imageCandidates = const [];
    try {
      final wholeRegion = await formulaOcr.recognize(strokes) ?? const [];
      imageCandidates = wholeRegion;
      if (splitLines) {
        final recognizedLines = <String>[];
        for (final line in lines) {
          final result = await formulaOcr.recognize(line.strokes);
          if (result == null || result.isEmpty || result.first.trim().isEmpty) {
            break;
          }
          recognizedLines.add(result.first.trim());
        }
        if (recognizedLines.length == lines.length) {
          imageCandidates = [
            if (wholeRegion.isNotEmpty) wholeRegion.first,
            recognizedLines.join('\n'),
            ...wholeRegion.skip(1),
          ];
        }
      }
    } catch (error) {
      debugPrint('Experimental formula OCR unavailable: $error');
    }
    final source = useExperimentalFormulaModel && imageCandidates.isNotEmpty
        ? formulaSource
        : _firstMathCandidateSource(
      nativeCandidates: nativeCandidates,
      textOcr: textOcr,
      localLineCandidate: localLineCandidate,
      local: local,
      imageCandidates: imageCandidates,
      formulaSource: formulaSource,
    );
    final candidateSources = <String?>[
      ...List<String?>.filled(
        nativeCandidates.length,
        'Google ML Kit Digital Ink',
      ),
      if (textOcr != null) 'Google ML Kit Text Recognition',
      if (local.error == null) 'Local symbol OCR',
      if (localLineCandidate != null) 'Local symbol OCR',
      ...List<String?>.filled(imageCandidates.length, formulaSource),
      if (local.error == null)
        ...List<String?>.filled(local.alternatives.length, 'Local symbol OCR'),
    ];
    final candidates = <String?>[
      ...nativeCandidates,
      ?textOcr,
      if (local.error == null) local.text,
      ?localLineCandidate,
      ...imageCandidates,
      if (local.error == null) ...local.alternatives,
    ];
    final orderedCandidates = useExperimentalFormulaModel
        ? [
            ...imageCandidates,
            ...nativeCandidates,
            ?textOcr,
            if (local.error == null) local.text,
            ?localLineCandidate,
            if (local.error == null) ...local.alternatives,
          ]
        : candidates;
    final orderedSources = useExperimentalFormulaModel
        ? [
            ...List<String?>.filled(imageCandidates.length, formulaSource),
            ...candidateSources.take(nativeCandidates.length),
            if (textOcr != null) 'Google ML Kit Text Recognition',
            if (local.error == null) 'Local symbol OCR',
            if (localLineCandidate != null) 'Local symbol OCR',
            if (local.error == null)
              ...List<String?>.filled(
                local.alternatives.length,
                'Local symbol OCR',
              ),
          ]
        : candidateSources;
    return RecognitionResult.fromCandidates(
      orderedCandidates,
      candidateSources: orderedSources,
      source: source,
    );
  }

  String? _firstMathCandidateSource({
    required List<String> nativeCandidates,
    required String? textOcr,
    required String? localLineCandidate,
    required RecognitionResult local,
    required List<String> imageCandidates,
    required String formulaSource,
  }) {
    if (nativeCandidates.any((candidate) => candidate.trim().isNotEmpty)) {
      return 'Google ML Kit Digital Ink';
    }
    if (textOcr?.trim().isNotEmpty == true) {
      return 'Google ML Kit Text Recognition';
    }
    if (localLineCandidate?.trim().isNotEmpty == true) {
      return 'Local symbol OCR';
    }
    if (local.error == null && local.text.trim().isNotEmpty) {
      return 'Local symbol OCR';
    }
    if (imageCandidates.any((candidate) => candidate.trim().isNotEmpty)) {
      return formulaSource;
    }
    return null;
  }

  Future<void> unload() async {
    if (_closed) return;
    _closed = true;
    await _digitalInk.close();
    await _textImageOcr.close();
    await _formulaOcr.close();
    await _experimentalFormulaOcr.close();
  }
}

String _lastRecognitionContext(String context) => context.length <= 20
    ? context
    : context.substring(context.length - 20);

RecognitionResult _recognizeMathSymbols(
  ({List<List<InkSample>> strokes, bool expanded}) request,
) => const MathSymbolOcr().recognize(
  request.strokes,
  expanded: request.expanded,
);
