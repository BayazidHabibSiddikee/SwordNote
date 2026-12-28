import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/canvas/presentation/study_content_screen.dart';
import 'package:swordnote/features/sources/data/pdf_source_importer.dart';
import 'package:swordnote/features/sources/domain/saved_source_question.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';
import 'package:swordnote/features/sources/presentation/reading_sources_screen.dart';
import 'package:swordnote/features/sources/presentation/source_question.dart';

import '../archive/study_archive_repository_test.dart' show HostDatabase;
import '../integration/learning_workspace_test.dart'
    show HostCanvasRepository, makeNote, openHost;
import 'pdf_fixture.dart';
import 'pdf_reader_screen_test.dart' show reveal;

const original = 'solve 2x+3=x+7';
const reviewed = 'solve 2x+3 = x+7';
StudySource sampleSource({String id = 'source'}) => StudySource(
  id: id,
  noteId: 'note',
  draft: StudySourceDraft.fromPdfPage(
    filename: 'algebra.pdf',
    page: 1,
    pageCount: 3,
    pdfDigest: 'a' * 64,
    extractedText: 'Heading\n$original\nOther',
  ),
);
SourceAnnotation quote(StudySource source, int line) => SourceAnnotation.create(
  source,
  id: 'excerpt',
  start: line,
  end: line,
  comment: '',
);

Future<HostCanvasRepository> fileRepo(String path) async =>
    HostCanvasRepository(
      HostDatabase(
        await Process.start('python3', [
          'test/storage/archive_sqlite_bridge.py',
          path,
        ]),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('real PDF question persists as a separate citation and draft across SQLite reopen and archive restore', () async {
    final dir = await Directory.systemTemp.createTemp(
      'swordnote-question-test-',
    );
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/study.sqlite';
    final session = await openStudyPdfBytes(
      filename: 'algebra.pdf',
      bytes: realStudyPdf(solvingQuestion: true),
      initialize: () => pdfrxInitialize(),
    );
    final page = await session.readPage(1);
    final pdfDigest = session.pdfDigest;
    await session.close();
    final repo = await fileRepo(path);
    late StudySource source;
    late SourceAnnotation excerpt;
    try {
      await repo.save(makeNote('note', 'Algebra', 'alice'));
      await repo.save(makeNote('other', 'Other', 'alice'));
      await repo.appendStudySection(
        'note',
        'alice',
        const StudySection(title: 'Keep', text: 'Independent text'),
      );
      source = await repo.addReadingSource('note', 'alice', page.source!);
      final line = source.lines
          .singleWhere((l) => l.text.contains('2x+3'))
          .number;
      excerpt = quote(source, line);
      expect(excerpt.quote.trim(), original);
      await expectLater(
        repo.appendSourceQuestion('note', 'bob', source, excerpt, reviewed),
        throwsStateError,
      );
      await expectLater(
        repo.appendSourceQuestion('other', 'alice', source, excerpt, reviewed),
        throwsStateError,
      );
      final tmp = sampleSource(id: 'temporary-pdf-page');
      await expectLater(
        repo.appendSourceQuestion(
          'note',
          'alice',
          tmp,
          quote(tmp, 2),
          reviewed,
        ),
        throwsStateError,
      );
      await expectLater(
        repo.appendSourceQuestion('note', 'alice', source, excerpt, 'solve □'),
        throwsFormatException,
      );
      final saved = await repo.appendSourceQuestion(
        'note',
        'alice',
        source,
        excerpt,
        reviewed,
      );
      final retried = await repo.appendSourceQuestion(
        'note',
        'alice',
        source,
        excerpt,
        reviewed,
      );
      expect(saved.sections.length, 2);
      expect(retried.sections.length, 2);
      expect(saved.sections.last.question!.reviewed, reviewed);
      expect(saved.sections.last.question!.quote, excerpt.quote);
      expect(saved.sections.last.question!.origin, contains(pdfDigest));
      expect(saved.sections.first.text, 'Independent text');
    } finally {
      await repo.host.close();
    }
    final reopened = await fileRepo(path);
    try {
      final content = (await reopened.getById(
        'note',
        ownerId: 'alice',
      ))!.studyContent;
      final record = content.sections.last.question!;
      expect(record.quote, excerpt.quote);
      expect(record.reviewed, reviewed);
      expect(record.origin, contains(pdfDigest));
      expect(record.digest, source.draft.digest);
      expect(content.sections.first.text, 'Independent text');
      final archive = await reopened.archive.capture('alice');
      final restored = await openHost();
      await restored.archive.restore(archive, 'bob');
      final notes = await restored.listNotesForUser('bob');
      final result = notes
          .singleWhere((n) => n.title == 'Algebra')
          .studyContent
          .sections
          .last
          .question!;
      expect(result.toJson(), record.toJson());
    } finally {
      await reopened.host.close();
    }
  });

  test('stale typed editor cannot erase a newer saved PDF question', () async {
    final repo = await openHost();
    await repo.save(makeNote('note', 'Algebra', 'alice'));
    await repo.appendStudySection(
      'note',
      'alice',
      const StudySection(title: 'Keep', text: 'Old text'),
    );
    final opening = (await repo.getById(
      'note',
      ownerId: 'alice',
    ))!.studyContent;
    final source = await repo.addReadingSource(
      'note',
      'alice',
      sampleSource().draft,
    );
    final excerpt = quote(source, 2);
    final newer = await repo.appendSourceQuestion(
      'note',
      'alice',
      source,
      excerpt,
      reviewed,
    );
    final stale = StudyContent.create([
      const StudySection(title: 'Keep', text: 'My edit'),
    ], opening.subjects);
    await expectLater(
      repo.saveStudyContent('note', 'alice', stale, expected: opening),
      throwsA(isA<StudyContentConflict>()),
    );
    final after = (await repo.getById('note', ownerId: 'alice'))!.studyContent;
    expect(after.encode(), newer.encode());
    expect(after.sections.last.question!.quote, excerpt.quote);
    final resolved = StudyContent.create([
      stale.sections.first,
      after.sections.last,
    ], after.subjects);
    await expectLater(
      repo.saveStudyContent('note', 'bob', resolved, expected: after),
      throwsStateError,
    );
    await repo.saveStudyContent('note', 'alice', resolved, expected: after);
    await repo.saveStudyContent('note', 'alice', resolved, expected: after);
    expect(
      (await repo.getById('note', ownerId: 'alice'))!.studyContent.encode(),
      resolved.encode(),
    );
    // A confirmed deletion using a current snapshot is allowed.
    await repo.saveStudyContent('note', 'alice', stale, expected: resolved);
    expect(
      (await repo.getById('note', ownerId: 'alice'))!.studyContent.encode(),
      stale.encode(),
    );
  });

  test('versioned record rejects edited citation and missing metadata; ordinary sections remain v1', () {
    final source = sampleSource();
    final question = SavedSourceQuestion.fromSource(
      source,
      quote(source, 2),
      reviewed,
    );
    final saved = StudyContent.create([
      StudySection.savedQuestion(question),
    ], []);
    expect(jsonDecode(saved.encode())['version'], 2);
    final data = jsonDecode(saved.encode());
    data['sections'][0]['text'] = 'Replaced';
    expect(StudyContent.decode(jsonEncode(data)).unavailable, true);
    data['sections'][0].remove('question');
    expect(StudyContent.decode(jsonEncode(data)).unavailable, true);
    expect(
      jsonDecode(
        StudyContent.create([
          const StudySection(title: 'x', text: 'y'),
        ], []).encode(),
      )['version'],
      1,
    );
    final temp = sampleSource(id: 'temporary-pdf-page');
    expect(
      () => SavedSourceQuestion.fromSource(temp, quote(temp, 2), reviewed),
      throwsFormatException,
    );
  });

  testWidgets(
    'saved source action explicitly saves corrected draft, retains quote on failure, and reopens without answer',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final source = sampleSource();
      SavedSourceQuestion? saved;
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: SourceReaderScreen(
            source: source,
            loadAnnotations: () async => [],
            onAnnotate: (_, __, ___) async => throw StateError('unused'),
            onRemoveAnnotation: (_) async {},
            onAddToStudy: (_) async {},
            onSaveQuestion: (excerpt, draft) async {
              attempts++;
              if (attempts == 1) throw StateError('disk');
              saved = SavedSourceQuestion.fromSource(source, excerpt, draft);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('source-study-question')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('question-start')), '2');
      await t.enterText(find.byKey(const ValueKey('question-end')), '2');
      await t.pumpAndSettle();
      await t.tap(find.text('Review question'));
      await t.pumpAndSettle();
      final input = find.byKey(const ValueKey('visualization-input'));
      await t.enterText(input, reviewed);
      await t.pumpAndSettle();
      final save = find.byKey(const ValueKey('save-source-question'));
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(find.textContaining('Question not saved'), findsOneWidget);
      expect(t.widget<TextField>(input).controller!.text, reviewed);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(attempts, 2);
      expect(saved!.quote, original);
      expect(saved!.reviewed, reviewed);
      expect(t.widget<OutlinedButton>(save).onPressed, isNull);
      await t.enterText(input, 'solve x=9');
      await t.pumpAndSettle();
      expect(saved!.reviewed, reviewed);

      final store = StudyContent.decode(
        StudyContent.create([
          StudySection.savedQuestion(saved!),
          const StudySection(title: 'Other', text: 'Independent'),
        ], []).encode(),
      );
      StudyContent? editedNotebook;
      // Replace the entire Navigator rather than retaining the old review route.
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => StudyContentScreen(
              noteTitle: 'Algebra',
              initial: store,
              onSave: (content, _) async {
                editedNotebook = content;
              },
              onVisualize: (_) async {},
              onOpenQuestion: (q) => openSavedSourceQuestion(context, q),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final other = find.byKey(const ValueKey('study-section-text-1'));
      await reveal(t, other);
      await t.enterText(other, 'Independent revised');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Save study content'));
      await t.pumpAndSettle();
      expect(
        editedNotebook!.sections.first.question!.toJson(),
        saved!.toJson(),
      );
      expect(editedNotebook!.sections.last.text, 'Independent revised');
      final reopen = find.byKey(const ValueKey('reopen-source-question-0'));
      await reveal(t, reopen);
      expect(find.byKey(const ValueKey('study-section-text-0')), findsNothing);
      await t.tap(reopen);
      await t.pumpAndSettle();
      expect(t.widget<TextField>(input).controller!.text, reviewed);
      expect(
        t
            .widget<SelectableText>(
              find.byKey(const ValueKey('source-question-original')),
            )
            .data,
        original,
      );
      expect(find.byKey(const ValueKey('solve-root-0')), findsNothing);
      final solve = find.byKey(const ValueKey('open-written-solver'));
      await reveal(t, solve);
      await t.tap(solve);
      await t.pumpAndSettle();
      final root = find.byKey(const ValueKey('solve-root-0'));
      await reveal(t, root);
      expect(t.widget<SelectableText>(root).data, contains('4'));
      expect(t.takeException(), isNull);
    },
  );
}
