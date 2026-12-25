import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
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
  test('rectangular row-column multiplication, noncommuting square products, vector column combination', () {
    final m = MatrixStudy.parse(MatrixStudy.productExample);
    expect(m.a.shape, '2 × 3');
    expect(m.b!.shape, '3 × 2');
    expect(m.resultShape, '2 × 2');
    expect(m.resultLiteral, '[[7, 4], [16, 13]]');
    expect(m.products(1, 1).map((v) => v.toString()), ['8', '5', '0']);
    expect(
      m.derivation(1, 1),
      'Result (2, 2) = (4) × (2) + (5) × (1) + (6) × (0) = 13',
    );
    final ab = MatrixStudy.parse('Matrix: [[1,2],[0,1]] * [[2,0],[1,2]]');
    final ba = MatrixStudy.parse('Matrix: [[2,0],[1,2]] * [[1,2],[0,1]]');
    expect(ab.resultLiteral, '[[4, 4], [1, 2]]');
    expect(ba.resultLiteral, '[[2, 4], [1, 4]]');
    final ax = MatrixStudy.parse(MatrixStudy.transformExample);
    expect(ax.operation, MatrixOperation.vector);
    expect(ax.resultLiteral, '[[4], [2]]');
    expect(ax.b!.width, 1);
    expect(MatrixStudy.parse('Matrix: [[1]] * [2]').resultLiteral, '[[2]]');
    expect(
      MatrixStudy.parse('Matrix: [[1]] * [ [2] ]').operation,
      MatrixOperation.multiply,
    );
  });

  test(
    'exact decimal add, subtract, scalar, transpose, zero and singular map',
    () {
      expect(
        MatrixStudy.parse('Matrix: [[0.1,2],[-3,0]] + [[0.2,4],[1,0]]')
            .resultLiteral,
        '[[3/10, 6], [-2, 0]]',
      );
      expect(
        MatrixStudy.parse('Matrix: [[1,2]] − [[2,1]]').resultLiteral,
        '[[-1, 1]]',
      );
      expect(
        MatrixStudy.parse('Matrix: [[1,2,3],[4,5,6]] transpose').resultLiteral,
        '[[1, 4], [2, 5], [3, 6]]',
      );
      expect(
        MatrixStudy.parse('Matrix: [[1,-2]] scale -0.5').resultLiteral,
        '[[-1/2, 1]]',
      );
      expect(
        MatrixStudy.parse('Matrix: [[0.1,0.2]] * [3,-1.5]').resultLiteral,
        '[[0]]',
      );
      expect(
        MatrixStudy.parse('Matrix: [[1,2],[2,4]] * [2,-1]').resultLiteral,
        '[[0], [0]]',
      );
      expect(
        MatrixStudy.parse('Matrix: [[0,0],[0,0]] transform').colorScale,
        1,
      );
      expect(
        MatrixStudy.parse('Matrix: [[১,২]] * [2,3]').resultLiteral,
        '[[8]]',
      );
    },
  );

  test('strict dimensions and malformed requests, no silent reshape or extra terms', () {
    for (final input in [
      'Matrix: [[1,2],[3]] transpose',
      'Matrix: [[1,2]] + [[1],[2]]',
      'Matrix: [[1,2]] * [[1,2]]',
      'Matrix: [[1,2]] * [1]',
      'Matrix: [[1,2]] * [1,2] extra',
      'Matrix: [[1e-400]] transpose',
      'Matrix: [[1,,2]] transform',
      'Matrix: [[1,2],] transpose',
      'Matrix: [[1,2,3,4,5,6,7,8,9]] transpose',
      'Matrix: [[1]] scale NaN',
      'Matrix: [[1]]',
    ]) {
      expect(
        () => MatrixStudy.parse(input),
        throwsFormatException,
        reason: input,
      );
    }
  });

  test(
    'bounded high-size matrix roundtrip and exact evidence, private backup',
    () async {
      final a = StudyMatrix(
        List.generate(
          8,
          (i) => List.generate(8, (j) => (i + 1) * (j + 1) * .0123456789012345),
        ),
      );
      final b = StudyMatrix(
        List.generate(8, (i) => List.generate(8, (j) => i == j ? 1.0 : 0.0)),
      );
      final m = MatrixStudy(a: a, b: b, operation: MatrixOperation.multiply);
      expect(m.result, a.exact);
      final snap = ExperimentSnapshot.matrix(source: m.request, study: m);
      expect(ExperimentSnapshot.decode(snap.encode()).matrix!.result, a.exact);
      final raw = jsonDecode(snap.encode()) as Map<String, dynamic>;
      for (final changed in [
        {'matrices': m.request + ' '},
        {'matrices': 'Matrix: [[1,2]] * [1]'},
        {'result': 'invented'},
        {'source': 'invalid'},
      ]) {
        expect(
          () => ExperimentSnapshot.decode(jsonEncode({...raw, ...changed})),
          throwsFormatException,
        );
      }
      expect(
        recognizedCandidates('Lecture\n${m.request}').single.text,
        m.request,
      );
      final repo = await openHost();
      await repo.save(makeNote('mat', 'Matrix study', 'alice'));
      await repo.saveExperimentPin('mat', 'alice', snap);
      expect(await repo.listFormulaPins('mat', 'bob'), isEmpty);
      final archive = await repo.archive.capture('alice');
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final restored = (await repo.listNotesForUser('bob')).single;
      final pin = (await repo.listFormulaPins(restored.id, 'bob')).single;
      final entry = SavedStudyEntry.fromPin(pin);
      expect(entry.available, isTrue);
      expect(entry.experiment!.matrix!.result, a.exact);
      expect(StudyReport.fromPin(pin)!.fitsSection, isTrue);
      final other = SavedStudyEntry.fromPin(
        SavedFormulaPin(
          id: 'other',
          payload: snap.encode(),
          createdAt: DateTime.utc(2026),
        ),
      );
      expect(SavedStudyComparison.compare(entry, other).comparable, isTrue);
      final unequal = MatrixStudy.parse(MatrixStudy.productExample);
      final incompatible = SavedStudyEntry.fromPin(
        SavedFormulaPin(
          id: 'incompatible',
          payload: ExperimentSnapshot.matrix(
            source: unequal.request,
            study: unequal,
          ).encode(),
          createdAt: DateTime.utc(2026),
        ),
      );
      expect(
        SavedStudyComparison.compare(entry, incompatible).comparable,
        isFalse,
      );
    },
  );

  testWidgets(
    'notebook opens real matrix math, selects result cell, rejects stale or incompatible input, saves and reopens',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Matrices',
            initialText: MatrixStudy.transformExample,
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
      await reveal(t, key('matrix-transform-figure'));
      await tap(t, key('matrix-cell-1-0'));
      await reveal(t, key('matrix-derivation'));
      expect(
        t.widget<SelectableText>(key('matrix-derivation')).data,
        contains('= 2'),
      );
      await enter(t, key('matrix-b'), '[3]');
      await reveal(t, key('save-experiment-study'));
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('matrix-calculate'));
      expect(key('matrix-derivation'), findsNothing);
      await enter(t, key('matrix-b'), '[3,4]');
      await tap(t, key('matrix-calculate'));
      await tap(t, key('save-experiment-study'));
      expect(
        pins.single.experimentSnapshot!.matrix!.resultLiteral,
        '[[10], [4]]',
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        MatrixStudy.transformExample,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Matrix workbench'));
      await reveal(t, key('matrix-derivation'));
      expect(
        t.widget<SelectableText>(key('matrix-derivation')).data,
        contains('= 10'),
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'operation selector changes dimensions, transpose and scalar remain exact',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          home: MatrixStudyScreen(
            source: MatrixStudy.productExample,
            initial: MatrixStudy.parse(MatrixStudy.productExample),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('matrix-operation'));
      await t.tap(find.text('Transpose Aᵀ').last);
      await t.pumpAndSettle();
      await tap(t, key('matrix-calculate'));
      await reveal(t, key('matrix-shapes'));
      expect(t.widget<Text>(key('matrix-shapes')).data, contains('→ 3 × 2'));
      await tap(t, key('matrix-cell-2-1'));
      await reveal(t, key('matrix-derivation'));
      expect(
        t.widget<SelectableText>(key('matrix-derivation')).data,
        contains('A(2, 3) = 6'),
      );
      await tap(t, key('matrix-operation'));
      await t.tap(find.text('Scalar product kA').last);
      await t.pumpAndSettle();
      await enter(t, key('matrix-scalar'), '-0.5');
      await tap(t, key('matrix-calculate'));
      await reveal(t, key('matrix-derivation'));
      expect(
        t.widget<SelectableText>(key('matrix-derivation')).data,
        contains('= -1/2'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
