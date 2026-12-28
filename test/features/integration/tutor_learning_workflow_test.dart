import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/science_lab/algebra_tutor.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/physics_practice_examples_screen.dart';
import 'package:swordnote/features/science_lab/practice_attempt_snapshot.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/export/notebook_text_export.dart';

import '../science_lab/chemical_composition_screen_test.dart' show reveal;
import 'learning_workspace_test.dart' show openHost, makeNote;

// Independently computed answers. Never derive these from TutorStep.expected.
// F/g=10; F/m=4; sqrt(2K/m)=4; V/I=5; F/P=2;
// P/V=2.5; m/rho=0.4; p/v=4; v/f=3.
class Answer {
  const Answer(this.kind, this.values, {this.choice = false});
  final TutorKind kind;
  final List<String> values;
  final bool choice;
}

List<Answer> physicsAnswers(
  String unknown,
  String a,
  String b,
  String equation,
  String numerator,
  String denominator,
  String result,
  String unit, {
  String? squared,
}) => [
  Answer(TutorKind.unknownQuantity, [unknown], choice: true),
  Answer(TutorKind.knownQuantities, [a, b]),
  Answer(TutorKind.rearrange, [equation], choice: true),
  Answer(TutorKind.substitute, [numerator, denominator]),
  if (squared != null) Answer(TutorKind.squaredQuantity, [squared]),
  Answer(TutorKind.calculateQuantity, [result]),
  Answer(TutorKind.siUnit, [unit], choice: true),
];

final answers = [
  physicsAnswers(
    'Mass (m)',
    '98.1',
    '9.81',
    'm = F/g',
    '98.1',
    '9.81',
    '10',
    'kg',
  ),
  physicsAnswers(
    'Acceleration (a)',
    '12',
    '3',
    'a = F/m',
    '12',
    '3',
    '4',
    'm/s²',
  ),
  physicsAnswers(
    'Speed (v)',
    '24',
    '3',
    'v = √(2K/m)',
    '48',
    '3',
    '4',
    'm/s',
    squared: '16',
  ),
  physicsAnswers('Resistance (R)', '10', '2', 'R = V/I', '10', '2', '5', 'Ω'),
  physicsAnswers(
    'Contact area (A)',
    '60',
    '120',
    'A = F/P',
    '120',
    '60',
    '2',
    'm²',
  ),
  physicsAnswers('Current (I)', '30', '12', 'I = P/V', '30', '12', '5/2', 'A'),
  physicsAnswers('Volume (V)', '15', '6', 'V = m/ρ', '6', '15', '2/5', 'm³'),
  physicsAnswers('Mass (m)', '8', '2', 'm = p/v', '8', '2', '4', 'kg'),
  physicsAnswers('Wavelength (λ)', '6', '2', 'λ = v/f', '6', '2', '3', 'm'),
];

const algebra = <(String, List<Answer>)>[
  (
    'solve 2x+3=x+7',
    [
      Answer(TutorKind.collect, ['0', '1', '-4']),
      Answer(TutorKind.roots, ['4']),
    ],
  ),
  (
    'solve x/2=(x+1)/3',
    [
      Answer(TutorKind.collect, ['0', '1/6', '-1/3']),
      Answer(TutorKind.denominator, ['6']),
      Answer(TutorKind.clear, ['0', '1', '-2']),
      Answer(TutorKind.roots, ['2']),
    ],
  ),
  (
    'solve x²=2x+3',
    [
      Answer(TutorKind.collect, ['1', '-2', '-3']),
      Answer(TutorKind.discriminate, ['16']),
      Answer(TutorKind.count, ['2'], choice: true),
      Answer(TutorKind.roots, ['3', '-1']),
    ],
  ),
  (
    'solve .1x²=.2x-.1',
    [
      Answer(TutorKind.collect, ['1/10', '-1/5', '1/10']),
      Answer(TutorKind.denominator, ['10']),
      Answer(TutorKind.clear, ['1', '-2', '1']),
      Answer(TutorKind.discriminate, ['0']),
      Answer(TutorKind.count, ['1'], choice: true),
      Answer(TutorKind.roots, ['1']),
    ],
  ),
  (
    'solve .1x+.2x=.3x',
    [
      Answer(TutorKind.collect, ['0', '0', '0']),
      Answer(TutorKind.classify, ['Identity'], choice: true),
    ],
  ),
  (
    'solve 2x=2x+1',
    [
      Answer(TutorKind.collect, ['0', '0', '-1']),
      Answer(TutorKind.classify, ['No real solution'], choice: true),
    ],
  ),
  (
    'solve x²+x=x+2',
    [
      Answer(TutorKind.collect, ['1', '0', '-2']),
      Answer(TutorKind.discriminate, ['8']),
      Answer(TutorKind.count, ['2'], choice: true),
    ],
  ),
  (
    'solve x²+x=x-1',
    [
      Answer(TutorKind.collect, ['1', '0', '1']),
      Answer(TutorKind.discriminate, ['-4']),
      Answer(TutorKind.count, ['0'], choice: true),
    ],
  ),
];

Finder key(String name) => find.byKey(ValueKey(name));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> enter(WidgetTester t, int i, String text) async {
  await reveal(t, key('tutor-input-$i'));
  await t.enterText(key('tutor-input-$i'), text);
  FocusManager.instance.primaryFocus?.unfocus();
  t.testTextInput.hide();
  await t.pumpAndSettle();
}

Future<void> submit(WidgetTester t, Answer a) async {
  if (a.choice) {
    await tap(t, key('tutor-choice-${a.values.single}'));
  } else {
    for (final (i, v) in a.values.indexed) {
      await enter(t, i, v);
    }
  }
  await tap(t, key('tutor-check'));
  await reveal(t, key('tutor-feedback'));
  expect(
    t.widget<Text>(key('tutor-feedback')).data,
    startsWith('Correct'),
    reason: a.kind.name,
  );
  await tap(t, key('tutor-next'));
}

void main() {
  for (final (i, steps) in answers.indexed) {
    testWidgets(
      'physics example ${i + 1}: actual composer, independent answers, hints, saved attempt and review',
      (t) async {
        final size = i == 8 ? const Size(1024, 768) : const Size(360, 760);
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final pins = <SavedFormulaPin>[];
        final sections = <StudySection>[];
        final question = PhysicsPracticeExamplesScreen.examples[i].question;
        await t.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(1.35)),
              child: child!,
            ),
            home: VisualStudyLibraryScreen(
              noteTitle: 'Study notebook',
              initialText: 'F = mg',
              load: () async => List.of(pins.reversed),
              save: (_) async => throw StateError('wrong route'),
              saveExperiment: (s) async => pins.add(
                SavedFormulaPin(
                  id: 'pin-${pins.length}',
                  payload: s.encode(),
                  createdAt: DateTime.utc(2026, 1, pins.length + 1),
                ),
              ),
              onAddReport: (s) async => sections.add(s),
              remove: (_) async => throw StateError('unexpected deletion'),
            ),
          ),
        );
        await t.pumpAndSettle();
        await tap(t, find.text('New visualization'));
        await tap(t, key('open-physics-practice-examples'));
        await tap(t, key('physics-practice-example-$i'));
        await tap(t, find.text('Use example'));
        expect(
          t.widget<TextField>(key('visualization-input')).controller!.text,
          question,
        );
        await tap(t, key('open-written-practice'));
        expect(key('solve-root-0'), findsNothing);
        expect(key('tutor-revealed-answer'), findsNothing);
        expect(pins, isEmpty);
        for (final a in steps) {
          // Wrong numerator on every model. Hints must not implicitly reveal.
          if (a.kind == TutorKind.substitute) {
            await enter(t, 0, '0');
            await enter(t, 1, a.values[1]);
            await tap(t, key('tutor-check'));
            expect(key('tutor-next'), findsNothing);
            await tap(t, key('tutor-hint'));
            await tap(t, key('tutor-hint'));
            expect(key('tutor-revealed-answer'), findsNothing);
            expect(t.widget<Text>(key('tutor-hint-text')).data, isNotEmpty);
          }
          await submit(t, a);
          expect(t.takeException(), isNull);
        }
        await reveal(t, key('tutor-complete'));
        expect(key('tutor-complete'), findsOneWidget);
        expect(pins, isEmpty);
        await tap(t, key('tutor-save-attempt'));
        expect(pins, hasLength(1));
        final attempt = pins.single.experimentSnapshot!.practice!;
        expect(attempt.records.map((r) => r.kind), steps.map((a) => a.kind));
        expect(
          attempt.records.map((r) => r.answer),
          steps.map((a) => a.values),
        );
        expect(attempt.difficultKinds, [TutorKind.substitute]);
        expect(attempt.helped, 1);
        expect(attempt.independent, steps.length - 1);
        await t.pageBack();
        await t.pumpAndSettle();
        expect(
          t.widget<TextField>(key('visualization-input')).controller!.text,
          question,
        );
        await t.pageBack();
        await t.pumpAndSettle();
        await tap(t, find.text('Physics practice attempt'));
        await tap(t, key('practice-retry-difficult'));
        await reveal(t, key('tutor-progress'));
        expect(t.widget<Text>(key('tutor-progress')).data, 'Step 1 of 1');
        await submit(
          t,
          steps.singleWhere((a) => a.kind == TutorKind.substitute),
        );
        await tap(t, key('tutor-save-attempt'));
        expect(pins, hasLength(2));
        expect(pins.last.experimentSnapshot!.practice!.isFocused, isTrue);
        expect(pins.first.experimentSnapshot!.practice!.struggled, 1);
        await t.pageBack();
        await t.pumpAndSettle();
        await t.pageBack();
        await t.pumpAndSettle();
        // The original saved attempt remains available independently.
        await tap(t, key('study-report-pin-0'));
        await reveal(t, key('report-reflection'));
        await t.enterText(
          key('report-reflection'),
          'Checked the physical dimensions.',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        t.testTextInput.hide();
        await t.pumpAndSettle();
        await tap(t, key('save-study-report'));
        expect(
          sections.single.text,
          contains('Checked the physical dimensions.'),
        );
        expect(sections.single.text, contains('Last incorrect answer: 0'));
        expect(t.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'tablet algebra workflow checks exact balances and classifications without network or saving incomplete work',
    (t) async {
      t.view.physicalSize = const Size(1024, 768);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c)
                .copyWith(textScaler: TextScaler.linear(1.35)),
            child: child!,
          ),
          home: VisualStudyLibraryScreen(
            noteTitle: 'Algebra',
            initialText: '',
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong route'),
            saveExperiment: (s) async => pins.add(
              SavedFormulaPin(
                id: '${pins.length}',
                payload: s.encode(),
                createdAt: DateTime.utc(2026),
              ),
            ),
            remove: (_) async => throw StateError('unexpected deletion'),
          ),
        ),
      );
      await t.pumpAndSettle();
      for (final (source, steps) in algebra) {
        await tap(t, find.text('New visualization'));
        await reveal(t, key('visualization-input'));
        await t.enterText(key('visualization-input'), source);
        FocusManager.instance.primaryFocus?.unfocus();
        t.testTextInput.hide();
        await t.pumpAndSettle();
        await tap(t, key('open-written-practice'));
        expect(key('tutor-revealed-answer'), findsNothing);
        expect(key('tutor-save-attempt'), findsNothing);
        for (final a in steps) {
          await submit(t, a);
        }
        await tap(t, key('tutor-save-attempt'));
        expect(
          pins.last.experimentSnapshot!.practice!.records.map((r) => r.answer),
          steps.map((a) => a.values),
        );
        await t.pageBack();
        await t.pumpAndSettle();
        await t.pageBack();
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
      expect(pins, hasLength(algebra.length));
    },
  );

  test('independent physics/algebra records, reports, selected text and archive restore across owners', () async {
    final repo = await openHost();
    await repo.save(makeNote('learning', 'Study records', 'alice'));
    await repo.save(makeNote('foreign', 'Unrelated private notebook', 'bob'));
    final sources = [
      for (final (i, a) in answers.indexed)
        (PhysicsPracticeExamplesScreen.examples[i].question, a, true),
      for (final (s, a) in algebra) (s, a, false),
    ];
    for (final (source, steps, physics) in sources) {
      final attempt = PracticeAttemptSnapshot.capture(source, [
        for (final a in steps)
          PracticeStepRecord(
            kind: a.kind,
            hints: 0,
            revealed: false,
            incorrect: 0,
            invalid: 0,
            lastWrong: null,
            answer: a.values,
          ),
      ], physics: physics);
      await repo.saveExperimentPin(
        'learning',
        'alice',
        ExperimentSnapshot.practice(study: attempt),
      );
    }
    final pins = await repo.listFormulaPins('learning', 'alice');
    expect(pins, hasLength(sources.length));
    expect(await repo.listFormulaPins('learning', 'bob'), isEmpty);
    final report = StudyReport.fromPin(pins.first)!
        .section('My own conclusion');
    final content = StudyContent.create(
      [
        const StudySection(
          title: 'Private unrelated text',
          text: 'DO NOT EXPORT',
        ),
        report,
      ],
      ['Physics', 'Math'],
    );
    await repo.saveStudyContent('learning', 'alice', content, expected: const StudyContent.empty());
    final export = NotebookTextExport.create(
      noteTitle: 'Study records',
      content: content,
      selected: {1},
      includeTitle: false,
      includeSubjects: false,
    );
    expect(export.text, contains('My own conclusion'));
    expect(export.text, isNot(contains('DO NOT EXPORT')));
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final restored = (await repo.listNotesForUser('bob'))
        .firstWhere((n) => n.title == 'Study records');
    final restoredPins = await repo.listFormulaPins(restored.id, 'bob');
    expect(
      restoredPins.map((p) => p.payload).toSet(),
      pins.map((p) => p.payload).toSet(),
    );
    expect(restored.studyContent.sections.last.text, report.text);
    expect(await repo.listFormulaPins(restored.id, 'alice'), isEmpty);
    expect(
      (await repo.getById('foreign', ownerId: 'bob'))!.title,
      'Unrelated private notebook',
    );
  });
}
