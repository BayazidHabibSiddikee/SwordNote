import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:swordnote/features/sources/data/pdf_page_mark_layout.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';

StudySourceDraft draft(String text, {String filename = 'page.pdf'}) =>
    StudySourceDraft.fromPdfPage(
      filename: filename,
      page: 1,
      pageCount: 1,
      pdfDigest: 'a' * 64,
      extractedText: text,
    );

PdfPageRawText raw(String text, {bool reverse = false, bool gap = false}) {
  final rects = <PdfRect>[];
  var line = 0, column = 0;
  for (final c in text.split('')) {
    if (c == '\r' || c == '\n') {
      rects.add(PdfRect.empty);
      if (c == '\n') {
        line++;
        column = 0;
      }
      continue;
    }
    final x = 10.0 + column * 5 + (gap && column > 0 ? 50 : 0);
    final y = reverse ? 50.0 + line * 20 : 90.0 - line * 20;
    rects.add(PdfRect(x, y, x + 4, y - 8));
    column++;
  }
  return PdfPageRawText(text, rects);
}

PdfPageMarkLayout? layout(
  PdfPageRawText data,
  StudySourceDraft source, {
  PdfPageRotation rotation = PdfPageRotation.none,
}) => PdfPageMarkLayout.fromRaw(
  raw: data,
  source: source,
  width: 100,
  height: 100,
  rotation: rotation,
);

void main() {
  test(
    'CRLF normalization preserves exact line numbers and source identity',
    () {
      final source = draft('ab\r\ncd\r\nef');
      final geometry = layout(raw('ab\r\ncd\r\nef'), source)!;
      expect(geometry.lines.keys, [1, 2, 3]);
      expect(geometry.select(const Rect.fromLTRB(.09, .29, .21, .39), source), (
        2,
        2,
      ));
      expect(geometry.select(const Rect.fromLTRB(.09, .09, .21, .59), source), (
        1,
        3,
      ));
      expect(
        geometry.select(const Rect.fromLTRB(.6, .1, .9, .5), source),
        isNull,
      );
      expect(
        geometry.select(
          const Rect.fromLTRB(.09, .29, .21, .39),
          draft('ab\ncd\nef', filename: 'other.pdf'),
        ),
        isNull,
      );
    },
  );

  test('ambiguous column order, large gap, rotated and mismatched geometry decline', () {
    final source = draft('ab\ncd');
    expect(layout(raw('ab\ncd', reverse: true), source), isNull);
    expect(layout(raw('ab\ncd', gap: true), source), isNull);
    expect(
      layout(raw('ab\ncd'), source, rotation: PdfPageRotation.clockwise90),
      isNull,
    );
    expect(layout(PdfPageRawText('ab\ncd', []), source), isNull);
    expect(layout(raw('different'), source), isNull);
  });
}
