import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/block_algebra_study.dart';
import 'package:swordnote/features/science_lab/block_algebra_screen.dart';
import 'package:swordnote/features/science_lab/routh_stability_study.dart';
import 'package:swordnote/features/science_lab/routh_stability_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'vector_span_test.dart' show key, reveal, tap, enter;

List<int> counts(RouthAnalysis a) => [a.left, a.axis, a.right];
void main() {
  test('regular exact stable and unstable cubics, monic scaling and rational coefficients', () {
    final a = RouthStabilityStudy.parse(RouthStabilityStudy.stableExample)
        .analysis;
    expect(counts(a), [3, 0, 0]);
    expect(a.strictHurwitz, isTrue);
    expect(a.rows.map((r) => r.cells.first), ['1', '6', '10', '6']);
    expect(a.originalSignChanges, 0);
    expect(a.shiftLeftSigns, isNull);
    final b = RouthStabilityStudy.parse(RouthStabilityStudy.unstableExample)
        .analysis;
    expect(counts(b), [2, 0, 1]);
    expect(b.rows.map((r) => r.cells.first), ['1', '2', '−2', '−6']);
    expect(b.originalSignChanges, 1);
    final f = RouthStabilityStudy.parse('Routh: [-2,-12,-22,-12]').analysis;
    expect(counts(f), [3, 0, 0]);
    expect(counts(RouthStabilityStudy.parse('Routh: [1,3/2,1/2]').analysis), [
      2,
      0,
      0,
    ]);
  });
  test('zero first pivot uses exact epsilon, verified strict counts', () {
    final a = RouthStabilityStudy.parse(RouthStabilityStudy.zeroPivotExample)
        .analysis;
    expect(a.zeroPivots, 1);
    expect(a.zeroRows, 0);
    expect(a.rows[2].cells.first, 'ε');
    expect(a.rows[2].explanation, contains('ε > 0'));
    expect(a.rows.map((r) => r.firstSign), [1, 1, 1, -1, 1]);
    expect(a.originalSignChanges, 2);
    expect(counts(a), [2, 0, 2]);
    expect(a.shiftLeftSigns, isNotNull);
    expect(a.shiftRightSigns, isNotNull);
  });
  test('all-zero rows and boundary count, including symmetric real roots', () {
    final a = RouthStabilityStudy.parse(RouthStabilityStudy.zeroRowExample)
        .analysis;
    expect(counts(a), [2, 2, 0]);
    expect(a.zeroRows, 1);
    expect(a.strictHurwitz, isFalse);
    expect(a.rows.any((r) => r.explanation.contains('auxiliary A(s)')), isTrue);
    expect(a.originalSignChanges, 0);
    final real = RouthStabilityStudy.parse('Routh: [1,0,-1]').analysis;
    expect(counts(real), [1, 0, 1]);
    expect(real.zeroRows, 1);
    final repeated = RouthStabilityStudy.parse('Routh: [1,0,2,0,1]').analysis;
    expect(counts(repeated), [0, 4, 0]);
    expect(repeated.zeroRows, greaterThan(0));
    final mixed = RouthStabilityStudy.parse('Routh: [1,1,2,4,-8]').analysis;
    expect(counts(mixed), [1, 2, 1]);
  });
  test('origin factors, exact near-axis distinction, eighth degree factorized reference', () {
    final origin = RouthStabilityStudy.parse(RouthStabilityStudy.originExample)
        .analysis;
    expect(origin.origin, 2);
    expect(counts(origin), [2, 2, 0]);
    expect(counts(RouthStabilityStudy.parse('Routh: [1,0,0,0]').analysis), [
      0,
      3,
      0,
    ]);
    expect(
      counts(RouthStabilityStudy.parse('Routh: [1,0.000000001,1]').analysis),
      [2, 0, 0],
    );
    expect(
      counts(RouthStabilityStudy.parse('Routh: [1,-0.000000001,1]').analysis),
      [0, 0, 2],
    );
    // (s+1)^3(s-2)^2(s²+1)(s+4), independently expanded.
    final high = RouthStabilityStudy.parse('Routh: [1,3,-8,-16,3,17,28,36,16]')
        .analysis;
    expect(counts(high), [4, 2, 2]);
    expect(high.shiftLeftSigns, isNotNull);
    expect(high.shiftRightSigns, isNotNull);
  });
  test('factorized eighth-order stress: repeated axis and mixed real/complex multiplicities', () {
    // Each polynomial is expanded independently from known linear/quadratic factors.
    List<int> mul(List<int> a, List<int> b) {
      final out = List.filled(a.length + b.length - 1, 0);
      for (var i = 0; i < a.length; i++)
        for (var j = 0; j < b.length; j++) out[i + j] += a[i] * b[j];
      return out;
    }

    final cases = [
      (factors: List.generate(4, (_) => [1, 0, -1]), expected: [4, 0, 4]),
      (factors: List.generate(4, (_) => [1, 0, 1]), expected: [0, 8, 0]),
      (
        factors: [
          [1, 0, -4],
          [1, 0, 9],
          [1, 1],
          [1, 1],
          [1, -1],
          [1, 2],
        ],
        expected: [4, 2, 2],
      ),
      (
        factors: [
          [1, 2, 5],
          [1, -2, 5],
          [1, 3],
          [1, -4],
        ],
        expected: [3, 0, 3],
      ),
      (
        factors: [
          [1, 0, 4],
          [1, 0, 4],
          [1, -3],
          [1, -3],
          [1, 4],
          [1, 4],
        ],
        expected: [2, 4, 2],
      ),
    ];
    for (final example in cases) {
      final poly = example.factors.fold(<int>[1], mul);
      expect(
        counts(
          RouthStabilityStudy.parse('Routh: [${poly.join(',')}]').analysis,
        ),
        example.expected,
        reason: poly.toString(),
      );
    }
    expect(
      counts(
        RouthStabilityStudy.parse('Routh: [1,1/1000000000000000000000,1]')
            .analysis,
      ),
      [2, 0, 0],
    );
  });
  test('strict bounded grammar, no guessed leading coefficients or zero denominators', () {
    for (final input in [
      'Routh: [0,1,2]',
      'Routh: [1]',
      'Routh: [1,2,,3]',
      'Routh: [1,1/0,2]',
      'Routh: [1,2] extra',
      'Routh: [1,1,1,1,1,1,1,1,1,1]',
      'Routh: [1,1e-400,2]',
    ])
      expect(
        () => RouthStabilityStudy.parse(input),
        throwsFormatException,
        reason: input,
      );
    expect(
      recognizedCandidates('Lecture\n${RouthStabilityStudy.zeroPivotExample}')
          .single
          .text,
      RouthStabilityStudy.zeroPivotExample,
    );
  });
  test('saved exact polynomial, owner-scoped archive and reports', () async {
    final s = RouthStabilityStudy.parse(RouthStabilityStudy.zeroRowExample);
    final snap = ExperimentSnapshot.routhStability(source: s.request, study: s);
    expect(
      counts(ExperimentSnapshot.decode(snap.encode()).routhStability!.analysis),
      [2, 2, 0],
    );
    final raw = jsonDecode(snap.encode()) as Map<String, dynamic>;
    for (final changed in [
      {'routh': s.request + ' '},
      {'right': 100},
      {'source': 'invalid'},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...raw, ...changed})),
        throwsFormatException,
      );
    }
    final repo = await openHost();
    await repo.save(makeNote('routh', 'Stability', 'alice'));
    await repo.saveExperimentPin('routh', 'alice', snap);
    expect(await repo.listFormulaPins('routh', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single,
        pin = (await repo.listFormulaPins(note.id, 'bob')).single;
    final entry = SavedStudyEntry.fromPin(pin);
    expect(counts(entry.experiment!.routhStability!.analysis), [2, 2, 0]);
    expect(StudyReport.fromPin(pin)!.evidence, contains('imaginary axis: 2'));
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
    'actual notebook special table row, edit, stale save and exact reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Routh',
            initialText: RouthStabilityStudy.zeroPivotExample,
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
      await reveal(t, key('routh-counts'));
      expect(
        t.widget<SelectableText>(key('routh-counts')).data,
        contains('Right: 2'),
      );
      await tap(t, key('routh-row-2'));
      await reveal(t, key('routh-explanation'));
      expect(
        t.widget<SelectableText>(key('routh-explanation')).data,
        contains('ε > 0'),
      );
      await reveal(t, key('routh-shift-check'));
      await enter(t, key('routh-coefficients'), '[1,2,2,2,1]');
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await tap(t, key('routh-calculate'));
      await reveal(t, key('routh-counts'));
      expect(
        t.widget<SelectableText>(key('routh-counts')).data,
        contains('origin): 2'),
      );
      await tap(t, key('save-experiment-study'));
      expect(counts(pins.single.experimentSnapshot!.routhStability!.analysis), [
        2,
        2,
        0,
      ]);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        RouthStabilityStudy.zeroPivotExample,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Routh–Hurwitz stability').last);
      await reveal(t, key('routh-counts'));
      expect(
        t.widget<SelectableText>(key('routh-counts')).data,
        contains('Right: 0'),
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'original and reduced block denominators handed off independently',
    (t) async {
      final s = BlockAlgebraStudy.parse(BlockAlgebraStudy.cancelExample);
      await t.pumpWidget(
        MaterialApp(
          home: BlockAlgebraScreen(initial: s, source: s.request),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-original-routh'));
      expect(find.byType(RouthStabilityScreen), findsOneWidget);
      await reveal(t, key('routh-counts'));
      expect(
        t.widget<SelectableText>(key('routh-counts')).data,
        contains('Right: 1'),
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, key('open-reduced-routh'));
      await reveal(t, key('routh-counts'));
      expect(
        t.widget<SelectableText>(key('routh-counts')).data,
        contains('Right: 0'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
