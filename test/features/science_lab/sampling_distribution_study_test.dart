import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/sampling_distribution_study.dart';
import 'package:swordnote/features/science_lab/sampling_distribution_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  test('fair coin exact support, merged sums, moments and inclusive tails', () {
    final s = SamplingDistributionStudy.parse(
      SamplingDistributionStudy.coinExample,
    );
    expect(s.distribution.map((p) => p.mean.toString()), ['0', '1/2', '1']);
    expect(s.distribution.map((p) => p.mass.toString()), ['1/4', '1/2', '1/4']);
    expect(s.atThreshold.toString(), '1/2');
    expect(s.atMost.toString(), '3/4');
    expect(s.atLeast.toString(), '3/4');
    expect(s.populationMean.toString(), '1/2');
    expect(s.populationVariance.toString(), '1/4');
    expect(s.distributionMean.toString(), '1/2');
    expect(s.distributionVariance.toString(), '1/8');
    final one = s.withView(n: 1);
    expect(one.distributionVariance, s.populationVariance);
    expect(one.atThreshold.isZero, isTrue);
    final eight = s.withView(n: 8);
    expect(eight.distributionVariance.toString(), '1/32');
  });
  test('two dice triangular sample means and exact probability', () {
    final s = SamplingDistributionStudy.parse(
      SamplingDistributionStudy.dieExample,
    );
    expect(s.distribution.length, 11);
    expect(s.atThreshold.toString(), '1/6');
    expect(s.atMost.toString(), '7/12');
    expect(s.distributionMean.toString(), '7/2');
    expect(s.distributionVariance.toString(), '35/24');
  });
  test('weighted Bernoulli and rational signed support', () {
    final w = SamplingDistributionStudy.parse(
      SamplingDistributionStudy.weightedExample,
    );
    expect(w.atThreshold.toString(), '27/128');
    expect(w.distributionVariance.toString(), '3/64');
    final r = SamplingDistributionStudy.parse(
      SamplingDistributionStudy.rationalExample,
    );
    expect(r.distribution.map((p) => p.mean.toString()), [
      '-1',
      '-1/4',
      '1/2',
      '5/4',
      '2',
    ]);
    expect(r.distribution.map((p) => p.mass.toString()), [
      '1/9',
      '2/9',
      '1/3',
      '2/9',
      '1/9',
    ]);
    expect(r.populationMean.toString(), '1/2');
    expect(r.distributionVariance.toString(), '3/4');
  });
  test('population counts with replacement and zero mass points', () {
    final c = SamplingDistributionStudy.parse(
      SamplingDistributionStudy.countsExample,
    );
    expect(c.total.toString(), '4');
    expect(c.weights.map((v) => v.toString()), ['1', '3']);
    expect(c.atThreshold.toString(), '27/64');
    expect(c.populationVariance.toString(), '75/4');
    expect(c.distributionVariance.toString(), '25/4');
    final z = SamplingDistributionStudy.parse(
      SamplingDistributionStudy.constantExample,
    );
    expect(z.distribution.length, 1);
    expect(z.distribution.single.mean.toString(), '5');
    expect(z.distribution.single.mass.toString(), '1');
    expect(z.standardError, 0);
    expect(z.atMost.toString(), '1');
  });
  test('nonattainable and exterior thresholds with no fake mass', () {
    final s = SamplingDistributionStudy.parse(
      SamplingDistributionStudy.gapExample,
    );
    expect(s.atThreshold.isZero, isTrue);
    expect(s.atMost.toString(), '1/4');
    expect(s.atLeast.toString(), '3/4');
    expect(
      SamplingDistributionStudy.parse(s.request.replaceFirst('at=1/4', 'at=10'))
          .atMost
          .toString(),
      '1',
    );
    expect(
      SamplingDistributionStudy.parse(
        s.request.replaceFirst('at=1/4', 'at=-10'),
      ).atMost.toString(),
      '0',
    );
  });
  test('generated exact mean can have larger denominator and survives canonical read', () {
    final s = SamplingDistributionStudy.parse(
      'Sample mean: X=[1/999983,1/999979,1/999961]; p=[1/3,1/3,1/3]; n=12; at=0',
    );
    final p = s.distribution.firstWhere((p) => p.mean.d.toString().length > 12);
    final changed = s.withView(threshold: p.mean),
        restored = SamplingDistributionStudy.parse(changed.request);
    expect(restored.threshold, p.mean);
    expect(restored.atThreshold, p.mass);
  });
  test(
    'state cap and invalid inputs rejected without normalization or truncation',
    () {
      for (final r in [
        'Sample mean: X=[1,13,169,2197,28561,371293]; counts=[1,1,1,1,1,1]; n=12; at=0',
        SamplingDistributionStudy.coinExample.replaceFirst(
          '1/2,1/2',
          '1/2,0.49999999',
        ),
        SamplingDistributionStudy.coinExample.replaceFirst(
          'X=[0,1]',
          'X=[0,0]',
        ),
        SamplingDistributionStudy.coinExample.replaceFirst('n=2', 'n=13'),
        SamplingDistributionStudy.countsExample.replaceFirst(
          'counts=[1,3]',
          'counts=[1/2,3]',
        ),
        SamplingDistributionStudy.coinExample.replaceFirst(
          'p=[1/2,1/2]',
          'counts=[0,0]',
        ),
      ]) {
        expect(() => SamplingDistributionStudy.parse(r), throwsFormatException);
      }
    },
  );
  test('canonical snapshot, raw counts, threshold, report, recognition and comparison', () {
    final s = SamplingDistributionStudy.parse(
          SamplingDistributionStudy.countsExample,
        ),
        t = s.withView(n: 2);
    final snap = ExperimentSnapshot.samplingDistribution(
          source: s.request,
          study: t,
        ),
        restored = ExperimentSnapshot.decode(snap.encode());
    expect(restored.source, s.request);
    expect(restored.samplingDistribution!.n, 2);
    expect(restored.samplingDistribution!.threshold, t.threshold);
    expect(restored.samplingDistribution!.total.toString(), '4');
    final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
    map['samplingDistribution'] = t.request + ' ';
    expect(
      () => ExperimentSnapshot.decode(jsonEncode(map)),
      throwsFormatException,
    );
    SavedFormulaPin pin(SamplingDistributionStudy v) => SavedFormulaPin(
      id: 's',
      payload: ExperimentSnapshot.samplingDistribution(
        source: s.request,
        study: v,
      ).encode(),
      createdAt: DateTime.utc(2026),
    );
    final report = StudyReport.fromPin(pin(t))!;
    expect(report.title, 'Sampling distributions');
    expect(report.evidence, contains('Sample mean expectation'));
    expect(report.fitsSection, isTrue);
    expect(
      StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(s)))!.signature,
      StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(t)))!.signature,
    );
    expect(recognizedCandidates('Lesson\n${s.request}').single.text, s.request);
  });
  testWidgets('written entry, size and outcome selection, save and reopen', (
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
          noteTitle: 'Sampling study',
          initialText: SamplingDistributionStudy.coinExample,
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
    expect(find.byType(SamplingDistributionScreen), findsOneWidget);
    await enter(
      t,
      key('sampling-dist-input'),
      SamplingDistributionStudy.gapExample,
    );
    expect(
      t.widget<FilledButton>(key('save-experiment-study')).onPressed,
      isNull,
    );
    await tap(t, key('sampling-dist-calculate'));
    await reveal(t, key('sampling-dist-mass'));
    expect(
      t.widget<SelectableText>(key('sampling-dist-mass')).data,
      contains('= 0'),
    );
    await reveal(t, key('sampling-dist-size'));
    t.widget<Slider>(key('sampling-dist-size')).onChanged!(4);
    await t.pumpAndSettle();
    await reveal(t, key('sampling-dist-outcome'));
    t.widget<Slider>(key('sampling-dist-outcome')).onChanged!(2);
    await t.pumpAndSettle();
    await reveal(t, key('sampling-dist-mass'));
    expect(
      t.widget<SelectableText>(key('sampling-dist-mass')).data,
      contains('3/8'),
    );
    await tap(t, key('save-experiment-study'));
    expect(pins.single.payload, contains('n=4; at=1/2'));
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Sampling distributions').last);
    await reveal(t, key('sampling-dist-mass'));
    expect(
      t.widget<SelectableText>(key('sampling-dist-mass')).data,
      contains('3/8'),
    );
    expect(t.takeException(), isNull);
  });
}
