import 'dart:math' as math;
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/root_locus_study.dart';
import 'package:swordnote/features/science_lab/root_locus_screen.dart';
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
  test('cubic exact counts, numeric roots, and matched Nyquist criterion', () {
    for (final (request, right, axis, re, im, winding) in [
      (RootLocusStudy.cubicExample, 0, 0, -.5, math.sqrt(3) / 2, 0),
      (RootLocusStudy.boundaryExample, 0, 2, 0.0, math.sqrt(3), null),
      (RootLocusStudy.rightExample, 2, 0, .5, 3 * math.sqrt(3) / 2, 2),
    ]) {
      final s = RootLocusStudy.parse(request), a = s.analysis;
      expect(a.right, right);
      expect(a.axis, axis);
      expect(s.poles[1].real, closeTo(re, 1e-10));
      expect(s.poles[1].imaginary, closeTo(im, 1e-10));
      final n = NyquistCriterionStudy(
        FrequencyResponseStudy.parse(s.nyquistRequest),
      );
      expect(n.originalClosed!.right, right);
      expect(n.originalClosed!.axis, axis);
      expect(n.clockwise, winding);
      expect(s.tracks[0].length, greaterThanOrEqualTo(121));
    }
  });
  test(
    'near-axis location uses exact difference before floating approximation',
    () {
      final a = RootLocusStudy.parse(
        'Root locus: cubic shift=1; min=0; max=27; gain=8000000000000000000000000000001/1000000000000000000000000000000',
      );
      expect(a.analysis.right, 2);
      expect(a.poles[1].real, greaterThan(0));
      final tiny = RootLocusStudy.parse(
        'Root locus: quadratic [1,4,3]; min=0; max=0.000001; gain=0',
      );
      expect(tiny.withGain(tiny.gainAt(1)).gain.toString(), '1/120000000');
    },
  );
  test('quadratic branches meet exactly and cross origin', () {
    final s = RootLocusStudy.parse(RootLocusStudy.quadraticExample);
    expect(s.meeting.toString(), '1');
    expect(s.poles.map((x) => x.real), [-2, -2]);
    expect(s.analysis.left, 2);
    final end = s.withGain(s.max);
    expect(end.poles.first.imaginary, closeTo(math.sqrt(3), 1e-10));
    final o = RootLocusStudy.parse(RootLocusStudy.originExample);
    expect(o.poles.first.real, 0);
    expect(o.analysis.origin, 1);
    expect(o.withGain(o.min).analysis.right, 1);
    expect(o.withGain(o.max).analysis.left, 2);
  });
  test(
    'zero gain preserves original roots, exact fractions and shifted cubic',
    () {
      final s = RootLocusStudy.parse(
        'Root locus: cubic shift=1/2; min=0; max=4; gain=1',
      );
      expect(s.boundary.toString(), '1');
      expect(s.analysis.axis, 2);
      final z = s.withGain(s.min);
      expect(z.poles.map((x) => x.real), [-.5, -.5, -.5]);
      final n = NyquistCriterionStudy(
        FrequencyResponseStudy.parse(z.nyquistRequest),
      );
      expect(n.originalClosed!.left, 3);
      expect(n.reducedClosed!.left, 0);
      final q = RootLocusStudy.parse(
        'Root locus: quadratic [1,0,1]; min=0; max=1; gain=1/3',
      );
      expect(q.analysis.axis, 2);
      expect(RootLocusStudy.parse(q.request).gain, q.gain);
    },
  );
  test('invalid unsupported family, negative gain and degenerate interval rejected', () {
    for (final r in [
      'Root locus: quadratic [2,4,3]; min=0; max=4; gain=1',
      'Root locus: cubic shift=-1; min=0; max=27; gain=1',
      'Root locus: cubic shift=1; min=0; max=27; gain=-1',
      'Root locus: cubic shift=1; min=0; max=0; gain=0',
      'Root locus: cubic [1,3,2,1]; min=0; max=1; gain=1',
    ]) {
      expect(() => RootLocusStudy.parse(r), throwsFormatException);
    }
  });
  test(
    'canonical snapshot, report, recognition and comparable exact family',
    () {
      final s = RootLocusStudy.parse(RootLocusStudy.cubicExample),
          edited = s.withGain(s.max);
      final snap = ExperimentSnapshot.rootLocus(
        source: s.request,
        study: edited,
      );
      final decoded = ExperimentSnapshot.decode(snap.encode());
      expect(decoded.source, s.request);
      expect(decoded.rootLocus!.gain, edited.gain);
      final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
      map['locus'] = edited.request + ' ';
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      SavedFormulaPin pin(RootLocusStudy x) => SavedFormulaPin(
        id: x.request,
        payload: ExperimentSnapshot.rootLocus(
          source: s.request,
          study: x,
        ).encode(),
        createdAt: DateTime.utc(2026),
      );
      final report = StudyReport.fromPin(pin(edited))!;
      expect(report.evidence, contains('right: 2'));
      expect(report.fitsSection, isTrue);
      expect(
        StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(s)))!.signature,
        StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin(edited)))!
            .signature,
      );
      expect(
        recognizedCandidates('Lesson\n${s.request}').single.text,
        s.request,
      );
    },
  );
  testWidgets('written entry edit and save, exact gain and Routh handoff', (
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
          noteTitle: 'Root locus lesson',
          initialText: RootLocusStudy.cubicExample,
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
    expect(find.byType(RootLocusScreen), findsOneWidget);
    await enter(t, key('locus-input'), RootLocusStudy.boundaryExample);
    expect(
      t.widget<FilledButton>(key('save-experiment-study')).onPressed,
      isNull,
    );
    await tap(t, key('locus-calculate'));
    await reveal(t, key('locus-counts'));
    expect(t.widget<Text>(key('locus-counts')).data, contains('axis: 2'));
    await tap(t, find.text('Verify with Routh table'));
    expect(find.byType(RouthStabilityScreen), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, key('save-experiment-study'));
    expect(pins.single.payload, contains('gain=8'));
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Root locus').last);
    await reveal(t, key('locus-counts'));
    expect(t.widget<Text>(key('locus-counts')).data, contains('axis: 2'));
    await reveal(t, key('locus-slider'));
    final slider = t.widget<Slider>(key('locus-slider'));
    slider.onChanged!(120);
    await t.pumpAndSettle();
    await reveal(t, key('locus-counts'));
    expect(t.widget<Text>(key('locus-counts')).data, contains('right: 2'));
    expect(t.takeException(), isNull);
  });
}
