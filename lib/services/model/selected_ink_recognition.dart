import 'model_service.dart';
import 'models.dart';

/// One selected-ink workflow. The broad local reader has no installation
/// dependency. The native text reader is tried only when needed and never
/// starts a download here. Both readers produce drafts requiring review.
Future<RecognitionResult> recognizeSelectedInk(
  ModelService service,
  List<List<InkSample>> strokes, {
  required double writingWidth,
  required double writingHeight,
  bool nativeOnly = false,
}) async {
  RecognitionResult? local;
  if (!nativeOnly) {
    try {
      local = await service.recognizeMathSymbols(
        strokes,
        writingWidth: writingWidth,
        writingHeight: writingHeight,
      );
    } catch (_) {
      // A failed local worker must not disable the native reader.
    }
    // Do not automatically restrict the alphabet to force a successful
    // maths reading: case and letter/digit differences can change meaning.
    if (local != null &&
        _usable(local) &&
        RegExp(r'[=+\-/]').hasMatch(local.text)) {
      return local;
    }
  }
  final native = await service.recognizeContent(
    strokes,
    writingWidth: writingWidth,
    writingHeight: writingHeight,
  );
  if (_usable(native)) return native;
  // A standalone glyph is still a useful reviewable draft offline.
  if (local != null && _usable(local)) return local;
  if (!nativeOnly) {
    try {
      final draft = await service.recognizeMathDraft(
        strokes,
        writingWidth: writingWidth,
        writingHeight: writingHeight,
      );
      if (_usable(draft) && draft.text.contains('□')) return draft;
    } catch (_) {
      // Preserve the actionable original error if the draft reader failed.
    }
  }
  return native;
}

bool _usable(RecognitionResult result) =>
    result.error == null && result.text.trim().isNotEmpty;
