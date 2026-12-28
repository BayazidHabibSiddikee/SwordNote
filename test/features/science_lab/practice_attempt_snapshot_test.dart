import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/algebra_tutor.dart';
import 'package:swordnote/features/science_lab/practice_attempt_snapshot.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import 'chemical_composition_screen_test.dart' show reveal;
import '../integration/learning_workspace_test.dart' show openHost, makeNote;

const source = 'solve 2x+3=x+7';
PracticeStepRecord collect() => PracticeStepRecord(
  kind: TutorKind.collect,
  hints: 2,
  revealed: false,
  incorrect: 1,
  invalid: 1,
  lastWrong: ['0', '-1', '-4'],
  answer: ['0', '1', '-4'],
);
PracticeStepRecord root({bool reveal = false}) => PracticeStepRecord(
  kind: TutorKind.roots,
  hints: 0,
  revealed: reveal,
  incorrect: 0,
  invalid: 0,
  lastWrong: null,
  answer: reveal ? null : ['4'],
);
ExperimentSnapshot all() => ExperimentSnapshot.practice(
  study: PracticeAttemptSnapshot.capture(source, [collect(), root()]),
);
Finder key(String v) => find.byKey(ValueKey(v));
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

void main() {
  test('immutable exact history validates correct, wrong and assisted evidence on decode', () {
    final a = ExperimentSnapshot.decode(all().encode()).practice!;
    expect(a.source, source);
    expect(a.records.length, 2);
    expect(a.isFocused, isFalse);
    expect(a.helped, 1);
    expect(a.independent, 1);
    expect(a.struggled, 1);
    expect(a.difficultKinds, [TutorKind.collect]);
    expect(a.records.first.lastWrong, ['0', '-1', '-4']);
    expect(a.records.first.answer, ['0', '1', '-4']);
    expect(a.records.first.invalid, 1);
    expect(() => a.records.first.answer!.add('0'), throwsUnsupportedError);
    final focused = PracticeAttemptSnapshot.capture(source, [
      root(reveal: true),
    ]);
    expect(focused.isFocused, isTrue);
    expect(focused.helped, 1);
    expect(focused.records.single.answer, isNull);
    expect(
      focused.reportLines.join(' '),
      contains('no correct submission recorded'),
    );
    final retry = a.tutor.focus(a.difficultKinds)!;
    expect(retry.steps.single.kind, TutorKind.collect);
    expect(retry.question.source, source);
  });

  test('reject altered evidence, unknown steps, stale source, duplicate/order and unbounded raw fields', () {
    final raw = jsonDecode(all().encode()) as Map<String, dynamic>;
    final records = raw['records'] as List;
    void invalid(Map<String, dynamic> patch) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...raw, ...patch})),
        throwsFormatException,
      );
    }

    invalid({'practiceVersion': 2});
    invalid({'source': 'solve 2x+3=x+8'});
    invalid({'records': []});
    invalid({
      'records': [records[1], records[0]],
    });
    invalid({
      'records': [records[0], records[0]],
    });
    for (final patch in [
      {'step': 'unrecognized'},
      {'hints': 3},
      {'incorrect': -1},
      {'invalid': 1000},
      {'incorrect': 0},
      {
        'answer': ['0', '-1', '-4'],
      },
      {'answer': null},
      {
        'lastWrong': ['0', '1', '-4'],
      },
      {
        'lastWrong': ['private free text', '0', '0'],
      },
      {
        'lastWrong': ['9' * 65, '0', '0'],
      },
      {'lastWrong': null},
      {'extra': 'invalid'},
    ]) {
      invalid({
        'records': [
          {...(records[0] as Map<String, dynamic>), ...patch},
          records[1],
        ],
      });
    }
    final altered = {
      ...(records[1] as Map<String, dynamic>),
      'answer': ['4/0'],
    };
    invalid({
      'records': [records[0], altered],
    });
  });

  test('owner-scoped repository, notebook archive, library search and independent report', () async {
    final repo = await openHost();
    await repo.save(makeNote('practice', 'Math notes', 'alice'));
    await repo.saveExperimentPin('practice', 'alice', all());
    expect(await repo.listFormulaPins('practice', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final restored = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(restored.id, 'bob')).single;
    final entry = SavedStudyEntry.fromPin(pin);
    expect(entry.available, isTrue);
    expect(entry.title, 'Algebra practice attempt');
    expect(entry.experiment!.practice!.records.first.lastWrong, [
      '0',
      '-1',
      '-4',
    ]);
    final result = await StudySearch(repo).run(
      'Algebra practice attempt',
      'bob',
      current: () => true,
      kind: StudyMatchKind.visual,
    );
    expect(result!.matches.single.noteId, restored.id);
    final report = StudyReport.fromPin(pin)!;
    expect(report.evidence, contains('Last incorrect answer: 0 · -1 · -4'));
    expect(report.evidence, contains('Checked correct answer: 4'));
    expect(report.evidence, contains('not a mastery score'));
    final other = SavedStudyEntry.fromPin(
      SavedFormulaPin(
        id: 'other',
        payload: all().encode(),
        createdAt: DateTime.utc(2026),
      ),
    );
    final comparison = SavedStudyComparison.compare(entry, other);
    expect(comparison.comparable, isFalse);
    expect(comparison.explanation, contains('not a measure of mastery'));
  });

  testWidgets(
    'actual notebook saves private checked evidence, retries failed save and reopens a focused retry',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(1.2)),
            child: child!,
          ),
          home: VisualStudyLibraryScreen(
            noteTitle: 'Algebra',
            initialText: source,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('Wrong route'),
            saveExperiment: (s) async {
              attempts++;
              if (attempts == 1) throw StateError('simulate disk failure');
              pins.add(
                SavedFormulaPin(
                  id: 'p$attempts',
                  payload: s.encode(),
                  createdAt: DateTime.utc(2026, 1, attempts),
                ),
              );
            },
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.text('New visualization'));
      await tap(t, key('open-written-practice'));
      await enter(t, 0, 'private invalid free text');
      await tap(t, key('tutor-check'));
      await enter(t, 0, '0');
      await enter(t, 1, '-1');
      await enter(t, 2, '-4');
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-hint'));
      await enter(t, 1, '1');
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      await enter(t, 0, '4');
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      await tap(t, key('tutor-save-attempt'));
      expect(key('tutor-save-error'), findsOneWidget);
      expect(pins, isEmpty);
      await tap(t, key('tutor-save-attempt'));
      expect(pins.length, 1);
      expect(pins.single.payload, isNot(contains('private invalid free text')));
      expect(
        t.widget<FilledButton>(key('tutor-save-attempt')).onPressed,
        isNull,
      );
      expect(
        pins.single.experimentSnapshot!.practice!.records.first.invalid,
        1,
      );
      expect(
        pins.single.experimentSnapshot!.practice!.records.first.incorrect,
        1,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        source,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Algebra practice attempt'));
      await reveal(t, key('practice-review-wrong-collect'));
      expect(
        t.widget<SelectableText>(key('practice-review-wrong-collect')).data,
        'Last incorrect answer: 0 · -1 · -4',
      );
      await tap(t, key('practice-retry-difficult'));
      expect(t.widget<Text>(key('tutor-progress')).data, 'Step 1 of 1');
      expect(
        t.widget<TextField>(key('tutor-input-0')).controller!.text,
        isEmpty,
      );
      await enter(t, 0, '0');
      await enter(t, 1, '1');
      await enter(t, 2, '-4');
      await tap(t, key('tutor-check'));
      await tap(t, key('tutor-next'));
      await tap(t, key('tutor-save-attempt'));
      expect(pins.length, 2);
      expect(pins.last.experimentSnapshot!.practice!.isFocused, isTrue);
      expect(pins.last.experimentSnapshot!.practice!.struggled, 0);
      expect(pins.first.experimentSnapshot!.practice!.struggled, 1);
      expect(t.takeException(), isNull);
    },
  );
}
