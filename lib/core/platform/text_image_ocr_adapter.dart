import '../../services/model/models.dart';
import 'text_image_ocr_adapter_stub.dart'
    if (dart.library.io) 'text_image_ocr_adapter_mobile.dart'
    as platform;

/// Optional image based text recognition for ink when a native ML Kit host exists.
/// This supplements stroke based Digital Ink and is not an equation parser.
abstract interface class TextImageOcrAdapter {
  bool get available;

  Future<String?> recognize(List<List<InkSample>> strokes);

  Future<void> close();
}

class TextImageOcrAdapterFactory {
  const TextImageOcrAdapterFactory._();

  static TextImageOcrAdapter create() => platform.createTextImageOcrAdapter();
}
