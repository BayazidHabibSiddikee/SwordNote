import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/science_lab/unit_conversion.dart';
import 'package:swordnote/features/science_lab/unit_conversion_screen.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/saved_study_comparison.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/visualization_catalog.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import '../integration/learning_workspace_test.dart' show openHost, makeNote;
import 'chemical_composition_screen_test.dart' show reveal;

UnitConversion convert(String text) => UnitConversion.parse('Convert: $text');
ExperimentSnapshot saved({String text = '36 km/h to m/s'}) =>
    ExperimentSnapshot.units(
      source: UnitConversion.example,
      study: convert(text),
    );
SavedFormulaPin pin(String id, ExperimentSnapshot s) =>
    SavedFormulaPin(id: id, payload: s.encode(), createdAt: DateTime.utc(2026));
void main() {
  test('scale factors and explicit compound quantities', () {
    final examples = <String, double>{
      '72 km/h to m/s': 20,
      '250 cm to m': 2.5,
      '10000 cm² to m²': 1,
      '1000 mL to L': 1,
      '1 cm³ to mL': 1,
      '1000 mg to g': 1,
      '2 h to s': 7200,
      '1 atm to Pa': 101325,
      '1 kWh to J': 3600000,
      '1 g/cm³ to kg/m³': 1000,
      '2 mol/L to mmol/L': 2000,
      '3 mmol/L to mol/m³': 3,
      '5 kΩ to Ω': 5000,
      '1 µm to nm': 1000,
      '2 kN to N': 2000,
    };
    for (final e in examples.entries) {
      expect(
        convert(e.key).result,
        closeTo(e.value, e.value.abs() * 1e-12 + 1e-12),
        reason: e.key,
      );
    }
    expect(convert('-5 m to cm').result, -500);
    expect(convert('10000 cm^2 to m²').result, 1);
    expect(convert('1 uL to mL').result, closeTo(.001, 1e-14));
    expect(convert('1 kohm to Ω').result, 1000);
  });
  test('absolute temperature references and signed temperature differences are distinct', () {
    expect(convert('32 °F to °C').result, 0);
    expect(convert('212 °F to °C').result, 100);
    expect(convert('0 °C to °F').result, 32);
    expect(convert('100 °C to °F').result, 212);
    expect(convert('-40 °C to °F').result, -40);
    expect(convert('-273.15 °C to K').result, 0);
    expect(convert('-459.67 °F to K').result, 0);
    expect(convert('0 K to °C').result, -273.15);
    expect(convert('20 °C to K').result, closeTo(293.15, 1e-12));
    expect(convert('18 Δ°F to Δ°C').result, closeTo(10, 1e-12));
    expect(convert('-10 Δ°C to ΔK').result, -10);
    expect(convert('1 Δ°C to ΔK').result, 1);
    for (final bad in [
      '-273.1501 °C to K',
      '-459.671 °F to K',
      '-1 K to °C',
      '1 K to Δ°C',
      '1 Δ°F to °F',
    ]) {
      expect(() => convert(bad), throwsFormatException, reason: bad);
    }
  });
  test('all registered units round trip at a valid representative value', () {
    expect(
      StudyUnit.values.map((u) => u.symbol).toSet().length,
      StudyUnit.values.length,
    );
    for (final q in UnitQuantity.values) {
      expect(q.units.length, greaterThanOrEqualTo(2));
      for (final from in q.units) {
        for (final to in q.units) {
          final value = q == UnitQuantity.absoluteTemperature ? 100.0 : 2.5;
          final conversion = UnitConversion(value: value, from: from, to: to);
          expect(conversion.canonical.isFinite, true);
          expect(
            conversion.swapped().result,
            closeTo(value, 1e-9),
            reason: '${from.symbol} to ${to.symbol}',
          );
        }
      }
    }
    expect(convert('20 °C to °C').result, 20);
    expect(convert('1e60 km to nm').canSwap, false);
  });
  test('strict unit selection case, bounds, incompatible groups and recognized lines', () {
    for (final bad in [
      '1 m to kg',
      '1 m² to m',
      '1 Hz to s',
      '1 K to ΔK',
      '1 kwh to J',
      '1 M to cm',
      '1e-999 m to cm',
      '1e61 m to cm',
      'NaN m to cm',
      '1 m to cm extra',
      '1m to cm',
      '1 m/s² to m/s',
      '1 m to cm\nextra',
    ]) {
      expect(() => convert(bad), throwsFormatException, reason: bad);
    }
    expect(
      recognizedCandidates('Lab notes\n${UnitConversion.example}').single.text,
      UnitConversion.example,
    );
    expect(
      VisualizationCatalog.find(
        'temperature conversion',
        VisualSubject.measurement,
      ).map((e) => e.id),
      contains('unit-temperature'),
    );
  });
  test('strict snapshots, canonical comparisons and reproducible report', () {
    final a = saved(), b = ExperimentSnapshot.decode(a.encode());
    expect(a.encode(), b.encode());
    expect(b.units!.result, 10);
    final data = jsonDecode(a.encode()) as Map<String, dynamic>;
    for (final bad in [
      {'fromUnit': 'unknown'},
      {'toUnit': 'kilogram'},
      {'value': 'NaN'},
      {'value': '36.00'},
      {'result': 999},
      {'source': 'unrecognized'},
      {'version': 2},
    ]) {
      expect(
        () => ExperimentSnapshot.decode(jsonEncode({...data, ...bad})),
        throwsFormatException,
      );
    }
    final c = SavedStudyComparison.compare(
      SavedStudyEntry.fromPin(pin('a', a)),
      SavedStudyEntry.fromPin(pin('b', saved(text: '10 m/s to km/h'))),
    );
    expect(c.comparable, true);
    expect(c.rows.single.delta, closeTo(0, 1e-12));
    expect(c.rows.single.a.unit, 'm/s');
    final abs = SavedStudyEntry.fromPin(pin('abs', saved(text: '20 °C to K'))),
        gap = SavedStudyEntry.fromPin(pin('gap', saved(text: '20 Δ°C to ΔK')));
    expect(SavedStudyComparison.compare(abs, gap).comparable, false);
    final report = StudyReport.fromPin(pin('r', saved(text: '32 °F to °C')))!;
    expect(report.evidence, contains('Target = (32.0 − 32) × 5 ÷ 9'));
    expect(report.evidence, contains('Computed result: 0.0 °C'));
  });
  test(
    'real SQLite owner scope, archive recovery and search edited values',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('units', 'Lab notebook', 'alice'));
      await repo.saveExperimentPin('units', 'alice', saved());
      expect(await repo.listFormulaPins('units', 'bob'), isEmpty);
      await expectLater(
        repo.saveExperimentPin('units', 'bob', saved()),
        throwsStateError,
      );
      final archive = await repo.archive.capture('alice');
      final corrupt = jsonDecode(utf8.decode(archive.bytes));
      final row = (corrupt['tables']['note_formula_pins'] as List).single;
      row['payload'] = jsonEncode({
        ...jsonDecode(row['payload']),
        'toUnit': 'kelvin',
      });
      expect(
        () => StudyArchive.parse(utf8.encode(jsonEncode(corrupt))),
        throwsFormatException,
      );
      await repo.archive.restore(StudyArchive.parse(archive.bytes), 'bob');
      final note = (await repo.listNotesForUser('bob')).single;
      final restored = (await repo.listFormulaPins(note.id, 'bob')).single;
      expect(restored.experimentSnapshot!.encode(), saved().encode());
      expect(note.strokes.single.points.single.x, 15);
      final result = await StudySearch(repo).run(
        '36.0 km/h',
        'bob',
        current: () => true,
        kind: StudyMatchKind.visual,
      );
      expect(result!.matches.single.noteId, note.id);
    },
  );
  testWidgets(
    'incompatible unit input cannot fall through to other formula parsers',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'Convert: 1 m to kg'),
        ),
      );
      expect(
        t
            .widget<FilledButton>(
              find.byKey(const ValueKey('visualize-submit')),
            )
            .onPressed,
        isNull,
      );
      expect(find.textContaining('same quantity group'), findsOneWidget);
    },
  );
  testWidgets(
    'compact notebook edits, swaps, saves, reopens and rejects invalid absolute temperature',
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
            noteTitle: 'Lab',
            initialText: UnitConversion.example,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong callback'),
            saveExperiment: (s) async {
              if (++attempts == 1) throw StateError('disk full');
              pins.add(pin('units', s));
            },
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      Finder key(String k) => find.byKey(ValueKey(k));
      Future<void> tap(Finder f) async {
        await reveal(t, f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(find.text('New visualization'));
      await tap(key('visualize-submit'));
      expect(find.byType(UnitConversionScreen), findsOneWidget);
      await reveal(t, key('unit-result'));
      expect(t.widget<SelectableText>(key('unit-result')).data, '20.0 m/s');
      await reveal(t, key('unit-value'));
      await t.enterText(key('unit-value'), '36');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, key('unit-result'));
      expect(t.widget<SelectableText>(key('unit-result')).data, '10.0 m/s');
      await tap(key('unit-swap'));
      await reveal(t, key('unit-result'));
      expect(t.widget<SelectableText>(key('unit-result')).data, '36.0 km/h');
      await tap(key('unit-swap'));
      final save = key('save-experiment-study');
      await tap(save);
      expect(pins, isEmpty);
      await tap(save);
      expect(pins.single.experimentSnapshot!.encode(), saved().encode());
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(find.text('Unit conversion study'));
      expect(t.widget<TextField>(key('unit-value')).controller!.text, '36.0');
      await tap(key('unit-quantity'));
      await t.tap(find.text('Absolute temperature').last);
      await t.pumpAndSettle();
      expect(
        t.widget<DropdownButton<StudyUnit>>(key('unit-from')).value,
        StudyUnit.kelvin,
      );
      expect(
        t
            .widget<DropdownButton<StudyUnit>>(key('unit-to'))
            .items!
            .map((i) => i.value),
        [StudyUnit.kelvin, StudyUnit.celsius, StudyUnit.fahrenheit],
      );
      await reveal(t, key('unit-value'));
      await t.enterText(key('unit-value'), '-1');
      await t.pumpAndSettle();
      expect(key('unit-invalid'), findsOneWidget);
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      expect(pins, hasLength(1));
      expect(t.takeException(), isNull);
    },
  );
}
