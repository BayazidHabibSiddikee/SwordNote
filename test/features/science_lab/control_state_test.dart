import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/control_state_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/matrix_study.dart';
import 'package:swordnote/features/science_lab/matrix_study_screen.dart';
import 'package:swordnote/features/science_lab/control_state_screen.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  test(
    'exact continuous characteristic, eigenvectors and analytical decay',
    () {
      final s = ControlStateStudy.parse(ControlStateStudy.stableExample);
      expect(s.trace.toString(), '-3');
      expect(s.determinant.toString(), '2');
      expect(s.discriminant.toString(), '1');
      expect(s.eigenvalues.map((e) => e.exactReal.toString()), ['-1', '-2']);
      expect(s.stability, StateStability.asymptotic);
      for (final e in s.eigenvalues) {
        final v = e.exactDirection!, lambda = e.exactReal!;
        for (var i = 0; i < 2; i++)
          expect(
            s.a.exact[i][0] * v[0] + s.a.exact[i][1] * v[1],
            lambda * v[i],
          );
      }
      final x = s.trajectory.states.last;
      expect(x[0], closeTo(2 * math.exp(-5) - math.exp(-10), 1e-12));
      expect(x[1], closeTo(-2 * math.exp(-5) + 2 * math.exp(-10), 1e-12));
      final alias = ControlStateStudy.parse('Eigen: [[2,1],[1,2]]');
      expect(alias.eigenvalues.map((e) => e.exactReal.toString()), ['3', '1']);
      expect(alias.initial, [1, 0]);
      expect(alias.horizon, 5);
    },
  );
  test(
    'exact complex and repeated root classification including Jordan growth',
    () {
      final c = ControlStateStudy.parse(ControlStateStudy.centerExample);
      expect(c.complex, isTrue);
      expect(c.discriminant.toString(), '-4');
      expect(c.stability, StateStability.marginal);
      expect(c.eigenvalues.map((e) => e.imaginary), [1, -1]);
      expect(c.eigenvalues.first.symbolicDirection, '(1, 0 − (1)i)');
      expect(c.eigenvalues.every((e) => e.direction == null), isTrue);
      expect(c.trajectory.states.last[0], closeTo(math.cos(6), 1e-12));
      expect(c.trajectory.states.last[1], closeTo(math.sin(6), 1e-12));
      final j = ControlStateStudy.parse(
        'State: continuous [[0,1],[0,0]]; x0=[0,1]; t=5',
      );
      expect(j.defective, isTrue);
      expect(j.stability, StateStability.unstable);
      expect(j.trajectory.states.last, [5, 1]);
      final zero = ControlStateStudy.parse(
        'State: continuous [[0,0],[0,0]]; x0=[2,-1]; t=5',
      );
      expect(zero.scalarMatrix, isTrue);
      expect(zero.stability, StateStability.marginal);
      expect(zero.eigenvalues.length, 2);
      expect(zero.trajectory.states.last, [2, -1]);
      final damped = ControlStateStudy.parse(
        'State: continuous [[-1,-2],[2,-1]]; x0=[1,0]; t=1',
      );
      expect(damped.stability, StateStability.asymptotic);
      expect(
        damped.trajectory.states.last[0],
        closeTo(math.exp(-1) * math.cos(2), 1e-12),
      );
      expect(
        damped.trajectory.states.last[1],
        closeTo(math.exp(-1) * math.sin(2), 1e-12),
      );
    },
  );
  test('Schur exact boundary cases, discrete response and near-boundary distinction', () {
    final d = ControlStateStudy.parse(ControlStateStudy.discreteExample);
    expect(d.stability, StateStability.asymptotic);
    expect(d.trajectory.states.length, 11);
    expect(d.trajectory.states[3][0], closeTo(.125, 1e-15));
    expect(d.trajectory.states[3][1], closeTo(.512, 1e-15));
    final j = ControlStateStudy.parse(ControlStateStudy.jordanExample);
    expect(j.stability, StateStability.unstable);
    expect(j.trajectory.states.last, [6, 1]);
    final neg = ControlStateStudy.parse(
      'State: discrete [[-1,1],[0,-1]]; x0=[0,1]; n=2',
    );
    expect(neg.stability, StateStability.unstable);
    expect(neg.trajectory.states.last, [-2, 1]);
    final rotation = ControlStateStudy.parse(
      'State: discrete [[0,-1],[1,0]]; x0=[1,0]; n=4',
    );
    expect(rotation.stability, StateStability.marginal);
    expect(rotation.trajectory.states.last, [1, 0]);
    final opposite = ControlStateStudy.parse(
      'State: discrete [[1,0],[0,-1]]; x0=[1,1]; n=2',
    );
    expect(opposite.stability, StateStability.marginal);
    final near = ControlStateStudy.parse(
      'State: discrete [[1.000000000001,0],[0,0.7]]; x0=[1,1]; n=1',
    );
    expect(near.stability, StateStability.unstable);
    expect(
      ControlStateStudy.parse(
        'State: discrete [[0.999999999999,0],[0,0.7]]; x0=[1,1]; n=1',
      ).stability,
      StateStability.asymptotic,
    );
  });
  test(
    'irrational roots verify residual, stable modal isolation and guarded plot',
    () {
      final s = ControlStateStudy.parse('Eigen: [[1,1],[1,0]]');
      expect(s.discriminant.toString(), '5');
      expect(s.eigenvalues[0].real, closeTo((1 + math.sqrt(5)) / 2, 1e-12));
      expect(s.eigenvalues[1].real, closeTo((1 - math.sqrt(5)) / 2, 1e-12));
      expect(s.eigenvalues.first.symbolicDirection, contains('√(5)'));
      expect(
        s.eigenvalues.every((e) => e.direction != null && e.exactReal == null),
        isTrue,
      );
      final pure = ControlStateStudy.parse(
        'State: continuous [[1000000,0],[0,-1]]; x0=[0,1]; t=5',
      );
      expect(pure.stability, StateStability.unstable);
      expect(pure.trajectory.issue, isNull);
      expect(pure.trajectory.states.last[0], 0);
      expect(pure.trajectory.states.last[1], closeTo(math.exp(-5), 1e-12));
      final huge = ControlStateStudy.parse(
        'State: continuous [[1000000,0],[0,-1]]; x0=[1,0]; t=5',
      );
      expect(huge.trajectory.issue, isNotNull);
      expect(huge.stability, StateStability.unstable);
      final fast = ControlStateStudy.parse(
        'State: continuous [[0,-10000],[10000,0]]; x0=[1,0]; t=5',
      );
      expect(fast.trajectory.issue, contains('too fast'));
      expect(fast.stability, StateStability.marginal);
      final t0 = ControlStateStudy.parse(
        'State: continuous [[0,1],[-2,-3]]; x0=[3,4]; t=0',
      );
      expect(t0.trajectory.states.single, [3, 4]);
    },
  );
  test(
    'invalid shape, mode, horizon, omitted state and malformed input reject',
    () {
      for (final input in [
        'Eigen: [[1,2,3],[4,5,6]]',
        'State: continuous [[1,0],[0,1]]; x0=[1]; t=5',
        'State: discrete [[1,0],[0,1]]; x0=[1,0]; n=1.5',
        'State: discrete [[1,0],[0,1]]; x0=[1,0]; t=2',
        'State: continuous [[1,0],[0,1]]; x0=[1,0]; t=101',
        'State: continuous [[1,0],[0,1]]; x0=[1,0]; t=-1',
        'State: continuous [[1,0],[0,1]]; t=5',
      ]) {
        expect(
          () => ControlStateStudy.parse(input),
          throwsFormatException,
          reason: input,
        );
      }
      expect(
        recognizedCandidates('Lecture\n${ControlStateStudy.stableExample}')
            .single
            .text,
        ControlStateStudy.stableExample,
      );
    },
  );
  test(
    'canonical snapshot rejects forged results and archive owner guard',
    () async {
      final s = ControlStateStudy.parse(ControlStateStudy.jordanExample);
      final snap = ExperimentSnapshot.controlState(source: s.request, study: s);
      expect(
        ExperimentSnapshot.decode(snap.encode())
            .controlState!
            .trajectory
            .states
            .last,
        [6, 1],
      );
      final raw = jsonDecode(snap.encode()) as Map<String, dynamic>;
      for (final changed in [
        {'state': s.request + ' '},
        {'stability': 'stable'},
        {'source': 'invalid'},
      ]) {
        expect(
          () => ExperimentSnapshot.decode(jsonEncode({...raw, ...changed})),
          throwsFormatException,
        );
      }
      final repo = await openHost();
      await repo.save(makeNote('control', 'State models', 'alice'));
      await repo.saveExperimentPin('control', 'alice', snap);
      expect(await repo.listFormulaPins('control', 'bob'), isEmpty);
      final archive = await repo.archive.capture('alice');
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
      expect(
        SavedStudyEntry.fromPin(pin).experiment!.controlState!.stability,
        StateStability.unstable,
      );
      expect(StudyReport.fromPin(pin)!.evidence, contains('Unstable'));
      expect(StudyReport.fromPin(pin)!.fitsSection, isTrue);
    },
  );
  testWidgets(
    'notebook state lesson shows figures, scrub, stale invalidation and changed stable result saved/reopened',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Control',
            initialText: ControlStateStudy.jordanExample,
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
      await reveal(t, key('state-stability'));
      expect(t.widget<Text>(key('state-stability')).data, 'Unstable');
      await reveal(t, key('state-pole-figure'));
      await reveal(t, key('state-scrub'));
      final slider = t.widget<Slider>(key('state-scrub'));
      slider.onChanged!(3);
      await t.pumpAndSettle();
      await reveal(t, key('state-probe'));
      expect(
        t.widget<SelectableText>(key('state-probe')).data,
        contains('k = 3'),
      );
      await reveal(t, key('state-phase-figure'));
      await enter(t, key('state-a'), '[[0.5,0],[0,0.8]]');
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('state-calculate'));
      await reveal(t, key('state-stability'));
      expect(
        t.widget<Text>(key('state-stability')).data,
        'Asymptotically stable',
      );
      await tap(t, key('save-experiment-study'));
      expect(
        pins.single.experimentSnapshot!.controlState!.stability,
        StateStability.asymptotic,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        ControlStateStudy.jordanExample,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Eigenvalues and state stability').last);
      await reveal(t, key('state-stability'));
      expect(
        t.widget<Text>(key('state-stability')).data,
        'Asymptotically stable',
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('2×2 matrix can launch spectral lesson directly', (t) async {
    final m = MatrixStudy.parse(MatrixStudy.transformExample);
    await t.pumpWidget(
      MaterialApp(
        home: MatrixStudyScreen(initial: m, source: m.request),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, key('open-control-state'));
    expect(find.byType(ControlStateScreen), findsOneWidget);
    await reveal(t, key('state-characteristic'));
    expect(
      t.widget<SelectableText>(key('state-characteristic')).data,
      contains('(3)'),
    );
    expect(t.takeException(), isNull);
  });
}
