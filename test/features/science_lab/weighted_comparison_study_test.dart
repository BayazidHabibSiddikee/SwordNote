import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/weighted_comparison_study.dart';
import 'package:swordnote/features/science_lab/weighted_comparison_screen.dart';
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
  WeightedComparisonStudy parse(String s) => WeightedComparisonStudy.parse(s);
  test('strict Simpson reversal with exact count pooling and common mix', () {
    final s = parse(WeightedComparisonStudy.reversalExample);
    expect(s.groupOrders, [ScoreOrder.a, ScoreOrder.a]);
    expect(s.pooledA.toString(), '39/110');
    expect(s.pooledB.toString(), '82/110');
    expect(s.pooledOrder, ScoreOrder.b);
    expect(s.reversal, isTrue);
    expect(s.standardizedA.toString(), '3/5');
    expect(s.standardizedB.toString(), '1/2');
    expect(s.standardizedOrder, ScoreOrder.a);
    expect(s.b.first.toString(), '80/100');
    final swapped = parse(
      'Model comparison: groups=[one-step,multi-step]; A=[80/100,2/10]; B=[9/10,30/100]; weights=[1/2,1/2]',
    );
    expect(swapped.reversal, isTrue);
    expect(swapped.pooledOrder, ScoreOrder.a);
    expect(swapped.standardizedOrder, ScoreOrder.b);
  });
  test('balanced mix pools exactly and no false reversal', () {
    final s = parse(WeightedComparisonStudy.balancedExample);
    expect(s.pooledA.rate, s.standardizedA);
    expect(s.pooledB.rate, s.standardizedB);
    expect(s.reversal, isFalse);
    final t = parse(
      'Model comparison: groups=[x,y]; A=[1/2,5/10]; B=[2/4,6/10]; weights=[1/2,1/2]',
    );
    expect(t.groupOrders, [ScoreOrder.tie, ScoreOrder.b]);
    expect(t.reversal, isFalse);
  });
  test('missing positive weight is undefined and zero weight omitted', () {
    final s = parse(WeightedComparisonStudy.missingExample),
        t = parse(WeightedComparisonStudy.zeroExample);
    expect(s.a.last.rate, isNull);
    expect(s.standardizedA, isNull);
    expect(s.standardizedOrder, ScoreOrder.undefined);
    expect(s.standardizedB.toString(), '1/2');
    expect(s.pooledA.rate.toString(), '9/10');
    expect(s.reversal, isFalse);
    expect(t.standardizedA.toString(), '9/10');
    expect(t.standardizedB.toString(), '4/5');
    final no = parse(
      'Model comparison: groups=[x,y]; A=[0/0,0/0]; B=[1/1,0/0]; weights=[1,0]',
    );
    expect(no.pooledA.rate, isNull);
    expect(no.standardizedA, isNull);
    expect(no.pooledOrder, ScoreOrder.undefined);
  });
  test('ranking can change with common composition, not always reversal', () {
    final s = parse(WeightedComparisonStudy.crossingExample);
    expect(s.standardizedOrder, ScoreOrder.tie);
    expect(s.standardizedA.toString(), '3/5');
    expect(s.groupOrders, [ScoreOrder.a, ScoreOrder.b]);
    expect(
      s.withWeights([SpanFraction.one, SpanFraction.zero]).standardizedOrder,
      ScoreOrder.a,
    );
    expect(
      s.withWeights([SpanFraction.zero, SpanFraction.one]).standardizedOrder,
      ScoreOrder.b,
    );
    expect(s.reversal, isFalse);
    final t = parse(WeightedComparisonStudy.threeExample);
    expect(t.standardizedA.toString(), '29/40');
    expect(t.standardizedB.toString(), '27/40');
  });
  test('large pooled counts retain full denominators', () {
    final s = parse(
      'Model comparison: groups=[x,y]; A=[999999/1000000,999999/1000000]; B=[1/1000000,1/1000000]; weights=[1/2,1/2]',
    );
    expect(s.pooledA.total, 2000000);
    expect(s.pooledA.rate.toString(), '999999/1000000');
    expect(s.standardizedA, s.pooledA.rate);
  });
  test('reject invalid counts, duplicate labels, mismatched lengths and nonunit weights', () {
    final r = WeightedComparisonStudy.reversalExample;
    for (final x in [
      r.replaceFirst('9/10', '11/10'),
      r.replaceFirst('9/10', '1/0'),
      r.replaceFirst('9/10', '9/1000001'),
      r.replaceFirst('9/10', '-1/10'),
      r.replaceFirst('one-step,multi-step', 'one-step,one-step'),
      r.replaceFirst('9/10,30/100', '9/10'),
      r.replaceFirst('1/2,1/2', '1/2,0.49'),
      r.replaceFirst('1/2,1/2', '2,-1'),
      r.replaceFirst('1/2,1/2', '1/1000000000001,1000000000000/1000000000001'),
    ]) {
      expect(() => parse(x), throwsFormatException, reason: x);
    }
  });
  test('canonical snapshot, exact original counts, report, recognition and comparisons', () {
    final s = parse(WeightedComparisonStudy.reversalExample),
        t = s.withWeights([SpanFraction.one, SpanFraction.zero]);
    final snap = ExperimentSnapshot.weightedComparison(
          source: s.request,
          study: t,
        ),
        restored = ExperimentSnapshot.decode(snap.encode());
    expect(restored.source, s.request);
    expect(restored.weightedComparison!.request, t.request);
    final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
    map['weightedComparison'] = t.request + ' ';
    expect(
      () => ExperimentSnapshot.decode(jsonEncode(map)),
      throwsFormatException,
    );
    SavedFormulaPin pin(WeightedComparisonStudy v) => SavedFormulaPin(
      id: 's',
      payload: ExperimentSnapshot.weightedComparison(
        source: s.request,
        study: v,
      ).encode(),
      createdAt: DateTime.utc(2026),
    );
    final report = StudyReport.fromPin(pin(t))!;
    expect(report.title, 'Weighted model comparison');
    expect(report.evidence, contains('39/110'));
    expect(report.fitsSection, isTrue);
    expect(
      StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(s)))!.signature,
      isNot(
        StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(t)))!.signature,
      ),
    );
    expect(recognizedCandidates('Lesson\n${s.request}').single.text, s.request);
  });
  testWidgets('phone composer, change shared mix, save and reopen exact data', (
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
          noteTitle: 'Model study',
          initialText: WeightedComparisonStudy.reversalExample,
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
    expect(find.byType(WeightedComparisonScreen), findsOneWidget);
    await reveal(t, key('weighted-comparison-reversal'));
    await enter(
      t,
      key('weighted-comparison-input'),
      WeightedComparisonStudy.crossingExample,
    );
    expect(
      t.widget<FilledButton>(key('save-experiment-study')).onPressed,
      isNull,
    );
    await tap(t, key('weighted-comparison-calculate'));
    await reveal(t, key('weighted-comparison-standardized'));
    expect(
      t.widget<SelectableText>(key('weighted-comparison-standardized')).data,
      contains('Tie'),
    );
    await reveal(t, key('weighted-comparison-mix'));
    t.widget<Slider>(key('weighted-comparison-mix')).onChanged!(.75);
    await t.pumpAndSettle();
    await reveal(t, key('weighted-comparison-exact'));
    expect(
      t.widget<SelectableText>(key('weighted-comparison-exact')).data,
      contains('3/4'),
    );
    await tap(t, key('save-experiment-study'));
    expect(pins.single.payload, contains('weights=[3/4,1/4]'));
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Weighted model comparison').last);
    await reveal(t, key('weighted-comparison-standardized'));
    expect(
      t.widget<SelectableText>(key('weighted-comparison-standardized')).data,
      contains('A higher'),
    );
    expect(t.takeException(), isNull);
  });
}
