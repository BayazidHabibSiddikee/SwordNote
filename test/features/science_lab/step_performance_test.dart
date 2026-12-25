import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/step_performance_study.dart';
import 'package:swordnote/features/science_lab/step_performance_screen.dart';
import 'package:swordnote/features/science_lab/transfer_response_screen.dart';
import 'package:swordnote/features/science_lab/transfer_response_study.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  test('first-order exact signed endpoint, time constant, rise and settling formulas', () {
    final s = StepPerformanceStudy.parse(StepPerformanceStudy.firstExample),
        m = s.metrics;
    expect(s.transfer.stepFinal.toString(), '1/2');
    expect(s.timeConstant, .5);
    expect(m.t10, closeTo(-math.log(.9) / 2, 1e-12));
    expect(m.t90, closeTo(-math.log(.1) / 2, 1e-12));
    expect(m.riseTime, closeTo(math.log(9) / 2, 1e-12));
    expect(m.settlingTime, closeTo(-math.log(.02) / 2, 1e-12));
    expect(m.overshootPercent, 0);
    expect(m.peakTime, isNull);
    expect(s.normalizedResponse(.5), closeTo(1 - math.exp(-1), 1e-12));
    final negative = StepPerformanceStudy.parse(
      'Performance: [-1] / [1,2]; amplitude=2; t=0; tolerance=5',
    );
    expect(negative.transfer.stepFinal.toString(), '-1');
    expect(negative.plot.samples.single.normalized, 0);
    expect(negative.metrics.riseTime, m.riseTime);
    expect(negative.metrics.settlingTime, closeTo(-math.log(.05) / 2, 1e-12));
  });
  test('underdamped analytical peak, first crossing and last settling verified beyond plotted horizon', () {
    final s = StepPerformanceStudy.parse(StepPerformanceStudy.underExample),
        m = s.metrics;
    expect(s.naturalFrequency, 2);
    expect(s.dampingRatio, .5);
    expect(s.regime, 'Underdamped');
    expect(m.peakTime, closeTo(math.pi / math.sqrt(3), 1e-12));
    expect(
      m.overshootPercent,
      closeTo(100 * math.exp(-math.pi / math.sqrt(3)), 1e-11),
    );
    expect(s.normalizedResponse(m.t10!), closeTo(.1, 1e-12));
    expect(s.normalizedResponse(m.t90!), closeTo(.9, 1e-12));
    expect(
      s.normalizedResponse(m.peakTime!),
      closeTo(1 + m.overshootPercent! / 100, 1e-12),
    );
    final t = m.settlingTime!;
    expect(t, greaterThan(2 * m.peakTime!));
    expect(s.normalizedError(t).abs(), closeTo(.02, 1e-12));
    expect(s.normalizedError(t - .0001).abs(), greaterThan(.02));
    for (var i = 1; i < 4000; i++)
      expect(
        s.normalizedError(t + i * .01).abs(),
        lessThanOrEqualTo(.02 + 1e-12),
      );
    expect(m.settlingBound, greaterThanOrEqualTo(t));
    expect(
      m.settlingBound,
      closeTo((math.log(2 / math.sqrt(3)) - math.log(.02)), 1e-10),
    );
    final short = StepPerformanceStudy.parse(
      'Performance: [4] / [1,2,4]; amplitude=1; t=0.2; tolerance=2',
    );
    expect(short.metrics.settlingTime, t);
    expect(short.plot.samples.last.time, closeTo(.2, 1e-12));
  });
  test('critical, overdamped and nearly repeated regimes use stable monotone/canonical expressions', () {
    final c = StepPerformanceStudy.parse(StepPerformanceStudy.criticalExample),
        cm = c.metrics;
    expect(c.regime, 'Critically damped');
    expect(c.dampingRatio, 1);
    expect(cm.overshootPercent, 0);
    expect(cm.peakTime, isNull);
    expect(c.normalizedError(cm.settlingTime!), closeTo(.02, 1e-12));
    expect(c.normalizedError(2), closeTo(3 * math.exp(-2), 1e-12));
    final o = StepPerformanceStudy.parse(StepPerformanceStudy.overExample);
    expect(o.regime, 'Overdamped');
    expect(o.timeConstant, 1);
    expect(
      o.metrics.settlingTime,
      closeTo(-math.log(1 - math.sqrt(.95)), 1e-11),
    );
    expect(
      o.normalizedError(2),
      closeTo(2 * math.exp(-2) - math.exp(-4), 1e-12),
    );
    final lower = StepPerformanceStudy.parse(
      'Performance: [1] / [1,1.999999999999,1]; amplitude=1; t=6; tolerance=2',
    );
    final higher = StepPerformanceStudy.parse(
      'Performance: [1] / [1,2.000000000001,1]; amplitude=1; t=6; tolerance=2',
    );
    expect(lower.regime, 'Underdamped');
    expect(higher.regime, 'Overdamped');
    expect(lower.metrics.positiveOvershootBelowPrecision, isTrue);
    expect(lower.normalizedError(2), closeTo(c.normalizedError(2), 1e-10));
    expect(higher.normalizedError(2), closeTo(c.normalizedError(2), 1e-10));
    expect(lower.metrics.riseTime, closeTo(cm.riseTime!, 1e-9));
    expect(higher.metrics.riseTime, closeTo(cm.riseTime!, 1e-9));
  });
  test('very lightly damped oscillation withholds unresolved settling crossing and dense plot, keeps bound', () {
    final s = StepPerformanceStudy.parse(
      'Performance: [1] / [1,1e-9,1000000]; amplitude=1; t=1; tolerance=2',
    );
    expect(s.metrics.issue, isNull);
    expect(s.metrics.settlingTime, isNull);
    expect(s.metrics.settlingBound, isNotNull);
    expect(s.plot.issue, contains('too many cycles'));
    final t = s.metrics.settlingBound!;
    expect(t, greaterThan(1e9));
    for (var i = 0; i < 50; i++)
      expect(
        s.normalizedError(t + i * .001).abs(),
        lessThanOrEqualTo(.02 + 1e-12),
      );
  });
  test('unsupported numerator, zero step, unstable transfer and cancellation guarded explicitly', () {
    for (final input in [
      'Performance: [1,0] / [1,2,1]; amplitude=1; t=5; tolerance=2',
      'Performance: [1] / [1,2]; amplitude=0; t=5; tolerance=2',
      'Performance: [0] / [1,2]; amplitude=1; t=5; tolerance=2',
      'Performance: [1] / [1,-2]; amplitude=1; t=5; tolerance=2',
      'Performance: [1] / [1,0]; amplitude=1; t=5; tolerance=2',
    ]) {
      final s = StepPerformanceStudy.parse(input);
      expect(s.metrics.issue, isNotNull);
      expect(s.metrics.riseTime, isNull);
      expect(s.plot.issue, isNotNull);
    }
    final original = TransferResponseStudy.parse(
      TransferResponseStudy.cancellationExample,
    );
    final external = StepPerformanceStudy.fromTransfer(original);
    expect(external.transfer.canceled, isTrue);
    expect(external.transfer.initial, [0, 0]);
    expect(original.initial, [1, 0]);
    expect(external.metrics.riseTime, closeTo(math.log(9) / 2, 1e-12));
    expect(
      () => StepPerformanceStudy.parse(
        'Performance: [1] / [1,2]; amplitude=1; t=5; tolerance=3',
      ),
      throwsFormatException,
    );
    expect(
      recognizedCandidates('Lecture\n${StepPerformanceStudy.firstExample}')
          .single
          .text,
      StepPerformanceStudy.firstExample,
    );
  });
  test('snapshot saves tolerance and revalidates results, archive ownership and comparisons', () async {
    final s = StepPerformanceStudy.parse(StepPerformanceStudy.overExample);
    final snap = ExperimentSnapshot.stepPerformance(
      source: s.request,
      study: s,
    );
    expect(
      ExperimentSnapshot.decode(snap.encode())
          .stepPerformance!
          .tolerancePercent,
      5,
    );
    final raw = jsonDecode(snap.encode()) as Map<String, dynamic>;
    for (final changed in [
      {'performance': s.request + ' '},
      {'settlingTime': 0},
      {'source': 'invalid'},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...raw, ...changed})),
        throwsFormatException,
      );
    }
    final repo = await openHost();
    await repo.save(makeNote('metrics', 'Time responses', 'alice'));
    await repo.saveExperimentPin('metrics', 'alice', snap);
    expect(await repo.listFormulaPins('metrics', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
    final entry = SavedStudyEntry.fromPin(pin);
    expect(
      entry.experiment!.stepPerformance!.metrics.settlingTime,
      s.metrics.settlingTime,
    );
    expect(StudyReport.fromPin(pin)!.evidence, contains('5% settling'));
    expect(StudyReport.fromPin(pin)!.fitsSection, isTrue);
    final other = SavedStudyEntry.fromPin(
      SavedFormulaPin(
        id: 'other',
        payload: snap.encode(),
        createdAt: DateTime.utc(2026),
      ),
    );
    expect(SavedStudyComparison.compare(entry, other).comparable, isTrue);
  });
  testWidgets(
    'notebook open, edit horizon and tolerance, stale save, plot, exact metrics reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Metrics',
            initialText: StepPerformanceStudy.underExample,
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
      await reveal(t, key('performance-overshoot'));
      expect(
        t.widget<SelectableText>(key('performance-overshoot')).data,
        contains('16.'),
      );
      await reveal(t, key('performance-figure'));
      await enter(t, key('performance-time'), '0.2');
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('performance-tolerance'));
      await t.tap(find.text('±5% of final output change').last);
      await t.pumpAndSettle();
      await tap(t, key('performance-calculate'));
      await reveal(t, key('performance-settling'));
      expect(
        t.widget<SelectableText>(key('performance-settling')).data,
        contains('5% settling'),
      );
      expect(
        t.widget<SelectableText>(key('performance-settling')).data,
        contains('beyond plotted horizon'),
      );
      await tap(t, key('save-experiment-study'));
      expect(
        pins.single.experimentSnapshot!.stepPerformance!.tolerancePercent,
        5,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        StepPerformanceStudy.underExample,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Step response measurements').last);
      await reveal(t, key('performance-settling'));
      expect(
        t.widget<SelectableText>(key('performance-settling')).data,
        contains('5% settling'),
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'transfer study opens separate zero-state performance lesson without mutating original',
    (t) async {
      final s = TransferResponseStudy.parse(
        TransferResponseStudy.cancellationExample,
      );
      await t.pumpWidget(
        MaterialApp(
          home: TransferResponseScreen(initial: s, source: s.request),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-step-performance'));
      expect(find.byType(StepPerformanceScreen), findsOneWidget);
      await reveal(t, key('performance-rise'));
      expect(
        t.widget<SelectableText>(key('performance-rise')).data,
        contains('1.098612'),
      );
      expect(s.initial, [1, 0]);
      expect(t.takeException(), isNull);
    },
  );
}
