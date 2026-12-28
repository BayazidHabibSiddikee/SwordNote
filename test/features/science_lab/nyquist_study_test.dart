import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/frequency_response_study.dart';
import 'package:swordnote/features/science_lab/frequency_response_screen.dart';
import 'package:swordnote/features/science_lab/nyquist_study.dart';
import 'package:swordnote/features/science_lab/nyquist_screen.dart';
import 'package:swordnote/features/science_lab/exact_control_coefficient.dart';
import 'package:swordnote/features/science_lab/vector_span_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

NyquistStudy model(String request) =>
    NyquistStudy(FrequencyResponseStudy.parse(request));
void main() {
  test('exact conjugacy, analytic semicircle, DC and high-frequency limit', () {
    final s = model(NyquistStudy.semicircleExample);
    final positive = s.atSigned(parseExactControlCoefficient('1'))!;
    final negative = s.atSigned(parseExactControlCoefficient('-1'))!;
    expect(positive.real.toString(), '1/2');
    expect(positive.imaginary.toString(), '-1/2');
    expect(negative.real, positive.real);
    expect(negative.imaginary.toString(), '1/2');
    expect(s.dc!.real.toString(), '1');
    expect(s.infinity.toString(), '0');
    for (final p in s.samples) {
      final c = p.coordinate!;
      expect(
        (c.real - .5) * (c.real - .5) + c.imaginary * c.imaginary,
        closeTo(.25, 1e-12),
      );
      expect(c.conjugate.imaginary, -c.imaginary);
    }
    expect(s.segments(s.fullViewport).length, 120);
    expect(
      recognizedCandidates('Lecture\n${NyquistStudy.semicircleExample}')
          .single
          .text,
      NyquistStudy.semicircleExample,
    );
  });
  test('pole gap skipped; zero is continuous complex response; no offscreen bridge', () {
    final p = model(NyquistStudy.poleExample);
    final gap = p.samples.indexWhere((v) => v.breakBefore);
    expect(gap, greaterThan(0));
    expect(p.samples[gap - 1].point.omega, lessThan(math.sqrt(2)));
    expect(p.samples[gap].point.omega, greaterThan(math.sqrt(2)));
    expect(
      p
          .segments(p.fullViewport)
          .any((seg) => identical(seg.to, p.samples[gap])),
      isFalse,
    );
    final z = model('Nyquist: [1,0,2]/[1,2,4]; min=.1; max=10; probe=1');
    expect(z.response.samples.any((p) => p.breakBefore), isTrue);
    expect(z.samples.any((p) => p.breakBefore), isFalse);
    expect(z.segments(z.fullViewport).length, 120);
    final i = model(NyquistStudy.integratorExample);
    expect(i.dc, isNull);
    expect(i.omitted(NyquistStudy.criticalViewport), greaterThan(0));
    for (final seg in i.segments(NyquistStudy.criticalViewport)) {
      expect(
        NyquistStudy.criticalViewport.includes(seg.from.coordinate!),
        isTrue,
      );
      expect(
        NyquistStudy.criticalViewport.includes(seg.to.coordinate!),
        isTrue,
      );
    }
    final proper = model('Nyquist: [2,1]/[1,3]; min=.1; max=10; probe=1');
    expect(proper.infinity.toString(), '2');
  });
  test(
    'exact -1 hits independent of sampled estimates, global versus viewport',
    () {
      final c = model(NyquistStudy.criticalExample).critical;
      expect(c.globalCount, 1);
      expect(c.points.single.interval.omega, closeTo(math.sqrt(3), 1e-8));
      final no = model(
        'Nyquist: [8.0000000000000001]/[1,3,3,1]; min=.1; max=10; probe=1',
      ).critical;
      expect(no.globalCount, 0);
      final out = model('Nyquist: [8]/[1,3,3,1]; min=2; max=10; probe=2')
          .critical;
      expect(out.globalCount, 1);
      expect(out.points, isEmpty);
      final dc = model('Nyquist: [-1]/[1,1]; min=.1; max=10; probe=0').critical;
      expect(dc.dcHit, isTrue);
      expect(dc.globalCount, 0);
      final canceled = model(
        'Nyquist: [8,0,24]/[1,3,6,10,9,3]; min=.1; max=10; probe=1',
      ).critical;
      expect(canceled.points.single.originalUndefined, isTrue);
      expect(model(NyquistStudy.cancelExample).critical.everywhere, isTrue);
      expect(
        model('Nyquist: [1]/[1]; min=.1; max=10; probe=1').critical.globalCount,
        0,
      );
    },
  );
  test(
    'multiple exact critical frequencies and nonrepresentable coordinates',
    () {
      final c = model('Nyquist: [1]/[1,0,5,0,5]; min=.1; max=10; probe=1')
          .critical;
      expect(c.globalCount, 2);
      expect(c.points.first.interval.omega, closeTo(math.sqrt(2), 1e-8));
      expect(c.points.last.interval.omega, closeTo(math.sqrt(3), 1e-8));
      final big = SpanFraction(BigInt.from(10).pow(350), BigInt.one);
      final tiny = SpanFraction(BigInt.one, BigInt.from(10).pow(350));
      expect(
        NyquistCoordinate.fromExact(ComplexFraction(big, SpanFraction.zero)),
        isNull,
      );
      expect(
        NyquistCoordinate.fromExact(ComplexFraction(tiny, SpanFraction.zero)),
        isNull,
      );
    },
  );
  test(
    'Nyquist snapshot canonical model and report preserve source-view intent',
    () {
      final s = model(NyquistStudy.criticalExample);
      final snap = ExperimentSnapshot.frequencyResponse(
        source: NyquistStudy.criticalExample,
        study: s.response,
      );
      final decoded = ExperimentSnapshot.decode(snap.encode());
      expect(FrequencyResponseStudy.isNyquistRequest(decoded.source), isTrue);
      expect(decoded.frequencyResponse!.request, startsWith('Bode:'));
      final pin = SavedFormulaPin(
        id: 'n',
        payload: snap.encode(),
        createdAt: DateTime.utc(2026),
      );
      final r = StudyReport.fromPin(pin)!;
      expect(r.title, 'Nyquist complex response');
      expect(r.evidence, contains('1 positive hits in range, 1 globally'));
      expect(r.evidence, contains('no sampled winding'));
      expect(r.fitsSection, isTrue);
    },
  );
  testWidgets('actual notebook Nyquist, signed probe, focus, save and reopen', (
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
          noteTitle: 'Nyquist',
          initialText: NyquistStudy.semicircleExample,
          load: () async => List.of(pins),
          save: (_) async => throw StateError('wrong route'),
          saveExperiment: (p) async => pins.add(
            SavedFormulaPin(
              id: 'n${pins.length}',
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
    expect(find.byType(NyquistScreen), findsOneWidget);
    await reveal(t, key('nyquist-plot'));
    await tap(t, key('nyquist-focus'));
    await reveal(t, key('nyquist-probe'));
    expect(
      t.widget<SelectableText>(key('nyquist-probe')).data,
      contains('imaginary = -1/2'),
    );
    await tap(t, key('nyquist-negative'));
    await reveal(t, key('nyquist-probe'));
    expect(
      t.widget<SelectableText>(key('nyquist-probe')).data,
      contains('imaginary = 1/2'),
    );
    await tap(t, key('nyquist-sample'));
    await reveal(t, key('nyquist-omega'));
    await tap(t, key('nyquist-reset-probe'));
    await enter(t, key('nyquist-input'), NyquistStudy.criticalExample);
    expect(
      t.widget<FilledButton>(key('save-experiment-study')).onPressed,
      isNull,
    );
    await tap(t, key('nyquist-calculate'));
    await reveal(t, key('nyquist-critical-count'));
    expect(
      t.widget<Text>(key('nyquist-critical-count')).data,
      contains('1 positive-frequency'),
    );
    await tap(t, key('save-experiment-study'));
    expect(pins.length, 1);
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Nyquist complex response').last);
    expect(find.byType(NyquistScreen), findsOneWidget);
    await reveal(t, key('nyquist-critical-count'));
    expect(
      t.widget<Text>(key('nyquist-critical-count')).data,
      contains('1 positive-frequency'),
    );
    expect(t.takeException(), isNull);
  });
  testWidgets('Bode handoff retains exact current coefficients', (t) async {
    final s = model(NyquistStudy.cancelExample);
    await t.pumpWidget(
      MaterialApp(
        home: FrequencyResponseScreen(
          source: s.response.request,
          initial: s.response,
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, key('open-nyquist'));
    expect(find.byType(NyquistScreen), findsOneWidget);
    await reveal(t, key('nyquist-original-status'));
    expect(
      t.widget<Text>(key('nyquist-original-status')).data,
      contains('undefined'),
    );
    expect(t.takeException(), isNull);
  });
}
