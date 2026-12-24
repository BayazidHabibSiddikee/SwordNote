import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/kinetics_study.dart';
import 'package:swordnote/features/science_lab/kinetics_study_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

KineticsStudy study(
  KineticsOrder order, {
  double initial = 2,
  double rate = .25,
  double duration = 8,
}) => KineticsStudy(
  order: order,
  initialConcentration: initial,
  rateConstant: rate,
  duration: duration,
);
ExperimentSnapshot saved() => ExperimentSnapshot.kinetics(
  source: KineticsStudy.example,
  study: study(KineticsOrder.second),
  fraction: .25,
);

void main() {
  test('zero order clamps at depletion, first and second order follow analytic half-lives', () {
    final zero = KineticsStudy.parse(KineticsStudy.zeroExample);
    expect(zero.halfLife, 2.5);
    expect(zero.depletionTime, 5);
    expect(zero.at(2.5).reactant, .5);
    expect(zero.at(2.5).rate, .2);
    expect(zero.at(5).reactant, 0);
    expect(zero.at(5).rate, 0);
    expect(zero.at(9).product, 1);
    expect(zero.at(9).rate, 0);
    final first = KineticsStudy.parse(KineticsStudy.example);
    expect(first.halfLife, closeTo(math.ln2 / .2, 1e-12));
    expect(first.at(first.halfLife).reactant, closeTo(.5, 1e-12));
    expect(
      study(KineticsOrder.first, initial: 1, rate: .2).halfLife,
      first.halfLife,
    );
    final second = study(KineticsOrder.second);
    expect(second.halfLife, 2);
    expect(second.at(2).reactant, 1);
    expect(second.at(2).product, 1);
    expect(second.at(2).rate, .25);
    expect(second.depletionTime, isNull);
    expect(study(KineticsOrder.second, initial: 1).halfLife, 4);
  });

  test(
    'curves conserve abstract species and keep bounded monotonic states',
    () {
      for (final order in KineticsOrder.values) {
        final s = study(order, initial: 10, rate: 10, duration: 10000);
        expect(s.at(0).reactant, 10);
        expect(s.at(0).product, 0);
        var old = 10.0;
        for (final t in s.plotTimes) {
          final p = s.at(t);
          expect(p.reactant, isNonNegative);
          expect(p.reactant, lessThanOrEqualTo(old));
          expect(p.product + p.reactant, closeTo(10, 1e-12));
          expect(p.rate.isFinite, true);
          expect(p.rate, isNonNegative);
          old = p.reactant;
        }
        expect(s.plotTimes.first, 0);
        expect(s.plotTimes.last, s.duration);
        expect(s.plotTimes.any((x) => x > 0 && x < s.duration / 160), true);
      }
    },
  );

  test('strict text units, range and interval validation', () {
    expect(
      KineticsStudy.parse(KineticsStudy.secondExample).order,
      KineticsOrder.second,
    );
    for (final text in [
      KineticsStudy.example.replaceFirst('order=1', 'order=2'),
      KineticsStudy.example.replaceFirst('1/s', 'mol/L/s'),
      KineticsStudy.example.replaceFirst('A0=1', 'A0=0'),
      KineticsStudy.example.replaceFirst('k=0.2', 'k=-1'),
      KineticsStudy.example.replaceFirst('time=20', 'time=10001'),
      KineticsStudy.example.replaceFirst('order=1', 'order=3'),
      'Kinetics: arbitrary reaction',
    ]) {
      expect(() => KineticsStudy.parse(text), throwsFormatException);
    }
    expect(
      () => study(KineticsOrder.first, rate: double.nan),
      throwsFormatException,
    );
    expect(() => study(KineticsOrder.first).at(9), throwsFormatException);
    expect(
      () => study(KineticsOrder.first).atFraction(-.1),
      throwsFormatException,
    );
  });

  test('saved kinetics exact values restore and corrupt results reject', () {
    final a = saved(), b = ExperimentSnapshot.decode(a.encode());
    expect(b.encode(), a.encode());
    expect(b.kinetics!.order, KineticsOrder.second);
    expect(b.kinetics!.atFraction(b.fraction!).reactant, 1);
    final data = jsonDecode(a.encode()) as Map<String, dynamic>;
    for (final change in [
      {'source': 'unrecognized'},
      {'order': 3},
      {'order': 1.0},
      {'rateConstant': 'NaN'},
      {'rateConstant': '0.250'},
      {'initialConcentration': '0.0'},
      {'duration': '0.0'},
      {'fraction': '1.1'},
      {'rate': 2},
      {'version': 2},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...data, ...change})),
        throwsFormatException,
      );
    }
    final report = StudyReport.fromPin(
      SavedFormulaPin(
        id: 'k',
        payload: b.encode(),
        createdAt: DateTime.utc(2026),
      ),
    )!;
    expect(report.evidence, contains('Saved reaction order: 2'));
    expect(
      report.evidence,
      contains('Calculated remaining A: 1.0 mol/L; product B: 1.0 mol/L'),
    );
    expect(report.evidence, contains('not measured data'));
  });

  test(
    'real SQLite owner scope, archive restoration, search and report',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('chem', 'Chemistry notebook', 'alice'));
      await repo.saveExperimentPin('chem', 'alice', saved());
      expect(await repo.listFormulaPins('chem', 'bob'), isEmpty);
      await expectLater(
        repo.saveExperimentPin('chem', 'bob', saved()),
        throwsStateError,
      );
      final archive = await repo.archive.capture('alice');
      final corrupted = jsonDecode(utf8.decode(archive.bytes));
      final row = (corrupted['tables']['note_formula_pins'] as List).single;
      row['payload'] = jsonEncode({...jsonDecode(row['payload']), 'order': 5});
      expect(
        () => StudyArchive.parse(utf8.encode(jsonEncode(corrupted))),
        throwsFormatException,
      );
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
      expect(pin.experimentSnapshot!.encode(), saved().encode());
      final search = await StudySearch(repo).run(
        'Second order',
        'bob',
        current: () => true,
        kind: StudyMatchKind.visual,
      );
      expect(search!.matches.single.noteId, note.id);
      expect(StudyReport.fromPin(pin)!.evidence, contains('Half-life: 2.0 s'));
      expect(note.strokes.single.points.single.x, 15);
    },
  );

  testWidgets('invalid units are rejected by actual composer', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: TextVisualizationScreen(
          initialText: KineticsStudy.example.replaceFirst('order=1', 'order=2'),
        ),
      ),
    );
    expect(
      t
          .widget<FilledButton>(find.byKey(const ValueKey('visualize-submit')))
          .onPressed,
      isNull,
    );
    expect(find.textContaining('requires k units'), findsOneWidget);
  });

  testWidgets(
    'compact notebook model changes order and values, plays, saves and reopens exact state',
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
            noteTitle: 'Chemistry',
            initialText: KineticsStudy.example,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('Wrong callback'),
            saveExperiment: (v) async {
              if (++attempts == 1) throw StateError('disk full');
              pins.add(
                SavedFormulaPin(
                  id: 'kinetics',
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
      expect(find.byType(KineticsStudyScreen), findsOneWidget);
      final order = find.byKey(const ValueKey('kinetics-order'));
      await tap(order);
      await t.tap(find.text('Second order').last);
      await t.pumpAndSettle();
      final a = find.byKey(const ValueKey('kinetics-initial')),
          k = find.byKey(const ValueKey('kinetics-rate')),
          duration = find.byKey(const ValueKey('kinetics-duration'));
      await t.enterText(a, '2');
      await t.enterText(k, '0.25');
      await t.enterText(duration, '8');
      FocusManager.instance.primaryFocus?.unfocus();
      t.testTextInput.hide();
      await t.pumpAndSettle();
      final f = find.byKey(const ValueKey('kinetics-fraction'));
      await reveal(t, f);
      t.widget<Slider>(f).onChanged!(.25);
      await t.pumpAndSettle();
      expect(find.text('[A]: 1.0 mol/L'), findsOneWidget);
      expect(find.text('[B]: 1.0 mol/L'), findsOneWidget);
      expect(find.text('Disappearance rate: 0.25 mol/L/s'), findsOneWidget);
      final play = find.byKey(const ValueKey('kinetics-play'));
      await reveal(t, play);
      await t.tap(play);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(t.widget<Slider>(f).value, greaterThan(.25));
      await t.tap(play);
      await t.pumpAndSettle();
      expect(find.text('Play'), findsOneWidget);
      t.widget<Slider>(f).onChanged!(.25);
      await t.pumpAndSettle();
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
      await tap(find.text('Reaction kinetics experiment'));
      expect(t.widget<TextField>(a).controller!.text, '2.0');
      expect(t.widget<TextField>(k).controller!.text, '0.25');
      expect(t.widget<TextField>(duration).controller!.text, '8.0');
      expect(t.widget<Slider>(f).value, .25);
      expect(find.text('[A]: 1.0 mol/L'), findsOneWidget);
      expect(find.text('Play'), findsOneWidget);
      await t.enterText(k, '-1');
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('kinetics-invalid')), findsOneWidget);
      expect(find.byKey(const ValueKey('kinetics-plot')), findsNothing);
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(pins, hasLength(1));
      expect(t.takeException(), isNull);
    },
  );
}
