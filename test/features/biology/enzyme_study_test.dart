import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/biology/enzyme_study.dart';
import 'package:swordnote/features/biology/enzyme_study_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import '../science_lab/chemical_composition_screen_test.dart' show reveal;

ExperimentSnapshot saved() => ExperimentSnapshot.enzyme(
  source: EnzymeStudy.example,
  study: EnzymeStudy(substrate: 6, km: 3, vmax: 12, range: 30),
);

void main() {
  test('Michaelis–Menten rate, 50% and 90% landmarks and local slope', () {
    final e = EnzymeStudy.parse(EnzymeStudy.example);
    expect(e.at(0).rate, 0);
    expect(e.at(0).slope, 4);
    expect(e.halfMaxSubstrate, 2);
    expect(e.at(e.km).rate, 4);
    expect(e.at(e.km).fractionOfMax, .5);
    expect(e.at(e.km).slope, 1);
    expect(e.ninetyPercentSubstrate, 18);
    expect(e.at(18).rate, closeTo(7.2, 1e-12));
    expect(e.at(18).fractionOfMax, closeTo(.9, 1e-12));
    expect(e.at(1000).rate, lessThan(e.vmax));
    final higher = EnzymeStudy(substrate: 2, km: 2, vmax: 16, range: 20);
    expect(higher.at(2).rate, 8);
    expect(higher.halfMaxSubstrate, e.halfMaxSubstrate);
  });

  test('curve is monotonic, concave down and includes early samples', () {
    final e = EnzymeStudy(substrate: 0, km: .01, vmax: 100, range: 1000);
    var previousRate = 0.0, previousSlope = double.infinity;
    for (final s in e.plotSubstrates) {
      final p = e.at(s);
      expect(p.rate.isFinite, true);
      expect(p.rate, greaterThanOrEqualTo(previousRate));
      expect(p.rate, lessThan(e.vmax));
      expect(p.slope, lessThanOrEqualTo(previousSlope));
      previousRate = p.rate;
      previousSlope = p.slope;
    }
    expect(e.plotSubstrates.first, 0);
    expect(e.plotSubstrates.last, 1000);
    expect(e.plotSubstrates, contains(e.km));
    expect(e.plotSubstrates, contains(e.ninetyPercentSubstrate));
    expect(e.plotSubstrates.any((s) => s > 0 && s < .001), true);
  });

  test('strict units, bounded parameters and substrate window reject invalid input', () {
    for (final input in [
      EnzymeStudy.example.replaceFirst('Vmax=8 mM/s', 'Vmax=8 mol/L'),
      EnzymeStudy.example.replaceFirst('Km=2', 'Km=0'),
      EnzymeStudy.example.replaceFirst('range=20', 'range=1'),
      EnzymeStudy.example.replaceFirst('S=2', 'S=-2'),
      EnzymeStudy.example.replaceFirst('Vmax=8', 'Vmax=101'),
      'Enzyme: unsupported statement',
    ]) {
      expect(() => EnzymeStudy.parse(input), throwsFormatException);
    }
    final e = EnzymeStudy.parse(EnzymeStudy.example);
    expect(() => e.at(-1), throwsFormatException);
    expect(() => e.at(double.nan), throwsFormatException);
    expect(() => e.at(1001), throwsFormatException);
    expect(
      () => EnzymeStudy(substrate: 2, km: double.infinity, vmax: 8, range: 20),
      throwsFormatException,
    );
  });

  test('saved enzyme preserves exact inputs, recomputes rate and rejects tampering', () {
    final a = saved(), b = ExperimentSnapshot.decode(a.encode());
    expect(b.encode(), a.encode());
    final e = b.enzyme!, s = e.at(e.substrate);
    expect(e.substrate, 6);
    expect(e.km, 3);
    expect(e.vmax, 12);
    expect(e.range, 30);
    expect(s.rate, 8);
    expect(s.slope, closeTo(4 / 9, 1e-10));
    final data = jsonDecode(a.encode()) as Map<String, dynamic>;
    for (final change in [
      {'source': 'unsupported'},
      {'km': '0.0'},
      {'substrate': '31.0'},
      {'vmax': 'NaN'},
      {'vmax': 12},
      {'range': '30.00'},
      {'rate': 8},
      {'version': 2},
      {'worksheet': 'bad'},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...data, ...change})),
        throwsFormatException,
      );
    }
    final report = StudyReport.fromPin(
      SavedFormulaPin(
        id: 'enz',
        payload: b.encode(),
        createdAt: DateTime.utc(2026),
      ),
    )!;
    expect(report.evidence, contains('Computed initial rate: 8.0 mM/s'));
    expect(report.evidence, contains('not binding occupancy'));
  });

  test(
    'real local storage, owner scope, archive restoration, search and report',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('biology', 'Biology notebook', 'alice'));
      await repo.saveExperimentPin('biology', 'alice', saved());
      expect(await repo.listFormulaPins('biology', 'bob'), isEmpty);
      await expectLater(
        repo.saveExperimentPin('biology', 'bob', saved()),
        throwsStateError,
      );
      final archive = await repo.archive.capture('alice');
      final corrupt = jsonDecode(utf8.decode(archive.bytes));
      final row = (corrupt['tables']['note_formula_pins'] as List).single;
      row['payload'] = jsonEncode({
        ...jsonDecode(row['payload']),
        'km': '-1.0',
      });
      expect(
        () => StudyArchive.parse(utf8.encode(jsonEncode(corrupt))),
        throwsFormatException,
      );
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
      expect(pin.experimentSnapshot!.encode(), saved().encode());
      final search = await StudySearch(repo).run(
        'Km = 3.0 mM',
        'bob',
        current: () => true,
        kind: StudyMatchKind.visual,
      );
      expect(search!.matches.single.noteId, note.id);
      expect(
        StudyReport.fromPin(pin)!.evidence,
        contains('Computed initial rate: 8.0 mM/s'),
      );
      expect(note.strokes.single.points.single.x, 15);
    },
  );

  testWidgets('wrong units rejected by actual composer', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: TextVisualizationScreen(
          initialText: EnzymeStudy.example.replaceFirst('mM/s', 'g/s'),
        ),
      ),
    );
    expect(
      t
          .widget<FilledButton>(find.byKey(const ValueKey('visualize-submit')))
          .onPressed,
      isNull,
    );
    expect(find.textContaining('Use: Enzyme:'), findsOneWidget);
  });

  testWidgets(
    'notebook composer edits enzyme parameters, checks landmarks, saves and reopens exact values',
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
            noteTitle: 'Biology',
            initialText: EnzymeStudy.example,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('Wrong callback'),
            saveExperiment: (v) async {
              if (++attempts == 1) throw StateError('disk full');
              pins.add(
                SavedFormulaPin(
                  id: 'enzyme',
                  payload: v.encode(),
                  createdAt: DateTime.utc(2026),
                ),
              );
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

      await tap(find.text('New visualization'));
      await tap(find.byKey(const ValueKey('visualize-submit')));
      expect(find.byType(EnzymeStudyScreen), findsOneWidget);
      final s = find.byKey(const ValueKey('enzyme-substrate')),
          km = find.byKey(const ValueKey('enzyme-km')),
          v = find.byKey(const ValueKey('enzyme-vmax')),
          range = find.byKey(const ValueKey('enzyme-range'));
      await t.enterText(s, '6');
      await t.enterText(km, '3');
      await t.enterText(v, '12');
      await t.enterText(range, '12');
      FocusManager.instance.primaryFocus?.unfocus();
      t.testTextInput.hide();
      await t.pumpAndSettle();
      expect(find.text('Initial rate: 8.0 mM/s'), findsOneWidget);
      final ninety = find.widgetWithText(OutlinedButton, 'At 90% of Vmax');
      expect(t.widget<OutlinedButton>(ninety).onPressed, isNull);
      await tap(find.text('At Km'));
      expect(find.text('Initial rate: 6.0 mM/s'), findsOneWidget);
      await reveal(t, range);
      await t.enterText(range, '30');
      FocusManager.instance.primaryFocus?.unfocus();
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(ninety);
      expect(find.text('90.0% of Vmax'), findsOneWidget);
      final slider = find.byKey(const ValueKey('enzyme-slider'));
      t.widget<Slider>(slider).onChanged!(6);
      await t.pumpAndSettle();
      expect(find.text('Initial rate: 8.0 mM/s'), findsOneWidget);
      final save = find.byKey(const ValueKey('save-experiment-study'));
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
      await tap(find.text('Enzyme saturation experiment'));
      expect(t.widget<TextField>(s).controller!.text, '6.0');
      expect(t.widget<TextField>(km).controller!.text, '3.0');
      expect(t.widget<TextField>(v).controller!.text, '12.0');
      expect(t.widget<TextField>(range).controller!.text, '30.0');
      expect(find.text('Initial rate: 8.0 mM/s'), findsOneWidget);
      await t.enterText(range, '1');
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('enzyme-invalid')), findsOneWidget);
      expect(find.byKey(const ValueKey('enzyme-plot')), findsNothing);
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(t.takeException(), isNull);
    },
  );
}
