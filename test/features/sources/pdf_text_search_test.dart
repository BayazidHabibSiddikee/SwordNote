import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:swordnote/features/sources/data/pdf_source_importer.dart';
import 'package:swordnote/features/sources/data/pdf_text_search.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';
import 'package:swordnote/features/sources/presentation/pdf_study_reader_screen.dart';

import 'pdf_fixture.dart';
import 'pdf_reader_screen_test.dart' show FakePdfSession, reveal;

class InstrumentedSession extends FakePdfSession {
  final visited = <int>[];
  bool failSecond = false;
  bool many = false;
  @override
  Future<PdfStudyText> readText(int number) async {
    visited.add(number);
    if (number == 2 && failSecond) throw StateError('simulated read failure');
    if (number == 1 && many) {
      return PdfStudyText(
        number,
        StudySourceDraft.fromPdfPage(
          filename: filename,
          page: number,
          pageCount: pageCount,
          pdfDigest: pdfDigest,
          extractedText: List.filled(130, 'F = mg').join('\n'),
        ),
        PdfTextStatus.available,
      );
    }
    return super.readText(number);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('actual PDFium searches all physical pages without rendering', () async {
    final session = await openStudyPdfBytes(
      filename: 'lecture.pdf',
      bytes: realStudyPdf(),
      initialize: () => pdfrxInitialize(),
    );
    addTearDown(session.close);
    final result = await searchStudyPdf(
      session,
      'PAGE',
      isCancelled: () => false,
    );
    expect(result.hits.map((h) => h.page).toSet(), {1, 2});
    expect(result.noTextPages, [3]);
    expect(result.failedPages, isEmpty);
    expect(result.pagesRead, 3);
    final hit = result.hits.last;
    final page = await session.readPage(hit.page);
    expect(page.source!.digest, hit.digest);
    final source = StudySource(id: 's', noteId: 'n', draft: page.source!);
    final annotation = SourceAnnotation.create(
      source,
      id: 'a',
      start: hit.line,
      end: hit.line,
      comment: 'Review',
    );
    expect(annotation.quote.toLowerCase(), contains('page'));
    expect(annotation.studyText(source), contains(session.pdfDigest));
  });
  test(
    'literal case-insensitive search, failure and no-text are distinct',
    () async {
      final session = InstrumentedSession()..failSecond = true;
      final result = await searchStudyPdf(
        session,
        'f = MG',
        isCancelled: () => false,
      );
      expect(result.hits.single.line, 2);
      expect(result.hits.single.page, 1);
      expect(result.failedPages, [2]);
      expect(result.noTextPages, [3]);
      expect(result.cancelled, false);
      final special = await searchStudyPdf(
        session,
        '.*',
        isCancelled: () => false,
      );
      expect(special.hits, isEmpty);
      await expectLater(
        searchStudyPdf(session, ' ', isCancelled: () => false),
        throwsFormatException,
      );
      await expectLater(
        searchStudyPdf(
          session,
          List.filled(121, 'x').join(),
          isCancelled: () => false,
        ),
        throwsFormatException,
      );
    },
  );
  test(
    'cap retained matches, count all lines, and stop between pages',
    () async {
      final session = InstrumentedSession()..many = true;
      final all = await searchStudyPdf(session, 'mg', isCancelled: () => false);
      expect(all.matchingLines, 130);
      expect(all.hits.length, 100);
      expect(all.pagesRead, 3);
      session.visited.clear();
      var cancel = false;
      final partial = await searchStudyPdf(
        session,
        'mg',
        isCancelled: () => cancel,
        onProgress: (_) => cancel = true,
      );
      expect(partial.cancelled, true);
      expect(partial.pagesRead, 1);
      expect(session.visited, [1]);
    },
  );
  testWidgets(
    'compact reader search jumps to exact page and line and returns its source',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final session = FakePdfSession();
      StudySourceDraft? selected;
      final positions = <int>[];
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => FilledButton(
              onPressed: () async {
                selected = await Navigator.of(context).push<StudySourceDraft>(
                  MaterialPageRoute(
                    builder: (_) => PdfStudyReaderScreen(
                      session: session,
                      onPageRead: (n) async {
                        positions.add(n);
                      },
                    ),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Search all PDF pages'));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const ValueKey('pdf-search-query')),
        'water',
      );
      await t.tap(find.text('Search all pages'));
      await t.pumpAndSettle();
      expect(
        find.text('1 matching lines · 3 of 3 pages checked'),
        findsOneWidget,
      );
      expect(
        find.textContaining('No extractable text on pages: 3'),
        findsOneWidget,
      );
      await t.tap(find.text('Page 2 · extracted line 2'));
      await t.pumpAndSettle();
      expect(find.text('Physical page 2 of 3'), findsOneWidget);
      expect(find.text('Search match · extracted line 2'), findsOneWidget);
      final save = find.byKey(const ValueKey('pdf-select-page'));
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(selected!.body, 'Page two chemistry\nWater composition');
      expect(selected!.origin, contains(session.pdfDigest));
      expect(positions, [1, 2]);
      expect(t.takeException(), isNull);
    },
  );
}
