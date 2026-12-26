import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/ridge_regression_study.dart';
import 'package:swordnote/features/science_lab/ridge_regression_screen.dart';
import 'package:swordnote/features/science_lab/vector_span_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  RidgeRegressionStudy parse(String s) => RidgeRegressionStudy.parse(s);
  test('exact ridge solution, objective and validation-only selection', () {
    final s = parse(RidgeRegressionStudy.shrinkExample);
    expect(s.variance, SpanFraction.one);
    expect(s.covariance.toString(), '2');
    expect(s.candidates.map((r) => r.slope.toString()), ['2', '1', '1/2']);
    expect(s.candidates.map((r) => r.trainingMse.toString()), [
      '0',
      '1',
      '9/4',
    ]);
    expect(s.candidates.map((r) => r.validationMse.toString()), [
      '1',
      '0',
      '1/4',
    ]);
    expect(s.current.penalty.toString(), '1');
    expect(s.current.objective.toString(), '2');
    expect(s.bestIndex, 1);
    expect(s.chosen.lambda.toString(), '1');
    expect(s.finalTestMse, isNull);
    expect(s.withView(revealed: true).finalTestMse, SpanFraction.zero);
  });
  test(
    'test labels and features cannot affect fitting, validation or choice',
    () {
      final a = parse(RidgeRegressionStudy.shrinkExample)
              .withView(revealed: true),
          b = parse(RidgeRegressionStudy.unrelatedTestExample)
              .withView(revealed: true);
      expect(a.bestIndex, b.bestIndex);
      expect(a.chosen.slope, b.chosen.slope);
      expect(
        a.candidates.map((r) => r.validationMse),
        b.candidates.map((r) => r.validationMse),
      );
      expect(a.finalTestMse, SpanFraction.zero);
      expect(b.finalTestMse.toString(), '4');
      final c = parse(
        RidgeRegressionStudy.shrinkExample.replaceFirst(
          'x=[-1,1,1,2]',
          'x=[-1,1,1,9]',
        ),
      ).withView(revealed: true);
      expect(c.bestIndex, a.bestIndex);
      expect(c.finalTestMse.toString(), '49');
      final browse = b.withView(at: 0);
      expect(browse.current.lambda, SpanFraction.zero);
      expect(browse.chosen.lambda, b.chosen.lambda);
      expect(browse.finalTestMse, b.finalTestMse);
    },
  );
  test('tied validation selects smaller lambda, and unregularized can win', () {
    final s = parse(RidgeRegressionStudy.tieExample);
    expect(s.candidates.map((r) => r.validationMse.toString()), ['1/4', '1/4']);
    expect(s.bestIndex, 0);
    final t = parse(RidgeRegressionStudy.unregularizedExample);
    expect(t.bestIndex, 0);
    expect(t.chosen.validationMse, SpanFraction.zero);
  });
  test('centered exact intercept and sign-preserving shrinkage', () {
    final s = parse(RidgeRegressionStudy.centeredExample);
    expect(s.meanX.toString(), '10');
    expect(s.meanY.toString(), '10');
    expect(s.chosen.slope.toString(), '1');
    expect(s.chosen.intercept, SpanFraction.zero);
    expect(
      s
          .prediction(s.chosen.slope, SpanFraction(BigInt.from(12), BigInt.one))
          .toString(),
      '12',
    );
    final t = parse(RidgeRegressionStudy.inverseExample);
    expect(t.candidates.map((r) => r.slope.toString()), ['-2', '-1', '-1/2']);
    expect(t.chosen.penalty.toString(), '1');
  });
  test('training normal equation exact for nontrivial rational inputs', () {
    final s = parse(
      'Ridge: x=[1/3,4/3,7/3,10/3,13/3]; y=[2/5,3/5,11/5,17/5,3]; train=3; validation=1; lambdas=[0,1/3,7/2]; at=2; test=0',
    );
    for (final r in s.candidates) {
      expect(r.slope * (s.variance + r.lambda), s.covariance);
      expect(r.intercept + r.slope * s.meanX, s.meanY);
    }
  });
  test('reject constant training features, invalid split, candidate order and bounds', () {
    final r = RidgeRegressionStudy.shrinkExample;
    for (final bad in [
      r.replaceFirst('x=[-1,1,1,2]', 'x=[1,1,1,2]'),
      r.replaceFirst('train=2', 'train=3'),
      r.replaceFirst('validation=1', 'validation=0'),
      r.replaceFirst('train=2', 'train=9223372036854775807'),
      r.replaceFirst('lambdas=[0,1,3]', 'lambdas=[0,3,1]'),
      r.replaceFirst('lambdas=[0,1,3]', 'lambdas=[1,3]'),
      r.replaceFirst('lambdas=[0,1,3]', 'lambdas=[0,1,1]'),
      r.replaceFirst('lambdas=[0,1,3]', 'lambdas=[0,1,1001]'),
      r.replaceFirst('at=1', 'at=3'),
    ]) {
      expect(() => parse(bad), throwsFormatException, reason: bad);
    }
  });
  test('save selected model, report only fixed test evaluation, comparison and recognition', () {
    final s = parse(RidgeRegressionStudy.shrinkExample),
        t = s.withView(at: 0, revealed: true);
    final snap = ExperimentSnapshot.ridgeRegression(
          source: s.request,
          study: t,
        ),
        restored = ExperimentSnapshot.decode(snap.encode());
    expect(restored.source, s.request);
    expect(restored.ridgeRegression!.request, t.request);
    expect(restored.ridgeRegression!.finalTestMse, SpanFraction.zero);
    final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
    map['ridgeRegression'] = t.request + ' ';
    expect(
      () => ExperimentSnapshot.decode(jsonEncode(map)),
      throwsFormatException,
    );
    SavedFormulaPin pin(RidgeRegressionStudy v) => SavedFormulaPin(
      id: 's',
      payload: ExperimentSnapshot.ridgeRegression(
        source: s.request,
        study: v,
      ).encode(),
      createdAt: DateTime.utc(2026),
    );
    final report = StudyReport.fromPin(pin(t))!;
    expect(report.title, 'Ridge regularization');
    expect(report.evidence, contains('Final test at validation choice: 0'));
    expect(report.fitsSection, isTrue);
    expect(StudyReport.fromPin(pin(s))!.evidence, contains('not evaluated'));
    expect(
      StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(s)))!.signature,
      StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(t)))!.signature,
    );
    expect(recognizedCandidates('Lesson\n${s.request}').single.text, s.request);
  });
  testWidgets(
    'phone composer, browse alternatives, reveal fixed test, save and reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Ridge',
            initialText: RidgeRegressionStudy.shrinkExample,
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
      expect(find.byType(RidgeRegressionScreen), findsOneWidget);
      await reveal(t, key('ridge-chosen'));
      expect(
        t.widget<SelectableText>(key('ridge-chosen')).data,
        contains('λ = 1'),
      );
      await enter(
        t,
        key('ridge-input'),
        RidgeRegressionStudy.unrelatedTestExample,
      );
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('ridge-calculate'));
      await reveal(t, key('ridge-slider'));
      t.widget<Slider>(key('ridge-slider')).onChanged!(0);
      await t.pumpAndSettle();
      await reveal(t, key('ridge-current'));
      expect(
        t.widget<SelectableText>(key('ridge-current')).data,
        contains('λ = 0'),
      );
      await tap(t, key('ridge-reveal-test'));
      await reveal(t, key('ridge-test-mse'));
      expect(
        t.widget<SelectableText>(key('ridge-test-mse')).data,
        contains('λ=1: MSE = 4'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.single.payload, contains('at=0; test=1'));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Ridge regularization').last);
      await reveal(t, key('ridge-test-mse'));
      expect(
        t.widget<SelectableText>(key('ridge-test-mse')).data,
        contains('λ=1: MSE = 4'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
