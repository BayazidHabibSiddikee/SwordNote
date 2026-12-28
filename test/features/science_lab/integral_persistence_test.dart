import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/integral_snapshot.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

ExperimentSnapshot study() {
  const source = 'F = m*g';
  final model = FormulaParser().parse(source).model!;
  final formula = FormulaSnapshot.capture(
    source: source,
    model: model,
    values: {'m': 5, 'g': 8},
    axis: 'm',
    domainMin: 1,
    domainMax: 10,
  );
  return ExperimentSnapshot.integral(
    study: IntegralStudySnapshot.capture(
      formula: formula,
      start: 5.125,
      end: 2.25,
      rectangles: 32,
    ),
  );
}

void main() {
  test('integral saves exact reversed bounds, fixed settings and recomputes without serialized output', () {
    final saved = study(), reopened = ExperimentSnapshot.decode(saved.encode());
    expect(reopened.encode(), saved.encode());
    final s = reopened.integral!;
    expect(s.formula.source, 'F = m*g');
    expect(s.formula.values, {'m': 5.0, 'g': 8.0});
    expect(s.formula.axis, 'm');
    expect(s.formula.domainMin, 1);
    expect(s.formula.domainMax, 10);
    expect(s.start, 5.125);
    expect(s.end, 2.25);
    expect(s.rectangles, 32);
    expect(s.estimate.signed, closeTo(-84.8125, 1e-10));
    expect(s.estimate.geometric, closeTo(84.8125, 1e-10));
    expect(s.unit, 'N·kg');
    final payload = jsonDecode(saved.encode()) as Map;
    expect(payload.keys.toSet(), {
      'version',
      'kind',
      'worksheet',
      'source',
      'formula',
      'start',
      'end',
      'rectangles',
    });
    final report = StudyReport.fromPin(
      SavedFormulaPin(
        id: 'integral',
        payload: saved.encode(),
        createdAt: DateTime.utc(2026),
      ),
    )!;
    expect(report.evidence, contains('Saved interval: 5.125 to 2.25'));
    expect(report.evidence, contains('Midpoint rectangles: 32'));
    expect(report.evidence, contains('Signed integral (numerical estimate):'));
    expect(report.evidence, contains('not a proof'));
  });

  test(
    'strict saved calculus validation rejects fabricated or incompatible data',
    () {
      final raw = jsonDecode(study().encode()) as Map<String, dynamic>;
      for (final change in [
        {'version': 1.0},
        {'worksheet': 'unknown'},
        {'source': 'F=ma'},
        {'start': 'NaN'},
        {'start': '5.1250'},
        {'start': 5.125},
        {'start': '2.25'},
        {'start': '11.0'},
        {'rectangles': 32.0},
        {'rectangles': 7},
        {'signed': 123},
        {'formula': '{}'},
      ]) {
        expect(
          () => ExperimentSnapshot.decode(jsonEncode({...raw, ...change})),
          throwsFormatException,
        );
      }
      final nested = jsonDecode(raw['formula']) as Map<String, dynamic>;
      for (final change in [
        {'version': 1.0},
        {'scene': 'generic'},
        {'source': 'F = mg'},
        {'result': 84},
        {'axis': 'q'},
        {
          'values': {'m': 5, 'g': -2},
        },
        {'domainMin': 3},
      ]) {
        expect(
          () => ExperimentSnapshot.decode(
            jsonEncode({
              ...raw,
              'formula': jsonEncode({...nested, ...change}),
            }),
          ),
          throwsFormatException,
        );
      }
      final reciprocal = FormulaParser().parse('y=1/x').model!;
      final formula = FormulaSnapshot.capture(
        source: 'y=1/x',
        model: reciprocal,
        values: reciprocal.samples,
        axis: 'x',
        domainMin: -2,
        domainMax: 2,
      );
      expect(
        () => IntegralStudySnapshot.capture(
          formula: formula,
          start: -1,
          end: 1,
          rectangles: 16,
        ),
        throwsFormatException,
      );
    },
  );

  test('local SQLite owner scope, archive restoration, search and report preserve integral inputs', () async {
    final repo = await openHost();
    await repo.save(makeNote('calculus', 'Calculus notebook', 'alice'));
    await repo.saveExperimentPin('calculus', 'alice', study());
    expect(await repo.listFormulaPins('calculus', 'bob'), isEmpty);
    await expectLater(
      repo.saveExperimentPin('calculus', 'bob', study()),
      throwsStateError,
    );
    final archive = await repo.archive.capture('alice');
    final corrupt = jsonDecode(utf8.decode(archive.bytes));
    final row = (corrupt['tables']['note_formula_pins'] as List).single;
    row['payload'] = jsonEncode({
      ...jsonDecode(row['payload']),
      'rectangles': 1,
    });
    expect(
      () => StudyArchive.parse(utf8.encode(jsonEncode(corrupt))),
      throwsFormatException,
    );
    await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
    final note = (await repo.listNotesForUser('bob')).single;
    final pin = (await repo.listFormulaPins(note.id, 'bob')).single;
    expect(pin.experimentSnapshot!.encode(), study().encode());
    final search = await StudySearch(repo).run(
      '5.125 to 2.25',
      'bob',
      current: () => true,
      kind: StudyMatchKind.visual,
    );
    expect(search!.matches.single.noteId, note.id);
    expect(note.strokes.single.points.single.x, 15);
    expect(
      StudyReport.fromPin(pin)!.evidence,
      contains('Geometric area (numerical estimate):'),
    );
    await repo.removeFormulaPin(note.id, 'bob', pin.id);
    expect(await repo.listFormulaPins(note.id, 'bob'), isEmpty);
    expect(
      (await repo.getById(note.id, ownerId: 'bob'))!.strokes,
      hasLength(1),
    );
  });

  testWidgets(
    'notebook library creates, retries and reopens exact integral bounds and rectangles',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      var attempts = 0;
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Calculus notebook',
            initialText: 'y = x²',
            load: () async => List.of(pins),
            save: (_) async => throw StateError('Wrong save path'),
            saveExperiment: (value) async {
              if (++attempts == 1) throw StateError('disk full');
              pins.add(
                SavedFormulaPin(
                  id: 'area',
                  payload: value.encode(),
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
      await tap(find.byKey(const ValueKey('explore-formula-integral')));
      final a = find.byKey(const ValueKey('integral-start')),
          b = find.byKey(const ValueKey('integral-end'));
      await t.enterText(a, '2.125');
      await t.enterText(b, '-0.5');
      FocusManager.instance.primaryFocus?.unfocus();
      t.testTextInput.hide();
      await t.pumpAndSettle();
      final chip = find.byKey(const ValueKey('integral-rectangles-32'));
      await tap(chip);
      final save = find.byKey(const ValueKey('save-experiment-study'));
      await tap(save);
      expect(pins, isEmpty);
      expect(
        find.text('Could not save experiment. Try again.'),
        findsOneWidget,
      );
      await tap(save);
      expect(pins, hasLength(1));
      final saved = pins.single.experimentSnapshot!.integral!;
      expect(saved.formula.source, 'y = x²');
      expect(saved.start, 2.125);
      expect(saved.end, -.5);
      expect(saved.rectangles, 32);
      for (var i = 0; i < 3; i++) {
        await t.pageBack();
        await t.pumpAndSettle();
      }
      await tap(find.text('Definite integral study'));
      expect(t.widget<TextField>(a).controller!.text, '2.125');
      expect(t.widget<TextField>(b).controller!.text, '-0.5');
      expect(t.widget<ChoiceChip>(chip).selected, true);
      final signed = t
          .widget<Text>(find.byKey(const ValueKey('integral-signed')))
          .data!;
      expect(signed, startsWith('≈ -'));
      await t.enterText(a, 'invalid');
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(pins, hasLength(1));
      expect(t.takeException(), isNull);
    },
  );
}
