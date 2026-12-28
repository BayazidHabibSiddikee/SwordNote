import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/binary_classification_study.dart';
import 'package:swordnote/features/science_lab/gradient_descent_study.dart';
import 'package:swordnote/features/science_lab/logistic_training_study.dart';
import 'package:swordnote/features/science_lab/probability_calibration_study.dart';
import 'package:swordnote/features/science_lab/ranking_curves_study.dart';
import 'package:swordnote/features/science_lab/ridge_regression_study.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import 'learning_workspace_test.dart' show openHost, makeNote;

void main() {
  test('recent ML studies: actual SQLite search, reports, isolation and archive restoration', () async {
    final repo = await openHost();
    await repo.save(makeNote('ml', 'College ML notebook', 'alice'));
    await repo.save(makeNote('foreign', 'Other notebook', 'bob'));
    final ridge = RidgeRegressionStudy.parse(
      RidgeRegressionStudy.shrinkExample,
    );
    final models = [
      ExperimentSnapshot.ridgeRegression(
        source: ridge.request,
        study: ridge.withView(at: 0, revealed: true),
      ),
      ExperimentSnapshot.probabilityCalibration(
        source: ProbabilityCalibrationStudy.confidenceExample,
        study: ProbabilityCalibrationStudy.parse(
          ProbabilityCalibrationStudy.confidenceExample,
        ),
      ),
      ExperimentSnapshot.logisticTraining(
        source: LogisticTrainingStudy.balancedExample,
        study: LogisticTrainingStudy.parse(
          LogisticTrainingStudy.balancedExample,
        ),
      ),
      ExperimentSnapshot.rankingCurves(
        source: RankingCurvesStudy.mixedExample,
        study: RankingCurvesStudy.parse(RankingCurvesStudy.mixedExample),
      ),
      ExperimentSnapshot.binaryClassification(
        source: BinaryClassificationStudy.mixedExample,
        study: BinaryClassificationStudy.parse(
          BinaryClassificationStudy.mixedExample,
        ),
      ),
      ExperimentSnapshot.gradientDescent(
        source: GradientDescentStudy.anisotropicExample,
        study: GradientDescentStudy.parse(
          GradientDescentStudy.anisotropicExample,
        ),
      ),
    ];
    for (final model in models) {
      await repo.saveExperimentPin('ml', 'alice', model);
    }
    final pins = await repo.listFormulaPins('ml', 'alice');
    expect(pins, hasLength(models.length));
    expect(await repo.listFormulaPins('ml', 'bob'), isEmpty);
    final entries = pins.map(SavedStudyEntry.fromPin).toList();
    expect(entries.every((e) => e.available), isTrue);
    for (final entry in entries) {
      final report = StudyReport.fromEntry(entry)!;
      expect(report.fitsSection, isTrue, reason: entry.title);
      await repo.appendStudySection(
        'ml',
        'alice',
        report.section('Reviewed independently.'),
      );
      final found = await StudySearch(repo).run(
        entry.title,
        'alice',
        current: () => true,
        kind: StudyMatchKind.visual,
      );
      expect(
        found!.matches.any(
          (m) => m.pinId == entry.pin.id && m.label == entry.title,
        ),
        isTrue,
        reason: entry.title,
      );
      final foreign = await StudySearch(repo).run(
        entry.title,
        'bob',
        current: () => true,
        kind: StudyMatchKind.visual,
      );
      expect(foreign!.matches, isEmpty);
    }
    final archive = await repo.archive.capture('alice');
    expect(archive.counts['note_formula_pins'], models.length);
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final restored = (await repo.listNotesForUser('bob'))
        .singleWhere((n) => n.title == 'College ML notebook');
    final restoredPins = await repo.listFormulaPins(restored.id, 'bob');
    expect(
      restoredPins.map((p) => p.payload).toSet(),
      pins.map((p) => p.payload).toSet(),
    );
    expect(restored.studyContent.sections.length, models.length);
    final recoveredRidge = restoredPins
        .map(SavedStudyEntry.fromPin)
        .singleWhere((e) => e.experiment!.isRidgeRegression);
    expect(
      recoveredRidge.experiment!.ridgeRegression!.request,
      ridge.withView(at: 0, revealed: true).request,
    );
    expect(
      StudyReport.fromEntry(recoveredRidge)!.evidence,
      contains('Final test at validation choice: 0'),
    );
    final search = await StudySearch(repo).run(
      'Ridge regularization',
      'bob',
      current: () => true,
      kind: StudyMatchKind.visual,
    );
    expect(search!.matches.single.pinId, recoveredRidge.pin.id);
    expect(search.matches.single.noteId, restored.id);
    expect(await repo.listFormulaPins(restored.id, 'alice'), isEmpty);
    expect(await repo.listFormulaPins('foreign', 'bob'), isEmpty);
  });
}
