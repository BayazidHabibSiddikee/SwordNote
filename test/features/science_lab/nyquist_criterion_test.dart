import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/frequency_response_study.dart';
import 'package:swordnote/features/science_lab/nyquist_criterion_study.dart';
import 'package:swordnote/features/science_lab/nyquist_criterion_screen.dart';
import 'package:swordnote/features/science_lab/nyquist_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/routh_stability_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

NyquistCriterionStudy model(String s) {
  final n = NyquistCriterionStudy(FrequencyResponseStudy.parse(s));
  n.verify();
  return n;
}

NyquistCriterionStudy loop(String n, String d) =>
    model('Nyquist criterion: [$n]/[$d]; min=.01; max=100; probe=1');
void main() {
  test('clockwise zero, +1, -1 exact count and sign orientation', () {
    final a = model(NyquistCriterionStudy.stableExample);
    expect(a.reducedOpen.right, 0);
    expect(a.reducedClosed!.right, 0);
    expect(a.clockwise, 0);
    expect(a.reducedStrictHurwitz, isTrue);
    final b = model(NyquistCriterionStudy.unstableExample);
    expect(b.reducedOpen.right, 0);
    expect(b.reducedClosed!.right, 1);
    expect(b.clockwise, 1);
    expect(b.counterclockwise, -1);
    final c = model(NyquistCriterionStudy.stabilizedExample);
    expect(c.reducedOpen.right, 1);
    expect(c.reducedClosed!.right, 0);
    expect(c.clockwise, -1);
    expect(c.counterclockwise, 1);
    expect(c.reducedCharacteristic.coefficients.map((x) => x.toString()), [
      '1',
      '1',
    ]);
    final high = loop('2,9,8,-3', '1,2,-3,-4,4');
    expect(high.reducedOpen.right, 2);
    expect(high.reducedClosed!.left, 4);
    expect(high.clockwise, -2);
  });
  test('eighth-order exact count and negative nonzero infinity limit', () {
    final a = loop('16,116,448,1114,1792,1796,1024,255', '1,0,-4,0,6,0,-4,0,1');
    expect(a.reducedOpen.right, 4);
    expect(a.reducedClosed!.left, 8);
    expect(a.clockwise, -4);
    final n = loop('-2,-3', '1,1');
    expect(n.limitOnePlusLoop.toString(), '-1');
    expect(n.wellPosed, isTrue);
    expect(n.clockwise, 0);
  });
  test('criterion comparisons do not substitute zero for withheld winding', () {
    StudyMetricSet metrics(String source) {
      final s = model(source);
      final pin = SavedFormulaPin(
        id: 'metric',
        payload: ExperimentSnapshot.frequencyResponse(
          source: source,
          study: s.loop,
        ).encode(),
        createdAt: DateTime.utc(2026),
      );
      return StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(pin))!;
    }

    final a = metrics(NyquistCriterionStudy.stableExample);
    final b = metrics(NyquistCriterionStudy.boundaryExample);
    expect(a.signature, b.signature);
    expect(a.metrics.singleWhere((v) => v.key == 'winding').value, 0);
    expect(b.metrics.singleWhere((v) => v.key == 'winding').value, isNull);
  });
  test('boundary and pole guards: no simple winding, not silently zero', () {
    final b = model(NyquistCriterionStudy.boundaryExample);
    expect(b.reducedClosed!.axis, 1);
    expect(b.clockwise, isNull);
    expect(b.contourIssue, contains('curve hits −1'));
    final p = model(NyquistCriterionStudy.axisPoleExample);
    expect(p.reducedOpen.axis, 1);
    expect(p.reducedClosed!.left, 1);
    expect(p.clockwise, isNull);
    expect(p.contourIssue, contains('indented contour'));
    final complex = loop('-2,-1', '1,2,2');
    expect(complex.reducedClosed!.axis, 2);
    expect(complex.clockwise, isNull);
    final nearLeft = loop('-0.9999999999999999', '1,1');
    final nearRight = loop('-1.0000000000000001', '1,1');
    expect(nearLeft.clockwise, 0);
    expect(nearRight.clockwise, 1);
  });
  test(
    'exact common factor counts and reduced continuation at axis cancellation',
    () {
      final c = model(NyquistCriterionStudy.canceledExample);
      expect(c.originalOpen.right, 1);
      expect(c.originalClosed!.right, 1);
      expect(c.canceledRoots.right, 1);
      expect(c.reducedOpen.right, 0);
      expect(c.reducedClosed!.right, 0);
      expect(c.clockwise, 0);
      expect(c.originalStrictHurwitz, isFalse);
      final axis = loop('1,0', '1,1,0');
      expect(axis.originalAxisCancellation, isTrue);
      expect(axis.originalOpen.axis, 1);
      expect(axis.reducedOpen.axis, 0);
      expect(axis.clockwise, 0);
      final zero = loop('0', '1,-2');
      expect(zero.canceledRoots.right, 1);
      expect(zero.reducedOpen.right, 0);
      expect(zero.clockwise, 0);
    },
  );
  test('singular high frequency and identical zero characteristic', () {
    final a = model(NyquistCriterionStudy.illPosedExample);
    expect(a.wellPosed, isFalse);
    expect(a.clockwise, isNull);
    expect(a.originalCharacteristic.degree, 0);
    expect(a.originalStrictHurwitz, isFalse);
    expect(a.limitOnePlusLoop.isZero, isTrue);
    final b = loop('-1', '1');
    expect(b.identicallyZero, isTrue);
    expect(b.originalClosed, isNull);
    expect(b.clockwise, isNull);
    final constant = loop('-2', '1');
    expect(constant.wellPosed, isTrue);
    expect(constant.clockwise, 0);
    expect(constant.limitOnePlusLoop.toString(), '-1');
  });
  test('canonical saved criterion retains source and derived report, no guessed winding', () {
    final s = model(NyquistCriterionStudy.canceledExample);
    final snap = ExperimentSnapshot.frequencyResponse(
      source: NyquistCriterionStudy.canceledExample,
      study: s.loop,
    );
    final restored = ExperimentSnapshot.decode(snap.encode());
    expect(FrequencyResponseStudy.isCriterionRequest(restored.source), isTrue);
    expect(restored.frequencyResponse!.request, startsWith('Bode:'));
    final pin = SavedFormulaPin(
      id: 'criterion',
      payload: snap.encode(),
      createdAt: DateTime.utc(2026),
    );
    final r = StudyReport.fromPin(pin)!;
    expect(r.title, 'Nyquist criterion');
    expect(r.evidence, contains('Algebraic clockwise winding Ncw = Z − P = 0'));
    expect(r.evidence, contains('Canceled roots: Left 0 · axis 0 · right 1'));
    expect(r.fitsSection, isTrue);
    expect(
      recognizedCandidates('Teacher\n${NyquistCriterionStudy.canceledExample}')
          .single
          .text,
      NyquistCriterionStudy.canceledExample,
    );
  });
  testWidgets(
    'notebook criterion, exact Routh link, boundary edit, save and reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Criterion',
            initialText: NyquistCriterionStudy.stabilizedExample,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong route'),
            saveExperiment: (p) async => pins.add(
              SavedFormulaPin(
                id: 'c${pins.length}',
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
      expect(find.byType(NyquistCriterionScreen), findsOneWidget);
      await reveal(t, key('criterion-winding'));
      expect(
        t.widget<SelectableText>(key('criterion-winding')).data,
        contains('Z − P = -1'),
      );
      await tap(t, key('criterion-reduced-open-routh'));
      expect(find.byType(RouthStabilityScreen), findsOneWidget);
      await reveal(t, key('routh-counts'));
      expect(
        t.widget<SelectableText>(key('routh-counts')).data,
        contains('Right: 1'),
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await enter(
        t,
        key('criterion-input'),
        NyquistCriterionStudy.boundaryExample,
      );
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('criterion-calculate'));
      await reveal(t, key('criterion-winding'));
      expect(
        t.widget<SelectableText>(key('criterion-winding')).data,
        contains('Winding withheld'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.length, 1);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Nyquist criterion').last);
      await reveal(t, key('criterion-winding'));
      expect(
        t.widget<SelectableText>(key('criterion-winding')).data,
        contains('curve hits −1'),
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Nyquist to criterion handoff preserves original algebra', (
    t,
  ) async {
    final s = model(NyquistCriterionStudy.canceledExample).loop;
    await t.pumpWidget(
      MaterialApp(
        home: NyquistScreen(source: s.request, initial: s),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, key('open-nyquist-criterion'));
    expect(find.byType(NyquistCriterionScreen), findsOneWidget);
    await reveal(t, key('criterion-canceled'));
    expect(t.widget<Text>(key('criterion-canceled')).data, contains('right 1'));
    expect(t.takeException(), isNull);
  });
}
