import 'dart:typed_data';

import '../../services/model/models.dart';
import 'text_image_ocr_adapter_stub.dart'
    if (dart.library.io) 'text_image_ocr_adapter_mobile.dart'
    as platform;

/// Optional image based text recognition for ink when a native ML Kit host exists.
/// This supplements stroke based Digital Ink and is not an equation parser.
abstract interface class TextImageOcrAdapter {
  bool get available;

  Future<String?> recognize(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
  });

  Future<void> close();
}

/// Optional adapter capability that preserves distinct image OCR layouts for
/// the user to review instead of silently choosing one rasterization.
abstract interface class CandidateTextImageOcrAdapter {
  Future<List<String>> recognizeCandidates(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
  });
}

/// Image OCR support for a rendered PDF or other encoded page image.
/// Implementations keep image processing local and return unverified text.
abstract interface class PageImageOcrAdapter {
  Future<String?> recognizePageImage(Uint8List encodedImage);
}

class TextImageOcrAdapterFactory {
  const TextImageOcrAdapterFactory._();

  static TextImageOcrAdapter create() => platform.createTextImageOcrAdapter();
}
