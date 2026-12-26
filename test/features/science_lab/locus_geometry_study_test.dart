import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/locus_geometry_study.dart';
import 'package:swordnote/features/science_lab/locus_geometry_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/frequency_response_study.dart';
import 'package:swordnote/features/science_lab/nyquist_criterion_study.dart';
import 'package:swordnote/features/science_lab/routh_stability_screen.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  test(
    'quadratic exact breakaway, parity, centroid, selected characteristic',
    () {
      final s = LocusGeometryStudy.parse(LocusGeometryStudy.quadraticExample);
      expect(s.intervals.where((i) => i.positiveGain).map((i) => i.label), [
        '(-3, -1)',
      ]);
      expect(s.centroid.toString(), '-2');
      expect(s.angles.map((v) => v.toString()), ['90', '270']);
      final p = s.stationary.single;
      expect(p.exact, isTrue);
      expect(p.lower.toString(), '-2');
      expect(p.exactGain.toString(), '1');
      expect(p.kind, 'Local maximum of K(s)');
      expect(s.probeGain.toString(), '1');
      expect(s.originalCounts.left, 2);
    },
  );
  test('triple pole is not a positive-gain stationary point', () {
    final s = LocusGeometryStudy.parse(LocusGeometryStudy.cubicExample);
    expect(s.angles.map((v) => v.toString()), ['60', '180', '300']);
    expect(s.centroid.toString(), '-1');
    expect(s.stationary, isEmpty);
    expect(s.intervals.where((i) => i.positiveGain).map((i) => i.label), [
      '(−∞, -1)',
    ]);
    expect(s.originalCounts.axis, 2);
    final n = NyquistCriterionStudy(
      FrequencyResponseStudy.parse(s.nyquistRequest),
    );
    expect(n.originalClosed!.axis, 2);
    expect(n.clockwise, isNull);
  });
  test(
    'finite zero and cancellation with fixed right-hand characteristic root',
    () {
      final s = LocusGeometryStudy.parse(LocusGeometryStudy.zeroExample);
      expect(s.centroid.toString(), '-7/2');
      expect(s.intervals.where((i) => i.positiveGain).map((i) => i.label), [
        '(-5, -3)',
        '(-2, -1)',
      ]);
      final c = LocusGeometryStudy.parse(
        LocusGeometryStudy.cancellationExample,
      );
      expect(c.canceled.single.toString(), '1');
      expect(c.originalCounts.right, 1);
      expect(c.reducedCounts.right, 0);
      expect(c.probeOriginalUndefined, isTrue);
      expect(c.probeGain.toString(), '-8');
      final n = NyquistCriterionStudy(
        FrequencyResponseStudy.parse(c.nyquistRequest),
      );
      expect(n.originalClosed!.right, 1);
      expect(n.reducedClosed!.right, 0);
    },
  );
  test('negative signed scale, even parity, zero root', () {
    final s = LocusGeometryStudy.parse(LocusGeometryStudy.negativeExample);
    expect(s.angles.map((v) => v.toString()), ['0', '180']);
    expect(s.intervals.where((i) => i.positiveGain).map((i) => i.label), [
      '(−∞, -3)',
      '(-1, +∞)',
    ]);
    expect(s.stationary, isEmpty);
    expect(s.probeGain.toString(), '3');
    expect(s.originalCounts.origin, 1);
  });
  test(
    'irrational stationary candidate isolated; negative-gain root excluded',
    () {
      final s = LocusGeometryStudy.parse(LocusGeometryStudy.separateExample),
          p = s.stationary.single;
      final expected = (-7 + math.sqrt(7)) / 3;
      expect(p.exact, isFalse);
      expect(locusNumber(p.lower), lessThan(expected));
      expect(locusNumber(p.upper), greaterThan(expected));
      expect(
        p.approxGain,
        closeTo(-(expected + 1) * (expected + 2) * (expected + 4), 1e-9),
      );
      expect(p.kind, 'Local maximum of K(s)');
    },
  );
  test('finite-zero interval has a positive local minimum; zero stationary coordinate', () {
    final s = LocusGeometryStudy.parse(
      'Locus geometry: poles=[-5,-4,-3]; zeros=[-2,-1]; scale=1; gain=1; probe=-3/2',
    );
    final p = s.stationary
        .where(
          (p) => locusNumber(p.midpoint) > -2 && locusNumber(p.midpoint) < -1,
        )
        .single;
    expect(p.kind, 'Local minimum of K(s)');
    expect(p.approxGain, greaterThan(0));
    final q = LocusGeometryStudy.parse(
      'Locus geometry: poles=[-1,1]; zeros=[]; scale=1; gain=1; probe=0',
    );
    expect(q.stationary.single.lower.toString(), '0');
    expect(q.stationary.single.exactGain.toString(), '1');
  });
  test('repeated zeros, signed fractions, and unsupported inputs', () {
    final s = LocusGeometryStudy.parse(
      'Locus geometry: poles=[-1,-1,-3]; zeros=[-1,-1]; scale=1/2; gain=0; probe=-3',
    );
    expect(s.canceled.length, 2);
    expect(s.reducedPoles.single.toString(), '-3');
    expect(s.centroid.toString(), '-3');
    expect(s.angles.single.toString(), '180');
    expect(s.originalCounts.left, 3);
    expect(s.probeGain.toString(), '0');
    for (final text in [
      'Locus geometry: poles=[]; zeros=[]; scale=1; gain=1; probe=0',
      'Locus geometry: poles=[-1]; zeros=[-2]; scale=1; gain=1; probe=0',
      'Locus geometry: poles=[-1]; zeros=[]; scale=0; gain=1; probe=0',
      'Locus geometry: poles=[-1]; zeros=[]; scale=1; gain=-1; probe=0',
    ]) {
      expect(() => LocusGeometryStudy.parse(text), throwsFormatException);
    }
    final z = LocusGeometryStudy.parse(
      'Locus geometry: poles=[-1,-3]; zeros=[-2]; scale=1; gain=1; probe=-2',
    );
    expect(z.probeGain, isNull);
  });
  test('snapshot, report, recognition, comparison', () {
    final source = LocusGeometryStudy.quadraticExample,
        s = LocusGeometryStudy.parse(source.replaceFirst('gain=1', 'gain=2'));
    final saved = ExperimentSnapshot.locusGeometry(source: source, study: s),
        decoded = ExperimentSnapshot.decode(saved.encode());
    expect(decoded.source, source);
    expect(decoded.locusGeometry!.gain.toString(), '2');
    final map = jsonDecode(saved.encode()) as Map<String, dynamic>;
    map['geometryLocus'] = s.request + ' ';
    expect(
      () => ExperimentSnapshot.decode(jsonEncode(map)),
      throwsFormatException,
    );
    SavedFormulaPin pin(LocusGeometryStudy x) => SavedFormulaPin(
      id: 'l',
      payload: ExperimentSnapshot.locusGeometry(
        source: source,
        study: x,
      ).encode(),
      createdAt: DateTime.utc(2026),
    );
    final report = StudyReport.fromPin(pin(s))!;
    expect(report.title, 'Root-locus geometry');
    expect(report.evidence, contains('Centroid: -2'));
    expect(report.fitsSection, isTrue);
    expect(
      StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(s)))!.signature,
      StudyMetricSet.fromEntry(
        SavedStudyEntry.fromPin(pin(LocusGeometryStudy.parse(source))),
      )!.signature,
    );
    expect(recognizedCandidates('Lesson\n$source').single.text, source);
  });
  testWidgets(
    'composer edit, verify original Routh, save and reopen exact probe',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Locus geometry',
            initialText: LocusGeometryStudy.quadraticExample,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong route'),
            saveExperiment: (p) async => pins.add(
              SavedFormulaPin(
                id: 'l',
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
      expect(find.byType(LocusGeometryScreen), findsOneWidget);
      await enter(
        t,
        key('geometry-locus-input'),
        LocusGeometryStudy.cancellationExample,
      );
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('geometry-locus-calculate'));
      await reveal(t, key('geometry-locus-counts'));
      expect(
        t.widget<Text>(key('geometry-locus-counts')).data,
        contains('right: 1'),
      );
      await tap(t, find.text('Verify with Routh table'));
      expect(find.byType(RouthStabilityScreen), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, key('save-experiment-study'));
      expect(pins.single.payload, contains('probe=1'));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Root-locus geometry').last);
      await reveal(t, key('geometry-locus-counts'));
      expect(
        t.widget<Text>(key('geometry-locus-counts')).data,
        contains('right: 1'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
