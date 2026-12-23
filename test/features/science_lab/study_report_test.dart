import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/biology/diffusion_study.dart';
import 'package:swordnote/features/science_lab/chemistry_snapshot.dart';
import 'package:swordnote/features/science_lab/concentration_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/study_report_screen.dart';
import 'package:swordnote/features/science_lab/vector_snapshot.dart';
import 'package:swordnote/features/science_lab/vector_study.dart';

import 'chemical_composition_screen_test.dart' show reveal;

SavedFormulaPin pin(String payload) => SavedFormulaPin(
  id: 'saved',
  payload: payload,
  createdAt: DateTime.utc(2026),
);

void main() {
  test(
    'report captures edited diffusion inputs, computed result and caveat',
    () {
      final snapshot = ExperimentSnapshot.diffusion(
        source: DiffusionStudy.example,
        study: DiffusionStudy(left: 90, right: 10, exchange: .5),
        step: 1,
      );
      final report = StudyReport.fromPin(pin(snapshot.encode()))!;
      expect(report.evidence, contains(DiffusionStudy.example));
      expect(report.evidence, contains('left 90.0, right 10.0'));
      expect(report.evidence, contains('Computed left: 50.0 mmol/L'));
      expect(report.evidence, contains('Conserved total solute: 100.0 mmol'));
      expect(report.evidence, contains('not physical time'));
      expect(
        report.section('Gradient decreased').text,
        endsWith('Gradient decreased'),
      );
      expect(() => report.section('a' * 1501), throwsFormatException);
    },
  );

  test('report preserves edited observations and undefined fit honestly', () {
    final snapshot = ExperimentSnapshot.data(
      source: 'Data: (1, 2), (2, 4)',
      pairs: 'Data: (5, 1), (5, 4)',
      xLabel: 'Time (s)',
      yLabel: 'Distance (m)',
      showFit: false,
    );
    final report = StudyReport.fromPin(pin(snapshot.encode()))!;
    expect(report.evidence, contains('Saved pairs: Data: (5, 1), (5, 4)'));
    expect(report.evidence, contains('Time (s)'));
    expect(report.evidence, contains('Fit display: off'));
    expect(report.evidence, contains('Linear fit undefined'));
    expect(report.section('').text, endsWith('(Not yet recorded)'));
    expect(StudyReport.fromPin(pin('{"version":99}')), isNull);
  });

  test('formula, vector and chemistry reports recompute from saved values', () {
    final model = FormulaParser().parse('F = mg').model!;
    final a = FormulaSnapshot.capture(
      source: 'F = mg',
      model: model,
      values: {'m': 5, 'g': 9.81},
      axis: 'm',
      domainMin: 1,
      domainMax: 10,
    );
    expect(StudyReport.fromPin(pin(a.encode()))!.evidence, contains('49.05'));
    final b = VectorSnapshot.capture(
      source: 'vectors (3, 4) + (-1, 2)',
      model: VectorStudy(StudyVector(3, 4), StudyVector(-1, 2)),
    );
    expect(
      StudyReport.fromPin(pin(b.encode()))!.evidence,
      contains('Computed A+B = (2.0, 6.0)'),
    );
    final c = ChemistrySnapshot.dilution(
      source: 'Dilution of NaCl',
      amount: 1,
      amountUnit: AmountUnit.moles,
      initialVolume: 1,
      initialUnit: SolutionVolumeUnit.litres,
      finalVolume: 2,
      finalUnit: SolutionVolumeUnit.litres,
    );
    final evidence = StudyReport.fromPin(pin(c.encode()))!.evidence;
    expect(evidence, contains('Final concentration: 0.5 mol/L'));
    expect(evidence, contains('CIAAW Abridged Standard Atomic Weights 2024'));
    final composition = ChemistrySnapshot.composition(
      source: 'Composition of H2O',
      amount: 1,
      amountUnit: AmountUnit.moles,
    );
    expect(
      StudyReport.fromPin(pin(composition.encode()))!.evidence,
      contains('H: 2, O: 1'),
    );
  });

  testWidgets(
    'compact report retry retains reflection and prevents duplicate writes',
    (t) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final report = StudyReport.fromPin(
        pin(
          ExperimentSnapshot.diffusion(
            source: DiffusionStudy.example,
            study: DiffusionStudy.parse(DiffusionStudy.example),
            step: 2,
          ).encode(),
        ),
      )!;
      int attempts = 0;
      String? saved;
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              child: const Text('Open'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => StudyReportScreen(
                    report: report,
                    onSave: (section) async {
                      attempts++;
                      if (attempts == 1) throw StateError('disk full');
                      saved = section.text;
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open'));
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const ValueKey('report-reflection')),
        'Evidence, not guesswork.',
      );
      t.testTextInput.hide();
      await t.pumpAndSettle();
      final save = find.byKey(const ValueKey('save-study-report'));
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(find.textContaining('Could not add report'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Discard unsaved reflection?'), findsOneWidget);
      await t.tap(find.text('Keep editing'));
      await t.pumpAndSettle();
      final field = find.byKey(const ValueKey('report-reflection'));
      await reveal(t, field);
      expect(
        t.widget<TextField>(field).controller!.text,
        'Evidence, not guesswork.',
      );
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(attempts, 2);
      expect(saved, endsWith('Evidence, not guesswork.'));
      expect(find.text('Open'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
