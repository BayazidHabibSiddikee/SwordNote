import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/binomial_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

ExperimentSnapshot saved() => ExperimentSnapshot.binomial(
  source: BinomialStudy.example,
  study: BinomialStudy(trials: 10, probability: .5, lower: 5, upper: 5),
);

void main() {
  test(
    'known distribution, normalization, symmetry, moments and endpoints',
    () {
      final b = BinomialStudy.parse(BinomialStudy.example);
      expect(b.probabilities[5], closeTo(252 / 1024, 1e-15));
      expect(b.mean, 5);
      expect(b.variance, 2.5);
      expect(saved().binomial!.intervalProbability, closeTo(252 / 1024, 1e-15));
      for (final n in [1, 2, 10, 50, 100]) {
        for (final p in [
          0.0,
          .00000001,
          .01,
          .2,
          .5,
          .8,
          .99,
          .99999999,
          1.0,
        ]) {
          final a = BinomialStudy(
            trials: n,
            probability: p,
            lower: 0,
            upper: n,
          );
          final reverse = BinomialStudy(
            trials: n,
            probability: 1 - p,
            lower: 0,
            upper: n,
          );
          expect(a.intervalProbability, closeTo(1, 1e-12));
          double mean = 0, variance = 0;
          for (var k = 0; k <= n; k++) {
            final v = a.probabilities[k];
            expect(v, inInclusiveRange(0, 1));
            expect(v, closeTo(reverse.probabilities[n - k], 1e-12));
            mean += k * v;
            variance += (k - a.mean) * (k - a.mean) * v;
          }
          expect(mean, closeTo(a.mean, 1e-10));
          expect(variance, closeTo(a.variance, 1e-10));
          if (p == 0) expect(a.probabilities.first, 1);
          if (p == 1) expect(a.probabilities.last, 1);
        }
      }
      expect(() => b.probabilities[0] = 0, throwsUnsupportedError);
      for (final bad in [
        'Binomial: n=0, p=.5',
        'Binomial: n=101, p=.5',
        'Binomial: n=3.5, p=.5',
        'Binomial: n=3, p=1.1',
        'Binomial: n=3, p=NaN',
        'Binomial: n=10, p=50%',
        '${BinomialStudy.example} extra',
      ]) {
        expect(() => BinomialStudy.parse(bad), throwsFormatException);
      }
    },
  );
  test(
    'snapshot, real storage owner boundary, archive and report/search',
    () async {
      final value = saved(),
          raw = jsonDecode(value.encode()) as Map<String, dynamic>;
      expect(
        ExperimentSnapshot.decode(value.encode()).encode(),
        value.encode(),
      );
      for (final change in [
        {'trials': 10.0},
        {'probability': 'NaN'},
        {'probability': .5},
        {'lower': 6},
        {'upper': 11},
        {'source': 'bad'},
        {'mean': 5},
        {'version': 2},
      ]) {
        expect(
          () => ExperimentSnapshot.decode(jsonEncode({...raw, ...change})),
          throwsFormatException,
        );
      }
      final repo = await openHost();
      await repo.save(makeNote('chance', 'Probability', 'alice'));
      await repo.saveExperimentPin('chance', 'alice', value);
      await expectLater(
        repo.saveExperimentPin('chance', 'bob', value),
        throwsStateError,
      );
      expect(await repo.listFormulaPins('chance', 'bob'), isEmpty);
      final archive = await repo.archive.capture('alice');
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
      expect(pin.experimentSnapshot!.encode(), value.encode());
      expect(
        StudyReport.fromPin(pin)!.evidence,
        contains('Selected inclusive interval: 5–5'),
      );
      final result = await StudySearch(repo).run(
        'interval 5–5',
        'bob',
        current: () => true,
        kind: StudyMatchKind.visual,
      );
      expect(result!.matches.single.noteId, note.id);
    },
  );
  testWidgets(
    'compact notebook composer, real range controls, save and reopen',
    (t) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Probability',
            initialText: BinomialStudy.example,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('not formula'),
            remove: (_) async {},
            saveExperiment: (value) async => pins.add(
              SavedFormulaPin(
                id: 'binomial',
                payload: value.encode(),
                createdAt: DateTime.utc(2026),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('New visualization'));
      await t.pumpAndSettle();
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      final result = find.byKey(const ValueKey('binomial-result'));
      await reveal(t, result);
      expect(find.text('1.00000'), findsOneWidget);
      final range = find.byKey(const ValueKey('binomial-range'));
      await reveal(t, range);
      t.widget<RangeSlider>(range).onChanged!(const RangeValues(5, 5));
      await t.pumpAndSettle();
      await reveal(t, result);
      expect(find.text('0.24609'), findsOneWidget);
      final save = find.byKey(const ValueKey('save-experiment-study'));
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins.single.experimentSnapshot!.encode(), saved().encode());
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      final tile = find.text('Binomial probability experiment');
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      await reveal(t, result);
      expect(find.text('0.24609'), findsOneWidget);
      await reveal(t, range);
      expect(t.widget<RangeSlider>(range).values, const RangeValues(5, 5));
      final trials = find.byKey(const ValueKey('binomial-n'));
      await reveal(t, trials);
      t.widget<Slider>(trials).onChanged!(3);
      await t.pumpAndSettle();
      await reveal(t, range);
      expect(t.widget<RangeSlider>(range).values, const RangeValues(3, 3));
      await reveal(t, find.text('Probability table'));
      await t.tap(find.text('Probability table'));
      await t.pumpAndSettle();
      await reveal(t, find.text('k = 3'));
      expect(find.text('k = 3'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
