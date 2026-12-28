import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/science_lab/study_report.dart';

import 'learning_workspace_test.dart' show openHost, makeNote, forceModel;

void main() {
  test('report append reads latest text, deduplicates and survives archive restore', () async {
    final repo = await openHost();
    await repo.save(makeNote('report-note', 'Mechanics', 'alice'));
    await repo.saveFormulaPin('report-note', 'alice', forceModel());
    final p = (await repo.listFormulaPins('report-note', 'alice')).single;
    final report = StudyReport.fromPin(p)!.section('Check acceleration units.');
    const oldSection = StudySection(
      title: 'Earlier notes',
      text: 'Keep existing text.',
    );
    await repo.saveStudyContent(
      'report-note',
      'alice',
      StudyContent.create([oldSection], ['Physics']),
      expected: const StudyContent.empty(),
    );
    final result = await repo.appendStudySection(
      'report-note',
      'alice',
      report,
    );
    expect(result.sections.length, 2);
    expect(result.sections.first.text, oldSection.text);
    expect(result.subjects, ['Physics']);
    final retry = await repo.appendStudySection('report-note', 'alice', report);
    expect(retry.sections.length, 2);
    await expectLater(
      repo.appendStudySection('report-note', 'bob', report),
      throwsA(isA<StateError>()),
    );
    final backup = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(backup.bytes), 'bob');
    final restored = (await repo.listNotesForUser('bob')).single;
    expect(restored.studyContent.sections.last.text, report.text);
    expect(restored.studyContent.subjects, ['Physics']);
    expect(restored.strokes.single.points.single.x, 15);
    expect((await repo.listFormulaPins(restored.id, 'bob')).length, 1);
  });

  test(
    'full notebook refuses append without losing existing sections',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('full', 'Full notebook', 'alice'));
      final sections = List.generate(
        StudyContent.maxSections,
        (i) => StudySection(title: 'Section $i', text: 'Existing text $i'),
      );
      await repo.saveStudyContent(
        'full',
        'alice',
        StudyContent.create(sections, ['Physics']),
        expected: const StudyContent.empty(),
      );
      await expectLater(
        repo.appendStudySection(
          'full',
          'alice',
          const StudySection(title: 'New report', text: 'Computed result'),
        ),
        throwsFormatException,
      );
      final note = (await repo.getById('full', ownerId: 'alice'))!;
      expect(note.studyContent.sections.length, StudyContent.maxSections);
      expect(note.studyContent.sections.last.text, sections.last.text);
    },
  );
}
