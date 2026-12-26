import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/frequency_response_study.dart';
import 'package:swordnote/features/science_lab/frequency_crossover_study.dart';
import 'package:swordnote/features/science_lab/margin_screen.dart';
import 'package:swordnote/features/science_lab/frequency_response_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'vector_span_test.dart' show key, reveal, tap, enter;

MarginAnalysis model(String s) =>
    MarginAnalysis.compute(FrequencyResponseStudy.parse(s));
void main() {
  test('regular abstract loop, exact count and numerical textbook margins', () {
    final a = model(MarginAnalysis.regularExample);
    expect(a.gain.length, 1);
    expect(a.phase.length, 1);
    expect(a.gain.single.interval.omega, closeTo(math.sqrt(3), 1e-8));
    expect(a.gain.single.factor, closeTo(4, 1e-8));
    expect(a.conventionalGainDb, closeTo(20 * math.log(4) / math.ln10, 1e-8));
    final w = math.sqrt(math.pow(2, 2 / 3) - 1);
    expect(a.phase.single.interval.omega, closeTo(w, 1e-8));
    expect(
      a.conventionalPhaseDegrees,
      closeTo(180 - 3 * math.atan(w) * 180 / math.pi, 1e-7),
    );
    expect(a.phaseAnchor, isTrue);
  });
  test('critical −1 and continuous phase lift past branch cut', () {
    final c = model(MarginAnalysis.criticalExample);
    expect(c.gain.single.critical, isTrue);
    expect(c.gain.single.gainMarginDb, 0);
    expect(c.phase.single.critical, isTrue);
    expect(c.conventionalGainDb, isNull);
    expect(c.conventionalPhaseDegrees, isNull);
    final a = model('Margins: [27]/[1,3,3,1]; min=.1; max=10; probe=1');
    final p = a.phase.single;
    expect(p.principalPhase, greaterThan(0));
    expect(
      p.continuousPhase,
      closeTo(-3 * math.atan(math.sqrt(8)) * 180 / math.pi, 1e-7),
    );
    expect(p.phaseMargin, lessThan(0));
    expect(a.criterion.reducedClosed!.right, 2);
    expect(a.conventionalPhaseDegrees, isNull);
    expect(a.gain.single.factor, closeTo(8 / 27, 1e-8));
  });
  test('eighth-order phase lift crosses two negative-real roots', () {
    final a = model(
      'Margins: [65536]/[1,8,28,56,70,56,28,8,1]; min=.1; max=10; probe=1',
    );
    expect(a.gain.length, 2);
    expect(a.positiveReal, 1);
    expect(a.phase.single.interval.omega, closeTo(math.sqrt(15), 1e-8));
    expect(
      a.phase.single.continuousPhase,
      closeTo(-8 * math.atan(math.sqrt(15)) * 180 / math.pi, 1e-7),
    );
    expect(a.phase.single.principalPhase, greaterThan(0));
    expect(a.conventionalPhaseDegrees, isNull);
  });
  test('global multiple, tangent and all-pass roots withheld', () {
    final a = model(MarginAnalysis.multipleExample);
    expect(a.phase.length, 2);
    expect(a.phase.every((v) => !v.inView), isTrue);
    expect(a.conventionalPhaseDegrees, isNull);
    final t = model(MarginAnalysis.tangentExample);
    expect(t.phase.single.direction, CrossoverDirection.touchBelow);
    expect(t.conventionalPhaseDegrees, isNull);
    final all = model(MarginAnalysis.allPassExample);
    expect(all.unityContinuum, isTrue);
    expect(all.phase, isEmpty);
    expect(all.conventionalPhaseDegrees, isNull);
    final none = model('Margins: [1]/[1,1]; min=.1; max=10; probe=1');
    expect(none.dcUnity, isTrue);
    expect(none.phase, isEmpty);
    expect(none.conventionalPhaseDegrees, isNull);
  });
  test('axis pole and real-positive or zero/pole exclusions', () {
    final p = model(MarginAnalysis.poleExample);
    expect(p.phase.single.principalPhase, closeTo(-90, 1e-8));
    expect(p.phaseAnchor, isFalse);
    expect(p.phase.single.continuousPhase, isNull);
    expect(p.conventionalPhaseDegrees, isNull);
    final a = model('Margins: [2]/[1,5,10,10,5,1]; min=.1; max=20; probe=1');
    expect(a.positiveReal, 1);
    expect(a.gain.length, 1);
    final z = model('Margins: [1,0,1]/[1,4,4]; min=.1; max=20; probe=1');
    expect(z.excludedPhase, 1);
    expect(z.phaseAnchor, isFalse);
  });
  test(
    'canceled critical original singularity and degenerate negative real',
    () {
      final c = model(
        'Margins: [8,0,24]/[1,3,6,10,9,3]; min=.1; max=10; probe=1',
      );
      expect(c.gain.single.originalUndefined, isTrue);
      expect(c.phase.single.originalUndefined, isTrue);
      expect(c.gain.single.critical, isTrue);
      expect(c.phase.single.critical, isTrue);
      final degenerate = model('Margins: [-1]/[1]; min=.1; max=10; probe=1');
      expect(degenerate.realContinuum, isTrue);
      expect(degenerate.unityContinuum, isTrue);
      expect(degenerate.conventionalGainDb, isNull);
    },
  );
  test(
    'saved source, recomputed report and comparison distinguish withholding',
    () {
      SavedFormulaPin pin(String source) {
        final s = FrequencyResponseStudy.parse(source);
        return SavedFormulaPin(
          id: 'm',
          payload: ExperimentSnapshot.frequencyResponse(
            source: source,
            study: s,
          ).encode(),
          createdAt: DateTime.utc(2026),
        );
      }

      final a = pin(MarginAnalysis.regularExample),
          b = pin(MarginAnalysis.criticalExample);
      final r = StudyReport.fromPin(a)!;
      expect(r.title, 'Gain and phase margins');
      expect(r.evidence, contains('Conventional gain margin dB'));
      expect(r.fitsSection, isTrue);
      final am = StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(a))!,
          bm = StudyMetricSet.fromEntry(SavedStudyEntry.fromPin(b))!;
      expect(am.signature, bm.signature);
      expect(
        am.metrics.singleWhere((v) => v.key == 'gainMargin').value,
        closeTo(12.0411998, 1e-6),
      );
      expect(
        bm.metrics.singleWhere((v) => v.key == 'gainMargin').value,
        isNull,
      );
      expect(
        recognizedCandidates('Lesson\n${MarginAnalysis.regularExample}')
            .single
            .text,
        MarginAnalysis.regularExample,
      );
    },
  );
  testWidgets(
    'notebook margins, global candidates, critical edit, save reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Margins',
            initialText: MarginAnalysis.regularExample,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong route'),
            saveExperiment: (p) async => pins.add(
              SavedFormulaPin(
                id: 'm${pins.length}',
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
      expect(find.byType(MarginScreen), findsOneWidget);
      await reveal(t, key('margin-phase-summary'));
      expect(
        t.widget<SelectableText>(key('margin-phase-summary')).data,
        contains('67.598'),
      );
      await reveal(t, key('margin-gain-count'));
      expect(
        t.widget<Text>(key('margin-gain-count')).data,
        contains('1 global'),
      );
      await enter(t, key('margin-input'), MarginAnalysis.criticalExample);
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('margin-calculate'));
      await reveal(t, key('margin-gain-summary'));
      expect(
        t.widget<SelectableText>(key('margin-gain-summary')).data,
        contains('withheld'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.length, 1);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Gain and phase margins').last);
      await reveal(t, key('margin-condition'));
      expect(
        t.widget<Text>(key('margin-condition')).data,
        contains('curve hits −1'),
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('Bode handoff uses the exact selected transfer', (t) async {
    final s = FrequencyResponseStudy.parse(MarginAnalysis.regularExample);
    await t.pumpWidget(
      MaterialApp(
        home: FrequencyResponseScreen(source: s.request, initial: s),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, key('open-margins'));
    expect(find.byType(MarginScreen), findsOneWidget);
    await reveal(t, key('margin-gain-summary'));
    expect(
      t.widget<SelectableText>(key('margin-gain-summary')).data,
      contains('12.041'),
    );
    expect(t.takeException(), isNull);
  });
}
