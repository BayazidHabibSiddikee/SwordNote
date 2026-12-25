import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/measurement_uncertainty.dart';
import 'package:swordnote/features/science_lab/measurement_uncertainty_screen.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/unit_conversion.dart';
import 'package:swordnote/features/science_lab/unit_conversion_screen.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/written_measurement_problem.dart';

import 'chemical_composition_screen_test.dart' show reveal;

typedef ConversionGold = ({
  String question,
  StudyUnit from,
  StudyUnit to,
  double value,
  double answer,
});
const conversions = <ConversionGold>[
  (
    question: 'Convert an absolute temperature of ১৮ °F to °C',
    from: StudyUnit.fahrenheit,
    to: StudyUnit.celsius,
    value: 18,
    answer: -70 / 9,
  ),
  (
    question: 'A temperature rises by ১৮ °F. Express the rise in °C.',
    from: StudyUnit.deltaFahrenheit,
    to: StudyUnit.deltaCelsius,
    value: 18,
    answer: 10,
  ),
  (
    question: 'Convert a temperature change of −18 °F to °C',
    from: StudyUnit.deltaFahrenheit,
    to: StudyUnit.deltaCelsius,
    value: -18,
    answer: -10,
  ),
  (
    question: 'Convert an absolute temperature of 0 K to °C',
    from: StudyUnit.kelvin,
    to: StudyUnit.celsius,
    value: 0,
    answer: -273.15,
  ),
  (
    question: 'Convert 1 MΩ to Ω',
    from: StudyUnit.megaohm,
    to: StudyUnit.ohm,
    value: 1,
    answer: 1000000,
  ),
  (
    question: 'Convert 72 km/h to m/s',
    from: StudyUnit.kilometrePerHour,
    to: StudyUnit.metrePerSecond,
    value: 72,
    answer: 20,
  ),
  (
    question: 'Convert 3 cm^2 to m²',
    from: StudyUnit.squareCentimetre,
    to: StudyUnit.squareMetre,
    value: 3,
    answer: .0003,
  ),
  (
    question: 'Convert 2.7 g/cm³ to kg/m³',
    from: StudyUnit.gramPerCubicCentimetre,
    to: StudyUnit.kilogramPerCubicMetre,
    value: 2.7,
    answer: 2700,
  ),
  (
    question: 'Convert ২ kWh to J',
    from: StudyUnit.kilowattHour,
    to: StudyUnit.joule,
    value: 2,
    answer: 7200000,
  ),
];

const independent =
    'Add 1 m and 20 cm with independent standard uncertainties 0.02 m and 1 cm';
const correlated =
    'Subtract 5 m from 8 m with standard uncertainties 0.1 m and 0.1 m, correlation coefficient 1';
const blocked = [
  'Convert -1 K to °C',
  'Convert an absolute temperature of 18 Δ°F to °C',
  'Convert 18 °F to Δ°C',
  'Convert a temperature difference of 18 m to cm',
  'A temperature rises by -18 °F. Express the rise in °C.',
  'A temperature rises by 18 °F. Express the rise in °C assuming another change.',
  'Convert 1 mΩ to Ω',
  'Convert 1 MOHM to Ω',
  'Convert 3 cm to m²',
  'Convert 3 cm² to m³',
  'Convert 3 cm^২ to m²',
  'Convert 1 m to cm then add 2',
  'Convert 1 m to cm বাংলা',
  'Add 1 m and 20 cm with standard uncertainties 0.02 m and 1 cm',
  'Add 1 m and 20 cm with independent instrument tolerances 0.02 m and 1 cm',
  'Add 1 m and 20 cm with 95% expanded intervals 0.02 m and 1 cm',
  'Add 1 m and 20 cm with independent standard uncertainties 2 cm and 1 cm',
  'Add 1 m and 20 cm with standard uncertainties 0.02 m and 1 cm, correlation coefficient 2',
  'Add 1 m and 20 s with independent standard uncertainties 0.02 m and 1 s',
  'Add 18 °F and 20 °C with independent standard uncertainties 1 °F and 1 °C',
  'Divide 1 m by 0 m with independent standard uncertainties 0.02 m and 0 m',
  'Multiply 1 m by 2 m with independent standard uncertainties 0.5 m and 0.1 m',
];

Finder key(String k) => find.byKey(ValueKey(k));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test('independent conversion results bind measurement kind and case; no offset for differences', () {
    for (final c in conversions) {
      final p = WrittenMeasurementProblem.tryParse(c.question)!;
      expect(p.source, c.question);
      final u = p.conversion!;
      expect(u.from, c.from);
      expect(u.to, c.to);
      expect(u.value, c.value);
      expect(
        u.result,
        closeTo(c.answer, math.max(1e-10, c.answer.abs() * 1e-12)),
      );
    }
    // Existing explicit worksheet syntax and numeric edit input now read
    // Bangla digits without modifying unit symbols/exponents.
    expect(UnitConversion.parse('Convert: ৭২ km/h to m/s').result, 20);
    expect(UnitConversion.parseNumber('−১.২৫e২'), -125);
    expect(
      () => UnitConversion.parse('Convert: ৩ cm^২ to m²'),
      throwsFormatException,
    );
    expect(
      MeasurementUncertainty.parse(
        'Uncertainty: op=add, a=১ ± ০.০২ m, b=২০ ± ১ cm, rho=০',
      ).result,
      closeTo(1.2, 1e-12),
    );
  });

  test(
    'every compatible registry pair round trips and unlike groups are rejected',
    () {
      for (final a in StudyUnit.values) {
        for (final b in StudyUnit.values) {
          if (a.quantity != b.quantity) {
            expect(
              () => UnitConversion(value: 20, from: a, to: b),
              throwsFormatException,
            );
            continue;
          }
          final u = UnitConversion(value: 20, from: a, to: b);
          expect(
            u.swapped().result,
            closeTo(20, 1e-9),
            reason: '${a.symbol} → ${b.symbol}',
          );
        }
      }
    },
  );

  test('standard uncertainty explicitly supplied, operand order and correlation respected', () {
    final u = WrittenMeasurementProblem.tryParse(independent)!.uncertainty!;
    expect(u.result, closeTo(1.2, 1e-12));
    expect(u.combinedUncertainty, closeTo(math.sqrt(.0005), 1e-12));
    expect(u.rho, 0);
    expect(u.unitA, StudyUnit.metre);
    expect(u.unitB, StudyUnit.centimetre);
    final c = WrittenMeasurementProblem.tryParse(correlated)!.uncertainty!;
    expect(c.a, 8);
    expect(c.b, 5);
    expect(c.result, 3);
    expect(c.combinedUncertainty, 0);
    expect(c.rho, 1);
    final p = WrittenMeasurementProblem.tryParse(
      'Multiply 3 m by 4 m with independent standard uncertainties 0.1 m and 0.2 m',
    )!.uncertainty!;
    expect(p.result, 12);
    expect(p.combinedUncertainty, closeTo(math.sqrt(.52), 1e-12));
    for (final s in blocked) {
      expect(WrittenMeasurementProblem.tryParse(s), isNull, reason: s);
    }
    expect(
      recognizedCandidates('Heading\n$independent').single.text,
      independent,
    );
  });

  test('snapshot round trip preserves original source and rejects incompatible or unsupported source', () {
    for (final text in [
      ...conversions.map((c) => c.question),
      independent,
      correlated,
    ]) {
      final p = WrittenMeasurementProblem.tryParse(text)!;
      final s = p.conversion != null
          ? ExperimentSnapshot.units(source: text, study: p.conversion!)
          : ExperimentSnapshot.uncertainty(source: text, study: p.uncertainty!);
      final r = ExperimentSnapshot.decode(s.encode());
      expect(r.source, text);
      expect(r.encode(), s.encode());
      final entry = SavedStudyEntry.fromPin(
        SavedFormulaPin(
          id: 'p',
          payload: s.encode(),
          createdAt: DateTime.utc(2026),
        ),
      );
      expect(entry.available, true);
      expect(StudyReport.fromEntry(entry)!.evidence, contains(text));
      final map = jsonDecode(s.encode()) as Map<String, dynamic>;
      map['source'] = blocked[0];
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      map['source'] = p.conversion != null
          ? independent
          : conversions[0].question;
      expect(
        () => ExperimentSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
    }
  });

  for (final c in [
    conversions[0],
    conversions[1],
    conversions[4],
    conversions[5],
  ]) {
    testWidgets('review units and save actual conversion: ${c.question}', (
      t,
    ) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <ExperimentSnapshot>[];
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: TextVisualizationScreen(
            initialText: c.question,
            onSaveExperiment: (s) async {
              pins.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(key('visualize-submit')).onPressed, isNull);
      await reveal(t, key('written-measurement-request'));
      expect(
        t.widget<SelectableText>(key('written-measurement-request')).data,
        contains(c.from.symbol),
      );
      await tap(t, key('open-written-measurement-worksheet'));
      expect(find.byType(UnitConversionScreen), findsOneWidget);
      await reveal(t, key('original-measurement-question'));
      expect(
        t.widget<SelectableText>(key('original-measurement-question')).data,
        c.question,
      );
      await tap(t, key('save-experiment-study'));
      final r = ExperimentSnapshot.decode(pins.single.encode());
      expect(r.source, c.question);
      expect(r.units!.quantity, c.from.quantity);
      expect(r.units!.result, closeTo(c.answer, 1e-9));
      expect(r.units!.value, c.value);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        c.question,
      );
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'actual uncertainty calculation, edits and reset preserve explicit original standard inputs',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <ExperimentSnapshot>[];
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: independent,
            onSaveExperiment: (s) async {
              pins.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-written-measurement-worksheet'));
      expect(find.byType(MeasurementUncertaintyScreen), findsOneWidget);
      await reveal(t, key('uncertainty-result'));
      expect(
        t.widget<SelectableText>(key('uncertainty-result')).data,
        contains('1.2 ± 0.02236068 m'),
      );
      await tap(t, key('save-experiment-study'));
      expect(pins.single.source, independent);
      await reveal(t, key('uncertainty-a'));
      await t.enterText(key('uncertainty-a'), '২');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(t, key('save-experiment-study'));
      expect(pins.last.uncertainty!.result, closeTo(2.2, 1e-12));
      await tap(t, find.text('Reset original'));
      await tap(t, key('save-experiment-study'));
      expect(pins.last.uncertainty!.result, closeTo(1.2, 1e-12));
      expect(pins.last.source, independent);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'saved measurement reopens edited values; Reset original restores written question',
    (t) async {
      final p = WrittenMeasurementProblem.tryParse(conversions[1].question)!;
      final snapshot = ExperimentSnapshot.units(
        source: p.source,
        study: UnitConversion(
          value: 36,
          from: StudyUnit.deltaFahrenheit,
          to: StudyUnit.deltaCelsius,
        ),
      );
      final pins = [
        SavedFormulaPin(
          id: 'p',
          payload: snapshot.encode(),
          createdAt: DateTime.utc(2026),
        ),
      ];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Physics notes',
            load: () async => List.of(pins),
            save: (_) async {},
            saveVector: (_) async {},
            saveChemistry: (_) async {},
            saveExperiment: (s) async {
              pins.add(
                SavedFormulaPin(
                  id: 'p2',
                  payload: s.encode(),
                  createdAt: DateTime.utc(2026),
                ),
              );
            },
            remove: (_) async {},
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(
        t,
        find.descendant(
          of: key('saved-study-p'),
          matching: find.byType(ListTile),
        ),
      );
      await reveal(t, key('unit-result'));
      expect(t.widget<SelectableText>(key('unit-result')).data, '20.0 Δ°C');
      await tap(t, find.text('Reset original'));
      await reveal(t, key('unit-result'));
      expect(t.widget<SelectableText>(key('unit-result')).data, '10.0 Δ°C');
      await tap(t, key('save-experiment-study'));
      expect(ExperimentSnapshot.decode(pins.last.payload).source, p.source);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'invalid written quantity and uncertainty clears preview and cannot open stale model',
    (t) async {
      await t.pumpWidget(
        MaterialApp(home: TextVisualizationScreen(initialText: independent)),
      );
      await t.pumpAndSettle();
      expect(key('written-measurement-preview'), findsOneWidget);
      final field = key('visualization-input');
      for (final s in blocked) {
        await reveal(t, field);
        await t.enterText(field, s);
        t.testTextInput.hide();
        await t.pumpAndSettle();
        expect(key('written-measurement-preview'), findsNothing, reason: s);
        expect(
          t.widget<FilledButton>(key('visualize-submit')).onPressed,
          isNull,
          reason: s,
        );
      }
      await t.enterText(field, conversions[1].question);
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(t, key('open-written-measurement-worksheet'));
      await reveal(t, key('unit-result'));
      expect(t.widget<SelectableText>(key('unit-result')).data, '10.0 Δ°C');
      expect(t.takeException(), isNull);
    },
  );
}
