import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/algebra_tutor.dart';
import 'package:swordnote/features/science_lab/physics_tutor.dart';
import 'package:swordnote/features/science_lab/written_solve_problem.dart';
import 'package:swordnote/features/science_lab/formula_solve.dart';
import 'package:swordnote/features/science_lab/physics_practice_examples_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/practice_attempt_snapshot.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

const area =
    'Find the contact area of a surface under a normal force of 120 N at a pressure of 60 Pa';
const current =
    'Find the current of a circuit with electrical power 30 W and voltage 12 V';
const volume =
    'Find the volume of an object with mass 6 kg and density 15 kg/m³';
const momentum =
    'Find the mass of an object with momentum 8 kg·m/s and speed 2 m/s';
const wave =
    'Find the wavelength of a wave with speed 6 m/s and frequency 2 Hz';
PhysicsTutor tutor(String s) =>
    PhysicsTutor.fromProblem(WrittenSolveProblem.tryParse(s))!;
TutorStep step(PhysicsTutor t, TutorKind k) =>
    t.steps.singleWhere((s) => s.kind == k);
Finder key(String k) => find.byKey(ValueKey(k));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test('five more actual written SI inverse types match exact solver quantities and tutor', () {
    for (final (
          source,
          axis,
          output,
          fixed,
          rearrangement,
          numerator,
          denominator,
          result,
          unit,
        )
        in [
          (area, 'A', '60', '120', 'A = F/P', '120', '60', '2', 'm²'),
          (current, 'I', '30', '12', 'I = P/V', '30', '12', '2.5', 'A'),
          (volume, 'V', '15', '6', 'V = m/ρ', '6', '15', '0.4', 'm³'),
          (momentum, 'm', '8', '2', 'm = p/v', '8', '2', '4', 'kg'),
          (wave, 'L', '6', '2', 'λ = v/f', '6', '2', '3', 'm'),
        ]) {
      final t = tutor(source);
      expect(t.question.unknown, axis);
      expect(t.question.source, source);
      final s = FormulaSolver.solve(
        model: t.question.model,
        axis: axis,
        values: t.question.values,
        target: t.question.target,
        lower: t.question.lower,
        upper: t.question.upper,
      );
      expect(s.status, FormulaSolveStatus.unique, reason: source);
      expect(
        s.solutions.single.value,
        closeTo(double.parse(result), 1e-10),
        reason: source,
      );
      expect(
        step(t, TutorKind.knownQuantities).check([output, fixed]).status,
        TutorCheck.correct,
      );
      expect(
        step(t, TutorKind.rearrange).check([rearrangement]).status,
        TutorCheck.correct,
      );
      expect(
        step(t, TutorKind.substitute).check([numerator, denominator]).status,
        TutorCheck.correct,
      );
      expect(
        step(t, TutorKind.calculateQuantity).check([result]).status,
        TutorCheck.correct,
      );
      expect(
        step(t, TutorKind.siUnit).check([unit]).status,
        TutorCheck.correct,
      );
    }
    final p = tutor(area);
    expect(
      step(p, TutorKind.substitute).check(['60', '120']).status,
      TutorCheck.incorrect,
    );
    expect(
      step(p, TutorKind.rearrange).hint(1, ['A = P/F']),
      contains('unknown positive denominator'),
    );
    expect(
      step(p, TutorKind.substitute).hint(2, ['60', '120']),
      contains('normal force (f)'),
    );
    expect(
      step(p, TutorKind.calculateQuantity).hint(2, ['.5']),
      contains('Divide (120) by (60)'),
    );
    final d = tutor(volume);
    expect(
      step(d, TutorKind.substitute).check(['15', '6']).status,
      TutorCheck.incorrect,
    );
    expect(
      step(d, TutorKind.calculateQuantity).hint(2, ['2.5']),
      contains('Divide (6) by (15)'),
    );
    expect(step(tutor(wave), TutorKind.calculateQuantity).fields, ['λ (m)']);
  });

  test('new strict SI templates support changed values and Bangla digits without mixing dimensions', () {
    final a = tutor(
      'Find the contact area of a surface under a normal force of ৯০ N at a pressure of ৩০ Pa',
    );
    expect(
      step(a, TutorKind.calculateQuantity).check(['3']).status,
      TutorCheck.correct,
    );
    final d = tutor(
      'Find the volume of an object with mass 5 kg and density 3 kg/m^3',
    );
    expect(
      step(d, TutorKind.calculateQuantity).check(['5/3']).status,
      TutorCheck.correct,
    );
    expect(step(d, TutorKind.calculateQuantity).expected, ['1.667']);
    expect(
      step(
        tutor(
          'Find the mass of an object with momentum 9 kg m/s and speed 2 m/s',
        ),
        TutorKind.calculateQuantity,
      ).check(['4.5']).status,
      TutorCheck.correct,
    );
    expect(
      step(
        tutor(
          'Find the mass of an object with momentum 9 kg*m/s and speed 2 m/s',
        ),
        TutorKind.calculateQuantity,
      ).check(['4.5']).status,
      TutorCheck.correct,
    );
    for (final bad in [
      'Find the contact area of a surface under a normal force of 120 N at a pressure of 0 Pa',
      'Find the contact area of a surface under a normal force of 120 N at a pressure of 60 kPa',
      'Find the contact area of a surface under a normal force of 120 N at a pressure of 1 Pa',
      'Find the contact area of a surface under a normal force of 0 N at a pressure of 0 Pa',
      'Find the current of a circuit with electrical power 30 W and voltage 0 V',
      'Find the current of a circuit with electrical power 30 W and voltage 12 mV',
      'Find the volume of an object with mass 6 kg and density 0 kg/m³',
      'Find the volume of an object with mass 6 kg and density 1000 kg/m³',
      'Find the volume of an object with mass 6 kg and density 15 g/cm³',
      'Find the mass of an object with momentum 8 kg·m/s and speed 0 m/s',
      'Find the mass of an object with momentum 8 N and speed 2 m/s',
      'Find the wavelength of a wave with speed 6 m/s and frequency 0 Hz',
      'Find the wavelength of a wave with speed 6 m/s and frequency 2 kHz',
      'Find the wavelength of a wave with speed 6 m/s',
    ])
      expect(
        PhysicsTutor.fromProblem(WrittenSolveProblem.tryParse(bad)),
        isNull,
        reason: bad,
      );
  });

  test('all nine browseable original examples use actual exact solver-backed tutor', () {
    expect(PhysicsPracticeExamplesScreen.examples.length, 9);
    for (final e in PhysicsPracticeExamplesScreen.examples) {
      final t = tutor(e.question);
      expect(t.steps.length, greaterThanOrEqualTo(6));
      for (final s in t.steps)
        expect(s.check(s.expected).status, TutorCheck.correct, reason: e.title);
    }
  });

  test('reverse pressure attempt validates reopens and archive restores under physics, not algebra', () async {
    final t = tutor(area);
    final records = [
      for (final s in t.steps)
        PracticeStepRecord(
          kind: s.kind,
          hints: s.kind == TutorKind.substitute ? 2 : 0,
          revealed: false,
          incorrect: s.kind == TutorKind.substitute ? 1 : 0,
          invalid: 0,
          lastWrong: s.kind == TutorKind.substitute ? ['60', '120'] : null,
          answer: s.expected,
        ),
    ];
    final snap = ExperimentSnapshot.practice(
      study: PracticeAttemptSnapshot.capture(area, records, physics: true),
    );
    final raw = jsonDecode(snap.encode()) as Map<String, dynamic>;
    expect(raw['worksheet'], 'physicsPractice');
    final recs = raw['records'] as List;
    final altered = [...recs];
    final i = t.steps.indexWhere((s) => s.kind == TutorKind.substitute);
    altered[i] = {
      ...(altered[i] as Map<String, dynamic>),
      'answer': ['60', '120'],
    };
    expect(
      () => ExperimentSnapshot.decode(jsonEncode({...raw, 'records': altered})),
      throwsFormatException,
    );
    final repo = await openHost();
    await repo.save(makeNote('p', 'Pressure', 'alice'));
    await repo.saveExperimentPin('p', 'alice', snap);
    expect(await repo.listFormulaPins('p', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
    final entry = SavedStudyEntry.fromPin(pin);
    expect(entry.subject, SavedStudySubject.physics);
    expect(entry.experiment!.practice!.difficultKinds, [TutorKind.substitute]);
    final retry = entry.experiment!.practice!.tutor.focus([
      TutorKind.substitute,
    ])!;
    expect(retry.steps.single.expected, ['120', '60']);
    expect(
      StudyReport.fromPin(pin)!.evidence,
      contains('Last incorrect answer: 60 · 120'),
    );
  });

  testWidgets(
    'new practice example picker preserves original draft and opens the actual tutor before answers',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: 'F = mg')),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-physics-practice-examples'));
      await tap(t, key('physics-practice-example-4'));
      await tap(t, find.text('Keep input'));
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        'F = mg',
      );
      await tap(t, key('open-physics-practice-examples'));
      await tap(t, key('physics-practice-example-4'));
      await tap(t, find.text('Use example'));
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        area,
      );
      await tap(t, key('open-written-practice'));
      expect(find.text('Physics practice'), findsOneWidget);
      expect(t.widget<SelectableText>(key('tutor-source')).data, area);
      expect(key('solve-root-0'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
