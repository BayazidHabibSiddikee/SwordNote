import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/chemical_composition_screen.dart';
import 'package:swordnote/features/science_lab/chemistry_snapshot.dart';
import 'package:swordnote/features/science_lab/concentration_study.dart';
import 'package:swordnote/features/science_lab/concentration_study_screen.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/written_chemistry_problem.dart';

import 'chemical_composition_screen_test.dart' show reveal;

typedef Gold = ({
  String question,
  String formula,
  double amount,
  AmountUnit unit,
  double? beforeL,
  double? afterL,
  double answer,
  String readout,
});

const cases = <Gold>[
  (
    question: 'How many moles are in ১৮.০১৫ g of H₂O?',
    formula: 'H2O',
    amount: 18.015,
    unit: AmountUnit.grams,
    beforeL: null,
    afterL: null,
    answer: 1,
    readout: '≈ 1.0 mol',
  ),
  (
    question: 'Calculate the mass in grams of 2 mol of NaCl.',
    formula: 'NaCl',
    amount: 2,
    unit: AmountUnit.moles,
    beforeL: null,
    afterL: null,
    answer: 116.88,
    readout: '≈ 116.88 g',
  ),
  (
    question: 'How many moles are in 58.933 g of Co?',
    formula: 'Co',
    amount: 58.933,
    unit: AmountUnit.grams,
    beforeL: null,
    afterL: null,
    answer: 1,
    readout: '≈ 1.0 mol',
  ),
  (
    question: 'How many moles are in 28.010 g of CO?',
    formula: 'CO',
    amount: 28.010,
    unit: AmountUnit.grams,
    beforeL: null,
    afterL: null,
    answer: 1,
    readout: '≈ 1.0 mol',
  ),
  (
    question: 'Calculate the molarity of ০.২৫ mol of NaCl in ৫০০ mL of total solution.',
    formula: 'NaCl',
    amount: .25,
    unit: AmountUnit.moles,
    beforeL: .5,
    afterL: .5,
    answer: .5,
    readout: 'Final ≈ 0.5 mol/L',
  ),
  (
    question: 'A solution contains 29.22 g of NaCl in 500 mL of total solution. What is its molarity?',
    formula: 'NaCl',
    amount: 29.22,
    unit: AmountUnit.grams,
    beforeL: .5,
    afterL: .5,
    answer: 1,
    readout: 'Final ≈ 1 mol/L',
  ),
  (
    question: 'What is the final molarity when 0.25 mol of NaCl in 500 mL of total solution is diluted to 1 L of total solution?',
    formula: 'NaCl',
    amount: .25,
    unit: AmountUnit.moles,
    beforeL: .5,
    afterL: 1,
    answer: .25,
    readout: 'Final ≈ 0.25 mol/L',
  ),
];

const blocked = [
  'How many moles are in 18 g of h2o?',
  'How many moles are in 18 g of H২O?',
  'How many moles are in 18 kg of H2O?',
  'How many moles are in 18 g of H2O and NaCl?',
  'How many moles are in 18 g of H2O if purity is 50%?',
  'How many moles are in -18 g of H2O?',
  'How many moles are in 18 g of CuSO4·5H2O?',
  'How many moles are in 18 g of Na+?',
  'Calculate the mass in grams of 2 mmol of NaCl.',
  'Calculate the molarity of 0.25 mol of NaCl in 500 mL of water.',
  'Calculate the molarity of 0.25 mol of NaCl in 500 ml of total solution.',
  'Calculate the molarity of 0.25 mol of NaCl in 0 L of total solution.',
  'Calculate the molarity of 0.25 mol of NaCl in 500 mL of total solution at unknown purity.',
  'Calculate the molarity of 0.25 mol of NaCl in 500 mL of total solution বাংলা',
  'Calculate the molarity of 0.25 mol of NaCl in 500 mL of total solution\nExtra clause',
  'What is the final molarity when 0.25 mol of NaCl in 500 mL of total solution is diluted to 250 mL of total solution?',
  'What is the final molarity when 0.25 mol of NaCl in 500 mL of total solution is diluted to 0.5 L of total solution?',
  'What is the final molarity when 0.25 mol of NaCl in 500 mL of total solution is diluted with 1 L of water?',
  'Calculate the concentration of 0.25 mol of NaCl',
  'Calculate the molarity of 0.25 mol of CaCO3 in 500 mL of total solution.',
];

ChemistrySnapshot snapshot(WrittenChemistryProblem p) => p.isConcentration
    ? ChemistrySnapshot.dilution(
        source: p.source,
        amount: p.amount,
        amountUnit: p.amountUnit,
        initialVolume: p.initialVolume!,
        initialUnit: p.initialUnit!,
        finalVolume: p.finalVolume!,
        finalUnit: p.finalUnit!,
      )
    : ChemistrySnapshot.composition(
        source: p.source,
        amount: p.amount,
        amountUnit: p.amountUnit,
      );

Finder key(String k) => find.byKey(ValueKey(k));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test('original question, case-sensitive formula, quantities, and independently known result', () {
    for (final c in cases) {
      final p = WrittenChemistryProblem.tryParse(c.question)!;
      expect(p.source, c.question);
      expect(p.composition.formula, c.formula);
      expect(p.amount, c.amount);
      expect(p.amountUnit, c.unit);
      final s = snapshot(p);
      if (p.isConcentration) {
        expect(s.concentration!.initialLitres, c.beforeL);
        expect(s.concentration!.finalLitres, c.afterL);
        expect(s.concentration!.finalMolarity, closeTo(c.answer, 1e-9));
      } else {
        expect(s.convertedAmount, closeTo(c.answer, 1e-9));
      }
    }
    expect(
      WrittenChemistryProblem.tryParse(cases[2].question)!.composition.counts,
      {'Co': 1},
    );
    expect(
      WrittenChemistryProblem.tryParse(cases[3].question)!.composition.counts,
      {'C': 1, 'O': 1},
    );
    for (final s in blocked) {
      expect(WrittenChemistryProblem.tryParse(s), isNull, reason: s);
    }
    expect(
      recognizedCandidates('Heading\n${cases.first.question}').single.text,
      cases.first.question,
    );
  });

  test('snapshot source must match formula and worksheet; edited values remain independent', () {
    for (final c in cases) {
      final s = snapshot(WrittenChemistryProblem.tryParse(c.question)!);
      final restored = ChemistrySnapshot.decode(s.encode());
      expect(restored.encode(), s.encode());
      expect(restored.source, c.question);
      final entry = SavedStudyEntry.fromPin(
        SavedFormulaPin(
          id: 'p',
          payload: s.encode(),
          createdAt: DateTime.utc(2026),
        ),
      );
      expect(entry.available, true);
      expect(StudyReport.fromEntry(entry)!.evidence, contains(c.question));
      final map = jsonDecode(s.encode()) as Map<String, dynamic>;
      map['source'] = blocked[0];
      expect(
        () => ChemistrySnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      map['source'] = s.isDilution ? cases[1].question : cases[4].question;
      expect(
        () => ChemistrySnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      map['source'] = c.question;
      map['formula'] = 'KCl';
      expect(
        () => ChemistrySnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
    }
  });

  for (final c in [cases[0], cases[1], cases[4], cases[5], cases[6]]) {
    testWidgets('review and actual chemistry worksheet: ${c.question}', (
      t,
    ) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <ChemistrySnapshot>[];
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: TextVisualizationScreen(
            initialText: c.question,
            onSaveChemistry: (s) async {
              pins.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(key('visualize-submit')).onPressed, isNull);
      await reveal(t, key('written-chemistry-request'));
      expect(
        t.widget<SelectableText>(key('written-chemistry-request')).data,
        contains(c.formula),
      );
      expect(pins, isEmpty);
      await tap(t, key('open-written-chemistry-worksheet'));
      expect(
        find.byType(
          c.beforeL == null
              ? ChemicalCompositionScreen
              : ConcentrationStudyScreen,
        ),
        findsOneWidget,
      );
      await reveal(t, key('original-chemistry-question'));
      expect(
        t.widget<SelectableText>(key('original-chemistry-question')).data,
        c.question,
      );
      final readout = key(
        c.beforeL == null ? 'composition-result' : 'concentration-final',
      );
      await reveal(t, readout);
      expect(t.widget<Text>(readout).data, c.readout);
      await tap(t, key('save-chemistry-study'));
      final restored = ChemistrySnapshot.decode(pins.single.encode());
      expect(restored.source, c.question);
      expect(restored.amount, c.amount);
      expect(restored.amountUnit, c.unit);
      if (c.beforeL != null) {
        expect(restored.concentration!.initialLitres, c.beforeL);
        expect(restored.concentration!.finalLitres, c.afterL);
      }
      if (c.question == cases[0].question) {
        await tap(t, key('composition-conversion'));
        await t.tap(find.text('Moles → grams').last);
        await t.pumpAndSettle();
        await reveal(t, key('composition-quantity'));
        await t.enterText(key('composition-quantity'), '2');
        t.testTextInput.hide();
        await t.pumpAndSettle();
        await tap(t, key('reset-written-chemistry-values'));
        await reveal(t, readout);
        expect(t.widget<Text>(readout).data, c.readout);
        await tap(t, key('save-chemistry-study'));
        expect(pins.last.amountUnit, AmountUnit.grams);
        expect(pins.last.amount, 18.015);
      }
      if (c.question == cases[6].question) {
        await reveal(t, key('concentration-after'));
        await t.enterText(key('concentration-after'), '2');
        t.testTextInput.hide();
        await t.pumpAndSettle();
        await tap(t, key('save-chemistry-study'));
        expect(pins.last.source, c.question);
        expect(pins.last.concentration!.finalMolarity, .125);
        await tap(t, key('concentration-before-unit'));
        await t.tap(find.text('L').last);
        await t.pumpAndSettle();
        await tap(t, key('reset-written-chemistry-values'));
        await reveal(t, readout);
        expect(t.widget<Text>(readout).data, c.readout);
        await tap(t, key('save-chemistry-study'));
        expect(pins.last.initialUnit, SolutionVolumeUnit.millilitres);
        expect(pins.last.initialVolume, 500);
        expect(pins.last.finalUnit, SolutionVolumeUnit.litres);
        expect(pins.last.finalVolume, 1);
      }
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
    'mismatched units, solvent volume, unsupported source and extra conditions clear preview',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(initialText: cases.first.question),
        ),
      );
      await t.pumpAndSettle();
      expect(key('written-chemistry-preview'), findsOneWidget);
      final field = key('visualization-input');
      for (final s in blocked) {
        await reveal(t, field);
        await t.enterText(field, s);
        t.testTextInput.hide();
        await t.pumpAndSettle();
        expect(key('written-chemistry-preview'), findsNothing, reason: s);
        expect(
          t.widget<FilledButton>(key('visualize-submit')).onPressed,
          isNull,
          reason: s,
        );
      }
      await t.enterText(field, cases[4].question);
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(t, key('open-written-chemistry-worksheet'));
      await reveal(t, key('concentration-final'));
      expect(t.widget<Text>(key('concentration-final')).data, cases[4].readout);
      expect(t.takeException(), isNull);
    },
  );
}
