import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/joint_probability_study.dart';
import 'package:swordnote/features/science_lab/joint_probability_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  test('exact marginal and conditional probabilities; independence', () {
    final s = JointProbabilityStudy.parse(
      JointProbabilityStudy.independentExample,
    );
    expect(s.total.toString(), '1');
    expect(s.marginalX.map((v) => v.toString()), ['1/2', '1/2']);
    expect(s.marginalY.map((v) => v.toString()), ['1/3', '2/3']);
    expect(s.selected.toString(), '1/3');
    expect(s.independentProduct, s.selected);
    expect(s.conditionalY!.map((v) => v.toString()), ['1/3', '2/3']);
    expect(s.conditionalX!.map((v) => v.toString()), ['1/2', '1/2']);
    expect(s.independent, isTrue);
    expect(s.covariance.toString(), '0');
    expect(s.correlation, 0);
    expect(s.meanX.toString(), '1/2');
    expect(s.meanY.toString(), '2/3');
  });
  test('exact covariance and signed perfect correlation', () {
    final p = JointProbabilityStudy.parse(
          JointProbabilityStudy.positiveExample,
        ),
        n = JointProbabilityStudy.parse(JointProbabilityStudy.negativeExample);
    expect(p.varianceX.toString(), '1/4');
    expect(p.varianceY.toString(), '1/4');
    expect(p.covariance.toString(), '1/4');
    expect(p.correlation, 1);
    expect(n.covariance.toString(), '-1/4');
    expect(n.correlation, -1);
    expect(p.independent, isFalse);
    expect(n.independent, isFalse);
  });
  test('dependent but uncorrelated and zero-evidence behavior', () {
    final s = JointProbabilityStudy.parse(
      JointProbabilityStudy.uncorrelatedExample,
    );
    expect(s.meanX.toString(), '0');
    expect(s.varianceX.toString(), '2/3');
    expect(s.varianceY.toString(), '2/9');
    expect(s.covariance.isZero, isTrue);
    expect(s.correlation, 0);
    expect(s.independent, isFalse);
    expect(s.conditionalY!.first.toString(), '1');
    final z = JointProbabilityStudy.parse(
      JointProbabilityStudy.zeroEvidenceExample,
    );
    expect(z.conditionalY, isNull);
    expect(z.conditionalX!.first.isZero, isTrue);
    expect(z.varianceX.isZero, isTrue);
    expect(z.correlation, isNull);
    expect(z.independent, isTrue);
  });
  test(
    'count mode preserves counts, normalized probabilities and exact moments',
    () {
      final s = JointProbabilityStudy.parse(
        JointProbabilityStudy.countsExample,
      );
      expect(s.kind, JointInputKind.counts);
      expect(s.total.toString(), '30');
      expect(s.cells[1][1].toString(), '7');
      expect(s.selected.toString(), '7/30');
      expect(s.conditionalY![1].toString(), '7/10');
      expect(s.meanX.toString(), '1/3');
      expect(s.meanY.toString(), '1/2');
      expect(s.crossMean.toString(), '7/30');
      expect(s.covariance.toString(), '1/15');
      expect(s.correlation, closeTo(mathSqrt2Over5(), 1e-12));
    },
  );
  test(
    'translated and near-independent exact tables do not round away dependence',
    () {
      final s = JointProbabilityStudy.parse(
        'Joint: X=[999999,1000000]; Y=[-1000000,-999999]; p=[[1/2,0],[0,1/2]]; cell=(1,1)',
      );
      expect(s.meanX.toString(), '1999999/2');
      expect(s.varianceX.toString(), '1/4');
      expect(s.covariance.toString(), '1/4');
      final n = JointProbabilityStudy.parse(
        'Joint: X=[0,1]; Y=[0,1]; p=[[25000000001/100000000000,24999999999/100000000000],[24999999999/100000000000,25000000001/100000000000]]; cell=(1,1)',
      );
      expect(n.independent, isFalse);
      expect(n.covariance.toString(), '1/100000000000');
      expect(n.correlation, closeTo(4e-11, 1e-20));
    },
  );
  test(
    'bounded six-by-six exact empirical table and one-point distribution',
    () {
      final rows = List.generate(
        6,
        (i) => '[${List.generate(6, (j) => i == j ? 2 : 1).join(",")}]',
      ).join(',');
      final s = JointProbabilityStudy.parse(
        'Joint: X=[0,1,2,3,4,5]; Y=[0,1,2,3,4,5]; counts=[$rows]; cell=(6,6)',
      );
      expect(s.total.toString(), '42');
      expect(s.marginalX.map((v) => v.toString()).toSet(), {'1/6'});
      expect(s.selected.toString(), '1/21');
      expect(s.conditionalY![5].toString(), '2/7');
      expect(s.independent, isFalse);
      final one = JointProbabilityStudy.parse(
        'Joint: X=[-3]; Y=[7]; p=[[1]]; cell=(1,1)',
      );
      expect(one.independent, isTrue);
      expect(one.correlation, isNull);
      expect(one.crossMean.toString(), '-21');
    },
  );
  test('invalid probability totals, fractional counts, duplicate support, shape, empty evidence table and index', () {
    for (final r in [
      JointProbabilityStudy.positiveExample.replaceFirst('1/2', '0.4999999999'),
      JointProbabilityStudy.countsExample.replaceFirst('12', '1/2'),
      JointProbabilityStudy.positiveExample.replaceFirst('X=[0,1]', 'X=[0,0]'),
      JointProbabilityStudy.positiveExample.replaceFirst('[1/2,0]', '[1/2]'),
      JointProbabilityStudy.positiveExample.replaceFirst(
        'cell=(2,2)',
        'cell=(0,2)',
      ),
      'Joint: X=[0]; Y=[1]; counts=[[0]]; cell=(1,1)',
      'Joint: X=[0,1]; Y=[0,1]; p=[[1/2,-1/2],[0,1]]; cell=(1,1)',
    ]) {
      expect(() => JointProbabilityStudy.parse(r), throwsFormatException);
    }
  });
  test('canonical snapshot retains raw counts and selected cell, report comparison and recognition', () {
    final s = JointProbabilityStudy.parse(JointProbabilityStudy.countsExample),
        t = s.select(0, 1);
    final snap = ExperimentSnapshot.jointProbability(
          source: s.request,
          study: t,
        ),
        restored = ExperimentSnapshot.decode(snap.encode());
    expect(restored.source, s.request);
    expect(restored.jointProbability!.row, 0);
    expect(restored.jointProbability!.total.toString(), '30');
    expect(restored.jointProbability!.selected.toString(), '4/15');
    final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
    map['jointProbability'] = t.request + ' ';
    expect(
      () => ExperimentSnapshot.decode(jsonEncode(map)),
      throwsFormatException,
    );
    SavedFormulaPin pin(JointProbabilityStudy v) => SavedFormulaPin(
      id: 'j',
      payload: ExperimentSnapshot.jointProbability(
        source: s.request,
        study: v,
      ).encode(),
      createdAt: DateTime.utc(2026),
    );
    final report = StudyReport.fromPin(pin(t))!;
    expect(report.title, 'Joint probability');
    expect(report.evidence, contains('Covariance: 1/15'));
    expect(report.fitsSection, isTrue);
    expect(
      StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(s)))!.signature,
      isNot(
        StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(t)))!.signature,
      ),
    );
    expect(recognizedCandidates('Lesson\n${s.request}').single.text, s.request);
  });
  testWidgets('written input, select cell, undefined evidence, save/reopen', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final pins = <SavedFormulaPin>[];
    await t.pumpWidget(
      MaterialApp(
        home: VisualStudyLibraryScreen(
          noteTitle: 'Joint probability study',
          initialText: JointProbabilityStudy.independentExample,
          load: () async => List.of(pins),
          save: (_) async => throw StateError('wrong route'),
          saveExperiment: (p) async => pins.add(
            SavedFormulaPin(
              id: 'j',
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
    expect(find.byType(JointProbabilityScreen), findsOneWidget);
    await enter(
      t,
      key('joint-input'),
      JointProbabilityStudy.zeroEvidenceExample,
    );
    expect(
      t.widget<FilledButton>(key('save-experiment-study')).onPressed,
      isNull,
    );
    await tap(t, key('joint-calculate'));
    await reveal(t, key('joint-conditional-y'));
    expect(
      t.widget<SelectableText>(key('joint-conditional-y')).data,
      contains('undefined'),
    );
    await tap(t, key('joint-cell-1-0'));
    await reveal(t, key('joint-conditional-y'));
    expect(
      t.widget<SelectableText>(key('joint-conditional-y')).data,
      contains('1/4'),
    );
    await tap(t, key('save-experiment-study'));
    expect(pins.single.payload, contains('cell=(2,1)'));
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Joint probability').last);
    await reveal(t, key('joint-conditional-y'));
    expect(
      t.widget<SelectableText>(key('joint-conditional-y')).data,
      contains('1/4'),
    );
    expect(t.takeException(), isNull);
  });
}

// cov=1/15, VarX=2/9, VarY=1/4 -> sqrt(2)/5.
double mathSqrt2Over5() => 0.282842712474619;
