import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/frequency_response_study.dart';
import 'package:swordnote/features/science_lab/frequency_crossover_study.dart';
import 'package:swordnote/features/science_lab/block_algebra_study.dart';
import 'package:swordnote/features/science_lab/vector_span_study.dart';
import 'package:swordnote/features/science_lab/resonance_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/frequency_response_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

ResonanceAnalysis model(String s) =>
    ResonanceAnalysis.compute(FrequencyResponseStudy.parse(s));
void main() {
  test(
    'RC exact global cutoff outside visible range and no stationary point',
    () {
      final r = model(ResonanceAnalysis.rcExample);
      expect(r.dcSquared.toString(), '1');
      expect(r.globalStationaryCount, 0);
      expect(r.infinitySquared.isZero, isTrue);
      expect(r.globalHalfPowerCount, 1);
      expect(r.bandwidthStatus, BandwidthStatus.finite);
      expect(r.bandwidth!.interval.omega, closeTo(10, 1e-8));
      final outside = model('Resonance: [1]/[0.1,1]; min=.1; max=1; probe=.5');
      expect(outside.halfPower, isEmpty);
      expect(outside.globalHalfPowerCount, 1);
      expect(outside.bandwidth!.interval.omega, closeTo(10, 1e-8));
    },
  );
  test('second-order finite stationary peak, not sampled maximum', () {
    final r = model(ResonanceAnalysis.peakExample);
    expect(r.globalStationaryCount, 1);
    final p = r.extrema.single;
    expect(p.kind, FrequencyExtremumKind.peak);
    expect(p.interval.omega, closeTo(math.sqrt(8), 1e-8));
    expect(p.gainDb, closeTo(20 * math.log(5 / 3) / math.ln10, 1e-8));
    expect(
      r.bandwidth!.interval.omega,
      closeTo(math.sqrt(8 + math.sqrt(164)), 1e-8),
    );
  });
  test('pole and zero DC, flat response, tangency not cutoff', () {
    final p = model(ResonanceAnalysis.poleExample);
    expect(p.unboundedGain, isTrue);
    expect(p.poles, 1);
    expect(p.globalStationaryCount, 0);
    expect(p.bandwidthStatus, BandwidthStatus.poleInterrupts);
    expect(p.bandwidth, isNull);
    expect(
      model(ResonanceAnalysis.zeroDcExample).bandwidthStatus,
      BandwidthStatus.undefinedDc,
    );
    expect(
      model('Resonance: [1]/[1,0]; min=.1; max=10; probe=1').bandwidthStatus,
      BandwidthStatus.undefinedDc,
    );
    final flat = model(ResonanceAnalysis.allPassExample);
    expect(flat.flat, isTrue);
    expect(flat.globalStationaryCount, isNull);
    expect(flat.bandwidthStatus, BandwidthStatus.noFiniteCutoff);
    final tangency = model(ResonanceAnalysis.tangentExample);
    expect(tangency.globalHalfPowerCount, 1);
    expect(tangency.halfPower.single.direction, CrossoverDirection.touchAbove);
    expect(tangency.bandwidthStatus, BandwidthStatus.noFiniteCutoff);
  });
  test('multiple half-power roots, exact notch and canceled singularity', () {
    final a = model(ResonanceAnalysis.bandGapExample);
    expect(a.globalHalfPowerCount, 2);
    expect(a.halfPower.map((p) => p.direction), [
      CrossoverDirection.falling,
      CrossoverDirection.rising,
    ]);
    expect(a.bandwidth!.interval.omega, closeTo(math.sqrt(5) - 1, 1e-8));
    expect(a.extrema.single.kind, FrequencyExtremumKind.minimum);
    expect(a.extrema.single.zeroNotch, isTrue);
    expect(a.extrema.single.gainDb, double.negativeInfinity);
    final canceled = model(
      'Resonance: [1,0,1]/[1,1,1,1]; min=.1; max=10; probe=1',
    );
    expect(canceled.halfPower.single.originalUndefined, isTrue);
    expect(canceled.bandwidth!.originalUndefined, isTrue);
  });
  test(
    'order-eight derivative products, original polynomial bound unchanged',
    () {
      final a = model(
        'Resonance: [1,0,0,0,0,0,0,0,1]/[1,8,28,56,70,56,28,8,1]; min=.01; max=100; probe=1',
      );
      expect(a.stationaryPolynomial.degree, greaterThan(8));
      expect(a.globalStationaryCount, 1);
      expect(a.extrema.single.kind, FrequencyExtremumKind.minimum);
      expect(a.globalHalfPowerCount, 2);
      expect(a.bandwidth!.interval.omega, closeTo(.30087545784, 1e-8));
      expect(
        () => BlockPolynomial(List.filled(10, SpanFraction.one)),
        throwsFormatException,
      );
      expect(
        () =>
            BlockPolynomial(List.filled(5, SpanFraction.one)) *
            BlockPolynomial(List.filled(6, SpanFraction.one)),
        throwsFormatException,
      );
    },
  );
  test('saved original request and exact derived report', () {
    final s = FrequencyResponseStudy.parse(ResonanceAnalysis.bandGapExample);
    final snap = ExperimentSnapshot.frequencyResponse(
      source: ResonanceAnalysis.bandGapExample,
      study: s,
    );
    expect(
      ExperimentSnapshot.decode(snap.encode()).frequencyResponse!.request,
      s.request,
    );
    final pin = SavedFormulaPin(
      id: 'r',
      payload: snap.encode(),
      createdAt: DateTime.utc(2026),
    );
    final r = StudyReport.fromPin(pin)!;
    expect(r.title, 'Resonance and bandwidth');
    expect(r.evidence, contains('Bandwidth status: finite'));
    expect(r.evidence, contains('half-power: 2 globally'));
    expect(r.fitsSection, isTrue);
    expect(
      recognizedCandidates('Lecture\n${ResonanceAnalysis.peakExample}')
          .single
          .text,
      ResonanceAnalysis.peakExample,
    );
  });
  testWidgets(
    'notebook resonance, plotted markers, edited zero-DC case, save and reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Resonance',
            initialText: ResonanceAnalysis.peakExample,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong route'),
            saveExperiment: (p) async => pins.add(
              SavedFormulaPin(
                id: 'r${pins.length}',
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
      expect(find.byType(ResonanceScreen), findsOneWidget);
      await reveal(t, key('resonance-plot'));
      await reveal(t, key('resonance-extremum-0'));
      expect(
        t.widget<SelectableText>(key('resonance-extremum-0')).data,
        contains('peak'),
      );
      await enter(t, key('resonance-input'), ResonanceAnalysis.zeroDcExample);
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('resonance-calculate'));
      await reveal(t, key('resonance-bandwidth'));
      expect(
        t.widget<SelectableText>(key('resonance-bandwidth')).data,
        contains('undefined'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.length, 1);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Resonance and bandwidth').last);
      await reveal(t, key('resonance-bandwidth'));
      expect(
        t.widget<SelectableText>(key('resonance-bandwidth')).data,
        contains('DC is zero'),
      );
      expect(t.takeException(), isNull);
    },
  );
  test('comparison preserves undefined bandwidth and distinct signature', () {
    StudyMetricSet metrics(String source) {
      final r = FrequencyResponseStudy.parse(source);
      final pin = SavedFormulaPin(
        id: 'band',
        payload: ExperimentSnapshot.frequencyResponse(
          source: source,
          study: r,
        ).encode(),
        createdAt: DateTime.utc(2026),
      );
      return StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin))!;
    }

    final a = metrics(ResonanceAnalysis.rcExample);
    final b = metrics(ResonanceAnalysis.zeroDcExample);
    expect(a.signature, b.signature);
    expect(
      a.metrics.singleWhere((v) => v.key == 'cutoff').value,
      closeTo(10, 1e-8),
    );
    expect(b.metrics.singleWhere((v) => v.key == 'cutoff').value, isNull);
  });
  testWidgets('Bode handoff to exact resonance worksheet', (t) async {
    final s = FrequencyResponseStudy.parse(ResonanceAnalysis.rcExample);
    await t.pumpWidget(
      MaterialApp(
        home: FrequencyResponseScreen(source: s.request, initial: s),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, key('open-resonance'));
    expect(find.byType(ResonanceScreen), findsOneWidget);
    await reveal(t, key('resonance-bandwidth'));
    expect(
      t.widget<SelectableText>(key('resonance-bandwidth')).data,
      contains('cutoff'),
    );
    expect(t.takeException(), isNull);
  });
}
