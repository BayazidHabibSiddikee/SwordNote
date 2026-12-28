import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/canvas/data/canvas_repository.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/projects/domain/study_projects.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';
import 'package:swordnote/features/study/domain/revision_planner.dart';

import '../archive/study_archive_repository_test.dart' show HostDatabase;

class HostCanvasRepository extends CanvasRepository {
  HostCanvasRepository(this.host);
  final HostDatabase host;
  @override
  Future<Database> get database async => host;
}

final at = DateTime.utc(2026, 12, 23);
const card = CanvasFlashcard(
  front: 'What changes weight?',
  back: 'Mass and gravitational acceleration',
);
CanvasNote makeNote(String id, String title, String? owner) => CanvasNote(
  id: id,
  ownerUserId: owner,
  title: title,
  recognizedText: 'F = mg',
  strokes: const [
    CanvasStroke(
      points: [CanvasPoint(x: 15, y: 20, timestamp: 12)],
      pressures: [0.8],
      colorValue: 0xff112233,
      width: 3,
    ),
  ],
  flashcards: const [card],
  createdAt: at,
  updatedAt: at,
);
FormulaSnapshot forceModel() => FormulaSnapshot.capture(
  source: 'F = mg',
  model: FormulaParser().parse('F = mg').model!,
  values: {'m': 7.125, 'g': 8},
  axis: 'g',
  domainMin: 5,
  domainMax: 10,
);

Future<HostCanvasRepository> openHost() async {
  final db = HostDatabase(
    await Process.start('python3', ['test/storage/archive_sqlite_bridge.py']),
  );
  addTearDown(db.close);
  return HostCanvasRepository(db);
}

void main() {
  test(
    'actual learning loop: ink, experiment, source, recall, project, archive, reopen',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('physics', 'Physics experiment', 'alice'));
      await repo.save(
        makeNote('engineering', 'Engineering application', 'alice'),
      );
      await repo.save(makeNote('foreign', 'Other account private', 'bob'));
      await repo.saveFormulaPin('physics', 'alice', forceModel());
      final source = await repo.addReadingSource(
        'physics',
        'alice',
        StudySourceDraft.create(
          title: 'Lecture note',
          origin: 'Physics lecture',
          body: 'Force\nF = mg\nMass in kilograms',
        ),
      );
      final annotation = await repo.saveSourceAnnotation(
        'physics',
        source.id,
        'alice',
        2,
        3,
        'Apply to the load calculation.',
      );
      await repo.saveStudyContent(
        'physics',
        'alice',
        StudyContent.create(
          [
            StudySection(
              title: 'Source citation',
              text: annotation.studyText(source),
            ),
            const StudySection(
              title: 'My explanation',
              text: 'A 7.125 kg mass at 8 m/s² weighs 57 N.',
            ),
          ],
          ['Physics', 'Math', 'Engineering'],
        ),
        expected: const StudyContent.empty(),
      );
      final progress = await repo.recordCardReview(
        'physics',
        'alice',
        card,
        RecallRating.recalled,
        at,
      );
      expect(progress.dueAt, at.add(const Duration(days: 1)));
      await repo.createStudyProject('alice', 'Cross-disciplinary project');
      final project = (await repo.listStudyProjects('alice')).single;
      await repo.addStudyProjectNote(project.id, 'alice', 'physics');
      await repo.addStudyProjectNote(project.id, 'alice', 'engineering');
      await repo.addStudyConnection(
        'physics',
        'engineering',
        'alice',
        StudyRelation.appliesTo,
      );
      // Overwriting the same owner's base row must not discard side data.
      await repo.save(makeNote('physics', 'Physics experiment', 'alice'));
      final initial = await repo.getById('physics', ownerId: 'alice');
      expect(initial!.studyContent.sections.length, 2);
      expect(initial.strokes.single.points.single.x, 15);
      final backup = await repo.archive.capture('alice');
      expect(backup.counts['canvas_notes'], 2);
      expect(backup.counts['note_formula_pins'], 1);
      expect(backup.counts['note_card_reviews'], 1);
      expect(backup.counts['study_project_notes'], 2);
      await repo.archive.restore(StudyArchive.parse(backup.bytes), 'bob');
      final restored = (await repo.listNotesForUser(
        'bob',
      )).firstWhere((n) => n.title == 'Physics experiment');
      final engineering = (await repo.listNotesForUser(
        'bob',
      )).firstWhere((n) => n.title == 'Engineering application');
      expect(restored.id, isNot('physics'));
      expect(restored.recognizedText, 'F = mg');
      expect(restored.strokes.single.points.single.y, 20);
      expect(restored.studyContent.subjects, [
        'Physics',
        'Math',
        'Engineering',
      ]);
      expect(
        restored.studyContent.sections.first.text,
        annotation.studyText(source),
      );
      final pin = (await repo.listFormulaPins(
        restored.id,
        'bob',
      )).single.snapshot!;
      expect(pin.model.evaluate(pin.values), 57);
      expect(pin.axis, 'g');
      final newSource = (await repo.listReadingSources(
        restored.id,
        'bob',
      )).single;
      expect(newSource.id, isNot(source.id));
      final newAnnotation = (await repo.listSourceAnnotations(
        restored.id,
        newSource.id,
        'bob',
      )).single;
      expect(newAnnotation.quote, 'F = mg\nMass in kilograms');
      expect(newAnnotation.digest, annotation.digest);
      final history = (await repo.listCardReviews(
        'bob',
      )).singleWhere((r) => r.noteId == restored.id);
      expect(history.progress!.encode(), progress.encode());
      final newProject = (await repo.listStudyProjects('bob')).single;
      expect(newProject.noteIds.toSet(), {restored.id, engineering.id});
      expect(
        (await repo.listStudyConnections(
          restored.id,
          'bob',
        )).single.otherNoteId,
        engineering.id,
      );
      expect(
        (await repo.listStudyConnections(
          engineering.id,
          'bob',
        )).single.outgoing,
        isFalse,
      );
      expect(
        (await repo.getById('foreign', ownerId: 'bob'))!.title,
        'Other account private',
      );
      expect(
        (await repo.getById(
          'physics',
          ownerId: 'alice',
        ))!.studyContent.sections.length,
        2,
      );
    },
  );

  test(
    'actual SQLite prevents cross-owner reads and overwrites, explicit guest claim preserves side data',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('alice-note', 'Alice private', 'alice'));
      await repo.save(makeNote('bob-note', 'Bob private', 'bob'));
      await repo.save(makeNote('guest', 'Guest draft', null));
      expect((await repo.listNotes()).map((n) => n.id), ['guest']);
      expect(
        (await repo.listNotes(ownerId: 'alice')).map((n) => n.id).toSet(),
        {'alice-note', 'guest'},
      );
      expect(await repo.getById('alice-note'), isNull);
      expect(await repo.getById('alice-note', ownerId: 'bob'), isNull);
      await expectLater(
        repo.save(makeNote('alice-note', 'Replaced', 'bob'), claimGuest: true),
        throwsStateError,
      );
      await expectLater(
        repo.save(makeNote('alice-note', 'Replaced', null)),
        throwsStateError,
      );
      await repo.updateRecognizedText('alice-note', 'Injected', ownerId: 'bob');
      expect(
        (await repo.getById('alice-note', ownerId: 'alice'))!.recognizedText,
        'F = mg',
      );
      await repo.saveFormulaPin('guest', null, forceModel());
      await repo.saveStudyContent(
        'guest',
        null,
        StudyContent.create(
          [const StudySection(title: 'A', text: 'Guest text')],
          ['Physics'],
        ),
        expected: const StudyContent.empty(),
      );
      await repo.recordCardReview(
        'guest',
        null,
        card,
        RecallRating.recalled,
        at,
      );
      final source = await repo.addReadingSource(
        'guest',
        null,
        StudySourceDraft.create(
          title: 'Guest source',
          origin: 'Local',
          body: 'F = mg',
        ),
      );
      await repo.saveSourceAnnotation(
        'guest',
        source.id,
        null,
        1,
        1,
        'Keep this',
      );
      await expectLater(
        repo.save(makeNote('guest', 'Implicit transfer', 'alice')),
        throwsStateError,
      );
      await repo.host.insert('note_study_content', {
        'note_id': 'guest',
        'owner_scope': 'account:alice',
        'payload': StudyContent.create([
          const StudySection(title: 'Conflict', text: 'Old isolated record'),
        ], []).encode(),
      });
      await expectLater(
        repo.save(
          makeNote('guest', 'Conflicting claim', 'alice'),
          claimGuest: true,
        ),
        throwsStateError,
      );
      expect(
        (await repo.getById('guest'))!.studyContent.sections.single.text,
        'Guest text',
      );
      expect(
        (await repo.listFormulaPins(
          'guest',
          null,
        )).single.snapshot!.values['m'],
        7.125,
      );
      await repo.host.delete(
        'note_study_content',
        where: 'note_id=? AND owner_scope=?',
        whereArgs: ['guest', 'account:alice'],
      );
      await repo.save(
        makeNote('guest', 'Claimed draft', 'alice'),
        claimGuest: true,
      );
      expect(await repo.getById('guest'), isNull);
      expect(await repo.getById('guest', ownerId: 'bob'), isNull);
      final claimed = await repo.getById('guest', ownerId: 'alice');
      expect(claimed!.studyContent.sections.single.text, 'Guest text');
      expect(
        (await repo.listFormulaPins(
          'guest',
          'alice',
        )).single.snapshot!.values['m'],
        7.125,
      );
      expect(
        (await repo.listCardReviews('alice')).single.progress!.attempts,
        1,
      );
      expect(
        (await repo.listSourceAnnotations(
          'guest',
          source.id,
          'alice',
        )).single.comment,
        'Keep this',
      );
      expect(await repo.listReadingSources('guest', 'bob'), isEmpty);
      await expectLater(
        repo.save(
          makeNote('guest', 'Another transfer', 'bob'),
          claimGuest: true,
        ),
        throwsStateError,
      );
      expect(
        (await repo.getById('guest', ownerId: 'alice'))!.title,
        'Claimed draft',
      );
    },
  );
}
