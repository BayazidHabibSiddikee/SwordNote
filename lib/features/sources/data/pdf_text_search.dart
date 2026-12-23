import 'pdf_source_importer.dart';

class PdfSearchHit {
  const PdfSearchHit({
    required this.page,
    required this.line,
    required this.snippet,
    required this.digest,
  });
  final int page, line;
  final String snippet, digest;
}

class PdfSearchResult {
  const PdfSearchResult({
    required this.hits,
    required this.pagesRead,
    required this.noTextPages,
    required this.failedPages,
    required this.matchingLines,
    required this.cancelled,
  });
  final List<PdfSearchHit> hits;
  final int pagesRead, matchingLines;
  final List<int> noTextPages, failedPages;
  final bool cancelled;
}

/// Search exact physical-page extracted lines, not rendered images or OCR.
/// Retain at most 100 snippets and only one extracted page at a time.
Future<PdfSearchResult> searchStudyPdf(
  PdfStudySession session,
  String query, {
  required bool Function() isCancelled,
  void Function(int completed)? onProgress,
}) async {
  final term = query.trim();
  if (term.isEmpty || term.length > 120 || term.contains(RegExp(r'[\r\n]'))) {
    throw const FormatException('Enter 1–120 characters on one line.');
  }
  final pattern = RegExp(RegExp.escape(term), caseSensitive: false);
  final hits = <PdfSearchHit>[];
  final noText = <int>[], failed = <int>[];
  var read = 0, matchingLines = 0;
  final count = session.pageCount;
  for (var number = 1; number <= count; number++) {
    if (isCancelled()) break;
    PdfStudyText? text;
    try {
      text = await session.readText(number);
    } catch (_) {
      // A page failure is reported rather than silently treated as no match.
    }
    if (isCancelled()) break;
    if (text == null ||
        text.number != number ||
        text.status == PdfTextStatus.failed ||
        (text.status == PdfTextStatus.available && text.source == null)) {
      failed.add(number);
    } else if (text.status == PdfTextStatus.noText) {
      noText.add(number);
    } else {
      final source = text.source!;
      final lines = source.body.split('\n');
      for (final (index, line) in lines.indexed) {
        final match = pattern.firstMatch(line);
        if (match == null) continue;
        matchingLines++;
        if (hits.length == 100) continue;
        final start = (match.start - 65).clamp(0, line.length);
        final end = (match.end + 65).clamp(0, line.length);
        final snippet =
            '${start > 0 ? '…' : ''}${line.substring(start, end)}${end < line.length ? '…' : ''}';
        hits.add(
          PdfSearchHit(
            page: number,
            line: index + 1,
            snippet: snippet,
            digest: source.digest,
          ),
        );
      }
    }
    read++;
    onProgress?.call(read);
    // Yield even if the data source resolves synchronously, so Cancel works.
    await Future<void>.delayed(Duration.zero);
  }
  return PdfSearchResult(
    hits: List.unmodifiable(hits),
    pagesRead: read,
    noTextPages: List.unmodifiable(noText),
    failedPages: List.unmodifiable(failed),
    matchingLines: matchingLines,
    cancelled: read < count && isCancelled(),
  );
}
