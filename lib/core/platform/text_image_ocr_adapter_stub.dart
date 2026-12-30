import 'dart:typed_data';

import '../../services/model/models.dart';
import 'text_image_ocr_adapter.dart';

TextImageOcrAdapter createTextImageOcrAdapter() =>
    const UnavailableTextImageOcrAdapter();

class UnavailableTextImageOcrAdapter
    implements TextImageOcrAdapter, PageImageOcrAdapter {
  const UnavailableTextImageOcrAdapter();

  @override
  bool get available => false;

  @override
  Future<String?> recognize(
    List<List<InkSample>> strokes, {
    required double writingWidth,
    required double writingHeight,
  }) async => null;

  @override
  Future<String?> recognizePageImage(Uint8List encodedImage) async => null;

  @override
  Future<void> close() async {}
}
