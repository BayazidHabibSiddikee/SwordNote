import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/sources/data/pdf_source_importer.dart';
import 'package:swordnote/features/sources/domain/saved_pdf.dart';
import 'package:swordnote/features/sources/presentation/pdf_study_reader_screen.dart';

class _PreviewPdfSession implements PdfStudySession {
  _PreviewPdfSession(this.preview);

  final Uint8List preview;

  @override
  String get filename => 'lecture.pdf';
  @override
  String get pdfDigest => 'digest';
  @override
  int get pageCount => 1;

  @override
  SavedPdfInput copyForBookshelf() => throw UnimplementedError();
  @override
  Future<void> close() async {}
  @override
  Future<PdfStudyPage> readPage(int number) async =>
      PdfStudyPage(number: number, source: null, preview: preview);
  @override
  Future<PdfStudyText> readText(int number) async =>
      const PdfStudyText(1, null, PdfTextStatus.noText);
}

void main() {
  testWidgets(
    'reader sends rendered page image to the notebook visual action',
    (tester) async {
      final preview = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/vl8AAAAASUVORK5CYII=',
      );
      String? title;
      Uint8List? received;
      await tester.pumpWidget(
        MaterialApp(
          home: PdfStudyReaderScreen(
            session: _PreviewPdfSession(preview),
            onAddVisual: (pageTitle, bytes) async {
              title = pageTitle;
              received = bytes;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final openPreview = find.byKey(const ValueKey('pdf-open-page-preview'));
      await tester.ensureVisible(openPreview);
      await tester.tap(openPreview);
      await tester.pumpAndSettle();
      final zoomViewer = tester.widget<InteractiveViewer>(
        find.byKey(const ValueKey('pdf-page-zoom-viewer')),
      );
      expect(zoomViewer.maxScale, 5);
      expect(
        tester.widget<Image>(find.byType(Image).last).semanticLabel,
        'Zoomable PDF page 1 of 1 from lecture.pdf',
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      final addVisual = find.byKey(const ValueKey('pdf-add-page-visual'));
      await tester.ensureVisible(addVisual);
      await tester.tap(addVisual);
      await tester.pumpAndSettle();

      expect(title, 'lecture.pdf · page 1');
      expect(received, preview);
      expect(
        find.textContaining('Close the reader to write over it'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
