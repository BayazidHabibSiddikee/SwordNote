import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/fraction_study_screen.dart';
import 'package:swordnote/features/science_lab/numeracy_study_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/study/examples/curriculum_examples.dart';

import '../science_lab/chemical_composition_screen_test.dart' show reveal;

enum _Route { fraction, numeracy, formula, blocked }

/// Synthetic reviewed writing, with independently specified outcomes. These
/// expectations are never computed by the production parser or the practice
/// prompt. The candidate text is simulated, not output from a native OCR model.
typedef _Case = ({
  String id,
  String reviewed,
  _Route route,
  String? readout,
  String? example,
  String? excludedExample,
  Map<String, String> values,
  FormulaScene? scene,
});

const _cases = <_Case>[
  (
    id: 'bangla-add',
    reviewed: '১/৩ + ১/৪',
    route: _Route.fraction,
    readout: '1/3 + 1/4 = 7/12',
    example: 'g5-fractions',
    excludedExample: null,
    values: {},
    scene: null,
  ),
  (
    id: 'bangla-subtract-not-add',
    reviewed: '১/৩ − ১/৪',
    route: _Route.fraction,
    readout: '1/3 − 1/4 = 1/12',
    example: null,
    excludedExample: 'g5-fractions',
    values: {},
    scene: null,
  ),
  (
    id: 'same-denominator',
    reviewed: '3/8 + 2/8',
    route: _Route.fraction,
    readout: '3/8 + 2/8 = 5/8',
    example: 'g4-fraction',
    excludedExample: 'g5-fractions',
    values: {},
    scene: null,
  ),
  // Equal numerical results do not make the problems interchangeable.
  (
    id: 'same-answer-subtraction',
    reviewed: '১/২ − ১/৪',
    route: _Route.fraction,
    readout: '1/2 − 1/4 = 1/4',
    example: null,
    excludedExample: 'g5-fractions',
    values: {},
    scene: null,
  ),
  (
    id: 'same-answer-addition',
    reviewed: '১/৮ + ১/৮',
    route: _Route.fraction,
    readout: '1/8 + 1/8 = 1/4',
    example: null,
    excludedExample: 'g5-fractions',
    values: {},
    scene: null,
  ),
  (
    id: 'decimal-compare',
    reviewed: '০.৬ > ০.৫৮',
    route: _Route.numeracy,
    readout: '0.6 > 0.58',
    example: 'g4-decimal',
    excludedExample: null,
    values: {},
    scene: null,
  ),
  (
    id: 'decimal-equivalence',
    reviewed: '০.৫ = ০.৫০',
    route: _Route.numeracy,
    readout: '0.5 = 0.50',
    example: null,
    excludedExample: null,
    values: {},
    scene: null,
  ),
  (
    id: 'percentage-of-whole',
    reviewed: '১৫% of ৮০',
    route: _Route.numeracy,
    readout: '15% of 80 = 12',
    example: 'g5-percent',
    excludedExample: null,
    values: {},
    scene: null,
  ),
  (
    id: 'percentage-change',
    reviewed: 'Percentage change: ৮০ to ১০০',
    route: _Route.numeracy,
    readout: '80 → 100: +25%',
    example: 'g11-econ',
    excludedExample: null,
    values: {},
    scene: null,
  ),
  (
    id: 'ratio-shares',
    reviewed: 'Ratio: ৮:১২',
    route: _Route.numeracy,
    readout: '8 : 12 — first 40%, second 60%',
    example: null,
    excludedExample: null,
    values: {},
    scene: null,
  ),
  (
    id: 'ratio-split',
    reviewed: 'Ratio: ৩:২, total=৩৫',
    route: _Route.numeracy,
    readout: '35 in 3 : 2 = 21 and 14',
    example: null,
    excludedExample: null,
    values: {},
    scene: null,
  ),
  (
    id: 'exponent',
    reviewed: 'y = ২x²',
    route: _Route.formula,
    readout: '18',
    example: null,
    excludedExample: null,
    values: {'x': '3'},
    scene: FormulaScene.generic,
  ),
  (
    id: 'weight',
    reviewed: 'F = mg',
    route: _Route.formula,
    readout: '40 N',
    example: 'g9-weight',
    excludedExample: null,
    values: {'m': '4', 'g': '10'},
    scene: FormulaScene.weight,
  ),
  (
    id: 'zero-coefficient',
    reviewed: 'W = ০ × .৫ × m × v²',
    route: _Route.formula,
    readout: '0',
    example: null,
    excludedExample: null,
    values: {'m': '2', 'v': '3'},
    scene: FormulaScene.generic,
  ),
  (
    id: 'zero-denominator',
    reviewed: '১/০',
    route: _Route.blocked,
    readout: null,
    example: null,
    excludedExample: 'g5-fractions',
    values: {},
    scene: null,
  ),
  (
    id: 'false-comparison',
    reviewed: '০.৬ < ০.৫৮',
    route: _Route.blocked,
    readout: null,
    example: null,
    excludedExample: 'g4-decimal',
    values: {},
    scene: null,
  ),
  (
    id: 'unsupported-prose',
    reviewed: 'গতি ও বল',
    route: _Route.blocked,
    readout: null,
    example: null,
    excludedExample: null,
    values: {},
    scene: null,
  ),
  (
    id: 'mixed-prose',
    reviewed: 'y = ২x² বাংলা',
    route: _Route.blocked,
    readout: null,
    example: null,
    excludedExample: null,
    values: {},
    scene: null,
  ),
];

Finder _key(String k) => find.byKey(ValueKey(k));

Future<void> _tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void _compact(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  for (final c in _cases) {
    testWidgets('reviewed classroom outcome: ${c.id}', (t) async {
      _compact(t);
      final experiments = <ExperimentSnapshot>[];
      final formulas = <FormulaSnapshot>[];
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: c.reviewed,
            onSaveExperiment: (s) async {
              experiments.add(s);
            },
            onSaveFormula: (s) async {
              formulas.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final submit = _key('visualize-submit');
      expect(
        t.widget<TextField>(_key('visualization-input')).controller!.text,
        c.reviewed,
      );
      final examples = CurriculumExamples.find(c.reviewed);
      if (c.example != null) {
        expect(
          examples.first.id,
          c.example,
          reason: 'worked example retrieval, separately from worksheet outcome',
        );
      }
      if (c.excludedExample != null) {
        expect(examples.map((e) => e.id), isNot(contains(c.excludedExample)));
      }
      if (c.route == _Route.blocked) {
        expect(t.widget<FilledButton>(submit).onPressed, isNull);
        expect(_key('calculation-validation-boundary'), findsNothing);
        expect(experiments, isEmpty);
        expect(formulas, isEmpty);
        return;
      }
      expect(t.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(_key('calculation-validation-boundary'), findsOneWidget);
      await _tap(t, submit);
      if (c.route == _Route.formula) {
        final screen = t.widget<FormulaVisualizationScreen>(
          find.byType(FormulaVisualizationScreen),
        );
        expect(screen.source, c.reviewed);
        expect(screen.model.scene, c.scene);
        for (final v in c.values.entries) {
          final field = _key('formula-input-${v.key}');
          await reveal(t, field);
          await t.enterText(field, v.value);
          t.testTextInput.hide();
          await t.pumpAndSettle();
        }
        expect(t.widget<Text>(_key('formula-readout')).data, c.readout);
        await _tap(t, find.byTooltip('Save visualization to notebook'));
        expect(
          FormulaSnapshot.decode(formulas.single.encode()).source,
          c.reviewed,
        );
        expect(experiments, isEmpty);
      } else {
        final fraction = c.route == _Route.fraction;
        expect(
          find.byType(fraction ? FractionStudyScreen : NumeracyStudyScreen),
          findsOneWidget,
        );
        expect(
          t
              .widget<SelectableText>(
                _key(fraction ? 'fraction-result' : 'numeracy-result'),
              )
              .data,
          c.readout,
        );
        await _tap(t, _key('save-experiment-study'));
        final saved = ExperimentSnapshot.decode(experiments.single.encode());
        expect(saved.source, c.reviewed);
        expect(
          fraction ? saved.fractions!.equation : saved.numeracy!.equation,
          c.readout,
        );
        expect(formulas, isEmpty);
      }
      expect(t.takeException(), isNull);
    });
  }

  testWidgets(
    'a plausible wrong recognition can calculate correctly for the wrong writing; explicit review changes the route result',
    (t) async {
      _compact(t);
      // The practice prompt was addition; independently reviewed writing was
      // subtraction. A mathematically valid first candidate is still wrong.
      const prompt = '১/৩ + ১/৪';
      const reviewed = '১/৩ − ১/৪';
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(
            initialText: prompt,
            recognitionAlternatives: [reviewed, '1/3 - 1/4'],
          ),
        ),
      );
      await t.pumpAndSettle();
      await _tap(t, _key('visualize-submit'));
      expect(
        t.widget<SelectableText>(_key('fraction-result')).data,
        '1/3 + 1/4 = 7/12',
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await _tap(t, _key('recognition-alternatives'));
      await _tap(t, _key('recognition-alternative-0'));
      await t.tap(find.text('Use alternative'));
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(_key('visualization-input')).controller!.text,
        reviewed,
      );
      await _tap(t, _key('open-curriculum-examples'));
      expect(
        t.widget<TextField>(_key('example-search')).controller!.text,
        reviewed,
      );
      expect(_key('example-g5-fractions'), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(_key('visualization-input')).controller!.text,
        reviewed,
      );
      await _tap(t, _key('visualize-submit'));
      expect(
        t.widget<SelectableText>(_key('fraction-result')).data,
        '1/3 − 1/4 = 1/12',
      );
      await t.pageBack();
      await t.pumpAndSettle();
      // Same math, different transcription: do not count this as exact OCR.
      final alternatives = _key('recognition-alternatives');
      if (_key('recognition-alternative-1').evaluate().isEmpty) {
        await _tap(t, alternatives);
      }
      await _tap(t, _key('recognition-alternative-1'));
      await t.tap(find.text('Use alternative'));
      await t.pumpAndSettle();
      final candidate = t
          .widget<TextField>(_key('visualization-input'))
          .controller!
          .text;
      expect(candidate, isNot(reviewed));
      await _tap(t, _key('visualize-submit'));
      expect(
        t.widget<SelectableText>(_key('fraction-result')).data,
        '1/3 − 1/4 = 1/12',
      );
      expect(t.takeException(), isNull);
    },
  );
}
