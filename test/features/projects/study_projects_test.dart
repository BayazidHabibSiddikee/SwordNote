import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/data/canvas_repository.dart';
import 'package:swordnote/features/projects/domain/study_projects.dart';
import 'package:swordnote/features/projects/presentation/study_projects_screen.dart';
import 'package:swordnote/features/projects/presentation/connected_notes_screen.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/ui/screens/home_screen.dart';

class ProjectsRepository extends CanvasRepository {
  ProjectsRepository(this.notes);
  final List<CanvasNote> notes;
  final Map<String, StudyProject> projects = {};
  final List<
    ({String id, String source, String target, StudyRelation relation})
  >
  links = [];
  bool fail = false;
  @override
  Future<List<CanvasNote>> listNotebookSummaries({String? ownerId}) => listNotes(ownerId: ownerId);
  @override
  Future<List<CanvasNote>> listNotes({String? ownerId}) async => notes;
  @override
  Future<List<StudyProject>> listStudyProjects(String? ownerId) async =>
      projects.values.toList();
  @override
  Future<void> createStudyProject(String? ownerId, String title) async {
    if (fail) {
      fail = false;
      throw StateError('failed');
    }
    final id = 'p${projects.length}';
    projects[id] = StudyProject(
      id: id,
      title: StudyProject.validateTitle(title),
      noteIds: [],
    );
  }

  @override
  Future<void> renameStudyProject(
    String id,
    String? ownerId,
    String title,
  ) async {
    projects[id] = StudyProject(
      id: id,
      title: title,
      noteIds: projects[id]!.noteIds,
    );
  }

  @override
  Future<void> deleteStudyProject(String id, String? ownerId) async {
    projects.remove(id);
  }

  @override
  Future<void> addStudyProjectNote(
    String id,
    String? ownerId,
    String noteId,
  ) async {
    final p = projects[id]!;
    projects[id] = StudyProject(
      id: id,
      title: p.title,
      noteIds: {...p.noteIds, noteId}.toList(),
    );
  }

  @override
  Future<void> removeStudyProjectNote(
    String id,
    String? ownerId,
    String noteId,
  ) async {
    final p = projects[id]!;
    projects[id] = StudyProject(
      id: id,
      title: p.title,
      noteIds: p.noteIds.where((n) => n != noteId).toList(),
    );
  }

  @override
  Future<List<StudyConnection>> listStudyConnections(
    String noteId,
    String? ownerId,
  ) async => [
    for (final link in links)
      if (link.source == noteId || link.target == noteId)
        StudyConnection(
          id: link.id,
          otherNoteId: link.source == noteId ? link.target : link.source,
          otherTitle: notes
              .firstWhere(
                (n) =>
                    n.id == (link.source == noteId ? link.target : link.source),
              )
              .title,
          relation: link.relation,
          outgoing: link.source == noteId,
        ),
  ];
  @override
  Future<void> addStudyConnection(
    String source,
    String target,
    String? ownerId,
    StudyRelation relation,
  ) async {
    if (source == target) throw StateError('self link');
    if (!links.any(
      (l) => l.source == source && l.target == target && l.relation == relation,
    )) {
      links.add((
        id: 'link${links.length}',
        source: source,
        target: target,
        relation: relation,
      ));
    }
  }

  @override
  Future<void> removeStudyConnection(
    String noteId,
    String linkId,
    String? ownerId,
  ) async => links.removeWhere(
    (l) => l.id == linkId && (l.source == noteId || l.target == noteId),
  );
}

void main() {
  final time = DateTime(2026);
  CanvasNote note(String id, String title) => CanvasNote(
    id: id,
    title: title,
    strokes: const [],
    createdAt: time,
    updatedAt: time,
  );
  test('project names validated, relation directions truthful', () {
    expect(StudyProject.validateTitle('  Robot   dynamics '), 'Robot dynamics');
    expect(() => StudyProject.validateTitle('  '), throwsFormatException);
    expect(() => StudyProject.validateTitle('x' * 81), throwsFormatException);
    expect(StudyRelation.prerequisite.outgoing, 'Prerequisite for');
    expect(StudyRelation.prerequisite.incoming, 'Requires');
  });

  testWidgets(
    'Home project flow creates real collection, selects notes, renames, removes and deletes without notes',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = ProjectsRepository([
        note('a', 'Vectors'),
        note('b', 'Forces'),
      ]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [canvasRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Study projects'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Study projects'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No projects yet'), findsOneWidget);
      await tester.tap(find.text('New project'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('study-project-title')),
        'Robot dynamics',
      );
      await tester.tap(find.text('Save project'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Robot dynamics'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add notebook'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('project-note-search')),
        'Vectors',
      );
      await tester.pumpAndSettle();
      expect(find.text('Forces'), findsNothing);
      await tester.tap(find.widgetWithText(ListTile, 'Vectors'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add notebook'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forces'));
      await tester.pumpAndSettle();
      expect(repo.projects.values.single.noteIds, ['a', 'b']);
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('study-project-title')),
        'Mechanical studies',
      );
      await tester.tap(find.text('Save project'));
      await tester.pumpAndSettle();
      expect(find.text('Mechanical studies'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove notebook from project').first);
      await tester.pumpAndSettle();
      expect(repo.projects.values.single.noteIds, hasLength(1));
      expect(repo.notes, hasLength(2));
      await tester.tap(find.text('Delete project'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete project').last);
      await tester.pumpAndSettle();
      expect(repo.projects, isEmpty);
      expect(repo.notes, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'explicit connection and backlink open correct visible notebook and remove edge only',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = ProjectsRepository([
        note('a', 'Vectors'),
        note('b', 'Forces'),
      ]);
      String? opened;
      Future<void> screen(String id, String name) async {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(id),
            overrides: [canvasRepositoryProvider.overrideWithValue(repo)],
            child: MaterialApp(
              home: ConnectedNotesScreen(
                noteId: id,
                noteTitle: name,
                onOpen: (n) async => opened = n,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await screen('a', 'Vectors');
      await tester.tap(find.text('Connect a notebook'));
      await tester.pumpAndSettle();
      expect(find.text('Forces'), findsOneWidget);
      await tester.tap(find.text('Forces'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Applies to'));
      await tester.pumpAndSettle();
      expect(find.text('Outgoing links'), findsOneWidget);
      expect(find.text('Applies to'), findsOneWidget);
      expect(repo.links.single.target, 'b');
      await tester.tap(find.text('Forces'));
      await tester.pumpAndSettle();
      expect(opened, 'b');
      await screen('b', 'Forces');
      expect(find.text('Backlinks'), findsOneWidget);
      expect(find.text('Application of'), findsOneWidget);
      await tester.tap(find.text('Vectors'));
      await tester.pumpAndSettle();
      expect(opened, 'a');
      await tester.tap(find.byTooltip('Remove connection'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(repo.links, isEmpty);
      expect(repo.notes, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );
}
