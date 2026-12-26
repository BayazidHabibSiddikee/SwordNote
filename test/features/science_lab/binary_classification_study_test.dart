import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/binary_classification_study.dart';
import 'package:swordnote/features/science_lab/binary_classification_screen.dart';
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
  BinaryClassificationStudy parse(String s) =>
      BinaryClassificationStudy.parse(s);
  test('mixed exact confusion counts, metrics and row order', () {
    final s = parse(BinaryClassificationStudy.mixedExample);
    expect([s.tp, s.tn, s.fp, s.fn], [2, 1, 2, 1]);
    expect(s.accuracy.toString(), '1/2');
    expect(s.precision.toString(), '1/2');
    expect(s.recall.toString(), '2/3');
    expect(s.specificity.toString(), '1/3');
    expect(s.falsePositiveRate.toString(), '2/3');
    expect(s.f1.toString(), '4/7');
    expect(s.balancedAccuracy.toString(), '1/2');
    expect(s.rows.map((r) => r.cell), [
      ClassificationCell.tp,
      ClassificationCell.fp,
      ClassificationCell.tp,
      ClassificationCell.fp,
      ClassificationCell.fn,
      ClassificationCell.tn,
    ]);
  });
  test(
    'exact threshold ties include every equal score independent of order',
    () {
      final s = parse(BinaryClassificationStudy.tieExample);
      expect([s.tp, s.tn, s.fp, s.fn], [2, 1, 1, 0]);
      expect(s.rows.take(2).map((r) => r.predicted), [1, 1]);
      expect(s.distinctScores.length, 3);
      final t = s.withThreshold(
        SpanFraction(BigInt.from(500000000001), BigInt.from(1000000000000 - 1)),
      );
      expect(t.rows.take(2).map((r) => r.predicted), [0, 0]);
    },
  );
  test('zero denominators, no predicted positives, missing classes and boundary score one', () {
    final none = parse(BinaryClassificationStudy.noneExample),
        negative = parse(BinaryClassificationStudy.negativeExample),
        positive = parse(BinaryClassificationStudy.positiveExample);
    expect(none.precision, isNull);
    expect(none.recall, SpanFraction.zero);
    expect(none.f1, SpanFraction.zero);
    expect(negative.accuracy, SpanFraction.one);
    expect(negative.specificity, SpanFraction.one);
    expect(negative.precision, isNull);
    expect(negative.recall, isNull);
    expect(negative.f1, isNull);
    expect(negative.balancedAccuracy, isNull);
    expect(positive.tp, 1);
    expect(positive.fn, 2);
    expect(positive.specificity, isNull);
    expect(positive.falsePositiveRate, isNull);
    expect(positive.f1.toString(), '1/2');
    final all = positive.withThreshold(SpanFraction.zero);
    expect(all.tp, 3);
    expect(all.precision, SpanFraction.one);
    expect(all.accuracy, SpanFraction.one);
  });
  test(
    'perfect scores and threshold extremes, monotone counts across grid',
    () {
      final s = parse(BinaryClassificationStudy.perfectExample);
      expect([
        s.accuracy,
        s.precision,
        s.recall,
        s.specificity,
        s.f1,
        s.balancedAccuracy,
      ], List.filled(6, SpanFraction.one));
      var lastTp = s.positives, lastFp = s.negatives;
      for (var i = 0; i <= 100; i++) {
        final t = s.withThreshold(
          SpanFraction(BigInt.from(i), BigInt.from(100)),
        );
        expect(t.tp + t.tn + t.fp + t.fn, t.rows.length);
        expect(t.tp + t.fn, s.positives);
        expect(t.fp + t.tn, s.negatives);
        expect(t.tp <= lastTp && t.fp <= lastFp, isTrue);
        lastTp = t.tp;
        lastFp = t.fp;
      }
    },
  );
  test('bounded row count, valid scores and matching labels', () {
    final r = BinaryClassificationStudy.perfectExample;
    for (final bad in [
      r.replaceFirst('0,1/4', '-1/10,1/4'),
      r.replaceFirst('3/4,1', '3/4,11/10'),
      r.replaceFirst('0,0,1,1', '0,0,1'),
      r.replaceFirst('0,0,1,1', '0,2,1,1'),
      r.replaceFirst('threshold=1/2', 'threshold=1.01'),
      r.replaceFirst('threshold=1/2', 'threshold=1/1000000000000'),
      'Classification: scores=[0]; actual=[0]; threshold=0',
      'Classification: scores=[${List.filled(81, '0').join(",")}]; actual=[${List.filled(81, '0').join(",")}]; threshold=0',
    ]) {
      expect(() => parse(bad), throwsFormatException, reason: bad);
    }
    final large = parse(
      'Classification: scores=[${List.filled(80, '1/2').join(",")}]; actual=[${List.generate(80, (i) => i % 2).join(",")}]; threshold=1/2',
    );
    expect(large.tp, 40);
    expect(large.fp, 40);
  });
  test(
    'snapshot, report, recognized request and useful comparison signature',
    () {
      final s = parse(BinaryClassificationStudy.mixedExample),
          t = s.withThreshold(SpanFraction.one);
      final snap = ExperimentSnapshot.binaryClassification(
            source: s.request,
            study: t,
          ),
          restored = ExperimentSnapshot.decode(snap.encode());
      expect(restored.source, s.request);
      expect(restored.binaryClassification!.request, t.request);
      final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
      map['binaryClassification'] = t.request + ' ';
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      SavedFormulaPin pin(BinaryClassificationStudy v) => SavedFormulaPin(
        id: 's',
        payload: ExperimentSnapshot.binaryClassification(
          source: s.request,
          study: v,
        ).encode(),
        createdAt: DateTime.utc(2026),
      );
      final report = StudyReport.fromPin(pin(t))!;
      expect(report.title, 'Binary classification');
      expect(report.evidence, contains('precision: undefined'));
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
    'phone composer, threshold changes, undefined metrics and saved round-trip',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Classification',
            initialText: BinaryClassificationStudy.mixedExample,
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
      expect(find.byType(BinaryClassificationScreen), findsOneWidget);
      await reveal(t, key('binary-classification-counts'));
      expect(
        t.widget<SelectableText>(key('binary-classification-counts')).data,
        contains('TP=2, TN=1, FP=2, FN=1'),
      );
      await enter(
        t,
        key('binary-classification-input'),
        BinaryClassificationStudy.tieExample,
      );
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('binary-classification-calculate'));
      await reveal(t, key('binary-classification-slider'));
      t.widget<Slider>(key('binary-classification-slider')).onChanged!(1);
      await t.pumpAndSettle();
      await reveal(t, key('binary-classification-precision'));
      expect(
        t.widget<Text>(key('binary-classification-precision')).data,
        contains('undefined'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.single.payload, contains('threshold=1'));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Binary classification').last);
      await reveal(t, key('binary-classification-precision'));
      expect(
        t.widget<Text>(key('binary-classification-precision')).data,
        contains('undefined'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
