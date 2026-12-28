import 'dart:ui';

import 'package:pdfrx/pdfrx.dart';

import '../domain/study_source.dart';

/// Temporary, normalized top-left line bounds for one exact extracted page.
/// This is text geometry, not OCR or a saved PDF annotation.
class PdfPageMarkLayout {
  PdfPageMarkLayout._(this.digest, this.origin, Map<int, Rect> lines)
    : lines = Map.unmodifiable(lines);

  final String digest, origin;
  final Map<int, Rect> lines;

  bool matches(StudySourceDraft source) =>
      digest == source.digest && origin == source.origin;

  /// Only a conservative single-column, top-to-bottom LTR layout is eligible.
  /// Reject mismatched code-unit counts (including unsupported surrogate pairs),
  /// clipped/nonfinite bounds, text reordered across columns, and large gaps.
  static PdfPageMarkLayout? fromRaw({
    required PdfPageRawText raw,
    required StudySourceDraft source,
    required double width,
    required double height,
    required PdfPageRotation rotation,
  }) {
    if (rotation != PdfPageRotation.none ||
        !width.isFinite ||
        !height.isFinite ||
        width <= 0 ||
        height <= 0 ||
        raw.fullText.length != raw.charRects.length ||
        raw.fullText.length > 20000 ||
        raw.fullText.replaceAll('\r\n', '\n').replaceAll('\r', '\n') !=
            source.body) {
      return null;
    }
    final lines = <int, Rect>{};
    final starts = source.body.split('\n');
    if (starts.length > 300) return null;
    var line = 1;
    Rect? bounds, previous;
    Rect? previousLine;
    bool finish() {
      if (starts[line - 1].trim().isNotEmpty) {
        final b = bounds;
        if (b == null ||
            (previousLine != null && b.top < previousLine!.bottom)) {
          return false;
        }
        previousLine = b;
        lines[line] = Rect.fromLTRB(
          b.left / width,
          b.top / height,
          b.right / width,
          b.bottom / height,
        );
      }
      bounds = null;
      previous = null;
      return true;
    }

    for (var i = 0; i < raw.fullText.length; i++) {
      final c = raw.fullText[i];
      if (c == '\r' || c == '\n') {
        if (!finish()) return null;
        if (c == '\r' &&
            i + 1 < raw.fullText.length &&
            raw.fullText[i + 1] == '\n') {
          i++;
        }
        line++;
        continue;
      }
      if (c.trim().isEmpty) continue;
      final r = raw.charRects[i];
      final b = Rect.fromLTRB(
        r.left,
        height - r.top,
        r.right,
        height - r.bottom,
      );
      if (!b.isFinite ||
          b.isEmpty ||
          b.left < 0 ||
          b.top < 0 ||
          b.right > width ||
          b.bottom > height) {
        return null;
      }
      final p = previous;
      if (p != null) {
        final h = p.height > b.height ? p.height : b.height;
        if (b.center.dx < p.center.dx - h * .25 ||
            (b.center.dy - p.center.dy).abs() > h * .65 ||
            b.left - p.right > h * 2.5) {
          return null;
        }
      }
      bounds = bounds == null ? b : bounds!.expandToInclude(b);
      previous = b;
    }
    if (!finish() || lines.isEmpty) return null;
    return PdfPageMarkLayout._(source.digest, source.origin, lines);
  }

  /// A mark selects whole text lines only when their centers are inside the
  /// vertical band and their horizontal extents meet the drag. Never silently
  /// include an intervening unmarked nonempty line or an overlong quote.
  (int, int)? select(Rect band, StudySourceDraft source) {
    if (!matches(source) || !band.isFinite || band.isEmpty) return null;
    final hit = lines.entries
        .where(
          (e) =>
              e.value.center.dy >= band.top &&
              e.value.center.dy <= band.bottom &&
              e.value.right > band.left &&
              e.value.left < band.right,
        )
        .toList();
    if (hit.isEmpty) return null;
    final first = hit.first.key, last = hit.last.key;
    if (last - first >= 20 ||
        lines.keys.where((n) => n >= first && n <= last).length != hit.length) {
      return null;
    }
    try {
      final study = StudySource(
        id: 'preview',
        noteId: 'preview',
        draft: source,
      );
      study.quote(first, last);
      return (first, last);
    } on FormatException {
      return null;
    }
  }
}
