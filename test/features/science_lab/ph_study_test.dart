import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/ph_study.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

ExperimentSnapshot saved() => ExperimentSnapshot.ph(
  source: PhStudy.example,
  study: PhStudy(kind: PhKind.base, concentration: .001, dilution: 100),
);

void main() {
  test('strong acid/base mirror, water equilibrium and dilution across all bounded values', () {
    final acid = PhStudy.parse(PhStudy.example);
    expect(acid.at(1).ph, closeTo(3, 1e-7));
    expect(acid.at(10).ph, closeTo(4, 1e-6));
    final base = PhStudy(kind: PhKind.base, concentration: .001, dilution: 10);
    expect(base.at(10).ph, closeTo(10, 1e-6));
    for (var exponent = -9; exponent <= -1; exponent++) {
      final c = math.pow(10, exponent).toDouble();
      final a = PhStudy(kind: PhKind.acid, concentration: c, dilution: 1);
      final b = PhStudy(kind: PhKind.base, concentration: c, dilution: 1);
      for (var i = 0; i <= 30; i++) {
        final f = math.pow(10, i / 10).toDouble();
        final aa = a.at(f), bb = b.at(f);
        expect(aa.hydrogen * aa.hydroxide, closeTo(PhStudy.kw, 1e-27));
        expect(aa.ph + aa.poh, closeTo(14, 1e-12));
        expect(aa.ph + bb.ph, closeTo(14, 1e-12));
        expect(aa.ph, lessThanOrEqualTo(7));
        expect(bb.ph, greaterThanOrEqualTo(7));
        if (i > 0)
          expect(
            aa.ph,
            greaterThan(a.at(math.pow(10, (i - 1) / 10).toDouble()).ph),
          );
      }
    }
    final dilute = PhStudy(
      kind: PhKind.acid,
      concentration: 1e-9,
      dilution: 1000,
    );
    expect(dilute.at(1000).ph, closeTo(7, 1e-5));
    for (final invalid in [
      'pH: weak acid, c=0.001 mol/L, dilution=10',
      'pH: strong acid, c=0 mol/L, dilution=10',
      'pH: strong acid, c=0.001 g/L, dilution=10',
      'pH: strong acid, c=1 mol/L, dilution=10',
      'pH: strong acid, c=0.001 mol/L, dilution=0.5',
      '${PhStudy.example} at 50 C',
    ]) {
      expect(() => PhStudy.parse(invalid), throwsFormatException);
    }
  });
  test('exact pH snapshot, report, owner-scoped backup and search', () async {
    final value = saved(),
        raw = jsonDecode(value.encode()) as Map<String, dynamic>;
    expect(ExperimentSnapshot.decode(value.encode()).encode(), value.encode());
    for (final change in [
      {'acidBase': 'weak'},
      {'concentration': 'NaN'},
      {'dilution': '1001.0'},
      {'source': 'bad'},
      {'ph': 4},
      {'concentration': 0.001},
      {'version': 2},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...raw, ...change})),
        throwsFormatException,
      );
    }
    final repo = await openHost();
    await repo.save(makeNote('ph', 'Chemistry', 'alice'));
    await repo.saveExperimentPin('ph', 'alice', value);
    await expectLater(
      repo.saveExperimentPin('ph', 'bob', value),
      throwsStateError,
    );
    expect(await repo.listFormulaPins('ph', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
    expect(pin.experimentSnapshot!.encode(), value.encode());
    expect(
      StudyReport.fromPin(pin)!.evidence,
      contains('Saved model: Strong base'),
    );
    final result = await StudySearch(repo).run(
      'factor = 100.0',
      'bob',
      current: () => true,
      kind: StudyMatchKind.visual,
    );
    expect(result!.matches.single.noteId, note.id);
    expect(note.strokes.single.points.single.x, 15);
  });
  testWidgets(
    'actual compact library text route edits pH kind and dilution and reopens',
    (t) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Chemistry',
            initialText: PhStudy.example,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('not formula'),
            remove: (_) async {},
            saveExperiment: (value) async => pins.add(
              SavedFormulaPin(
                id: 'ph',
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
      final result = find.byKey(const ValueKey('ph-result'));
      await reveal(t, result);
      expect(find.text('pH: 4.000'), findsOneWidget);
      final base = find.byKey(const ValueKey('ph-kind-base'));
      await reveal(t, base);
      await t.tap(base);
      await t.pumpAndSettle();
      final factor = find.byKey(const ValueKey('ph-log-factor'));
      await reveal(t, factor);
      t.widget<Slider>(factor).onChanged!(2);
      await t.pumpAndSettle();
      await reveal(t, result);
      expect(find.text('pH: 9.000'), findsOneWidget);
      final save = find.byKey(const ValueKey('save-experiment-study'));
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins.single.experimentSnapshot!.encode(), saved().encode());
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      final tile = find.text('pH dilution experiment');
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      await reveal(t, result);
      expect(find.text('pH: 9.000'), findsOneWidget);
      await reveal(t, base);
      expect(t.widget<ChoiceChip>(base).selected, true);
      await reveal(t, factor);
      expect(t.widget<Slider>(factor).value, closeTo(2, 1e-12));
      expect(t.takeException(), isNull);
    },
  );
}
