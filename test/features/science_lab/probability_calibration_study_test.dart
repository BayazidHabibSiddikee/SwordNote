import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/probability_calibration_study.dart';
import 'package:swordnote/features/science_lab/probability_calibration_screen.dart';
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
  ProbabilityCalibrationStudy parse(String s) =>
      ProbabilityCalibrationStudy.parse(s);
  test('same ranking and accuracy, different exact probability errors', () {
    final s = parse(ProbabilityCalibrationStudy.confidenceExample),
        a = s.metricsA,
        b = s.metricsB;
    expect(a.brier.toString(), '3/16');
    expect(b.brier.toString(), '91/400');
    expect(a.ranking.rocAuc.toString(), '3/4');
    expect(b.ranking.rocAuc, a.ranking.rocAuc);
    expect(a.ranking.averagePrecision.toString(), '11/16');
    expect(b.ranking.averagePrecision, a.ranking.averagePrecision);
    expect(a.classification.accuracy.toString(), '3/4');
    expect(b.classification.accuracy, a.classification.accuracy);
    expect(a.ece, SpanFraction.zero);
    expect(b.ece.toString(), '1/5');
    expect(a.bins[1].meanForecast.toString(), '1/4');
    expect(a.bins[1].observed.toString(), '1/4');
    expect(b.bins[0].meanForecast.toString(), '1/20');
    expect(b.bins[0].observed.toString(), '1/4');
    expect(b.bins[3].gap.toString(), '1/5');
    expect(b.signedBias, SpanFraction.zero);
  });
  test(
    'exact half-open bins and final inclusive endpoint; empty bins undefined',
    () {
      final s = parse(ProbabilityCalibrationStudy.emptyExample), a = s.metricsA;
      expect(a.bins.map((b) => b.count), [1, 0, 0, 0, 0, 0, 0, 0, 0, 1]);
      expect(a.bins[0].label, '[0, 1/10)');
      expect(a.bins.last.label, '[9/10, 1]');
      expect(a.bins[5].meanForecast, isNull);
      expect(a.bins[5].observed, isNull);
      expect(a.bins[5].gap, isNull);
      expect(a.brier, SpanFraction.zero);
      expect(a.ece, SpanFraction.zero);
      final t = parse(
        'Calibration: A=[0,1/4,1/2,3/4,1]; B=[0,1/4,1/2,3/4,1]; actual=[0,0,1,1,1]; bins=4; at=0',
      );
      expect(t.metricsA.bins.map((b) => b.count), [1, 1, 1, 2]);
    },
  );
  test('bin count changes empirical gap but not scores or rank metrics', () {
    final s = parse(ProbabilityCalibrationStudy.coarseExample),
        t = s.withView(bins: 4, at: 1);
    expect(s.metricsA.brier.toString(), '9/40');
    expect(t.metricsA.brier, s.metricsA.brier);
    expect(s.metricsA.ece, SpanFraction.zero);
    expect(t.metricsA.ece.toString(), '7/20');
    expect(t.metricsA.ranking.rocAuc, s.metricsA.ranking.rocAuc);
  });
  test(
    'perfect and constant predictors; missing class rank metric undefined',
    () {
      final s = parse(ProbabilityCalibrationStudy.perfectExample),
          c = parse(ProbabilityCalibrationStudy.constantExample),
          n = parse(ProbabilityCalibrationStudy.oneClassExample);
      expect(s.metricsA.brier, SpanFraction.zero);
      expect(s.metricsB.brier.toString(), '1/16');
      expect(s.metricsB.ece.toString(), '1/4');
      expect(c.metricsA.brier.toString(), '1/4');
      expect(c.metricsB.brier.toString(), '5/16');
      expect(c.metricsA.ranking.rocAuc.toString(), '1/2');
      expect(n.metricsA.ranking.rocAuc, isNull);
      expect(n.metricsA.ranking.averagePrecision, isNull);
      expect(n.metricsB.brier.toString(), '107/300');
      expect(n.metricsB.meanForecast.toString(), '1/2');
      expect(n.metricsB.ece.toString(), '1/2');
    },
  );
  test('80 rows exact count and independent Brier summation; bounded parser', () {
    final s = parse(
      'Calibration: A=[${List.generate(80, (i) => '$i/79').join(",")}]; B=[${List.filled(80, '1/2').join(",")}]; actual=[${List.generate(80, (i) => i % 2).join(",")}]; bins=10; at=9',
    );
    expect(s.metricsA.bins.fold<int>(0, (sum, b) => sum + b.count), 80);
    expect(s.metricsB.brier.toString(), '1/4');
    var sum = SpanFraction.zero;
    for (var i = 0; i < s.a.length; i++) {
      final e = s.a[i] - SpanFraction(BigInt.from(s.actual[i]), BigInt.one);
      sum += e * e;
    }
    expect(s.metricsA.brier, sum / SpanFraction(BigInt.from(80), BigInt.one));
  });
  test('invalid counts, labels, fractions and bin limits rejected', () {
    final r = ProbabilityCalibrationStudy.perfectExample;
    for (final bad in [
      r.replaceFirst('A=[0,0,1,1]', 'A=[0,0,1]'),
      r.replaceFirst('A=[0,0,1,1]', 'A=[-1/10,0,1,1]'),
      r.replaceFirst('A=[0,0,1,1]', 'A=[1/1000000,0,1,1]'),
      r.replaceFirst('actual=[0,0,1,1]', 'actual=[0,0,1,2]'),
      r.replaceFirst('bins=4', 'bins=11'),
      r.replaceFirst('at=3', 'at=4'),
    ]) {
      expect(() => parse(bad), throwsFormatException, reason: bad);
    }
  });
  test(
    'saved exact settings, report, recognition and common-bin comparison',
    () {
      final s = parse(ProbabilityCalibrationStudy.confidenceExample),
          t = s.withView(at: 0);
      final snap = ExperimentSnapshot.probabilityCalibration(
            source: s.request,
            study: t,
          ),
          restored = ExperimentSnapshot.decode(snap.encode());
      expect(restored.source, s.request);
      expect(restored.probabilityCalibration!.request, t.request);
      final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
      map['probabilityCalibration'] = t.request + ' ';
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      SavedFormulaPin pin(ProbabilityCalibrationStudy v) => SavedFormulaPin(
        id: 's',
        payload: ExperimentSnapshot.probabilityCalibration(
          source: s.request,
          study: v,
        ).encode(),
        createdAt: DateTime.utc(2026),
      );
      final report = StudyReport.fromPin(pin(t))!;
      expect(report.title, 'Probability calibration');
      expect(report.evidence, contains('91/400'));
      expect(report.fitsSection, isTrue);
      expect(
        StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(s)))!.signature,
        StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(t)))!.signature,
      );
      expect(
        recognizedCandidates('Lesson\n${s.request}').single.text,
        s.request,
      );
    },
  );
  testWidgets(
    'phone composer, change bins and selected empty bin, save and reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Reliability',
            initialText: ProbabilityCalibrationStudy.confidenceExample,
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
      expect(find.byType(ProbabilityCalibrationScreen), findsOneWidget);
      await reveal(t, key('calibration-b-brier'));
      expect(
        t.widget<SelectableText>(key('calibration-b-brier')).data,
        contains('91/400'),
      );
      await enter(
        t,
        key('probability-calibration-input'),
        ProbabilityCalibrationStudy.emptyExample,
      );
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('probability-calibration-calculate'));
      await reveal(t, key('calibration-bin-slider'));
      t.widget<Slider>(key('calibration-bin-slider')).onChanged!(4);
      await t.pumpAndSettle();
      await reveal(t, key('calibration-selected-slider'));
      t.widget<Slider>(key('calibration-selected-slider')).onChanged!(2);
      await t.pumpAndSettle();
      await reveal(t, key('calibration-bin-a-2'));
      expect(
        find.descendant(
          of: key('calibration-bin-a-2'),
          matching: find.textContaining('undefined'),
        ),
        findsOneWidget,
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.single.payload, contains('bins=4; at=2'));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Probability calibration').last);
      await reveal(t, key('calibration-selected'));
      expect(
        t.widget<SelectableText>(key('calibration-selected')).data,
        contains('[1/2, 3/4)'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
