import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/data/canvas_repository.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/canvas/presentation/notes_screen.dart';
import 'package:swordnote/providers/canvas_providers.dart';

import 'learning_workspace_test.dart' show openHost, makeNote, at;

class PreviewRepo extends CanvasRepository {
  final reads = <String>[];
  final List<CanvasNote> summaries = List.generate(
    100,
    (i) => CanvasNote(
      id: i.toString().padLeft(3, '0'),
      title: 'Notebook ${i.toString().padLeft(3, '0')}',
      strokes: const [],
      summaryOnly: true,
      createdAt: at,
      updatedAt: at,
    ),
  );
  @override
  Future<List<CanvasNote>> listNotebookSummaries({String? ownerId}) async =>
      summaries;
  @override
  Future<List<CanvasNote>> listNotes({String? ownerId}) async =>
      throw StateError('Full notebook list should not be requested');
  @override
  Future<NotebookPreview?> getNotebookPreview(
    String id,
    String? ownerId,
  ) async {
    reads.add(id);
    return (
      strokes: const <CanvasStroke>[],
      diagram: null,
      limited: id == '000',
    );
  }
}

void main() {
  test('SQLite summaries and previews preserve full ink, subjects, cards, scope and prevent accidental summary overwrite', () async {
    final repo = await openHost();
    await repo.save(makeNote('small', 'Small notebook', 'alice'));
    await repo.save(makeNote('guest', 'Guest notebook', null));
    await repo.save(makeNote('foreign', 'Foreign notebook', 'bob'));
    final big = CanvasNote(
      id: 'large',
      ownerUserId: 'alice',
      title: 'Large notebook',
      strokes: [
        CanvasStroke(
          points: List.generate(
            15000,
            (i) => CanvasPoint(x: i.toDouble(), y: 0, timestamp: i),
          ),
          colorValue: 0xff112233,
          width: 3,
        ),
      ],
      createdAt: at,
      updatedAt: at,
    );
    await repo.save(big);
    await repo.saveStudyContent(
      'small',
      'alice',
      StudyContent.create(
        [const StudySection(title: 'Lecture', text: 'F = mg')],
        ['Physics'],
      ),
      expected: const StudyContent.empty(),
    );
    final summaries = await repo.listNotebookSummaries(ownerId: 'alice');
    expect(summaries.map((n) => n.id), ['guest', 'large', 'small']);
    expect(
      summaries.every(
        (n) => n.summaryOnly && n.strokes.isEmpty && n.diagrams.isEmpty,
      ),
      isTrue,
    );
    final small = summaries.last;
    expect(small.flashcards.single.front, 'What changes weight?');
    expect(small.studyContent.sections.single.text, 'F = mg');
    expect(small.studyContent.subjects, ['Physics']);
    expect(() => small.toRow(), throwsStateError);
    expect(() => small.toCloudRow('alice'), throwsStateError);
    await expectLater(repo.save(small), throwsStateError);
    final preview = await repo.getNotebookPreview('small', 'alice');
    expect(preview!.strokes.single.points.single.x, 15);
    expect(preview.limited, isFalse);
    final large = await repo.getNotebookPreview('large', 'alice');
    expect(large!.limited, isTrue);
    expect(large.strokes, isEmpty);
    expect(await repo.getNotebookPreview('large', 'bob'), isNull);
    expect(
      (await repo.listNotebookSummaries(ownerId: 'bob')).map((n) => n.id),
      ['foreign', 'guest'],
    );
    expect((await repo.listNotebookSummaries()).single.id, 'guest');
    final reopened = await repo.getById('large', ownerId: 'alice');
    expect(reopened!.summaryOnly, isFalse);
    expect(reopened.strokes.single.points.length, 15000);
    expect(reopened.strokes.single.points.last.x, 14999);
    expect(
      (await repo.listNotes(ownerId: 'alice'))
          .singleWhere((n) => n.id == 'small')
          .strokes
          .single
          .points
          .single
          .x,
      15,
    );
  });

  testWidgets(
    'library requests only visible previews and preserves access to a large canvas',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final repo = PreviewRepo();
      await t.pumpWidget(
        ProviderScope(
          overrides: [canvasRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: NotesScreen()),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('100 saved locally'), findsOneWidget);
      expect(find.text('Notebook 000'), findsOneWidget);
      expect(repo.reads, contains('000'));
      expect(repo.reads, isNot(contains('099')));
      expect(repo.reads.length, lessThan(100));
      expect(find.byIcon(Icons.note_alt_outlined), findsOneWidget);
      final query = find.byKey(const ValueKey('note-search'));
      await t.enterText(query, 'Notebook 099');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      expect(find.widgetWithText(ListTile, 'Notebook 099'), findsOneWidget);
      expect(repo.reads, contains('099'));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
}
