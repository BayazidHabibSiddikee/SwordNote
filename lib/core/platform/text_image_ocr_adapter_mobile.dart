import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../services/model/models.dart';
import '../../services/model/realmath_formula_ocr.dart';
import '../../features/canvas/domain/ink_region_capture.dart';
import 'text_image_ocr_adapter.dart';
import 'text_image_ocr_adapter_stub.dart';

TextImageOcrAdapter createTextImageOcrAdapter() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android ||
        !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
    ? MlKitTextImageOcrAdapter()
    : const UnavailableTextImageOcrAdapter();

/// Google ML Kit image text recognition over the same rendered canvas ink.
/// ML Kit does not promise mathematical layout recovery, so callers treat this
/// as an editable text hypothesis alongside Digital Ink and the formula model.
class MlKitTextImageOcrAdapter
    implements
        TextImageOcrAdapter,
        CandidateTextImageOcrAdapter,
        PageImageOcrAdapter {
  MlKitTextImageOcrAdapter({TextRecognizer? recognizer})
    : _recognizer = recognizer ?? TextRecognizer();

  final TextRecognizer _recognizer;
  final FormulaInkRasterizer _rasterizer = const FormulaInkRasterizer();

  @override
  bool get available => true;

  @override
  Future<String?> recognize(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
  }) async {
    final candidates = await recognizeCandidates(
      strokes,
      writingWidth: writingWidth,
      writingHeight: writingHeight,
    );
    return candidates.isEmpty ? null : candidates.first;
  }

  @override
  Future<List<String>> recognizeCandidates(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
  }) async {
    // Keep Google's whole-selection reading and linewise reading separately.
    // The full image preserves relationships across rows; per-line images
    // give small handwriting more pixels. Both are hypotheses for review.
    final candidates = <String>[];
    final seen = <String>{};
    void add(String? candidate) {
      final value = candidate?.trim();
      if (value != null && value.isNotEmpty && seen.add(value)) {
        candidates.add(value);
      }
    }

    add(await _recognizeCanvasRegion(
      strokes,
      writingWidth: writingWidth,
      writingHeight: writingHeight,
    ));
    final lines = InkRegionCapture.splitIntoLines(
      strokes,
      writingHeight: writingHeight,
    );
    if (lines.length > 1 && lines.length <= 12) {
      final recognizedLines = <String>[];
      for (final line in lines) {
        final text = await _recognizeCanvasRegion(
          line.strokes,
          writingWidth: line.writingArea.width,
          writingHeight: line.writingArea.height,
        );
        if (text != null) recognizedLines.add(text);
      }
      add(recognizedLines.isEmpty ? null : recognizedLines.join('\n'));
    }
    return List.unmodifiable(candidates);
  }

  Future<String?> _recognizeCanvasRegion(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
  }) async {
    // Preserve each line or selection's aspect ratio; the math model has its
    // own raster and is not affected by these text OCR dimensions.
    const width = 1536;
    const height = 1024;
    final rgba = await _rasterizer.rasterizeRgba(
      strokes,
      targetWidth: width,
      targetHeight: height,
      writingWidth: writingWidth,
      writingHeight: writingHeight,
    );
    if (rgba == null) return null;
    final result = await _recognizer.processImage(
      InputImage.fromBitmap(bitmap: rgba, width: width, height: height),
    );
    final text = result.text.trim();
    return text.isEmpty ? null : text;
  }

  @override
  Future<String?> recognizePageImage(Uint8List encodedImage) async {
    if (encodedImage.isEmpty) return null;
    // PDF OCR supplies a dedicated 2000 px page render. Keep its native pixel
    // dimensions so small printed text is not reduced back to preview size.
    final codec = await ui.instantiateImageCodec(encodedImage);
    try {
      final frame = await codec.getNextFrame();
      final image = frame.image;
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (data == null) return null;
        final bitmap = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        final input = InputImage.fromBitmap(
          bitmap: bitmap,
          width: image.width,
          height: image.height,
        );
        final result = await _recognizer.processImage(input);
        final text = result.text.trim();
        return text.isEmpty ? null : text;
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  @override
  Future<void> close() => _recognizer.close();
}
