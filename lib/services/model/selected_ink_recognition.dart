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
  if (local?.requiresLayoutReview == true) {
    // A lost operator is a spatial conflict, not a text vocabulary error.
    // Do not allow a prose recognizer to flatten it back into a formula.
    try {
      final draft = await service.recognizeMathDraft(
        strokes,
        writingWidth: writingWidth,
        writingHeight: writingHeight,
      );
      if (_usable(draft) && draft.text.contains('□')) return draft;
    } catch (_) {}
    return local!;
  }
  final native = await service.recognizeContent(
    strokes,
    writingWidth: writingWidth,
    writingHeight: writingHeight,
  );
  RecognitionResult? partial;
  if (!nativeOnly && (local == null || !_usable(local))) {
    try {
      final draft = await service.recognizeMathDraft(
        strokes,
        writingWidth: writingWidth,
        writingHeight: writingHeight,
      );
      if (_usable(draft) && draft.text.contains('□')) partial = draft;
    } catch (_) {
      // Preserve the actionable original result if the draft reader failed.
    }
  }
  if (_usable(native)) {
    // Native prose OCR does not promise spatial math notation. If the
    // bounded layout recognizer found an exponent or decimal that the
    // native transcript omitted, show the explicit unknown and require
    // correction instead of flattening the expression into another one.
    if (partial != null &&
        ((partial.text.contains('^') &&
                !RegExp(r'[\^⁰¹²³⁴⁵⁶⁷⁸⁹]').hasMatch(native.text)) ||
            (partial.text.contains('.') && !native.text.contains('.')))) {
      return partial;
    }
    return native;
  }
  // A standalone glyph is still a useful reviewable draft offline.
  if (local != null && _usable(local)) return local;
  return partial ?? native;
}

bool _usable(RecognitionResult result) =>
    result.error == null && result.text.trim().isNotEmpty;
