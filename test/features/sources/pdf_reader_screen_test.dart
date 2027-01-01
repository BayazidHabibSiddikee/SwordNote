import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:swordnote/features/sources/data/pdf_source_importer.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';
import 'package:swordnote/features/sources/presentation/reading_sources_screen.dart';

import 'pdf_fixture.dart';

import 'package:swordnote/features/sources/domain/saved_pdf.dart';

class FakePdfSession implements PdfStudySession {
  FakePdfSession({this.withPreview = false});
  final bool withPreview;
  @override
  SavedPdfInput copyForBookshelf() => SavedPdfInput(
    filename: filename,
    pageCount: pageCount,
    bytes: realStudyPdf(),
  );
  @override
  String get filename => 'lecture.pdf';
  @override
  String get pdfDigest => sha256.convert(realStudyPdf()).toString();
  @override
  int get pageCount => 3;
  bool closed = false;
  @override
  Future<void> close() async {
    closed = true;
  }

  @override
  Future<PdfStudyText> readText(int number) async {
    final page = await readPage(number);
    return PdfStudyText(
      number,
      page.source,
      page.source == null ? PdfTextStatus.noText : PdfTextStatus.available,
      page.textIssue,
    );
  }

  @override
  Future<PdfStudyPage> readPage(int number) async {
    if (number == 3)
      return const PdfStudyPage(
        number: 3,
        source: null,
        preview: null,
        textIssue: 'No extractable page text. OCR is not available.',
      );
    final source = StudySourceDraft.fromPdfPage(
      filename: filename,
      page: number,
      pageCount: 3,
      pdfDigest: pdfDigest,
      extractedText: number == 1
          ? 'Page one physics\nF = mg'
          : 'Page two chemistry\nWater composition',
    );
    return PdfStudyPage(
      number: number,
      source: source,
      preview: withPreview
          ? Uint8List.fromList(base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/iZk9HQAAAABJRU5ErkJggg==',
            ))
          : null,
      previewIssue: withPreview ? null : 'Test preview not provided.',
    );
  }
}

Future<void> reveal(WidgetTester t, Finder f) async {
  if (f.evaluate().isEmpty) {
    t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      f,
      130,
      scrollable: find.byType(Scrollable).first,
    );
  } else {
    await t.ensureVisible(f);
  }
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'PDF reader selects physical page, blank cannot save, explicit confirmation retains page quote',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final items = <StudySource>[], sessions = <FakePdfSession>[];
      await t.pumpWidget(
        MaterialApp(
          home: ReadingSourcesScreen(
            noteTitle: 'Study',
            load: () async => items,
            importPdf: () async {
              final s = FakePdfSession();
              sessions.add(s);
              return s;
            },
            onAdd: (draft) async {
              final s = StudySource(id: 's', noteId: 'n', draft: draft);
              items.add(s);
              return s;
            },
            loadAnnotations: (_) async => [],
            onAnnotate: (_, __, ___, ____) async =>
                throw StateError('not used'),
            onRemoveAnnotation: (_, __) async {},
            onRemoveSource: (_) async {},
            onAddToStudy: (_, __) async {},
          ),
        ),
      );
      await t.pumpAndSettle();
      final open = find.byKey(const ValueKey('open-study-pdf'));
      await reveal(t, open);
      await t.tap(open);
      await t.pumpAndSettle();
      expect(find.text('Physical page 1 of 3'), findsOneWidget);
      await t.tap(find.text('Next'));
      await t.pumpAndSettle();
      expect(find.text('Physical page 2 of 3'), findsOneWidget);
      await t.tap(find.text('Next'));
      await t.pumpAndSettle();
      expect(find.textContaining('No extractable page text'), findsOneWidget);
      final save = find.byKey(const ValueKey('pdf-select-page'));
      await reveal(t, save);
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      final previous = find.text('Previous');
      await reveal(t, previous);
      await t.tap(previous);
      await t.pumpAndSettle();
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(find.text('Save imported source?'), findsOneWidget);
      expect(items, isEmpty);
      expect(sessions.single.closed, true);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(items, isEmpty);
      await reveal(t, open);
      await t.tap(open);
      await t.pumpAndSettle();
      final jump = find.byKey(const ValueKey('pdf-page-jump-open'));
      await reveal(t, jump);
      await t.tap(jump);
      await t.pumpAndSettle();
      final pageInput = find.byKey(const ValueKey('pdf-page-jump'));
      await t.enterText(pageInput, '2');
      await t.testTextInput.receiveAction(TextInputAction.go);
      await t.pumpAndSettle();
      if (find.text('Page 2 of 3').evaluate().isEmpty) {
        await reveal(t, find.text('Go'));
        await t.tap(find.text('Go'));
        await t.pumpAndSettle();
      }
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(find.text('Save imported source?'), findsOneWidget);
      await t.tap(find.text('Save source'));
      await t.pumpAndSettle();
      expect(items.single.draft.origin, contains('PDF page 2 of 3'));
      expect(items.single.draft.body, 'Page two chemistry\nWater composition');
      expect(items.single.draft.origin, contains(sessions.last.pdfDigest));
      expect(sessions.every((s) => s.closed), true);
      final stored = items.single;
      final a = SourceAnnotation.create(
        stored,
        id: 'a',
        start: 2,
        end: 2,
        comment: 'Study',
      );
      expect(a.studyText(stored), contains('extracted PDF text'));
      expect(a.studyText(stored), contains('Water composition'));
      expect(t.takeException(), isNull);
    },
  );
}
