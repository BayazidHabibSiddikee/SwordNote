import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/physics_tutor.dart';
import 'package:swordnote/features/science_lab/algebra_tutor.dart';
import 'package:swordnote/features/science_lab/written_solve_problem.dart';
import 'package:swordnote/features/science_lab/practice_attempt_snapshot.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

const weight =
    'Find the mass of an object with weight 98.1 N at gravitational acceleration 9.81 m/s²';
const force = 'Find the acceleration of a 3 kg mass under a net force of 12 N';
const energy = 'Find the speed of a 3 kg mass with kinetic energy 24 J';
const circuit =
    'Find the resistance of a resistor with voltage 10 V and current 2 A';
PhysicsTutor tutor(String source) =>
    PhysicsTutor.fromProblem(WrittenSolveProblem.tryParse(source))!;
TutorStep step(PhysicsTutor t, TutorKind k) =>
    t.steps.singleWhere((s) => s.kind == k);
Finder key(String s) => find.byKey(ValueKey(s));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> enter(WidgetTester t, int i, String v) async {
  await reveal(t, key('tutor-input-$i'));
  await t.enterText(key('tutor-input-$i'), v);
  FocusManager.instance.primaryFocus?.unfocus();
  t.testTextInput.hide();
  await t.pumpAndSettle();
}

PracticeAttemptSnapshot complete(String source) {
  final t = tutor(source);
  return PracticeAttemptSnapshot.capture(source, [
    for (final s in t.steps)
      PracticeStepRecord(
        kind: s.kind,
        hints: 0,
        revealed: false,
        incorrect: 0,
        invalid: 0,
        lastWrong: null,
        answer: s.expected,
      ),
  ], physics: true);
}

void main() {
  test('four actual SI inverse problems generate known quantities, rearrangement, substitutions and units', () {
    for (final (source, inputA, inputB, rearranged, numerator, value, unit) in [
      (weight, '98.1', '9.81', 'm = F/g', '98.1', '10', 'kg'),
      (force, '12', '3', 'a = F/m', '12', '4', 'm/s²'),
      (energy, '24', '3', 'v = √(2K/m)', '48', '4', 'm/s'),
      (circuit, '10', '2', 'R = V/I', '10', '5', 'Ω'),
    ]) {
      final t = tutor(source);
      expect(t.isPhysics, isTrue);
      expect(t.question.source, source);
      expect(
        step(t, TutorKind.knownQuantities).check([inputA, inputB]).status,
        TutorCheck.correct,
      );
      expect(
        step(t, TutorKind.rearrange).check([rearranged]).status,
        TutorCheck.correct,
      );
      expect(
        step(t, TutorKind.substitute).check([numerator, inputB]).status,
        TutorCheck.correct,
      );
      expect(
        step(t, TutorKind.calculateQuantity).check([value]).status,
        TutorCheck.correct,
      );
      expect(
        step(t, TutorKind.siUnit).check([unit]).status,
        TutorCheck.correct,
      );
      expect(
        step(t, TutorKind.siUnit).check([
          step(t, TutorKind.siUnit).choices.firstWhere((s) => s != unit),
        ]).status,
        TutorCheck.incorrect,
      );
    }
    expect(
      step(tutor(energy), TutorKind.squaredQuantity).check(['16']).status,
      TutorCheck.correct,
    );
    final w = tutor(weight);
    expect(
      step(w, TutorKind.knownQuantities).hint(2, ['98.1', '10']),
      contains('m/s²'),
    );
    expect(
      step(w, TutorKind.rearrange).hint(2, ['m = F·g']),
      contains('Divide weight'),
    );
    expect(
      step(tutor(energy), TutorKind.calculateQuantity).check(['-4']).status,
      TutorCheck.incorrect,
    );
  });

  test('exact SI ratios or explicitly rounded values; irrational and tiny positive speeds/accelerations handled without guessing', () {
    final third = step(
      tutor('Find the acceleration of a 3 kg mass under a net force of 1 N'),
      TutorKind.calculateQuantity,
    );
    expect(third.expected, ['0.333']);
    expect(third.check(['1/3']).status, TutorCheck.correct);
    expect(third.check(['0.333']).status, TutorCheck.correct);
    expect(third.check(['0.334']).status, TutorCheck.incorrect);
    final tie = step(
      tutor('Find the acceleration of a 16 kg mass under a net force of 1 N'),
      TutorKind.calculateQuantity,
    );
    expect(tie.expected, ['0.063']);
    expect(tie.check(['1/16']).status, TutorCheck.correct);
    final radical = step(
      tutor('Find the speed of a 2 kg mass with kinetic energy 3 J'),
      TutorKind.calculateQuantity,
    );
    expect(radical.expected, ['1.732']);
    expect(radical.exactAlternative, isNull);
    expect(radical.check(['1.732']).status, TutorCheck.correct);
    expect(radical.check(['1.731']).status, TutorCheck.incorrect);
    final small = step(
      tutor(
        'Find the acceleration of a 20 kg mass under a net force of 0.000001 N',
      ),
      TutorKind.calculateQuantity,
    );
    expect(small.expected, ['0.000000050']);
    expect(small.check(['0']).status, TutorCheck.incorrect);
    expect(small.check(['1/20000000']).status, TutorCheck.correct);
    expect(
      step(
        tutor('Find the speed of a 2 kg mass with kinetic energy 0 J'),
        TutorKind.calculateQuantity,
      ).check(['0']).status,
      TutorCheck.correct,
    );
    expect(
      step(
        tutor('Find the acceleration of a ৩ kg mass under a net force of ১২ N'),
        TutorKind.knownQuantities,
      ).check(['১২', '৩']).status,
      TutorCheck.correct,
    );
  });

  test('unresolved, zero divisor, out-of-model, incomplete, multi-unit or nonphysics requests are not coached', () {
    for (final source in [
      'Find the resistance of a resistor with voltage 10 V and current 0 A',
      'Find the resistance of a resistor with voltage 0 V and current 0 A',
      'Find the resistance of a resistor with voltage 100 V and current 1 A',
      'Find the acceleration of a 0 kg mass under a net force of 12 N',
      'Find the acceleration of a 3 kg mass under a net force of 120 N',
      'Find the mass of an object with weight 98.1 N',
      'Find the resistance of a resistor with voltage 10 V and current 2 mA',
      'Find the speed of a 3 kg mass with kinetic energy -24 J',
      'solve x²=4',
      'solve 2x+3=x+7',
    ])
      expect(
        PhysicsTutor.fromProblem(WrittenSolveProblem.tryParse(source)),
        isNull,
        reason: source,
      );
  });

  test('physics practice snapshots remain distinct from strict algebra snapshots and roundtrip archive', () async {
    final attempt = complete(circuit);
    final snapshot = ExperimentSnapshot.practice(study: attempt);
    final raw = jsonDecode(snapshot.encode()) as Map<String, dynamic>;
    expect(raw['worksheet'], 'physicsPractice');
    expect(
      ExperimentSnapshot.decode(snapshot.encode()).practice!.isPhysics,
      isTrue,
    );
    expect(
      () => ExperimentSnapshot.decode(
        jsonEncode({...raw, 'worksheet': 'algebraPractice'}),
      ),
      throwsFormatException,
    );
    expect(
      () => ExperimentSnapshot.decode(jsonEncode({...raw, 'source': force})),
      throwsFormatException,
    );
    final records = raw['records'] as List;
    final bad = [...records];
    bad[bad.length - 1] = {
      ...(bad.last as Map<String, dynamic>),
      'answer': ['A'],
    };
    expect(
      () => ExperimentSnapshot.decode(jsonEncode({...raw, 'records': bad})),
      throwsFormatException,
    );
    final repo = await openHost();
    await repo.save(makeNote('physics', 'Physics notes', 'alice'));
    await repo.saveExperimentPin('physics', 'alice', snapshot);
    expect(await repo.listFormulaPins('physics', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
    final saved = SavedStudyEntry.fromPin(pin);
    expect(saved.title, 'Physics practice attempt');
    expect(saved.subject, SavedStudySubject.electrical);
    expect(saved.experiment!.practice!.records.last.answer, ['Ω']);
    expect(
      StudyReport.fromPin(pin)!.evidence,
      contains('Checked correct answer: Ω'),
    );
  });

  testWidgets(
    'actual notebook physics hints guide every step before solution, save and reopen private evidence',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(1.2)),
            child: child!,
          ),
          home: VisualStudyLibraryScreen(
            noteTitle: 'Physics',
            initialText: force,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong route'),
            saveExperiment: (s) async => pins.add(
              SavedFormulaPin(
                id: 'p',
                payload: s.encode(),
                createdAt: DateTime.utc(2026),
              ),
            ),
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.text('New visualization'));
      await tap(t, key('open-written-practice'));
      expect(find.text('Physics practice'), findsOneWidget);
      expect(key('solve-root-0'), findsNothing);
      await tap(t, key('tutor-choice-Acceleration (a)'));
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      await enter(t, 0, '12');
      await enter(t, 1, '3');
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      await tap(t, key('tutor-choice-a = F·m'));
      await tap(t, key('tutor-check'));
      expect(key('tutor-next'), findsNothing);
      await tap(t, key('tutor-hint'));
      expect(
        t.widget<Text>(key('tutor-hint-text')).data,
        contains('dividing both sides'),
      );
      await tap(t, key('tutor-choice-a = F/m'));
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      await enter(t, 0, '12');
      await enter(t, 1, '3');
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      await enter(t, 0, '4');
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      await tap(t, key('tutor-choice-kg'));
      await tap(t, key('tutor-check'));
      expect(key('tutor-next'), findsNothing);
      await tap(t, key('tutor-choice-m/s²'));
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      await tap(t, key('tutor-save-attempt'));
      expect(pins.single.experimentSnapshot!.practice!.isPhysics, isTrue);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        force,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Physics practice attempt'));
      await reveal(t, key('practice-review-wrong-rearrange'));
      expect(
        t.widget<SelectableText>(key('practice-review-wrong-rearrange')).data,
        'Last incorrect answer: a = F·m',
      );
      await tap(t, key('practice-retry-difficult'));
      expect(t.widget<Text>(key('tutor-progress')).data, 'Step 1 of 2');
      expect(
        t.widget<Text>(key('tutor-step-title')).data,
        'Rearrange the equation',
      );
      expect(t.takeException(), isNull);
    },
  );
}
