import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/transfer_response_study.dart';
import 'package:swordnote/features/science_lab/control_state_study.dart'
    show StateStability;
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  test('first-order Laplace, exact stable gain and numerical step plus free initial response', () {
    final s = TransferResponseStudy.parse(TransferResponseStudy.firstExample);
    expect(s.original.poles.single.expression, '-2');
    expect(s.dcGain.toString(), '1/2');
    expect(s.stepFinal.toString(), '1/2');
    expect(s.biboStable, isTrue);
    expect(s.impulseExpression, 'h(t) = (1)e^((-2)t)');
    expect(s.curve.issue, isNull);
    for (final p in s.curve.points) {
      expect(p.forced, closeTo((1 - math.exp(-2 * p.time)) / 2, 1e-11));
      expect(p.free, 0);
    }
    final v = TransferResponseStudy.parse(
      'Transfer: [2] / [-2,-4]; input=step; amplitude=-3; initial=[4]; t=2',
    );
    expect(v.dcGain.toString(), '-1/2');
    expect(v.laplaceInitial, contains('−8'));
    final last = v.curve.points.last;
    expect(last.forced, closeTo(1.5 * (1 - math.exp(-4)), 1e-11));
    expect(last.free, closeTo(4 * math.exp(-4), 1e-11));
    expect(last.total, closeTo(last.forced + last.free, 1e-12));
  });
  test('underdamped, repeated critical and overdamped inverse Laplace responses', () {
    final s = TransferResponseStudy.parse(TransferResponseStudy.secondExample);
    expect(s.original.rootKind, 'Complex conjugate poles');
    expect(s.stepFinal.toString(), '1');
    for (final p in s.curve.points) {
      final t = p.time, w = math.sqrt(3);
      expect(
        p.forced,
        closeTo(
          1 - math.exp(-t) * (math.cos(w * t) + math.sin(w * t) / w),
          1e-10,
        ),
      );
    }
    final k = TransferResponseStudy.parse(
      TransferResponseStudy.criticalExample,
    );
    expect(k.original.rootKind, 'Repeated real pole');
    expect(k.impulseExpression, 'h(t) = e^((-1)t)[(0) + (1)t]');
    for (final p in k.curve.points)
      expect(p.forced, closeTo(p.time * math.exp(-p.time), 1e-10));
    final o = TransferResponseStudy.parse(
      'Transfer: [1] / [1,3,2]; input=impulse; amplitude=1; initial=[0,0]; t=5',
    );
    expect(o.original.poles.map((p) => p.expression), ['-1', '-2']);
    expect(o.impulseExpression, contains('(1)e^((-1)t) + (-1)e^((-2)t)'));
    for (final p in o.curve.points)
      expect(
        p.forced,
        closeTo(math.exp(-p.time) - math.exp(-2 * p.time), 1e-10),
      );
  });
  test('initial-only oscillation, numerator derivative, double integrator and t=0 right limit', () {
    final f = TransferResponseStudy.parse(TransferResponseStudy.freeExample);
    for (final p in f.curve.points) {
      expect(p.free, closeTo(math.cos(2 * p.time), 1e-10));
      expect(p.forced, 0);
    }
    expect(f.laplaceInitial, contains('(s)'));
    expect(f.stepFinal, isNull);
    final s = TransferResponseStudy.parse(
      'Transfer: [1,0] / [1,0,1]; input=step; amplitude=1; initial=[0,0]; t=4',
    );
    for (final p in s.curve.points)
      expect(p.forced, closeTo(math.sin(p.time), 1e-10));
    final i = TransferResponseStudy.parse(
      'Transfer: [2,0] / [1,0,1]; input=impulse; amplitude=3; initial=[4,0]; t=0',
    );
    expect(i.curve.points.single.forced, 6);
    expect(i.curve.points.single.total, 10);
    final integral = TransferResponseStudy.parse(
      'Transfer: [1] / [1,0,0]; input=step; amplitude=1; initial=[0,0]; t=2',
    );
    expect(integral.original.stability, StateStability.unstable);
    expect(integral.biboStable, isFalse);
    expect(integral.dcGain, isNull);
    expect(integral.curve.points.last.forced, closeTo(2, 1e-10));
  });
  test('exact pole-zero cancellation preserves original unstable initial response, including zero transfer', () {
    final s = TransferResponseStudy.parse(
      TransferResponseStudy.cancellationExample,
    );
    expect(s.canceled, isTrue);
    expect(s.zero.toString(), '1');
    expect(s.external.poles.single.expression, '-2');
    expect(s.biboStable, isTrue);
    expect(s.original.stability, StateStability.unstable);
    expect(s.stepFinal.toString(), '1/2');
    final x = s.curve.points.last;
    expect(x.forced, closeTo((1 - math.exp(-2 * x.time)) / 2, 1e-10));
    expect(
      x.free,
      closeTo(2 * math.exp(x.time) / 3 + math.exp(-2 * x.time) / 3, 1e-9),
    );
    final near = TransferResponseStudy.parse(
      'Transfer: [1,-1.000000000001] / [1,1,-2]; input=step; amplitude=1; initial=[0,0]; t=2',
    );
    expect(near.canceled, isFalse);
    expect(near.biboStable, isFalse);
    final zero = TransferResponseStudy.parse(
      'Transfer: [0] / [1,-1]; input=impulse; amplitude=1; initial=[1]; t=2',
    );
    expect(zero.zeroTransfer, isTrue);
    expect(zero.external.poles, isEmpty);
    expect(zero.biboStable, isTrue);
    expect(zero.curve.points.last.forced, 0);
    expect(zero.curve.points.last.free, closeTo(math.exp(2), 1e-10));
    final repeat = TransferResponseStudy.parse(
      'Transfer: [1,1] / [1,2,1]; input=step; amplitude=1; initial=[0,0]; t=2',
    );
    expect(repeat.canceled, isTrue);
    expect(repeat.external.poles.single.expression, '-1');
    expect(repeat.curve.points.last.forced, closeTo(1 - math.exp(-2), 1e-10));
  });
  test('strict syntax and honest plot limits', () {
    for (final x in [
      'Transfer: [1,2] / [1,2]; input=step; amplitude=1; initial=[0]; t=2',
      'Transfer: [1] / [0,2]; input=step; amplitude=1; initial=[0]; t=2',
      'Transfer: [1] / [1,2,3,4]; input=step; amplitude=1; initial=[0,0,0]; t=2',
      'Transfer: [1] / [1,2]; input=free; amplitude=1; initial=[0]; t=2',
      'Transfer: [1] / [1,2,1]; input=step; amplitude=1; initial=[0]; t=2',
      'Transfer: [1] / [1,2]; input=step; amplitude=1; initial=[0]; t=101',
    ])
      expect(
        () => TransferResponseStudy.parse(x),
        throwsFormatException,
        reason: x,
      );
    final huge = TransferResponseStudy.parse(
      'Transfer: [1] / [1,-1000000]; input=step; amplitude=1; initial=[0]; t=5',
    );
    expect(huge.curve.issue, isNotNull);
    expect(huge.biboStable, isFalse);
    final fast = TransferResponseStudy.parse(
      'Transfer: [1] / [1e-9,0,1000000]; input=step; amplitude=1; initial=[0,0]; t=5',
    );
    expect(fast.curve.issue, contains('too rapid'));
    expect(
      recognizedCandidates('Lecture\n${TransferResponseStudy.firstExample}')
          .single
          .text,
      TransferResponseStudy.firstExample,
    );
  });
  test(
    'saved exact transfer and owner-scoped archive, outputs recompute',
    () async {
      final s = TransferResponseStudy.parse(
        TransferResponseStudy.cancellationExample,
      );
      final snap = ExperimentSnapshot.transferResponse(
        source: s.request,
        study: s,
      );
      expect(
        ExperimentSnapshot.decode(snap.encode())
            .transferResponse!
            .curve
            .points
            .last
            .total,
        s.curve.points.last.total,
      );
      final raw = jsonDecode(snap.encode()) as Map<String, dynamic>;
      for (final changed in [
        {'transfer': s.request + ' '},
        {'output': 1},
        {'source': 'invalid'},
      ]) {
        expect(
          () => ExperimentSnapshot.decode(jsonEncode({...raw, ...changed})),
          throwsFormatException,
        );
      }
      final repo = await openHost();
      await repo.save(makeNote('transfer', 'Laplace', 'alice'));
      await repo.saveExperimentPin('transfer', 'alice', snap);
      expect(await repo.listFormulaPins('transfer', 'bob'), isEmpty);
      final archive = await repo.archive.capture('alice');
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
      expect(
        SavedStudyEntry.fromPin(pin).experiment!.transferResponse!.canceled,
        isTrue,
      );
      expect(
        StudyReport.fromPin(pin)!.evidence,
        contains('original free modes retained'),
      );
      expect(StudyReport.fromPin(pin)!.fitsSection, isTrue);
    },
  );
  testWidgets(
    'notebook opens separate free and forced curves, edits and saves exact model, then reopens',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Transfer',
            initialText: TransferResponseStudy.cancellationExample,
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
      await reveal(t, key('transfer-cancellation'));
      expect(
        t.widget<Text>(key('transfer-cancellation')).data,
        contains('canceled'),
      );
      await reveal(t, key('transfer-pole-figure'));
      await reveal(t, key('transfer-scrub'));
      t.widget<Slider>(key('transfer-scrub')).onChanged!(60);
      await t.pumpAndSettle();
      await reveal(t, key('transfer-probe'));
      expect(
        t.widget<SelectableText>(key('transfer-probe')).data,
        contains('t = 2.'),
      );
      await enter(t, key('transfer-initial'), '[0,0]');
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('transfer-calculate'));
      await tap(t, key('save-experiment-study'));
      expect(
        pins
            .single
            .experimentSnapshot!
            .transferResponse!
            .curve
            .points
            .last
            .free,
        0,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        TransferResponseStudy.cancellationExample,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Transfer function and response').last);
      await reveal(t, key('transfer-cancellation'));
      expect(t.takeException(), isNull);
    },
  );
}
