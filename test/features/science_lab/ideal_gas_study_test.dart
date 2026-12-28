import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/ideal_gas_study.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

ExperimentSnapshot saved() => ExperimentSnapshot.gas(
  source: IdealGasStudy.example,
  study: IdealGasStudy(amount: 1, temperature: 300, volume: 48),
  axis: GasAxis.temperature,
);

void main() {
  test('ideal gas reference and independent relationships, rejects unspecified units', () {
    final s = IdealGasStudy.parse(IdealGasStudy.example);
    expect(s.pressure, closeTo(103.9307827269, 1e-9));
    expect(s.pressureAt(GasAxis.volume, 48), closeTo(s.pressure / 2, 1e-12));
    expect(
      s.pressureAt(GasAxis.temperature, 600),
      closeTo(s.pressure * 2, 1e-12),
    );
    expect(s.pressureAt(GasAxis.amount, 2), closeTo(s.pressure * 2, 1e-12));
    for (final axis in GasAxis.values) {
      for (var i = 0; i <= 100; i++) {
        final v = axis.min + (axis.max - axis.min) * i / 100;
        expect(s.pressureAt(axis, v).isFinite, true);
        expect(s.pressureAt(axis, v), greaterThan(0));
      }
    }
    for (final input in [
      'Ideal gas: n=0 mol, T=300 K, V=24 L',
      'Ideal gas: n=1 mol, T=25 C, V=24 L',
      'Ideal gas: n=1 mol, T=300 K, V=0 L',
      'Ideal gas: n=1 mol, T=300 K, V=24 m3',
      '${IdealGasStudy.example} with real gas correction',
    ]) {
      expect(() => IdealGasStudy.parse(input), throwsFormatException);
    }
    expect(
      () => s.pressureAt(GasAxis.volume, double.nan),
      throwsFormatException,
    );
  });
  test('exact gas inputs and selected graph axis restored, searchable and owner scoped', () async {
    final snapshot = saved(),
        raw = jsonDecode(snapshot.encode()) as Map<String, dynamic>;
    expect(
      ExperimentSnapshot.decode(snapshot.encode()).encode(),
      snapshot.encode(),
    );
    for (final changed in [
      {'volume': '0.0'},
      {'temperature': 'NaN'},
      {'amount': '1e-999'},
      {'axis': 'pressure'},
      {'axis': 1},
      {'source': 'bad'},
      {'pressure': 123},
      {'version': 2},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...raw, ...changed})),
        throwsFormatException,
      );
    }
    final repo = await openHost();
    await repo.save(makeNote('gas', 'Thermodynamics', 'alice'));
    await repo.saveExperimentPin('gas', 'alice', snapshot);
    await expectLater(
      repo.saveExperimentPin('gas', 'bob', snapshot),
      throwsStateError,
    );
    expect(await repo.listFormulaPins('gas', 'bob'), isEmpty);
    final archive = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
    expect(pin.experimentSnapshot!.encode(), snapshot.encode());
    final report = StudyReport.fromPin(pin)!;
    expect(report.evidence, contains('Saved volume: 48.0 L'));
    expect(report.evidence, contains('Graph variable: Temperature (K)'));
    expect(report.evidence, contains('Computed absolute pressure:'));
    final match = await StudySearch(repo).run(
      'V = 48.0 L',
      'bob',
      current: () => true,
      kind: StudyMatchKind.visual,
    );
    expect(match!.matches.single.noteId, note.id);
    expect(note.strokes.single.points.single.x, 15);
  });
  testWidgets(
    'compact actual library text route gas edits axis and saves exact state',
    (t) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Gas',
            initialText: IdealGasStudy.example,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('not formula'),
            remove: (_) async {},
            saveExperiment: (value) async => pins.add(
              SavedFormulaPin(
                id: 'gas',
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
      final pressure = find.byKey(const ValueKey('gas-pressure'));
      await reveal(t, pressure);
      expect(find.text('Pressure: 103.931 kPa'), findsOneWidget);
      final volume = find.byKey(const ValueKey('gas-input-volume'));
      await reveal(t, volume);
      t.widget<Slider>(volume).onChanged!(48);
      await t.pumpAndSettle();
      final axis = find.byKey(const ValueKey('gas-axis-temperature'));
      await reveal(t, axis);
      await t.tap(axis);
      await t.pumpAndSettle();
      expect(t.widget<ChoiceChip>(axis).selected, true);
      await reveal(t, pressure);
      expect(find.text('Pressure: 51.965 kPa'), findsOneWidget);
      final save = find.byKey(const ValueKey('save-experiment-study'));
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins.single.experimentSnapshot!.encode(), saved().encode());
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      final tile = find.text('Ideal gas experiment');
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      await reveal(t, pressure);
      expect(find.text('Pressure: 51.965 kPa'), findsOneWidget);
      await reveal(t, axis);
      expect(t.widget<ChoiceChip>(axis).selected, true);
      await reveal(t, volume);
      expect(t.widget<Slider>(volume).value, 48);
      expect(t.takeException(), isNull);
    },
  );
}
