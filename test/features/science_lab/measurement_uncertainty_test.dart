import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/measurement_uncertainty.dart';
import 'package:swordnote/features/science_lab/measurement_uncertainty_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/visualization_catalog.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

MeasurementUncertainty parse(String draft) =>
    MeasurementUncertainty.parse('Uncertainty: $draft');
ExperimentSnapshot saved({
  String draft = 'op=multiply, a=5 ± 0.1 m, b=4 ± 0.2 m, rho=1',
}) => ExperimentSnapshot.uncertainty(
  source: MeasurementUncertainty.example,
  study: parse(draft),
);
SavedFormulaPin pin(String id, ExperimentSnapshot s) =>
    SavedFormulaPin(id: id, payload: s.encode(), createdAt: DateTime.utc(2026));
void main() {
  test('addition, product and quotient match hand-calculated uncertainty propagation', () {
    final sum = MeasurementUncertainty.parse(
      MeasurementUncertainty.additionExample,
    );
    expect(sum.result, closeTo(1.2, 1e-12));
    expect(sum.canonicalUb, .01);
    expect(sum.resultUnit, 'm');
    expect(sum.combinedUncertainty, closeTo(math.sqrt(.0005), 1e-12));
    final p = MeasurementUncertainty.parse(MeasurementUncertainty.example);
    expect(p.result, 12);
    expect(p.resultUnit, '(m)²');
    expect(p.contributionA, closeTo(.4, 1e-12));
    expect(p.contributionB, closeTo(.6, 1e-12));
    expect(p.combinedUncertainty, closeTo(math.sqrt(.52), 1e-12));
    final q = parse('op=divide, a=10 ± 0.2 m, b=2 ± 0.05 s, rho=0');
    expect(q.result, 5);
    expect(q.resultUnit, '(m)/(s)');
    expect(q.contributionA, .1);
    expect(q.contributionB, -.125);
    expect(q.combinedUncertainty, closeTo(math.sqrt(.01 + .015625), 1e-12));
    final correlated = parse('op=divide, a=10 ± 0.2 m, b=2 ± 0.05 s, rho=1');
    expect(correlated.combinedUncertainty, closeTo(.025, 1e-12));
    expect(
      parse('op=divide, a=10 ± 0.2 m, b=200 ± 5 cm, rho=0').resultUnit,
      '1',
    );
  });
  test('positive/negative correlation, cancellation and zero-result cases', () {
    final plus = MeasurementUncertainty.parse(
      MeasurementUncertainty.correlatedExample,
    );
    expect(plus.combinedUncertainty, 0);
    expect(plus.covarianceTerm, closeTo(-.02, 1e-12));
    final minus = parse('op=subtract, a=8 ± 0.1 m, b=5 ± 0.1 m, rho=-1');
    expect(minus.combinedUncertainty, .2);
    final zero = parse('op=add, a=1 ± 0.1 m, b=-1 ± 0.1 m, rho=0');
    expect(zero.result, 0);
    expect(zero.relativePercent, isNull);
    expect(zero.combinedUncertainty, closeTo(math.sqrt(.02), 1e-12));
    final near = parse(
      'op=subtract, a=8 ± 0.1 m, b=5 ± 0.1 m, rho=0.999999999999',
    );
    expect(near.combinedUncertainty, greaterThan(0));
    expect(near.combinedUncertainty.isFinite, true);
    final temperatureGap = parse('op=add, a=10 ± 1 Δ°C, b=18 ± 1.8 Δ°F, rho=0');
    expect(temperatureGap.result, closeTo(20, 1e-12));
    expect(temperatureGap.resultUnit, 'ΔK');
    expect(temperatureGap.combinedUncertainty, closeTo(math.sqrt(2), 1e-12));
  });
  test('strict units, explicitly supplied nonnegative uncertainty and correlation, nonlinear restriction', () {
    for (final bad in [
      'op=add, a=1 ± 0.1 m, b=2 ± 0.1 kg, rho=0',
      'op=add, a=1 ± -0.1 m, b=2 ± 0.1 m, rho=0',
      'op=add, a=1 ± 0.1 °C, b=2 ± 0.1 °C, rho=0',
      'op=add, a=1 ± 0.1 m, b=2 ± 0.1 m, rho=1.1',
      'op=multiply, a=1 ± 0.3 m, b=2 ± 0.1 m, rho=0',
      'op=multiply, a=0 ± 0.1 m, b=2 ± 0.1 m, rho=0',
      'op=divide, a=1 ± 0.1 m, b=0 ± 0 s, rho=0',
      'op=divide, a=1 ± 0.1 m, b=1 ± 0.25 s, rho=0',
      'op=add, a=1 ± 1e-999 m, b=2 ± 0.1 m, rho=0',
      'op=add, a=1 ± 0.1 unsupported, b=2 ± 0.1 m, rho=0',
      'op=add, a=1 ± 0.1 m, b=2 ± 0.1 m',
    ]) {
      expect(() => parse(bad), throwsFormatException, reason: bad);
    }
    expect(parse('op=multiply, a=0 +/- 0 m, b=2 ± 0.1 m, ρ=0').result, 0);
    expect(
      recognizedCandidates('Lab notes\n${MeasurementUncertainty.example}')
          .single
          .text,
      MeasurementUncertainty.example,
    );
    expect(
      VisualizationCatalog.find(
        'uncertainty measurement',
        VisualSubject.measurement,
      ).length,
      3,
    );
  });
  test('saved state strictly validates inputs and recomputes reports and compatible differences', () {
    final a = saved(), b = ExperimentSnapshot.decode(a.encode());
    expect(a.encode(), b.encode());
    expect(b.uncertainty!.result, 20);
    expect(b.uncertainty!.combinedUncertainty, closeTo(1.4, 1e-12));
    final data = jsonDecode(a.encode()) as Map<String, dynamic>;
    for (final bad in [
      {'source': 'unknown'},
      {'operation': 'unknown'},
      {'rho': '2.0'},
      {'ua': '-0.1'},
      {'unitA': 'kelvin'},
      {'value': 20},
      {'result': '20.0'},
      {'version': 2},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...data, ...bad})),
        throwsFormatException,
      );
    }
    final c = SavedStudyComparison.compare(
      SavedStudyEntry.fromPin(pin('a', a)),
      SavedStudyEntry.fromPin(
        pin(
          'b',
          saved(draft: 'op=multiply, a=500 ± 10 cm, b=400 ± 20 cm, rho=1'),
        ),
      ),
    );
    expect(c.comparable, true);
    expect(
      c.rows.singleWhere((r) => r.a.key == 'result').delta,
      closeTo(0, 1e-12),
    );
    final other = SavedStudyEntry.fromPin(
      pin('other', saved(draft: 'op=add, a=5 ± 0.1 m, b=4 ± 0.2 m, rho=1')),
    );
    expect(
      SavedStudyComparison.compare(
        SavedStudyEntry.fromPin(pin('a', a)),
        other,
      ).comparable,
      false,
    );
    final report = StudyReport.fromPin(pin('r', a))!;
    expect(
      report.evidence,
      contains('Computed result: 20.0 ± 1.4 (m)² (standard uncertainty)'),
    );
    expect(report.evidence, contains('Supplied correlation ρ: 1.0'));
    expect(report.evidence, contains('not assurance of accuracy'));
  });
  test(
    'real SQLite owner guard, strict archive restore and measurement search',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('uncertainty', 'Lab notebook', 'alice'));
      await repo.saveExperimentPin('uncertainty', 'alice', saved());
      expect(await repo.listFormulaPins('uncertainty', 'bob'), isEmpty);
      await expectLater(
        repo.saveExperimentPin('uncertainty', 'bob', saved()),
        throwsStateError,
      );
      final archive = await repo.archive.capture('alice');
      final corrupt = jsonDecode(utf8.decode(archive.bytes));
      final row = (corrupt['tables']['note_formula_pins'] as List).single;
      row['payload'] = jsonEncode({
        ...jsonDecode(row['payload']),
        'ub': '-0.2',
      });
      expect(
        () => StudyArchive.parse(utf8.encode(jsonEncode(corrupt))),
        throwsFormatException,
      );
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final restored = (await repo.listFormulaPins(note.id, 'bob')).single;
      expect(restored.experimentSnapshot!.encode(), saved().encode());
      expect(note.strokes.single.points.single.x, 15);
      final result = await StudySearch(repo).run(
        'rho = 1.0',
        'bob',
        current: () => true,
        kind: StudyMatchKind.visual,
      );
      expect(result!.matches.single.noteId, note.id);
    },
  );
  testWidgets(
    'invalid uncertainty input cannot fall through to another model',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(
            initialText:
                'Uncertainty: op=add, a=1 ± 0.1 m, b=2 ± 0.1 kg, rho=0',
          ),
        ),
      );
      expect(
        t
            .widget<FilledButton>(
              find.byKey(const ValueKey('visualize-submit')),
            )
            .onPressed,
        isNull,
      );
      expect(find.textContaining('same quantity group'), findsOneWidget);
    },
  );
  testWidgets(
    'compact notebook edits, correlation shortcut, retries save, reopens and rejects invalid input',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Lab',
            initialText: MeasurementUncertainty.example,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong callback'),
            saveExperiment: (s) async {
              if (++attempts == 1) throw StateError('disk full');
              pins.add(pin('uncertainty', s));
            },
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      Finder key(String k) => find.byKey(ValueKey(k));
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.text('New visualization'));
      await tap(key('visualize-submit'));
      expect(find.byType(MeasurementUncertaintyScreen), findsOneWidget);
      await reveal(t, key('uncertainty-result'));
      expect(
        t.widget<SelectableText>(key('uncertainty-result')).data,
        contains('12.0 ± 0.72111026'),
      );
      final a = key('uncertainty-a');
      await reveal(t, a);
      await t.enterText(a, '5');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(key('uncertainty-rho-1'));
      await reveal(t, key('uncertainty-result'));
      expect(
        t.widget<SelectableText>(key('uncertainty-result')).data,
        '20.0 ± 1.4 (m)²',
      );
      final save = key('save-experiment-study');
      await tap(save);
      expect(pins, isEmpty);
      await tap(save);
      expect(pins.single.experimentSnapshot!.encode(), saved().encode());
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(find.text('Measurement uncertainty study'));
      await reveal(t, a);
      expect(t.widget<TextField>(a).controller!.text, '5.0');
      await reveal(t, key('uncertainty-rho'));
      expect(
        t.widget<TextField>(key('uncertainty-rho')).controller!.text,
        '1.0',
      );
      final ua = key('uncertainty-ua');
      await reveal(t, ua);
      await t.enterText(ua, '-0.1');
      await t.pumpAndSettle();
      await reveal(t, key('uncertainty-invalid'));
      expect(key('uncertainty-result'), findsNothing);
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(pins, hasLength(1));
      expect(t.takeException(), isNull);
    },
  );
}
