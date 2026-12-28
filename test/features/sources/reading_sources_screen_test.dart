import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';
import 'package:swordnote/features/sources/presentation/reading_sources_screen.dart';

void main() {
  testWidgets(
    'explicit file import confirmation, failed save and exact draft retry',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final items = <StudySource>[];
      var attempts = 0;
      final draft = StudySourceDraft.create(
        title: 'Lecture.md',
        origin: 'Imported file: Lecture.md',
        body: 'First\nSecond',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: ReadingSourcesScreen(
            noteTitle: 'Note',
            load: () async => items,
            importText: () async => draft,
            onAdd: (d) async {
              attempts++;
              if (attempts == 1) throw StateError('disk');
              final s = StudySource(id: 's', noteId: 'n', draft: d);
              items.add(s);
              return s;
            },
            loadAnnotations: (_) async => [],
            onAnnotate: (_, __, ___, ____) async => throw StateError('unused'),
            onRemoveAnnotation: (_, __) async {},
            onRemoveSource: (_) async {},
            onAddToStudy: (_, __) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Import .txt or .md'));
      await tester.pumpAndSettle();
      expect(find.text('Save imported source?'), findsOneWidget);
      expect(attempts, 0);
      await tester.tap(find.text('Save source'));
      await tester.pumpAndSettle();
      expect(find.text('Unsaved source: Lecture.md'), findsOneWidget);
      expect(items, isEmpty);
      await tester.tap(find.text('Retry source save'));
      await tester.pumpAndSettle();
      expect(items.single.draft.body, 'First\nSecond');
      expect(find.text('Lecture.md'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'search retains line numbering, annotation failure retries exact selected excerpt',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final source = StudySource(
        id: 'source',
        noteId: 'note',
        draft: StudySourceDraft.create(
          title: 'Class',
          origin: 'Excerpt',
          body: 'Heading\nA result\nF = mg\nEnd',
        ),
      );
      final records = <SourceAnnotation>[];
      var attempts = 0;
      String? copied;
      await tester.pumpWidget(
        MaterialApp(
          home: SourceReaderScreen(
            source: source,
            loadAnnotations: () async => records,
            onAnnotate: (a, b, c) async {
              attempts++;
              if (attempts == 1) throw StateError('disk');
              final annotation = SourceAnnotation.create(
                source,
                id: 'annotation',
                start: a,
                end: b,
                comment: c,
              );
              records.add(annotation);
              return annotation;
            },
            onRemoveAnnotation: (id) async =>
                records.removeWhere((a) => a.id == id),
            onAddToStudy: (a) async => copied = a.studyText(source),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('source-line-search')),
        'mg',
      );
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      expect(find.text('1 of 4 original lines'), findsOneWidget);
      expect(find.byKey(const ValueKey('source-line-3')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('source-line-3')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('annotation-start')),
        '2',
      );
      await tester.enterText(
        find.byKey(const ValueKey('annotation-comment')),
        'Compare the weight formula',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('annotation-quote')), findsOneWidget);
      await tester.tap(find.text('Save annotation'));
      await tester.pumpAndSettle();
      expect(find.text('Retry annotation save'), findsOneWidget);
      expect(records, isEmpty);
      await tester.tap(find.text('Retry annotation save'));
      await tester.pumpAndSettle();
      expect(records.single.quote, 'A result\nF = mg');
      expect(records.single.comment, 'Compare the weight formula');
      await tester.tap(find.text('Annotations (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Lines 2–3 · Exact excerpt'), findsOneWidget);
      await tester.tap(find.text('Add citation to typed notes'));
      await tester.pumpAndSettle();
      expect(copied, contains('A result\nF = mg'));
      expect(copied, contains('Lines 2–3'));
      expect(tester.takeException(), isNull);
    },
  );
}
