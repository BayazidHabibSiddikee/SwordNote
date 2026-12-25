import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_solve.dart';
import 'package:swordnote/features/science_lab/solve_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

ExperimentSnapshot study({
  double target = 4,
  double lower = -3,
  double upper = 3,
  String source = 'y=x^2',
}) {
  final model = FormulaParser().parse(source).model!;
  final formula = FormulaSnapshot.capture(
    source: source,
    model: model,
    values: model.samples,
    axis: 'x',
    domainMin: -5,
    domainMax: 5,
  );
  return ExperimentSnapshot.solve(
    study: SolveStudySnapshot.capture(
      formula: formula,
      unknown: 'x',
      target: target,
      lower: lower,
      upper: upper,
    ),
  );
}

SavedFormulaPin pin(ExperimentSnapshot s) => SavedFormulaPin(
  id: 'solving',
  payload: s.encode(),
  createdAt: DateTime.utc(2026),
);
Finder key(String k) => find.byKey(ValueKey(k));

void main() {
  test(
    'exact inputs, all roots and distinct result states survive recomputation',
    () {
      for (final (snapshot, status, roots) in [
        (study(), FormulaSolveStatus.multiple, [-2.0, 2.0]),
        (study(lower: 0), FormulaSolveStatus.unique, [2.0]),
        (study(target: -1), FormulaSolveStatus.none, <double>[]),
        (
          study(source: 'y=3', target: 3),
          FormulaSolveStatus.identity,
          <double>[],
        ),
      ]) {
        final reopened = ExperimentSnapshot.decode(snapshot.encode());
        expect(reopened.encode(), snapshot.encode());
        expect(reopened.solve!.result.status, status);
        expect(reopened.solve!.result.solutions.map((r) => r.value), roots);
        expect(jsonDecode(snapshot.encode()).keys.toSet(), {
          'version',
          'kind',
          'worksheet',
          'source',
          'formula',
          'unknown',
          'target',
          'lower',
          'upper',
        });
        expect(
          StudyReport.fromPin(pin(snapshot))!.evidence,
          contains('Saved interval:'),
        );
        final entry = SavedStudyEntry.fromPin(pin(snapshot));
        expect(entry.subject, SavedStudySubject.mathematics);
        expect(StudyMetricSet.fromEntry(entry), isNull);
      }
      final tiny = study(target: 1e-40, lower: 0, upper: 1);
      expect(
        ExperimentSnapshot.decode(tiny.encode())
            .solve!
            .result
            .solutions
            .single
            .value,
        closeTo(1e-20, 1e-35),
      );
    },
  );

  test(
    'physics solve preserves selected unknown separately from graph axis',
    () {
      final m = FormulaParser().parse('F=mg').model!;
      final f = FormulaSnapshot.capture(
        source: 'F=mg',
        model: m,
        values: {'m': 5, 'g': 8},
        axis: 'm',
        domainMin: 1,
        domainMax: 10,
      );
      final saved = ExperimentSnapshot.solve(
        study: SolveStudySnapshot.capture(
          formula: f,
          unknown: 'g',
          target: 50,
          lower: 2,
          upper: 15,
        ),
      );
      final reopened = ExperimentSnapshot.decode(saved.encode());
      expect(reopened.solve!.unknown, 'g');
      expect(reopened.solve!.formula.axis, 'm');
      expect(reopened.solve!.formula.values, {'m': 5.0, 'g': 8.0});
      expect(reopened.solve!.result.solutions.single.value, 10);
      expect(
        SavedStudyEntry.fromPin(pin(saved)).subject,
        SavedStudySubject.physics,
      );
    },
  );

  test('strict saved solver rejects corruption and unresolved cases', () {
    final raw = jsonDecode(study().encode()) as Map<String, dynamic>;
    for (final change in [
      {'source': 'y=x'},
      {'unknown': 'z'},
      {'target': 'NaN'},
      {'target': 4.0},
      {'lower': '-3.00'},
      {'upper': '-3.0'},
      {'lower': '2.000000000000001'},
      {
        'roots': [2],
      },
      {'formula': '{}'},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...raw, ...change})),
        throwsFormatException,
        reason: change.toString(),
      );
    }
    expect(() => study(source: 'y=sin(x)'), throwsFormatException);
  });

  test(
    'owner scoping, backup, search and report retain the complete root set',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('solving', 'Equation notebook', 'alice'));
      await repo.saveExperimentPin('solving', 'alice', study());
      expect(await repo.listFormulaPins('solving', 'bob'), isEmpty);
      await expectLater(
        repo.saveExperimentPin('solving', 'bob', study()),
        throwsStateError,
      );
      final archive = await repo.archive.capture('alice');
      final corrupt = jsonDecode(utf8.decode(archive.bytes));
      final row = (corrupt['tables']['note_formula_pins'] as List).single;
      row['payload'] = jsonEncode({
        ...jsonDecode(row['payload']),
        'target': 'NaN',
      });
      expect(
        () => StudyArchive.parse(utf8.encode(jsonEncode(corrupt))),
        throwsFormatException,
      );
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final restored = (await repo.listFormulaPins(note.id, 'bob')).single;
      expect(restored.experimentSnapshot!.encode(), study().encode());
      final search = await StudySearch(repo).run(
        'Equation solving study',
        'bob',
        current: () => true,
        kind: StudyMatchKind.visual,
      );
      expect(search!.matches.single.noteId, note.id);
      expect(StudyReport.fromPin(restored)!.evidence, contains('x ≈ -2.0'));
      expect(StudyReport.fromPin(restored)!.evidence, contains('x ≈ 2.0'));
      expect(note.strokes.single.points.single.x, 15);
    },
  );

  testWidgets(
    'note library saves, retries and reopens both roots without applying one',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Equation notebook',
            initialText: 'y=x^2',
            load: () async => List.of(pins),
            save: (_) async => throw StateError('Unexpected formula save'),
            saveExperiment: (s) async {
              if (++attempts == 1) throw StateError('disk full');
              pins.add(pin(s));
            },
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> enter(String k, String text) async {
        await reveal(t, key(k));
        await t.enterText(key(k), text);
        FocusManager.instance.primaryFocus?.unfocus();
        t.testTextInput.hide();
        await t.pumpAndSettle();
      }

      await tap(find.text('New visualization'));
      await tap(key('visualize-submit'));
      await tap(key('solve-formula-input'));
      await enter('solve-target', '4');
      await enter('solve-lower', '-2.125');
      await enter('solve-upper', '2.25');
      await tap(key('save-experiment-study'));
      expect(pins, isEmpty);
      expect(
        find.text('Could not save experiment. Try again.'),
        findsOneWidget,
      );
      await tap(key('save-experiment-study'));
      expect(
        pins.single.experimentSnapshot!.solve!.result.solutions.map(
          (r) => r.value,
        ),
        [-2, 2],
      );
      for (var i = 0; i < 3; i++) {
        await t.pageBack();
        await t.pumpAndSettle();
      }
      await tap(find.text('Equation solving study'));
      expect(t.widget<TextField>(key('solve-target')).controller!.text, '4.0');
      expect(
        t.widget<TextField>(key('solve-lower')).controller!.text,
        '-2.125',
      );
      expect(t.widget<TextField>(key('solve-upper')).controller!.text, '2.25');
      await reveal(t, key('solve-root-1'));
      expect(t.widget<SelectableText>(key('solve-root-1')).data, 'x ≈ 2.0');
      expect(key('solve-use-0'), findsNothing);
      await enter('solve-lower', '2.000000000000001');
      await reveal(t, key('save-experiment-study'));
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      expect(pins, hasLength(1));
      expect(t.takeException(), isNull);
    },
  );
}
