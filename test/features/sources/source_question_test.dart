import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/sources/presentation/reading_sources_screen.dart';
import 'package:swordnote/features/sources/presentation/pdf_study_reader_screen.dart';
import 'package:swordnote/features/sources/data/pdf_source_importer.dart';

import 'pdf_reader_screen_test.dart' show FakePdfSession, reveal;

const problem = 'solve 2x+3=x+7';

class QuestionPdf extends FakePdfSession {
  @override
  Future<PdfStudyPage> readPage(int number) async => PdfStudyPage(
    number: number,
    source: StudySourceDraft.fromPdfPage(
      filename: filename,
      page: number,
      pageCount: pageCount,
      pdfDigest: pdfDigest,
      extractedText: 'Chapter 1\nsolve 2x+3=\nx+7\nOther question',
    ),
    preview: null,
  );
}

void main() {
  const inputKey = ValueKey('visualization-input');
  const acceptKey = ValueKey('open-written-solver');
  const originalKey = ValueKey('source-question-original');

  testWidgets('PDF marked question opens exact review and checked solution', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final session = QuestionPdf();
    await t.pumpWidget(
      MaterialApp(home: PdfStudyReaderScreen(session: session)),
    );
    await t.pumpAndSettle();
    final pageText = find.byKey(const ValueKey('pdf-page-text'));
    await reveal(t, pageText);
    final extracted = t.widget<SelectableText>(pageText);
    // Simulate the selection callback from the PDF text control.
    final body = extracted.data!;
    extracted.onSelectionChanged!(
      TextSelection(
        baseOffset: body.indexOf('solve'),
        extentOffset: body.indexOf('Other') - 1,
      ),
      SelectionChangedCause.longPress,
    );
    await t.pumpAndSettle();
    final button = find.byKey(const ValueKey('pdf-study-question'));
    await reveal(t, button);
    expect(find.text('Study marked lines 2–3'), findsOneWidget);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(find.text('solve 2x+3=\nx+7'), findsOneWidget);
    await t.tap(find.text('Review question'));
    await t.pumpAndSettle();
    expect(
      t.widget<TextField>(find.byKey(inputKey)).controller!.text,
      'solve 2x+3=\nx+7',
    );
    expect(
      t.widget<SelectableText>(find.byKey(originalKey)).data,
      'solve 2x+3=\nx+7',
    );
    expect(find.byKey(acceptKey), findsNothing);
    // Correct the line wrapping only on the editable solver draft.
    await t.tap(find.text('Join wrapped lines'));
    await t.pumpAndSettle();
    expect(
      t.widget<TextField>(find.byKey(inputKey)).controller!.text,
      'solve 2x+3= x+7',
    );
    expect(
      t.widget<SelectableText>(find.byKey(originalKey)).data,
      'solve 2x+3=\nx+7',
    );
    final hints = find.byKey(const ValueKey('open-written-practice'));
    await reveal(t, hints);
    await t.tap(hints);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('tutor-prompt')), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    final accept = find.byKey(acceptKey);
    await reveal(t, accept);
    await t.tap(accept);
    await t.pumpAndSettle();
    final root = find.byKey(const ValueKey('solve-root-0'));
    await reveal(t, root);
    expect(t.widget<SelectableText>(root).data, contains('4'));
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'saved annotation opens original quote without copying or editing it',
    (t) async {
      final source = StudySource(
        id: 's',
        noteId: 'n',
        draft: StudySourceDraft.create(
          title: 'Practice',
          origin: 'Notes',
          body: 'Heading\n$problem\nOther',
        ),
      );
      final annotation = SourceAnnotation.create(
        source,
        id: 'a',
        start: 2,
        end: 2,
        comment: 'Try first',
      );
      var mutations = 0;
      await t.pumpWidget(
        MaterialApp(
          home: SourceReaderScreen(
            source: source,
            loadAnnotations: () async => [annotation],
            onAnnotate: (_, __, ___) async {
              mutations++;
              throw StateError('not used');
            },
            onRemoveAnnotation: (_) async {
              mutations++;
            },
            onAddToStudy: (_) async {
              mutations++;
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('Annotations (1)'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('study-annotation-a')));
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(find.byKey(inputKey)).controller!.text,
        problem,
      );
      await t.enterText(
        find.byKey(inputKey),
        'Unrelated question not supported',
      );
      await t.pumpAndSettle();
      expect(find.byKey(acceptKey), findsNothing);
      expect(t.widget<SelectableText>(find.byKey(originalKey)).data, problem);
      expect(mutations, 0);
    },
  );
  testWidgets(
    'unknown OCR symbol blocks the solver until reviewed and corrected',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'solve 2x+□=x+7'),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.text(
          'Replace each □ with the original handwritten symbol before solving.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(acceptKey), findsNothing);
      await t.enterText(find.byKey(inputKey), problem);
      await t.pumpAndSettle();
      expect(find.byKey(acceptKey), findsOneWidget);
    },
  );
}
