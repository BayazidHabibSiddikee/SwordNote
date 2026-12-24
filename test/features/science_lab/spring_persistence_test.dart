import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/spring_oscillator.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

ExperimentSnapshot spring() => ExperimentSnapshot.spring(
  source: SpringOscillator.example,
  study: SpringOscillator(mass: 8, stiffness: 8, amplitude: .5),
  phase: .25,
);

void main() {
  test('spring snapshot validates exact saved inputs, rejects malformed data, computes report', () {
    final snapshot = spring();
    final restored = ExperimentSnapshot.decode(snapshot.encode());
    expect(restored.encode(), snapshot.encode());
    expect(restored.spring!.mass, 8);
    expect(restored.phase, .25);
    expect(restored.spring!.at(restored.phase!).velocity, closeTo(-.5, 1e-12));
    final raw = jsonDecode(snapshot.encode()) as Map<String, dynamic>;
    for (final change in [
      {'phase': '1.01'},
      {'phase': 'NaN'},
      {'phase': .25},
      {'mass': '0.0'},
      {'stiffness': 'Infinity'},
      {'amplitude': '1.1'},
      {'source': 'invalid'},
      {'worksheet': 'unknown'},
      {'energy': 1},
      {'version': 2},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...raw, ...change})),
        throwsFormatException,
      );
    }
    final report = StudyReport.fromPin(
      SavedFormulaPin(
        id: 'spring',
        payload: restored.encode(),
        createdAt: DateTime.utc(2026),
      ),
    )!;
    expect(report.evidence, contains('Saved mass: 8.0 kg'));
    expect(report.evidence, contains('Saved phase (fraction of cycle): 0.25'));
    expect(report.evidence, contains('Conserved total energy: 1.0 J'));
  });

  test(
    'spring archive and current edited settings are searchable, owner scoped',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('physics', 'Oscillations', 'alice'));
      await repo.saveExperimentPin('physics', 'alice', spring());
      expect(await repo.listFormulaPins('physics', 'bob'), isEmpty);
      await expectLater(
        repo.saveExperimentPin('physics', 'bob', spring()),
        throwsStateError,
      );
      final archive = await repo.archive.capture('alice');
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
      expect(pin.experimentSnapshot!.encode(), spring().encode());
      final search = await StudySearch(repo).run(
        'm = 8.0 kg',
        'bob',
        current: () => true,
        kind: StudyMatchKind.visual,
      );
      expect(search!.matches.single.noteId, note.id);
      expect(note.strokes.single.points.single.x, 15);
      expect(
        StudyReport.fromPin(pin)!.evidence,
        contains('Conserved total energy: 1.0 J'),
      );
    },
  );

  testWidgets(
    'real library opens spring, edits, saves, retries and reopens paused state',
    (t) async {
      t.view.physicalSize = const Size(360, 740);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Physics',
            initialText: SpringOscillator.example,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('not formula'),
            remove: (id) async => pins.removeWhere((p) => p.id == id),
            saveExperiment: (value) async {
              if (++attempts == 1) throw StateError('disk full');
              pins.add(
                SavedFormulaPin(
                  id: 'spring',
                  payload: value.encode(),
                  createdAt: DateTime.utc(2026),
                ),
              );
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final newStudy = find.text('New visualization');
      await reveal(t, newStudy);
      await t.tap(newStudy);
      await t.pumpAndSettle();
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      final mass = find.byKey(const ValueKey('spring-mass'));
      await reveal(t, mass);
      t.widget<Slider>(mass).onChanged!(8);
      await t.pumpAndSettle();
      final phase = find.byKey(const ValueKey('spring-phase'));
      await reveal(t, phase);
      t.widget<Slider>(phase).onChanged!(.25);
      await t.pumpAndSettle();
      final save = find.byKey(const ValueKey('save-experiment-study'));
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins, isEmpty);
      expect(
        find.text('Could not save experiment. Try again.'),
        findsOneWidget,
      );
      await reveal(t, save);
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins.single.experimentSnapshot!.encode(), spring().encode());
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      final saved = find.text('Spring oscillator experiment');
      await reveal(t, saved);
      await t.tap(saved);
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('spring-period')));
      expect(find.text('Period: 6.283 s'), findsOneWidget);
      await reveal(t, phase);
      expect(t.widget<Slider>(phase).value, .25);
      expect(find.text('Play'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('spring-velocity')));
      expect(find.text('Velocity: -0.500 m/s'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
}
