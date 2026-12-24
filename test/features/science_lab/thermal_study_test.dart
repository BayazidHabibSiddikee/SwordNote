import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/thermal_study.dart';
import 'package:swordnote/features/science_lab/thermal_study_screen.dart';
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

ThermalStudy study({
  double initial = 80,
  double ambient = 20,
  double rate = .05,
  double duration = 60,
}) => ThermalStudy(
  initialTemperature: initial,
  ambientTemperature: ambient,
  rateConstant: rate,
  duration: duration,
);
ExperimentSnapshot saved({
  double initial = 100,
  double ambient = 20,
  double fraction = .5,
}) => ExperimentSnapshot.thermal(
  source: ThermalStudy.example,
  study: study(initial: initial, ambient: ambient, duration: 40),
  fraction: fraction,
);
SavedFormulaPin pin(String id, ExperimentSnapshot value) => SavedFormulaPin(
  id: id,
  payload: value.encode(),
  createdAt: DateTime.utc(2026),
);

void main() {
  test('analytic cooling, heating, equilibrium and half-gap time', () {
    final cooling = ThermalStudy.parse(ThermalStudy.example);
    expect(cooling.direction, 'Cooling');
    expect(cooling.at(0).temperature, 80);
    expect(cooling.at(0).rate, -3);
    expect(cooling.timeConstant, 20);
    expect(cooling.at(20).temperature, closeTo(20 + 60 / math.e, 1e-12));
    expect(cooling.at(20).remainingFraction, closeTo(1 / math.e, 1e-12));
    expect(cooling.at(cooling.halfGapTime).temperature, closeTo(50, 1e-12));
    final heating = ThermalStudy.parse(ThermalStudy.heatingExample);
    expect(heating.direction, 'Heating');
    expect(heating.at(0).rate, 1);
    expect(heating.at(heating.halfGapTime).temperature, closeTo(15, 1e-12));
    final equal = study(initial: -10, ambient: -10);
    expect(equal.direction, 'At equilibrium');
    expect(equal.at(20).temperature, -10);
    expect(equal.at(20).rate, 0);
    expect(equal.at(20).remainingFraction, isNull);
    expect(thermalPlotMax(equal), greaterThan(thermalPlotMin(equal)));
  });

  test('bounded monotonic curves and rapid transient sampling', () {
    for (final s in [
      study(initial: 200, ambient: -100, rate: 5, duration: 10000),
      study(initial: -100, ambient: 200, rate: 5, duration: 10000),
    ]) {
      var previous = s.initialGap.abs();
      expect(s.plotTimes.first, 0);
      expect(s.plotTimes.last, s.duration);
      expect(s.plotTimes, contains(s.timeConstant));
      expect(s.plotTimes, contains(s.halfGapTime));
      expect(s.plotTimes.any((v) => v > 0 && v < s.duration / 160), true);
      for (final t in s.plotTimes) {
        final point = s.at(t);
        expect(point.temperature, inInclusiveRange(-100, 200));
        expect(point.gap.abs(), lessThanOrEqualTo(previous));
        expect(point.rate.isFinite, true);
        expect(point.gap * point.rate, lessThanOrEqualTo(0));
        previous = point.gap.abs();
      }
    }
    expect(() => study().at(-1), throwsFormatException);
    expect(() => study().atFraction(1.01), throwsFormatException);
    expect(() => study(rate: double.infinity), throwsFormatException);
  });

  test('strict grammar rejects unknown units, unbounded inputs and extra conditions', () {
    expect(
      ThermalStudy.parse('thermal: T₀=−20 °C, Ta=20 °C, k=5e-2 1/s, time=6e1 s')
          .initialTemperature,
      -20,
    );
    for (final text in [
      ThermalStudy.example.replaceFirst('°C', 'K'),
      ThermalStudy.example.replaceFirst('80', '-273'),
      ThermalStudy.example.replaceFirst('0.05', '0'),
      ThermalStudy.example.replaceFirst('1/s', 'W/K'),
      ThermalStudy.example.replaceFirst('60 s', '0 s'),
      '${ThermalStudy.example}, extra heat source',
      'Thermal: 50 degrees',
    ]) {
      expect(
        () => ThermalStudy.parse(text),
        throwsFormatException,
        reason: text,
      );
    }
    expect(
      VisualizationCatalog.find(
        'thermal',
        VisualSubject.physics,
      ).map((e) => e.id),
      containsAll(['thermal-cooling', 'thermal-heating']),
    );
  });

  test('thermal snapshot and comparison preserve exact state without trusting outputs', () {
    final a = saved(), b = ExperimentSnapshot.decode(a.encode());
    expect(b.encode(), a.encode());
    expect(
      b.thermal!.atFraction(b.fraction!).temperature,
      closeTo(20 + 80 / math.e, 1e-12),
    );
    final data = jsonDecode(a.encode()) as Map<String, dynamic>;
    for (final change in [
      {'source': 'unrecognized'},
      {'initialTemperature': '-273.0'},
      {'ambientTemperature': 'NaN'},
      {'rateConstant': '0.050'},
      {'fraction': '2.0'},
      {'temperature': 100},
      {'duration': '0.0'},
      {'version': 2},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...data, ...change})),
        throwsFormatException,
      );
    }
    final first = SavedStudyEntry.fromPin(pin('a', saved(initial: 20))),
        second = SavedStudyEntry.fromPin(pin('b', a));
    final comparison = SavedStudyComparison.compare(first, second);
    expect(comparison.comparable, true);
    expect(
      comparison.rows.singleWhere((r) => r.a.key == 'temperature').delta,
      closeTo(80 / math.e, 1e-12),
    );
    expect(
      comparison.rows.singleWhere((r) => r.a.key == 'remaining').delta,
      isNull,
    );
    final report = StudyReport.fromComparison(comparison);
    expect(report.evidence, contains('Saved initial temperature: 100.0 °C'));
    expect(report.evidence, contains('not measured data'));
    expect(
      report.evidence,
      contains('Remaining initial gap fraction: A unavailable'),
    );
  });

  test(
    'real SQLite owner scope, backup recovery, search and reports',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('thermal', 'Physics notebook', 'alice'));
      await repo.saveExperimentPin('thermal', 'alice', saved());
      expect(await repo.listFormulaPins('thermal', 'bob'), isEmpty);
      await expectLater(
        repo.saveExperimentPin('thermal', 'bob', saved()),
        throwsStateError,
      );
      final archive = await repo.archive.capture('alice');
      final corrupted = jsonDecode(utf8.decode(archive.bytes));
      final row = (corrupted['tables']['note_formula_pins'] as List).single;
      row['payload'] = jsonEncode({
        ...jsonDecode(row['payload']),
        'ambientTemperature': '-300.0',
      });
      expect(
        () => StudyArchive.parse(utf8.encode(jsonEncode(corrupted))),
        throwsFormatException,
      );
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final restored = (await repo.listFormulaPins(note.id, 'bob')).single;
      expect(restored.experimentSnapshot!.encode(), saved().encode());
      final result = await StudySearch(repo).run(
        '100.0 °C',
        'bob',
        current: () => true,
        kind: StudyMatchKind.visual,
      );
      expect(result!.matches.single.noteId, note.id);
      expect(
        StudyReport.fromPin(restored)!.evidence,
        contains('Computed object temperature:'),
      );
      expect(note.strokes.single.points.single.x, 15);
    },
  );

  testWidgets('invalid thermal input cannot fall through to formula parser', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        home: TextVisualizationScreen(
          initialText: ThermalStudy.example.replaceFirst('°C', 'K'),
        ),
      ),
    );
    expect(
      t
          .widget<FilledButton>(find.byKey(const ValueKey('visualize-submit')))
          .onPressed,
      isNull,
    );
    expect(find.textContaining('Use: Thermal:'), findsOneWidget);
  });

  testWidgets(
    'compact notebook opens, edits, animates, saves and reopens thermal state',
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
            initialText: ThermalStudy.example,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong callback'),
            saveExperiment: (v) async {
              if (++attempts == 1) throw StateError('disk full');
              pins.add(pin('thermal', v));
            },
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Finder key(String name) => find.byKey(ValueKey(name));
      await tap(find.text('New visualization'));
      await tap(key('visualize-submit'));
      expect(find.byType(ThermalStudyScreen), findsOneWidget);
      await t.enterText(key('thermal-initial'), '100');
      await t.enterText(key('thermal-duration'), '40');
      FocusManager.instance.primaryFocus?.unfocus();
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(key('thermal-half-gap'));
      expect(find.text('Object: 60.0 °C'), findsOneWidget);
      await tap(key('thermal-tau'));
      final slider = key('thermal-fraction');
      expect(t.widget<Slider>(slider).value, .5);
      final play = key('thermal-play');
      await reveal(t, play);
      await t.tap(play);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(t.widget<Slider>(slider).value, greaterThan(.5));
      await t.tap(play);
      await t.pumpAndSettle();
      await tap(key('thermal-tau'));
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
      await tap(find.text('Thermal relaxation experiment'));
      expect(
        t.widget<TextField>(key('thermal-initial')).controller!.text,
        '100.0',
      );
      expect(t.widget<Slider>(slider).value, .5);
      expect(find.text('Object: 49.4304 °C'), findsOneWidget);
      await reveal(t, key('thermal-plot'));
      expect(key('thermal-plot'), findsOneWidget);
      await reveal(t, key('thermal-rate'));
      await t.enterText(key('thermal-rate'), '-1');
      await t.pumpAndSettle();
      expect(key('thermal-invalid'), findsOneWidget);
      expect(key('thermal-plot'), findsNothing);
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(pins, hasLength(1));
      expect(t.takeException(), isNull);
    },
  );
}
