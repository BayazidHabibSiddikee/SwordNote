import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/rc_sampling_study.dart';
import 'package:swordnote/features/science_lab/rc_sampling_screen.dart';
import 'package:swordnote/features/science_lab/rc_charge_study.dart';
import 'package:swordnote/features/science_lab/unit_circle_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  test('same college RC values, timing and first ideal sample', () {
    final s = RcSamplingStudy.parse(RcSamplingStudy.oneTauExample),
        rc = RcChargeStudy(voltage: 1, resistance: 1000, capacitanceUf: 100);
    expect(s.tau.toString(), '1/10');
    expect(s.ratio.toString(), '1');
    expect(rc.tau, closeTo(.1, 1e-15));
    expect(s.samples.first.time.toString(), '0');
    expect(s.samples.first.ideal, 0);
    expect(s.selected.time.toString(), '1/10');
    expect(s.selected.ideal, closeTo(1 - math.exp(-1), 1e-14));
    expect(s.selected.ideal, closeTo(rc.at(.2).vc, 1e-14));
    expect(s.selected.forward.toString(), '1');
    expect(s.selected.backward.toString(), '1/2');
    expect(s.selected.trapezoid.toString(), '2/3');
  });
  test('Euler exact unit-circle boundary at twice tau', () {
    final s = RcSamplingStudy.parse(RcSamplingStudy.boundaryExample);
    expect(s.ratio.toString(), '2');
    expect(s.coefficient(RcSamplingMethod.forward).toString(), '-1');
    expect(s.classification(RcSamplingMethod.forward), contains('boundary'));
    expect(s.samples.take(5).map((p) => p.forward.toString()), [
      '0',
      '2',
      '0',
      '2',
      '0',
    ]);
    expect(s.idealPole, closeTo(math.exp(-2), 1e-14));
    expect(s.selected.trapezoid.toString(), '1');
  });
  test(
    'artificial growing approximation vs monotonic ideal exact exponent',
    () {
      final s = RcSamplingStudy.parse(RcSamplingStudy.unstableExample);
      expect(s.ratio.toString(), '5/2');
      expect(s.coefficient(RcSamplingMethod.forward).toString(), '-3/2');
      expect(s.classification(RcSamplingMethod.forward), contains('Outside'));
      expect(s.samples[1].forward.toString(), '5/2');
      expect(s.selected.forward.toString(), '-5/4');
      expect(s.selected.time.toString(), '1/2');
      expect(s.selected.ideal, closeTo(1 - math.exp(-5), 1e-14));
      expect(s.idealPole, closeTo(.0820849986238988, 1e-14));
      expect(
        s.selected.error(RcSamplingMethod.forward),
        closeTo(-1.25 - (1 - math.exp(-5)), 1e-13),
      );
    },
  );
  test('backward and trapezoidal exact recurrences and same sample times', () {
    final b = RcSamplingStudy.parse(RcSamplingStudy.backwardExample),
        t = RcSamplingStudy.parse(RcSamplingStudy.trapezoidExample);
    expect(b.coefficient(b.method).toString(), '2/7');
    expect(b.selected.value(b.method).toString(), '5/7');
    expect(t.coefficient(t.method).toString(), '-1/9');
    expect(t.selected.value(t.method).toString(), '10/9');
    expect(t.classification(t.method), contains('alternating decay'));
    expect(b.samples.map((p) => p.time), t.samples.map((p) => p.time));
    expect(b.selected.ideal, t.selected.ideal);
    expect(t.samples[2].trapezoid.toString(), '80/81');
  });
  test('nonzero initial and equal target; exact boundary without rounding', () {
    final s = RcSamplingStudy.parse(RcSamplingStudy.initialExample);
    expect(s.samples.first.ideal, 5);
    expect(s.selected.forward.toString(), '3');
    expect(s.selected.ideal, closeTo(1 + 4 * math.exp(-.5), 1e-13));
    final e = RcSamplingStudy.parse(
      RcSamplingStudy.unstableExample.replaceFirst('initial=0', 'initial=1'),
    );
    expect(
      e.samples.every((p) => p.ideal == 1 && p.forward.toString() == '1'),
      isTrue,
    );
    final l = RcSamplingStudy.parse(
      RcSamplingStudy.boundaryExample.replaceFirst(
        'T=1/5',
        'T=1999999/10000000',
      ),
    );
    expect(l.classification(RcSamplingMethod.forward), contains('Inside'));
    final h = RcSamplingStudy.parse(
      RcSamplingStudy.boundaryExample.replaceFirst(
        'T=1/5',
        'T=2000001/10000000',
      ),
    );
    expect(h.classification(RcSamplingMethod.forward), contains('Outside'));
  });
  test('finer step at identical final time reduces numerical error', () {
    final a = RcSamplingStudy.parse(
      'Sampling: R=1000; C=100; T=1/100; initial=0; target=1; n=10; index=10; method=forward',
    );
    final b = RcSamplingStudy.parse(
      'Sampling: R=1000; C=100; T=1/200; initial=0; target=1; n=20; index=20; method=forward',
    );
    expect(a.selected.time, b.selected.time);
    expect(a.selected.ideal, b.selected.ideal);
    for (final m in RcSamplingMethod.values) {
      expect(b.selected.error(m).abs(), lessThan(a.selected.error(m).abs()));
    }
    expect(
      a.selected.error(RcSamplingMethod.trapezoid).abs(),
      lessThan(a.selected.error(RcSamplingMethod.forward).abs()),
    );
  });
  test('minimum ratio, finite numerical range and validation', () {
    final s = RcSamplingStudy.parse(
      'Sampling: R=1000; C=100; T=1/10000000; initial=0; target=1; n=32; index=1; method=forward',
    );
    expect(s.ratio.toString(), '1/1000000');
    expect(s.selected.ideal, closeTo(.0000009999995, 1e-18));
    final high = RcSamplingStudy.parse(
      'Sampling: R=1000; C=100; T=1; initial=0; target=1; n=32; index=32; method=forward',
    );
    expect(high.maxError(high.method).isFinite, isTrue);
    for (final r in [
      RcSamplingStudy.oneTauExample.replaceFirst('C=100', 'C=0'),
      RcSamplingStudy.oneTauExample.replaceFirst('T=1/10', 'T=0'),
      RcSamplingStudy.oneTauExample.replaceFirst('n=10', 'n=33'),
      RcSamplingStudy.oneTauExample.replaceFirst(
        'method=forward',
        'method=unknown',
      ),
    ]) {
      expect(() => RcSamplingStudy.parse(r), throwsFormatException);
    }
  });
  test('saved canonical input, method, report, recognition and exact selected time comparison', () {
    final s = RcSamplingStudy.parse(RcSamplingStudy.oneTauExample),
        edited = s.withView(index: 3, method: RcSamplingMethod.backward);
    final snap = ExperimentSnapshot.rcSampling(
          source: s.request,
          study: edited,
        ),
        restored = ExperimentSnapshot.decode(snap.encode());
    expect(restored.source, s.request);
    expect(restored.rcSampling!.method, RcSamplingMethod.backward);
    expect(restored.rcSampling!.index, 3);
    final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
    map['rcSampling'] = edited.request + ' ';
    expect(
      () => ExperimentSnapshot.decode(jsonEncode(map)),
      throwsFormatException,
    );
    SavedFormulaPin pin(RcSamplingStudy v) => SavedFormulaPin(
      id: 'r',
      payload: ExperimentSnapshot.rcSampling(
        source: s.request,
        study: v,
      ).encode(),
      createdAt: DateTime.utc(2026),
    );
    final report = StudyReport.fromPin(pin(edited))!;
    expect(report.title, 'RC sampling comparison');
    expect(report.evidence, contains('τ=1/10'));
    expect(report.fitsSection, isTrue);
    expect(
      StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(edited)))!.signature,
      StudyMetricSet.fromEntry(
        SavedStudyEntry.fromPin(
          pin(edited.withView(method: RcSamplingMethod.forward)),
        ),
      )!.signature,
    );
    expect(recognizedCandidates('Lesson\n${s.request}').single.text, s.request);
  });
  testWidgets('notebook edit method and index, check Schur, save/reopen', (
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
          initialText: RcSamplingStudy.oneTauExample,
          load: () async => List.of(pins),
          save: (_) async => throw StateError('wrong route'),
          saveExperiment: (p) async => pins.add(
            SavedFormulaPin(
              id: 'r',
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
    expect(find.byType(RcSamplingScreen), findsOneWidget);
    await enter(t, key('rc-sampling-input'), RcSamplingStudy.unstableExample);
    expect(
      t.widget<FilledButton>(key('save-experiment-study')).onPressed,
      isNull,
    );
    await tap(t, key('rc-sampling-calculate'));
    await reveal(t, key('rc-sampling-class-forward'));
    expect(
      t.widget<Text>(key('rc-sampling-class-forward')).data,
      contains('Outside'),
    );
    await tap(t, key('rc-sampling-schur'));
    expect(find.byType(UnitCircleScreen), findsOneWidget);
    await reveal(t, key('unit-circle-counts'));
    expect(
      t.widget<Text>(key('unit-circle-counts')).data,
      contains('outside: 1'),
    );
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, key('rc-sampling-method-backward'));
    await reveal(t, key('rc-sampling-slider'));
    t.widget<Slider>(key('rc-sampling-slider')).onChanged!(1);
    await t.pumpAndSettle();
    await reveal(t, key('rc-sampling-value'));
    expect(
      t.widget<SelectableText>(key('rc-sampling-value')).data,
      contains('5/7'),
    );
    await tap(t, key('save-experiment-study'));
    expect(pins.single.payload, contains('method=backward'));
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('RC sampling comparison').last);
    await reveal(t, key('rc-sampling-value'));
    expect(
      t.widget<SelectableText>(key('rc-sampling-value')).data,
      contains('5/7'),
    );
    expect(t.takeException(), isNull);
  });
}
