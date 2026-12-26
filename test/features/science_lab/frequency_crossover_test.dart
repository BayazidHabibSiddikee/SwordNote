import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/frequency_response_study.dart';
import 'package:swordnote/features/science_lab/frequency_crossover_study.dart';
import 'package:swordnote/features/science_lab/frequency_response_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

FrequencyResponseStudy model(
  String n,
  String d, {
  String min = '.1',
  String max = '10',
}) => FrequencyResponseStudy.parse(
  'Bode: [$n]/[$d]; min=$min; max=$max; probe=1',
);
CrossoverAnalysis analysis(
  String n,
  String d, {
  String min = '.1',
  String max = '10',
}) => CrossoverAnalysis.compute(model(n, d, min: min, max: max));

const multiple = 'Bode: [7.5]/[1,2,10]; min=.1; max=10; probe=1';
void main() {
  test('exact zero, tangent and two distinct unity crossings, finite viewport separate', () {
    final a = analysis('5', '1,2,10');
    expect(a.globalUnityCount, 0);
    expect(a.gain, isEmpty);
    final b = analysis('6', '1,2,10');
    expect(b.globalUnityCount, 1);
    final touch = b.gain.single;
    expect(touch.interval.omega, closeTo(math.sqrt(8), 1e-8));
    expect(touch.multiplicity, 2);
    expect(touch.direction, CrossoverDirection.touchBelow);
    expect(touch.phaseDegrees, closeTo(-70.528779, 1e-5));
    final c = analysis('7.5', '1,2,10');
    expect(c.globalUnityCount, 2);
    expect(c.gain.map((r) => r.direction), [
      CrossoverDirection.rising,
      CrossoverDirection.falling,
    ]);
    expect(c.gain.first.interval.omega, closeTo(math.sqrt(3.5), 1e-8));
    expect(c.gain.last.interval.omega, closeTo(math.sqrt(12.5), 1e-8));
    expect(c.gain.first.phaseDegrees, closeTo(-29.926435, 1e-5));
    expect(c.gain.last.phaseDegrees, closeTo(-109.471221, 1e-5));
    final narrow = analysis('7.5', '1,2,10', min: '2', max: '3');
    expect(narrow.gain, isEmpty);
    expect(narrow.globalUnityCount, 2);
  });
  test('phase crossing and quadruple/even tangencies; distinguish positive real and undefined', () {
    final a = analysis('8', '1,3,3,1');
    expect(a.gain.single.interval.omega, closeTo(math.sqrt(3), 1e-8));
    final p = a.negativeReal.single;
    expect(p.interval.omega, closeTo(math.sqrt(3), 1e-8));
    expect(p.direction, CrossoverDirection.rising);
    expect(p.gainDb, closeTo(0, 1e-8));
    final t = analysis('1', '1,0,2,0,1,-1');
    expect(t.gain.single.multiplicity, 4);
    expect(t.negativeReal.single.multiplicity, 2);
    expect(t.negativeReal.single.direction, CrossoverDirection.touchBelow);
    expect(t.negativeReal.single.interval.omega, closeTo(1, 1e-8));
    final positive = analysis('1', '1,0,2,0,1,1');
    expect(positive.negativeReal, isEmpty);
    expect(positive.positiveRealCount, 1);
    final pole = analysis('1', '1,2,1,2');
    expect(pole.negativeReal, isEmpty);
    expect(pole.undefinedPhaseCount, 1);
    final zero = analysis('1,0,1', '1,4,4');
    expect(zero.negativeReal, isEmpty);
    expect(zero.undefinedPhaseCount, 1);
  });
  test('all-pass and real-axis continua, no fake isolated points', () {
    final a = CrossoverAnalysis.compute(
      FrequencyResponseStudy.parse(FrequencyResponseStudy.allPassExample),
    );
    expect(a.gainEverywhere, isTrue);
    expect(a.globalUnityCount, isNull);
    expect(a.gain, isEmpty);
    final negative = analysis('-1', '1');
    expect(negative.gainEverywhere, isTrue);
    expect(negative.phaseRealEverywhere, isTrue);
    expect(negative.negativeReal, isEmpty);
    expect(
      negative.realAxisDescription,
      contains('Negative real response throughout'),
    );
    expect(
      analysis('1', '1').realAxisDescription,
      contains('Positive real response throughout'),
    );
    expect(
      analysis('0', '1').realAxisDescription,
      contains('undefined everywhere'),
    );
    final realPole = analysis('1', '1,0,1');
    expect(realPole.phaseRealEverywhere, isTrue);
    expect(realPole.realAxisDescription, contains('zeros or poles'));
  });
  test('range endpoint is included, origin excluded, and original cancellation retained', () {
    final lower = analysis('1', '1,0', min: '1', max: '10');
    expect(lower.gain.single.interval.exact, isTrue);
    expect(lower.gain.single.interval.lower.toString(), '1');
    final upper = analysis('1', '1,0', min: '.1', max: '1');
    expect(upper.gain.single.interval.exact, isTrue);
    expect(analysis('1', '1,1').globalUnityCount, 0);
    final canceled = analysis('1,0,1', '1,0,1,0');
    expect(canceled.gain.single.originalUndefined, isTrue);
    expect(canceled.gain.single.direction, CrossoverDirection.falling);
    expect(canceled.gain.single.interval.omega, closeTo(1, 1e-8));
  });
  test('close roots both isolated, with correct directions', () {
    final a = analysis('60000000000000001/10000000000000000', '1,2,10');
    expect(a.globalUnityCount, 2);
    expect(a.gain.length, 2);
    expect(a.gain.first.interval.omega, lessThan(a.gain.last.interval.omega));
    expect(a.gain.first.direction, CrossoverDirection.rising);
    expect(a.gain.last.direction, CrossoverDirection.falling);
  });
  test(
    'saved Bode inputs recompute crossover evidence, not stored guesses',
    () {
      final s = FrequencyResponseStudy.parse(multiple);
      final e = ExperimentSnapshot.frequencyResponse(
        source: s.request,
        study: s,
      );
      final pin = SavedFormulaPin(
        id: 'cross',
        payload: e.encode(),
        createdAt: DateTime.utc(2026),
      );
      final report = StudyReport.fromPin(pin)!;
      expect(report.evidence, contains('2 isolated in range; 2 globally'));
      expect(report.evidence, contains('multiplicity 1'));
      expect(report.fitsSection, isTrue);
    },
  );
  testWidgets(
    'actual Bode notebook crossover results, edited narrower range, save and reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Crossovers',
            initialText: multiple,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong route'),
            saveExperiment: (p) async => pins.add(
              SavedFormulaPin(
                id: 'p${pins.length}',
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
      expect(find.byType(FrequencyResponseScreen), findsOneWidget);
      await reveal(t, key('bode-unity-count'));
      expect(
        t.widget<Text>(key('bode-unity-count')).data,
        contains('2 isolated point(s) in this range; 2 globally'),
      );
      await reveal(t, key('bode-unityGain-1'));
      await enter(
        t,
        key('bode-input'),
        'Bode: [7.5]/[1,2,10]; min=2; max=3; probe=2',
      );
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('bode-calculate'));
      await reveal(t, key('bode-unity-count'));
      expect(
        t.widget<Text>(key('bode-unity-count')).data,
        contains('0 isolated point(s) in this range; 2 globally'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.length, 1);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Bode frequency response').last);
      await reveal(t, key('bode-unity-count'));
      expect(
        t.widget<Text>(key('bode-unity-count')).data,
        contains('0 isolated point(s) in this range; 2 globally'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
