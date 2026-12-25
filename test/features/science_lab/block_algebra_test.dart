import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/block_algebra_study.dart';
import 'package:swordnote/features/science_lab/block_algebra_screen.dart';
import 'package:swordnote/features/science_lab/transfer_response_screen.dart';
import 'package:swordnote/features/science_lab/control_state_study.dart'
    show StateStability;
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/vector_span_study.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'vector_span_test.dart' show key, reveal, tap, enter;

void main() {
  test('series and parallel exact intermediate polynomials and probe', () {
    final a = BlockAlgebraStudy.parse(BlockAlgebraStudy.seriesExample);
    expect(a.rawNumerator.literal, '[2]');
    expect(a.rawDenominator.literal, '[1, 3, 2]');
    expect(a.directAt.toString(), '1/3');
    expect(a.reducedAt, a.directAt);
    expect(a.probeVerified, isTrue);
    expect(a.dcGain.toString(), '1');
    final p = BlockAlgebraStudy.parse(BlockAlgebraStudy.parallelExample);
    expect(p.crossG.literal, '[1, 2]');
    expect(p.crossH.literal, '[1, 1]');
    expect(p.rawNumerator.literal, '[2, 3]');
    expect(p.rawDenominator.literal, '[1, 3, 2]');
    expect(p.directAt.toString(), '5/6');
    expect(p.probeVerified, isTrue);
  });
  test('both feedback signs and exact non-unity denominator', () {
    final n = BlockAlgebraStudy.parse(BlockAlgebraStudy.negativeExample);
    expect(n.rawNumerator.literal, '[2, 4]');
    expect(n.rawDenominator.literal, '[1, 3, 4]');
    expect(n.signalEquation, 'E = R − HY; Y = GE');
    expect(n.directAt.toString(), '3/4');
    expect(n.probeVerified, isTrue);
    expect(n.externalPoles!.stability, StateStability.asymptotic);
    final p = BlockAlgebraStudy.parse(BlockAlgebraStudy.positiveExample);
    expect(p.rawDenominator.literal, '[1, -1]');
    expect(p.externalPoles!.stability, StateStability.unstable);
    expect(p.directAt.toString(), '-2');
    final unity = BlockAlgebraStudy.parse(
      'Block: negative [2] / [1,1]; [1] / [1]; probe=0',
    );
    expect(unity.rawDenominator.literal, '[1, 3]');
    expect(unity.dcGain.toString(), '2/3');
    final stat = BlockAlgebraStudy.parse(
      'Block: negative [2] / [1]; [3] / [1]; probe=0',
    );
    expect(stat.reducedNumerator.literal, '[2/7]');
    expect(stat.reducedDenominator.literal, '[1]');
  });
  test(
    'exact polynomial division, GCD, cancellation, zero and near-cancellation',
    () {
      BlockPolynomial poly(List<double> x) =>
          BlockPolynomial(x.map(SpanFraction.decimal));
      final f = poly([1, 1]), g = poly([1, -2]), h = poly([1, 3]);
      final aa = f * f * g,
          bb = f * f * h,
          common = BlockPolynomial.gcd(aa, bb);
      expect(common.literal, '[1, 2, 1]');
      expect(aa.exactDivide(common).literal, g.literal);
      expect(bb.exactDivide(common).literal, h.literal);
      final s = BlockAlgebraStudy.parse(BlockAlgebraStudy.cancelExample);
      expect(s.common.literal, '[1, -1]');
      expect(s.rawDenominator.literal, '[1, 1, -2]');
      expect(s.reducedNumerator.literal, '[1]');
      expect(s.reducedDenominator.literal, '[1, 2]');
      expect(s.originalPoles!.stability, StateStability.unstable);
      expect(s.externalPoles!.stability, StateStability.asymptotic);
      expect(s.directAt, isNull);
      expect(s.reducedAt.toString(), '1/3');
      final near = BlockAlgebraStudy.parse(
        'Block: series [1,-1.000000000001] / [1,1,-2]; [1] / [1]; probe=2',
      );
      expect(near.canceled, isFalse);
      expect(near.probeVerified, isTrue);
      final zero = BlockAlgebraStudy.parse(
        'Block: parallel [1] / [1,-1]; [-1] / [1,-1]; probe=1',
      );
      expect(zero.rawNumerator.isZero, isTrue);
      expect(zero.reducedDenominator.literal, '[1]');
      expect(zero.originalPoles!.stability, StateStability.unstable);
      expect(zero.reducedAt.toString(), '0');
      expect(zero.directAt, isNull);
    },
  );
  test('bounded order eight, high-order stability not invented, exact decimal common scaling', () {
    final high = BlockAlgebraStudy.parse(
      'Block: negative [1] / [1,0,0,0,1]; [1] / [1,0,0,0,2]; probe=1',
    );
    expect(high.rawDenominator.literal, '[1, 0, 0, 0, 3, 0, 0, 0, 3]');
    expect(high.originalPoles, isNull);
    expect(high.externalPoles, isNull);
    expect(high.responseLesson, isNull);
    expect(high.probeVerified, isTrue);
    final half = BlockAlgebraStudy.parse(
      'Block: series [0.1] / [0.3,1]; [2] / [1]; probe=1',
    );
    expect(half.directAt.toString(), '2/13');
    final r = half.responseLesson!;
    expect(r.numerator, [2]);
    expect(r.denominator, [3, 10]);
    expect(r.dcGain.toString(), '1/5');
    final canceled = BlockAlgebraStudy.parse(BlockAlgebraStudy.cancelExample)
        .responseLesson!;
    expect(canceled.denominator, [1, 1, -2]);
    expect(canceled.canceled, isTrue);
  });
  test('ill-posed algebraic loop, improper, zero denominator and malformed requests rejected', () {
    for (final input in [
      'Block: positive [1] / [1]; [1] / [1]; probe=0',
      'Block: positive [1,1] / [1,2]; [1] / [1]; probe=0',
      'Block: negative [-1] / [1]; [1] / [1]; probe=0',
      'Block: series [1,2] / [1]; [1] / [1]; probe=0',
      'Block: series [1] / [0,1]; [1] / [1]; probe=0',
      'Block: series [1] / [1,1,1,1,1,1]; [1] / [1]; probe=0',
      'Block: series [1] / [1]; [1] / [1]; probe=0 extra',
    ])
      expect(
        () => BlockAlgebraStudy.parse(input),
        throwsFormatException,
        reason: input,
      );
    final s = BlockAlgebraStudy.parse(
      'Block: negative [1] / [1,0]; [1] / [1]; probe=0',
    );
    expect(s.directAt, isNull);
    expect(s.reducedAt.toString(), '1');
    expect(
      recognizedCandidates('Lecture\n${BlockAlgebraStudy.negativeExample}')
          .single
          .text,
      BlockAlgebraStudy.negativeExample,
    );
  });
  test('canonical snapshot, exact report and archive ownership', () async {
    final s = BlockAlgebraStudy.parse(BlockAlgebraStudy.cancelExample);
    final snap = ExperimentSnapshot.blockAlgebra(source: s.request, study: s);
    expect(
      ExperimentSnapshot.decode(snap.encode()).blockAlgebra!.reducedTransfer,
      s.reducedTransfer,
    );
    final raw = jsonDecode(snap.encode()) as Map<String, dynamic>;
    for (final changed in [
      {'blocks': s.request + ' '},
      {'result': 'forged'},
      {'source': 'invalid'},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...raw, ...changed})),
        throwsFormatException,
      );
    }
    final repo = await openHost();
    await repo.save(makeNote('blocks', 'Blocks', 'alice'));
    await repo.saveExperimentPin('blocks', 'alice', snap);
    expect(await repo.listFormulaPins('blocks', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single,
        pin = (await repo.listFormulaPins(note.id, 'bob')).single;
    final entry = SavedStudyEntry.fromPin(pin);
    expect(entry.experiment!.blockAlgebra!.reducedTransfer, s.reducedTransfer);
    expect(
      StudyReport.fromPin(pin)!.evidence,
      contains('original candidate modes retained'),
    );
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
    'notebook diagram, switch feedback sign, stale save, exact probe and reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Blocks',
            initialText: BlockAlgebraStudy.negativeExample,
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
      await reveal(t, key('block-diagram'));
      await reveal(t, key('block-characteristic'));
      expect(
        t.widget<SelectableText>(key('block-characteristic')).data,
        contains('s^2 + (3)s + 4'),
      );
      await tap(t, key('block-mode'));
      await t.tap(find.text('Positive feedback').last);
      await t.pumpAndSettle();
      expect(
        t.widget<FilledButton>(key('save-experiment-study')).onPressed,
        isNull,
      );
      await enter(t, key('block-h'), '[1] / [1]');
      await enter(t, key('block-probe'), '0');
      await tap(t, key('block-calculate'));
      await reveal(t, key('block-probe-result'));
      expect(
        t.widget<SelectableText>(key('block-probe-result')).data,
        contains('Direct composition = -2'),
      );
      await tap(t, key('save-experiment-study'));
      expect(
        pins.single.experimentSnapshot!.blockAlgebra!.connection,
        BlockConnection.positive,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        BlockAlgebraStudy.negativeExample,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Block-diagram algebra').last);
      await reveal(t, key('block-probe-result'));
      expect(
        t.widget<SelectableText>(key('block-probe-result')).data,
        contains('Direct composition = -2'),
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'response handoff preserves original denominator, refuses guessed higher order',
    (t) async {
      final s = BlockAlgebraStudy.parse(BlockAlgebraStudy.cancelExample);
      await t.pumpWidget(
        MaterialApp(
          home: BlockAlgebraScreen(initial: s, source: s.request),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-block-response'));
      expect(find.byType(TransferResponseScreen), findsOneWidget);
      await reveal(t, key('transfer-cancellation'));
      expect(
        t.widget<Text>(key('transfer-cancellation')).data,
        contains('canceled'),
      );
      expect(t.takeException(), isNull);
    },
  );
}
