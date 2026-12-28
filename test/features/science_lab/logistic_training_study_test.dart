import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/logistic_training_study.dart';
import 'package:swordnote/features/science_lab/logistic_training_screen.dart';
import 'package:swordnote/features/science_lab/vector_span_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap;

void main() {
  LogisticTrainingStudy parse(String s) => LogisticTrainingStudy.parse(s);
  test(
    'first batch step matches independent gradient, held-out logits and BCE',
    () {
      final s = parse(LogisticTrainingStudy.balancedExample);
      expect(s.origin.toString(), '-2');
      expect(s.offset, 2);
      expect(s.scale, closeTo(math.sqrt(2.5), 1e-14));
      expect(s.weight, closeTo(.375 / math.sqrt(2.5), 1e-14));
      expect(s.bias, closeTo(0, 1e-14));
      expect(s.rows[4].logit, closeTo(-.45, 1e-14));
      expect(s.rows[5].logit, closeTo(.45, 1e-14));
      expect(s.holdout.loss, closeTo(math.log(1 + math.exp(-.45)), 1e-14));
      expect(s.holdout.accuracy, SpanFraction.one);
      expect(s.training.accuracy, SpanFraction.one);
      expect(s.lossHistory.first, closeTo(math.log(2), 1e-14));
      expect(s.lossHistory.last, lessThan(s.lossHistory.first));
      final long = s.withView(steps: 200);
      expect(long.lossHistory.length, 201);
      for (var i = 1; i < long.lossHistory.length; i++)
        expect(
          long.lossHistory[i],
          lessThanOrEqualTo(long.lossHistory[i - 1] + 1e-14),
        );
    },
  );
  test('held-out features and labels cannot change normalization or training results', () {
    final s = parse(LogisticTrainingStudy.balancedExample).withView(steps: 50);
    final t = parse(
      LogisticTrainingStudy.balancedExample
          .replaceFirst('-3,3', '1000000,-1000000')
          .replaceFirst('0,0,1,1,0,1', '0,0,1,1,1,0'),
    ).withView(steps: 50);
    expect(s.offset, t.offset);
    expect(s.scale, t.scale);
    expect(s.weight, t.weight);
    expect(s.bias, t.bias);
    expect(s.lossHistory, t.lossHistory);
    expect(t.holdout.loss.isFinite, isTrue);
    expect(t.holdout.loss, isNot(s.holdout.loss));
    final shifted = parse(LogisticTrainingStudy.shiftedExample);
    expect(shifted.origin.toString(), '999996');
    expect(shifted.scale, closeTo(math.sqrt(1.25), 1e-14));
    expect(shifted.weight, greaterThan(0));
  });
  test('stable sigmoid and cross entropy retain tiny tails and extreme incorrect losses', () {
    expect(logisticSigmoid(1000), 1);
    expect(logisticSigmoid(-1000), 0);
    expect(logisticCrossEntropy(1000, 0), 1000);
    expect(logisticCrossEntropy(-1000, 1), 1000);
    expect(logisticCrossEntropy(40, 1), closeTo(math.exp(-40), 1e-30));
    expect(logisticCrossEntropy(-40, 0), greaterThan(0));
    final s = parse(LogisticTrainingStudy.singleExample)
        .withView(threshold: SpanFraction.one);
    expect(s.predictLogit(1000), 0);
    expect(s.predictLogit(-1000), 0);
    final z = s.withView(threshold: SpanFraction.zero);
    expect(z.predictLogit(-1000), 1);
    expect(z.weight, s.weight);
    expect(z.lossHistory, s.lossHistory);
    // Exact rational threshold 1/2 and equality at logit zero.
    final h = s.withView(threshold: SpanFraction(BigInt.one, BigInt.two));
    expect(h.predictLogit(0), 1);
  });
  test(
    'imbalanced bias update, single held-out row and contradictory labels',
    () {
      final i = parse(LogisticTrainingStudy.imbalanceExample)
          .withView(steps: 1);
      expect(i.bias, closeTo(-.125, 1e-14));
      final s = parse(LogisticTrainingStudy.singleExample);
      expect(s.weight, .5);
      expect(s.bias, 0);
      expect(s.holdout.count, 1);
      expect(s.rows.last.logit, 1);
      expect(s.holdout.accuracy, SpanFraction.one);
      final t = parse(LogisticTrainingStudy.contradictoryExample);
      expect(t.weight, 0);
      expect(t.bias, 0);
      expect(
        t.lossHistory.every((l) => (l - math.log(2)).abs() < 1e-14),
        isTrue,
      );
      expect(t.training.accuracy.toString(), '1/2');
    },
  );
  test('untrained and threshold changes preserve previous weights and metrics undefined', () {
    final zero = parse(LogisticTrainingStudy.zeroExample);
    expect(zero.weight, 0);
    expect(zero.bias, 0);
    expect(
      zero.rows.every((p) => p.probability == .5 && p.predicted == 1),
      isTrue,
    );
    final s = zero.withView(steps: 10),
        t = s.withView(threshold: SpanFraction.one);
    expect(t.lossHistory, s.lossHistory);
    expect(t.bias, s.bias);
    expect(t.weight, s.weight);
    expect(t.training.loss, s.training.loss);
    expect(t.training.precision, isNull);
    expect(t.training.recall, SpanFraction.zero);
    expect(t.training.f1, SpanFraction.zero);
  });
  test(
    'reject invalid splits, training classes, constant features and parameters',
    () {
      final r = LogisticTrainingStudy.balancedExample;
      for (final bad in [
        r.replaceFirst('train=4', 'train=6'),
        r.replaceFirst('train=4', 'train=1'),
        r.replaceFirst('actual=[0,0,1,1,0,1]', 'actual=[0,0,0,0,1,1]'),
        r.replaceFirst('x=[-2,-1,1,2,-3,3]', 'x=[0,0,0,0,-3,3]'),
        r.replaceFirst('rate=1/2', 'rate=0'),
        r.replaceFirst('rate=1/2', 'rate=2'),
        r.replaceFirst('steps=1', 'steps=201'),
        r.replaceFirst('threshold=1/2', 'threshold=2'),
      ]) {
        expect(() => parse(bad), throwsFormatException, reason: bad);
      }
    },
  );
  test(
    'saved deterministic rerun, report, recognition and compatible evaluation',
    () {
      final s = parse(LogisticTrainingStudy.balancedExample),
          t = s.withView(steps: 11);
      final snap = ExperimentSnapshot.logisticTraining(
            source: s.request,
            study: t,
          ),
          restored = ExperimentSnapshot.decode(snap.encode());
      expect(restored.source, s.request);
      expect(restored.logisticTraining!.request, t.request);
      expect(restored.logisticTraining!.lossHistory, t.lossHistory);
      final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
      map['logisticTraining'] = t.request + ' ';
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      SavedFormulaPin pin(LogisticTrainingStudy v) => SavedFormulaPin(
        id: 's',
        payload: ExperimentSnapshot.logisticTraining(
          source: s.request,
          study: v,
        ).encode(),
        createdAt: DateTime.utc(2026),
      );
      final report = StudyReport.fromPin(pin(t))!;
      expect(report.title, 'Logistic regression training');
      expect(report.evidence, contains('Held-out cross-entropy'));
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
    'phone composer, train, change threshold and save precise settings',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Logistic',
            initialText: LogisticTrainingStudy.zeroExample,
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
      expect(find.byType(LogisticTrainingScreen), findsOneWidget);
      await tap(t, key('logistic-training-one'));
      await reveal(t, key('logistic-training-steps'));
      expect(
        t.widget<SelectableText>(key('logistic-training-steps')).data,
        contains('1 / 200'),
      );
      await reveal(t, key('logistic-holdout-counts'));
      expect(
        t.widget<SelectableText>(key('logistic-holdout-counts')).data,
        contains('TP=1, TN=1, FP=0, FN=0'),
      );
      await reveal(t, key('logistic-training-slider'));
      t.widget<Slider>(key('logistic-training-slider')).onChanged!(1);
      await t.pumpAndSettle();
      await reveal(t, key('logistic-holdout-counts'));
      expect(
        t.widget<SelectableText>(key('logistic-holdout-counts')).data,
        contains('TP=0, TN=1, FP=0, FN=1'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.single.payload, contains('steps=1; threshold=1'));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Logistic regression training').last);
      await reveal(t, key('logistic-holdout-counts'));
      expect(
        t.widget<SelectableText>(key('logistic-holdout-counts')).data,
        contains('TP=0, TN=1, FP=0, FN=1'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
