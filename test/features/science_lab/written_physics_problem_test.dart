import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/written_physics_problem.dart';
import 'package:swordnote/features/science_lab/saved_study_index.dart';
import 'package:swordnote/features/science_lab/study_report.dart';

import 'chemical_composition_screen_test.dart' show reveal;

typedef Gold = ({
  String question,
  FormulaScene scene,
  Map<String, double> values,
  double answer,
  String readout,
});

const cases = <Gold>[
  (
    question: 'Calculate the weight of a mass of ৭ kg at gravitational acceleration ১০ m/s²',
    scene: FormulaScene.weight,
    values: {'m': 7, 'g': 10},
    answer: 70,
    readout: '70 N',
  ),
  (
    question: 'A 5 kg mass is in a region where gravitational acceleration is 9.8 m/s². Calculate its weight.',
    scene: FormulaScene.weight,
    values: {'m': 5, 'g': 9.8},
    answer: 49,
    readout: '49 N',
  ),
  (
    question: 'Calculate the net force on a 3 kg mass accelerating at 4 m/s^2.',
    scene: FormulaScene.force,
    values: {'m': 3, 'a': 4},
    answer: 12,
    readout: '12 N',
  ),
  (
    question: 'Calculate the kinetic energy of a 3 kg mass moving at 4 m/s.',
    scene: FormulaScene.kinetic,
    values: {'m': 3, 'v': 4},
    answer: 24,
    readout: '24 J',
  ),
  (
    question: 'Calculate the voltage across a 5 Ω resistor carrying 2 A.',
    scene: FormulaScene.circuit,
    values: {'R': 5, 'I': 2},
    answer: 10,
    readout: '10 V',
  ),
  (
    question: 'Calculate the voltage across a 4 ohm resistor carrying 3 A.',
    scene: FormulaScene.circuit,
    values: {'R': 4, 'I': 3},
    answer: 12,
    readout: '12 V',
  ),
];

const blocked = [
  'Calculate the weight of a mass of 7 kg',
  'Calculate the weight of a mass of 7 g at gravitational acceleration 10 m/s²',
  'Calculate the weight of a mass of 70 kg at gravitational acceleration 10 m/s²',
  'Calculate the weight of a mass of 7 kg at gravitational acceleration 0 m/s²',
  'Calculate the weight of a mass of 7 kg at gravitational acceleration 10 m/s',
  'Calculate the weight of a mass of 7 kg at gravitational acceleration 10 m/s² in a lift',
  'Calculate the net force on a 3 kg mass accelerating at 4 m/s.',
  'Calculate the net force on a 3 kg mass accelerating at 4 m/s² with another 5 N force',
  'Calculate the net force on a 3 kg mass accelerating at -4 m/s²',
  'Calculate the kinetic energy of a 3 kg mass moving at 4 km/h.',
  'Calculate the kinetic energy of a 3 kg mass moving at 40 m/s.',
  'Calculate the kinetic energy of a 3 kg mass moving at 4 m/s and spinning.',
  'Calculate the work on a 3 kg mass moving at 4 m/s.',
  'Calculate the voltage across a 5 kΩ resistor carrying 2 A.',
  'Calculate the voltage across a 5 Ω resistor carrying 2 mA.',
  'Calculate the voltage across a 5 Ω resistor carrying 2 a.',
  'Calculate the voltage across a 0 Ω resistor carrying 2 A.',
  'Calculate the voltage across a 5 Ω resistor carrying 2 A plus another resistor.',
  'Calculate the voltage across a 5 Ω resistor carrying 2 A বাংলা',
];

Finder key(String k) => find.byKey(ValueKey(k));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void compact(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  test('gold physics questions preserve exact source, model, named operands and independent answer', () {
    for (final c in cases) {
      final p = WrittenPhysicsProblem.tryParse(c.question)!;
      expect(p.source, c.question);
      expect(p.model.scene, c.scene);
      expect(p.values, c.values);
      expect(p.model.evaluate(p.values), closeTo(c.answer, 1e-9));
    }
    for (final s in blocked) {
      expect(WrittenPhysicsProblem.tryParse(s), isNull, reason: s);
    }
  });

  test('physical question can be restored with original source but independently edited values', () {
    for (final c in cases) {
      final p = WrittenPhysicsProblem.tryParse(c.question)!;
      final v = p.model.variables.firstWhere((v) => v.symbol == p.axis);
      final snap = FormulaSnapshot.capture(
        source: p.source,
        model: p.model,
        values: p.values,
        axis: p.axis,
        domainMin: v.min,
        domainMax: v.max,
      );
      final restored = FormulaSnapshot.decode(snap.encode());
      expect(restored.source, c.question);
      expect(restored.model.scene, c.scene);
      expect(restored.values, c.values);
      final entry = SavedStudyEntry.fromPin(
        SavedFormulaPin(
          id: 'p',
          payload: restored.encode(),
          createdAt: DateTime.utc(2026),
        ),
      );
      expect(entry.available, true);
      expect(StudyReport.fromEntry(entry)!.evidence, contains(c.question));
      final map = jsonDecode(snap.encode()) as Map<String, dynamic>;
      map['source'] = blocked[0];
      expect(
        () => FormulaSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
      map['source'] = c.scene == FormulaScene.weight
          ? cases[2].question
          : cases[0].question;
      expect(
        () => FormulaSnapshot.decode(jsonEncode(map)),
        throwsFormatException,
      );
    }
    expect(
      recognizedCandidates('Notes\n${cases[0].question}').single.text,
      cases[0].question,
    );
  });

  for (final c in [cases[0], cases[2], cases[3], cases[4]]) {
    testWidgets('explicit review of named SI values: ${c.scene}', (t) async {
      compact(t);
      final saved = <FormulaSnapshot>[];
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: c.question,
            onSaveFormula: (s) async {
              saved.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(key('visualize-submit')).onPressed, isNull);
      await reveal(t, key('written-physics-request'));
      final preview = t
          .widget<SelectableText>(key('written-physics-request'))
          .data!;
      for (final v in c.values.entries) {
        expect(preview, contains('${v.key} = ${v.value}'));
      }
      await tap(t, key('open-written-physics-worksheet'));
      expect(find.byType(FormulaVisualizationScreen), findsOneWidget);
      expect(t.widget<Text>(key('formula-readout')).data, c.readout);
      await tap(t, find.byTooltip('Save visualization to notebook'));
      final restored = FormulaSnapshot.decode(saved.single.encode());
      expect(restored.source, c.question);
      expect(restored.values, c.values);
      if (c.question == cases.first.question) {
        await reveal(t, key('original-physics-question'));
        expect(
          t.widget<SelectableText>(key('original-physics-question')).data,
          c.question,
        );
        await reveal(t, key('formula-input-m'));
        await t.enterText(key('formula-input-m'), '8');
        t.testTextInput.hide();
        await t.pumpAndSettle();
        expect(t.widget<Text>(key('formula-readout')).data, '80 N');
        await tap(t, find.byTooltip('Save visualization to notebook'));
        final edited = FormulaSnapshot.decode(saved.last.encode());
        expect(edited.source, c.question);
        expect(edited.values, {'m': 8.0, 'g': 10.0});
        await tap(t, find.text('Reset question values'));
        expect(t.widget<Text>(key('formula-readout')).data, '70 N');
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

  testWidgets('review and reset fit a narrow phone with larger text', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(1.3)),
          child: child!,
        ),
        home: TextVisualizationScreen(initialText: cases[0].question),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, key('open-written-physics-worksheet'));
    await reveal(t, find.text('Reset question values'));
    await tap(t, find.text('Reset question values'));
    expect(t.widget<Text>(key('formula-readout')).data, '70 N');
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'unrecognized units and extra conditions never enable either visualization path',
    (t) async {
      compact(t);
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(initialText: cases[0].question),
        ),
      );
      await t.pumpAndSettle();
      expect(key('written-physics-preview'), findsOneWidget);
      final field = key('visualization-input');
      for (final s in blocked) {
        await reveal(t, field);
        await t.enterText(field, s);
        t.testTextInput.hide();
        await t.pumpAndSettle();
        expect(key('written-physics-preview'), findsNothing, reason: s);
        expect(
          t.widget<FilledButton>(key('visualize-submit')).onPressed,
          isNull,
          reason: s,
        );
      }
      await t.enterText(field, cases[4].question);
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(t, key('open-written-physics-worksheet'));
      expect(t.widget<Text>(key('formula-readout')).data, '10 V');
      expect(t.takeException(), isNull);
    },
  );
}
