import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/matrix_elimination.dart';
import 'package:swordnote/features/science_lab/matrix_elimination_screen.dart';
import 'package:swordnote/features/science_lab/matrix_study.dart';
import 'package:swordnote/features/science_lab/matrix_study_screen.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  test(
    'unique system, exact determinant, inverse and row-operation snapshots',
    () {
      final a = MatrixElimination.parse(MatrixElimination.uniqueExample)
          .analysis;
      expect(a.rank, 2);
      expect(a.rankAugmented, 2);
      expect(a.nullity, 0);
      expect(a.kind, SystemKind.unique);
      expect(a.particular!.map((q) => q.toString()), ['3', '1']);
      expect(a.determinant.toString(), '-3');
      expect(exactRowsText(a.inverse!), '[[1/3, 1/3], [1/3, -2/3]]');
      expect(exactRowsText(a.steps.first.rows), '[[2, 1, 7], [1, -1, 2]]');
      expect(exactRowsText(a.steps.last.rows), '[[1, 0, 3], [0, 1, 1]]');
      expect(exactRowsText(a.rref), '[[1, 0], [0, 1]]');
      expect(a.steps[1].description, contains('÷'));
      final inv = MatrixElimination.parse(MatrixElimination.inverseExample)
          .analysis;
      expect(inv.determinant.toString(), '1');
      expect(exactRowsText(inv.inverse!), '[[1, -1], [-1, 2]]');
      expect(
        exactRowsText(inv.steps.last.rows),
        '[[1, 0, 1, -1], [0, 1, -1, 2]]',
      );
    },
  );
  test('dependent, inconsistent, zero and overdetermined systems preserve exact ranks', () {
    final a = MatrixElimination.parse(MatrixElimination.infiniteExample)
        .analysis;
    expect(a.rank, 1);
    expect(a.rankAugmented, 1);
    expect(a.nullity, 2);
    expect(a.kind, SystemKind.infinite);
    expect(a.particular!.map((x) => x.toString()), ['4', '0', '0']);
    expect(exactRowsText(a.nullBasis), '[[-2, 1, 0], [-3, 0, 1]]');
    expect(a.determinant, isNull);
    expect(a.inverse, isNull);
    final bad = MatrixElimination.parse(
      'Eliminate: [[1,2],[2,4],[0,0]] -> [3,7,1]',
    ).analysis;
    expect(bad.rank, 1);
    expect(bad.rankAugmented, 2);
    expect(bad.kind, SystemKind.inconsistent);
    expect(bad.particular, isNull);
    expect(
      exactRowsText(bad.steps.last.rows),
      '[[1, 2, 0], [0, 0, 1], [0, 0, 0]]',
    );
    expect(exactRowsText(bad.nullBasis), '[[-2, 1]]');
    final zero = MatrixElimination.parse('Eliminate: [[0,0],[0,0]] -> [0,0]')
        .analysis;
    expect(zero.rank, 0);
    expect(zero.kind, SystemKind.infinite);
    expect(zero.determinant.toString(), '0');
    expect(exactRowsText(zero.nullBasis), '[[1, 0], [0, 1]]');
    expect(zero.inverse, isNull);
    final over = MatrixElimination.parse(
      'Eliminate: [[1,0],[0,1],[1,1]] -> [2,3,5]',
    ).analysis;
    expect(over.kind, SystemKind.unique);
    expect(over.rank, 2);
    expect(over.particular!.map((v) => v.toString()), ['2', '3']);
  });
  test('row swap sign, nonconsecutive pivots, near dependence and 8 dimensional exact matrix', () {
    final swap = MatrixElimination.parse('Eliminate: [[0,2],[3,4]]').analysis;
    expect(swap.determinant.toString(), '-6');
    expect(swap.swaps, 1);
    expect(swap.pivotValues.map((q) => q.toString()), ['3', '2']);
    expect(swap.determinantExplanation, contains('(−1)^1 × (3) × (2) = -6'));
    expect(swap.steps[1].description, contains('Swap'));
    expect(
      MatrixElimination.parse('Eliminate: [[1,2,3],[0,4,5],[1,0,6]]')
          .analysis
          .determinant
          .toString(),
      '22',
    );
    final near = MatrixElimination.parse(
      'Eliminate: [[1,1],[1,1.000000000001]] -> [0,1]',
    ).analysis;
    expect(near.rank, 2);
    expect(near.determinant.toString(), '1/1000000000000');
    expect(near.particular!.map((q) => q.toString()), [
      '-1000000000000',
      '1000000000000',
    ]);
    final non = MatrixElimination.parse(
      'Eliminate: [[0,1,2,3],[0,0,0,1]] -> [5,2]',
    ).analysis;
    expect(non.pivots, [1, 3]);
    expect(non.free, [0, 2]);
    expect(exactRowsText(non.nullBasis), '[[1, 0, 0, 0], [0, -2, 1, 0]]');
    final eight = StudyMatrix(
      List.generate(
        8,
        (i) => List.generate(
          8,
          (j) => j < i
              ? 0.0
              : j == i
              ? 2.0
              : 1.0,
        ),
      ),
    );
    final a = MatrixElimination(a: eight).analysis;
    expect(a.rank, 8);
    expect(a.determinant.toString(), '256');
    expect(a.inverse!.first.first.toString(), '1/2');
    expect(a.inverse!.first[1].toString(), '-1/4');
    expect(a.steps.length, greaterThan(8));
    final single = MatrixElimination.parse('Eliminate: [[5]] -> [2]').analysis;
    expect(single.particular!.single.toString(), '2/5');
  });
  test(
    'invalid, ragged or out-of-bounds requests do not invent components',
    () {
      for (final s in [
        'Eliminate: [[1,2],[3]]',
        'Eliminate: [[1,2],[3,4]] -> [1]',
        'Eliminate: [[1,2]] -> [1,2]',
        'Eliminate: [[1,2]] -> [1] -> [2]',
        'Eliminate: [[1e-400]]',
        'Eliminate: [[1,2,3,4,5,6,7,8,9]]',
        'Eliminate: [[1,2]] -> [1] extra',
      ]) {
        expect(
          () => MatrixElimination.parse(s),
          throwsFormatException,
          reason: s,
        );
      }
      expect(
        recognizedCandidates(
          'Linear algebra\n${MatrixElimination.uniqueExample}',
        ).single.text,
        MatrixElimination.uniqueExample,
      );
    },
  );
  test(
    'saved exact system and archive remain owner scoped; outcomes recompute',
    () async {
      final s = MatrixElimination.parse(MatrixElimination.infiniteExample);
      final snap = ExperimentSnapshot.elimination(source: s.request, study: s);
      expect(
        ExperimentSnapshot.decode(snap.encode())
            .elimination!
            .analysis
            .solutionText,
        s.analysis.solutionText,
      );
      final raw = jsonDecode(snap.encode()) as Map<String, dynamic>;
      for (final changed in [
        {'elimination': s.request + ' '},
        {'elimination': 'Eliminate: [[1,2]] -> [2,3]'},
        {'rank': 3},
        {'source': 'invalid'},
      ]) {
        expect(
          () => ExperimentSnapshot.decode(jsonEncode({...raw, ...changed})),
          throwsFormatException,
        );
      }
      final repo = await openHost();
      await repo.save(makeNote('eliminate', 'Linear systems', 'alice'));
      await repo.saveExperimentPin('eliminate', 'alice', snap);
      expect(await repo.listFormulaPins('eliminate', 'bob'), isEmpty);
      final archive = await repo.archive.capture('alice');
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
      final entry = SavedStudyEntry.fromPin(pin);
      expect(entry.available, isTrue);
      expect(
        entry.experiment!.elimination!.analysis.solutionText,
        s.analysis.solutionText,
      );
      expect(StudyReport.fromPin(pin)!.evidence, contains('nullity: 2'));
      expect(StudyReport.fromPin(pin)!.fitsSection, isTrue);
      final other = SavedStudyEntry.fromPin(
        SavedFormulaPin(
          id: 'other',
          payload: snap.encode(),
          createdAt: DateTime.utc(2026),
        ),
      );
      expect(SavedStudyComparison.compare(entry, other).comparable, isTrue);
    },
  );
  testWidgets(
    'actual notebook system steps, geometry, stale save, changed classification and reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Systems',
            initialText: MatrixElimination.uniqueExample,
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
      await reveal(t, key('elimination-solution'));
      expect(
        t.widget<SelectableText>(key('elimination-solution')).data,
        contains('Unique solution: x = (3, 1)'),
      );
      await tap(t, key('elimination-next'));
      await reveal(t, key('elimination-step-number'));
      expect(
        t.widget<Text>(key('elimination-step-number')).data,
        startsWith('Step 2 /'),
      );
      await reveal(t, key('elimination-geometry'));
      await enter(t, key('elimination-a'), '[[1,2],[2,4]]');
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await enter(t, key('elimination-b'), '[3]');
      await tap(t, key('elimination-calculate'));
      expect(key('elimination-solution'), findsNothing);
      await enter(t, key('elimination-b'), '[3,7]');
      await tap(t, key('elimination-calculate'));
      await reveal(t, key('elimination-solution'));
      expect(
        t.widget<SelectableText>(key('elimination-solution')).data,
        contains('No solution'),
      );
      await tap(t, key('save-experiment-study'));
      expect(
        pins.single.experimentSnapshot!.elimination!.analysis.kind,
        SystemKind.inconsistent,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        MatrixElimination.uniqueExample,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Matrix elimination'));
      await reveal(t, key('elimination-solution'));
      expect(
        t.widget<SelectableText>(key('elimination-solution')).data,
        contains('No solution'),
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'matrix-vector lesson opens coefficient analysis without misusing input vector as RHS',
    (t) async {
      final s = MatrixStudy.parse('Matrix: [[1,2,3],[4,5,6]] * [1,2,3]');
      await t.pumpWidget(
        MaterialApp(
          home: MatrixStudyScreen(source: s.request, initial: s),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-matrix-elimination'));
      expect(find.byType(MatrixEliminationScreen), findsOneWidget);
      await reveal(t, key('elimination-rank'));
      expect(
        t.widget<SelectableText>(key('elimination-rank')).data,
        contains('Rank(A) = 2'),
      );
      await reveal(t, key('elimination-system'));
      expect(
        t.widget<SwitchListTile>(key('elimination-system')).value,
        isFalse,
      );
      expect(t.takeException(), isNull);
    },
  );
}
