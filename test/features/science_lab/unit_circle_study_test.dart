import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/unit_circle_study.dart';
import 'package:swordnote/features/science_lab/unit_circle_screen.dart';
import 'package:swordnote/features/science_lab/difference_equation_study.dart';
import 'package:swordnote/features/science_lab/difference_equation_screen.dart';
import 'package:swordnote/features/science_lab/routh_stability_screen.dart';
import 'package:swordnote/features/science_lab/block_algebra_study.dart';
import 'package:swordnote/features/science_lab/exact_control_coefficient.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

List<int> counts(UnitCircleStudy s) => [
  s.counts.inside,
  s.counts.boundary,
  s.counts.outside,
];
BlockPolynomial p(String s) =>
    BlockPolynomial(s.split(',').map(parseExactControlCoefficient));
void main() {
  test(
    'strict Schur and reciprocal equality distinguish outside from on circle',
    () {
      final s = UnitCircleStudy.parse(UnitCircleStudy.stableExample);
      expect(counts(s), [2, 0, 0]);
      expect(s.rows.length, 2);
      expect(s.rows.every((r) => r.passes), isTrue);
      final r = UnitCircleStudy.parse(UnitCircleStudy.outsideExample);
      expect(counts(r), [1, 0, 1]);
      expect(r.rows.single.passes, isFalse);
      expect(r.rows.single.constant.toString(), '1');
    },
  );
  test('unit-circle conjugate, exact exceptional −1, and z=1 maps origin', () {
    final c = UnitCircleStudy.parse(UnitCircleStudy.conjugateExample);
    expect(counts(c), [0, 2, 0]);
    expect(c.mapped.coefficients.map((x) => x.toString()), ['2', '0', '2']);
    final m = UnitCircleStudy.parse(UnitCircleStudy.repeatedExample);
    expect(counts(m), [0, 3, 0]);
    expect(m.counts.minusOne, 2);
    expect(m.counts.plusOne, 1);
    expect(m.mapped.coefficients.map((x) => x.toString()), ['2', '0']);
    final both = UnitCircleStudy.parse(UnitCircleStudy.mixedExample);
    expect(counts(both), [1, 2, 0]);
    final all = UnitCircleStudy.parse('Schur: [1,3,3,1]');
    expect(all.routh, isNull);
    expect(counts(all), [0, 3, 0]);
  });
  test(
    'exact zero roots, zero-degree nonzero polynomial and invalid input',
    () {
      final s = UnitCircleStudy.parse(UnitCircleStudy.zeroExample);
      expect(counts(s), [3, 0, 0]);
      expect(s.counts.zero, 2);
      expect(s.rows.length, 3);
      final c = UnitCircleStudy.parse('Schur: [-3]');
      expect(counts(c), [0, 0, 0]);
      expect(c.counts.strict, isTrue);
      expect(c.routh, isNull);
      expect(c.rows, isEmpty);
      for (final input in [
        'Schur: [0]',
        'Schur: [0,1]',
        'Schur: [1,2,3,4,5,6,7,8,9,10]',
        'Schur: [1,1/0]',
      ]) {
        expect(() => UnitCircleStudy.parse(input), throwsFormatException);
      }
    },
  );
  test('tiny exact margins and complex radius boundary', () {
    expect(
      counts(
        UnitCircleStudy.parse('Schur: [1,-9999999999999999/10000000000000000]'),
      ),
      [1, 0, 0],
    );
    expect(
      counts(
        UnitCircleStudy.parse(
          'Schur: [1,-10000000000000001/10000000000000000]',
        ),
      ),
      [0, 0, 1],
    );
    expect(
      counts(
        UnitCircleStudy.parse(
          'Schur: [1,0,9999999999999999/10000000000000000]',
        ),
      ),
      [2, 0, 0],
    );
    expect(
      counts(
        UnitCircleStudy.parse(
          'Schur: [1,0,10000000000000001/10000000000000000]',
        ),
      ),
      [0, 0, 2],
    );
    expect(counts(UnitCircleStudy.parse('Schur: [-2,2,-2]')), [0, 2, 0]);
  });
  test('eighth-order factorized fixtures, exact degree and multiplicities', () {
    final a =
        p('1,1') *
        p('1,1') *
        p('1,-1') *
        p('1,0,1') *
        p('1,0') *
        p('1,-1/2') *
        p('1,-2');
    final mixed = UnitCircleStudy(a.coefficients);
    expect(a.degree, 8);
    expect(counts(mixed), [2, 5, 1]);
    expect(mixed.counts.minusOne, 2);
    expect(mixed.counts.plusOne, 1);
    expect(mixed.counts.zero, 1);
    expect(mixed.mapped.degree, 6);
    final b =
        p('1,-1/2') *
        p('1,-1/2') *
        p('1,-1/2') *
        p('1,-1/2') *
        p('1,0,1/4') *
        p('1,0,1/4');
    final stable = UnitCircleStudy(b.coefficients);
    expect(counts(stable), [8, 0, 0]);
    expect(stable.rows.length, 8);
    final c =
        p('1,1') *
        p('1,1') *
        p('1,1') *
        p('1,1') *
        p('1,1') *
        p('1,1') *
        p('1,1') *
        p('1,1');
    expect(counts(UnitCircleStudy(c.coefficients)), [0, 8, 0]);
  });
  test('nonreal conjugate groups classified under coefficient rescaling', () {
    final mixed =
        p('1,-1/3,4/9') *
        p('1,-1/2,4') *
        p('1,-1,1') *
        p('1,-3/4') *
        p('1,-3/2');
    expect(mixed.degree, 8);
    final original = UnitCircleStudy(mixed.coefficients);
    final scaled = UnitCircleStudy(
      mixed.scale(parseExactControlCoefficient('-7/13')).coefficients,
    );
    expect(counts(original), [3, 2, 3]);
    expect(counts(scaled), counts(original));
    expect(original.rows.every((r) => r.passes), isFalse);
    final near = p('1,0,99999999/100000000') * p('1,0,100000001/100000000');
    expect(counts(UnitCircleStudy(near.coefficients)), [2, 0, 2]);
  });
  test('saved canonical polynomial, report, comparison and recognition', () {
    final s = UnitCircleStudy.parse(UnitCircleStudy.stableExample),
        edit = UnitCircleStudy.parse(UnitCircleStudy.outsideExample);
    final snapshot = ExperimentSnapshot.unitCircle(
      source: s.request,
      study: edit,
    );
    final decoded = ExperimentSnapshot.decode(snapshot.encode());
    expect(decoded.source, s.request);
    expect(counts(decoded.unitCircle!), [1, 0, 1]);
    final map = jsonDecode(snapshot.encode()) as Map<String, dynamic>;
    map['unitCircle'] = edit.request + ' ';
    expect(
      () => ExperimentSnapshot.decode(jsonEncode(map)),
      throwsFormatException,
    );
    SavedFormulaPin pin(UnitCircleStudy v) => SavedFormulaPin(
      id: 's',
      payload: ExperimentSnapshot.unitCircle(
        source: s.request,
        study: v,
      ).encode(),
      createdAt: DateTime.utc(2026),
    );
    final report = StudyReport.fromPin(pin(edit))!;
    expect(report.title, 'Unit-circle stability');
    expect(report.evidence, contains('Inside: 1; on: 0; outside: 1'));
    expect(report.fitsSection, isTrue);
    expect(
      StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(s)))!.signature,
      StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(edit)))!.signature,
    );
    expect(recognizedCandidates('Lesson\n${s.request}').single.text, s.request);
  });
  testWidgets('written Schur entry edit, map to Routh, save/reopen', (t) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final pins = <SavedFormulaPin>[];
    await t.pumpWidget(
      MaterialApp(
        home: VisualStudyLibraryScreen(
          noteTitle: 'Schur study',
          initialText: UnitCircleStudy.stableExample,
          load: () async => List.of(pins),
          save: (_) async => throw StateError('wrong route'),
          saveExperiment: (p) async => pins.add(
            SavedFormulaPin(
              id: 's',
              payload: p.encode(),
              createdAt: DateTime.utc(2026),
            ),
          ),
          remove: (_) async => throw StateError('unexpected deletion'),
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('New visualization'));
    await tap(t, key('visualize-submit'));
    expect(find.byType(UnitCircleScreen), findsOneWidget);
    await enter(t, key('unit-circle-input'), UnitCircleStudy.repeatedExample);
    expect(
      t.widget<FilledButton>(key('save-experiment-study')).onPressed,
      isNull,
    );
    await tap(t, key('unit-circle-calculate'));
    await reveal(t, key('unit-circle-counts'));
    expect(t.widget<Text>(key('unit-circle-counts')).data, contains('on: 3'));
    await tap(t, find.text('Inspect mapped Routh table'));
    expect(find.byType(RouthStabilityScreen), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, key('save-experiment-study'));
    expect(pins.single.payload, contains('[1,1,-1,-1]'));
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Unit-circle stability').last);
    await reveal(t, key('unit-circle-counts'));
    expect(t.widget<Text>(key('unit-circle-counts')).data, contains('on: 3'));
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'difference equation handoff uses original characteristic, not canceled numerator',
    (t) async {
      final s = DifferenceEquationStudy.parse(
        DifferenceEquationStudy.cancellationExample,
      );
      await t.pumpWidget(
        MaterialApp(
          home: DifferenceEquationScreen(source: s.request, initial: s),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('difference-unit-circle'));
      expect(find.byType(UnitCircleScreen), findsOneWidget);
      await reveal(t, key('unit-circle-counts'));
      expect(
        t.widget<Text>(key('unit-circle-counts')).data,
        contains('outside: 1'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
