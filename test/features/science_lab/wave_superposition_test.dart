import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/wave_superposition.dart';
import 'package:swordnote/features/science_lab/wave_superposition_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/visualization_catalog.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

WaveSuperposition waves({
  double a = 2,
  double b = 2,
  double lambda = 1,
  double f = 1,
  double phase = 180,
}) => WaveSuperposition(
  amplitudeA: a,
  amplitudeB: b,
  wavelength: lambda,
  frequency: f,
  phaseDegrees: phase,
);
ExperimentSnapshot saved({double phase = 90}) => ExperimentSnapshot.waves(
  source: WaveSuperposition.example,
  study: waves(a: 3, b: 4, lambda: 2, f: .5, phase: phase),
  fraction: .25,
  probe: .25,
);
SavedFormulaPin pin(String id, ExperimentSnapshot s) =>
    SavedFormulaPin(id: id, payload: s.encode(), createdAt: DateTime.utc(2026));
void main() {
  test('exact destructive/constructive interference and quadrature phasor amplitude', () {
    final cancel = WaveSuperposition.parse(WaveSuperposition.example);
    expect(cancel.interference, 'Complete cancellation');
    expect(cancel.resultantAmplitude, 0);
    for (var i = 0; i <= 50; i++) {
      for (var j = 0; j <= 8; j++) {
        expect(cancel.atFractions(i / 50, j / 8).sum, 0);
      }
    }
    final add = WaveSuperposition.parse(WaveSuperposition.inPhaseExample);
    expect(add.resultantAmplitude, 4);
    expect(add.atFractions(.125, 0).sum, 4);
    expect(waves(phase: 360).atFractions(.125, 0).sum, 4);
    final unequal = waves(a: 3, b: 4);
    expect(unequal.resultantAmplitude, 1);
    expect(unequal.atFractions(.125, 0).sum, -1);
    final q = waves(a: 3, b: 4, phase: 90, lambda: 2, f: .5);
    expect(q.resultantAmplitude, 5);
    expect(q.period, 2);
    expect(q.speed, 1);
    final s = q.atFractions(.25, .25);
    expect(s.x, 1);
    expect(s.time, .5);
    expect(s.a, 3);
    expect(s.b, 0);
    expect(s.sum, 3);
    final single = waves(a: 0, b: 4);
    expect(single.resultantAmplitude, 4);
    expect(single.interference, 'No two-wave interference');
    expect(wavePlotLimit(waves(a: 0, b: 0)), 1);
  });
  test('wave translation and bounded sum agree with analytical phasor', () {
    final s = waves(a: 1.7, b: 2.3, phase: 37, lambda: 3, f: 2);
    // Increasing time by one quarter period shifts the spatial pattern +λ/4.
    expect(
      s.atFractions(.375, .25).sum,
      closeTo(s.atFractions(.25, 0).sum, 1e-12),
    );
    final radians = 37 * math.pi / 180;
    expect(
      s.resultantAmplitude,
      closeTo(
        math.sqrt(1.7 * 1.7 + 2.3 * 2.3 + 2 * 1.7 * 2.3 * math.cos(radians)),
        1e-12,
      ),
    );
    for (var i = 0; i <= 100; i++) {
      final p = s.atFractions(i / 100, .79);
      expect(p.sum.abs(), lessThanOrEqualTo(s.resultantAmplitude + 1e-12));
      expect(p.a + p.b, p.sum);
    }
    expect(s.atFractions(.2, 0).sum, closeTo(s.atFractions(.2, 1).sum, 1e-12));
    expect(() => s.atFractions(-.1, 0), throwsFormatException);
    expect(() => s.atFractions(.1, 1.1), throwsFormatException);
    expect(() => waves(a: double.nan), throwsFormatException);
    expect(() => waves(a: 1e-200), throwsFormatException);
  });
  test(
    'explicit grammar requires common wave properties and correct units',
    () {
      expect(
        WaveSuperposition.parse(
          'waves: A₁=2 cm, A₂=3 cm, λ=2 m, f=.5 Hz, phase=90°',
        ).resultantAmplitude,
        closeTo(math.sqrt(13), 1e-12),
      );
      for (final bad in [
        WaveSuperposition.example.replaceFirst('cm', 'm'),
        WaveSuperposition.example.replaceFirst('A1=2', 'A1=-2'),
        WaveSuperposition.example.replaceFirst('A1=2', 'A1=1e-999'),
        WaveSuperposition.example.replaceFirst('phase=180', 'phase=361'),
        WaveSuperposition.example.replaceFirst('f=1', 'f=0'),
        WaveSuperposition.example.replaceFirst('wavelength=1', 'wavelength=0'),
        '${WaveSuperposition.example}, f2=2 Hz',
      ]) {
        expect(
          () => WaveSuperposition.parse(bad),
          throwsFormatException,
          reason: bad,
        );
      }
      expect(
        VisualizationCatalog.find(
          'wave interference',
          VisualSubject.physics,
        ).map((e) => e.id),
        containsAll(['wave-destructive', 'wave-constructive']),
      );
    },
  );
  test(
    'saved wave validation and comparison retain both selected fractions',
    () {
      final a = saved(), restored = ExperimentSnapshot.decode(a.encode());
      expect(restored.encode(), a.encode());
      expect(restored.probe, .25);
      expect(restored.fraction, .25);
      expect(restored.waves!.resultantAmplitude, 5);
      final data = jsonDecode(a.encode()) as Map<String, dynamic>;
      for (final bad in [
        {'source': 'bad'},
        {'probe': '1.1'},
        {'fraction': 'NaN'},
        {'phaseDegrees': '-1.0'},
        {'amplitudeA': '0.0000001'},
        {'frequency': '0.50'},
        {'sum': 3},
        {'version': 2},
      ]) {
        expect(
          () => ExperimentSnapshot.decode(jsonEncode({...data, ...bad})),
          throwsFormatException,
        );
      }
      final b = saved(phase: 180),
          c = SavedStudyComparison.compare(
            SavedStudyEntry.fromPin(pin('a', a)),
            SavedStudyEntry.fromPin(pin('b', b)),
          );
      expect(c.comparable, true);
      expect(c.rows.singleWhere((r) => r.a.key == 'resultAmplitude').delta, -4);
      expect(c.explanation, contains('not the shortest circular angle'));
      final report = StudyReport.fromComparison(c);
      expect(
        report.evidence,
        contains('Calculated resultant amplitude: 5.0 cm'),
      );
      expect(
        report.evidence,
        contains('Selected probe: 1.0 m; selected time: 0.5 s'),
      );
      expect(report.evidence, contains('No energy or intensity inference'));
    },
  );
  test('SQLite owner scope backup restore search and evidence', () async {
    final repo = await openHost();
    await repo.save(makeNote('waves', 'Physics notebook', 'alice'));
    await repo.saveExperimentPin('waves', 'alice', saved());
    expect(await repo.listFormulaPins('waves', 'bob'), isEmpty);
    await expectLater(
      repo.saveExperimentPin('waves', 'bob', saved()),
      throwsStateError,
    );
    final archive = await repo.archive.capture('alice');
    final corrupt = jsonDecode(utf8.decode(archive.bytes));
    final row = (corrupt['tables']['note_formula_pins'] as List).single;
    row['payload'] = jsonEncode({
      ...jsonDecode(row['payload']),
      'probe': '2.0',
    });
    expect(
      () => StudyArchive.parse(utf8.encode(jsonEncode(corrupt))),
      throwsFormatException,
    );
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final p = (await repo.listFormulaPins(note.id, 'bob')).single;
    expect(p.experimentSnapshot!.encode(), saved().encode());
    final result = await StudySearch(repo)
        .run('4.0 cm', 'bob', current: () => true, kind: StudyMatchKind.visual);
    expect(result!.matches.single.noteId, note.id);
    expect(StudyReport.fromPin(p)!.evidence, contains('sum: 3.0 cm'));
    expect(note.strokes.single.points.single.x, 15);
  });
  testWidgets('invalid wave input cannot fall through to another parser', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: TextVisualizationScreen(
          initialText: WaveSuperposition.example.replaceFirst('Hz', 'm/s'),
        ),
      ),
    );
    expect(
      t
          .widget<FilledButton>(find.byKey(const ValueKey('visualize-submit')))
          .onPressed,
      isNull,
    );
    expect(find.textContaining('Use: Waves:'), findsOneWidget);
  });
  testWidgets(
    'compact notebook opens, changes phase, probe and time, saves/reopens',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Physics',
            initialText: WaveSuperposition.example,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong callback'),
            saveExperiment: (v) async {
              if (++attempts == 1) throw StateError('disk full');
              pins.add(pin('waves', v));
            },
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      Finder key(String name) => find.byKey(ValueKey(name));
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.text('New visualization'));
      await tap(key('visualize-submit'));
      expect(find.byType(WaveSuperpositionScreen), findsOneWidget);
      expect(find.text('Complete cancellation'), findsOneWidget);
      await tap(key('waves-phase-0'));
      expect(find.text('Resultant amplitude: 4.0 cm'), findsOneWidget);
      await reveal(t, key('waves-a'));
      await t.enterText(key('waves-a'), '3');
      await reveal(t, key('waves-b'));
      await t.enterText(key('waves-b'), '4');
      await reveal(t, key('waves-lambda'));
      await t.enterText(key('waves-lambda'), '2');
      await reveal(t, key('waves-frequency'));
      await t.enterText(key('waves-frequency'), '0.5');
      FocusManager.instance.primaryFocus?.unfocus();
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(key('waves-phase-90'));
      expect(find.text('Resultant amplitude: 5.0 cm'), findsOneWidget);
      final probe = key('waves-probe'), time = key('waves-fraction');
      await reveal(t, probe);
      t.widget<Slider>(probe).onChanged!(.25);
      await t.pumpAndSettle();
      await reveal(t, time);
      t.widget<Slider>(time).onChanged!(.25);
      await t.pumpAndSettle();
      expect(find.text('Sum at probe: 3.0 cm'), findsOneWidget);
      final play = key('waves-play');
      await reveal(t, play);
      await t.tap(play);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(t.widget<Slider>(time).value, greaterThan(.25));
      await t.tap(play);
      await t.pumpAndSettle();
      t.widget<Slider>(time).onChanged!(.25);
      await t.pumpAndSettle();
      final save = key('save-experiment-study');
      await tap(save);
      expect(pins, isEmpty);
      expect(
        find.text('Could not save experiment. Try again.'),
        findsOneWidget,
      );
      await tap(save);
      expect(pins.single.experimentSnapshot!.encode(), saved().encode());
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(find.text('Wave superposition experiment'));
      expect(t.widget<TextField>(key('waves-a')).controller!.text, '3.0');
      expect(t.widget<Slider>(probe).value, .25);
      expect(t.widget<Slider>(time).value, .25);
      expect(find.text('Sum at probe: 3.0 cm'), findsOneWidget);
      await reveal(t, key('waves-plot'));
      expect(key('waves-plot'), findsOneWidget);
      await reveal(t, key('waves-frequency'));
      await t.enterText(key('waves-frequency'), '0');
      await t.pumpAndSettle();
      expect(key('waves-invalid'), findsOneWidget);
      expect(key('waves-plot'), findsNothing);
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(pins, hasLength(1));
      expect(t.takeException(), isNull);
    },
  );
}
