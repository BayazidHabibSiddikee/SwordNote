import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/bangla_numerals.dart';
import 'package:swordnote/features/science_lab/arithmetic_study.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/fraction_study.dart';
import 'package:swordnote/features/science_lab/fraction_study_screen.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/geometry_study.dart';
import 'package:swordnote/features/science_lab/numeracy_study.dart';
import 'package:swordnote/features/science_lab/numeracy_study_screen.dart';
import 'package:swordnote/features/science_lab/recognized_candidates.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/visualization_request.dart';
import 'package:swordnote/features/study/examples/curriculum_examples.dart';

import 'chemical_composition_screen_test.dart' show reveal;

void main() {
  test('narrow digit mapping preserves every other character', () {
    const source = ' ০১২৩৪৫৬৭৮৯ −০.৫ × x² + H₂O ½ π বাংলা ١２ ';
    const expected = ' 0123456789 −0.5 × x² + H₂O ½ π বাংলা ١２ ';
    expect(normalizeBanglaNumerals(source), expected);
    expect(normalizeBanglaNumerals(expected), expected);
    expect(source, contains('−০.৫'));
  });

  test(
    'fraction and whole-number arithmetic preserve exact values and validation',
    () {
      expect(FractionStudy.looksLikeRequest('১/৩ + ১/৪'), true);
      expect(FractionStudy.parse('১/৩ + ১/৪').result!.reduced.text, '7/12');
      expect(
        FractionStudy.parse('Fraction: ৫/৬ − ১/৩').result!.reduced.text,
        '1/2',
      );
      expect(ArithmeticStudy.parse('৮ + ৪ = ১২').result, 12);
      expect(ArithmeticStudy.parse('২৭ ÷ ৩').result, 9);
      expect(ArithmeticStudy.parseNumber('১০০'), 100);
      for (final input in [
        '১/০',
        '৩/২',
        '১/৩ − ১/২',
        '১/২ + ১/৩ + ১/৪',
        '১/৩ + ১/৪ বাংলা',
      ]) {
        expect(
          () => FractionStudy.parse(input),
          throwsFormatException,
          reason: input,
        );
      }
      for (final input in ['৮ + ৪ = ১৩', '২৭ ÷ ০', '২ ৭ + ৩']) {
        expect(
          () => ArithmeticStudy.parse(input),
          throwsFormatException,
          reason: input,
        );
      }
    },
  );

  test(
    'decimal assertions use exact comparison, not inferred or reversed claims',
    () {
      expect(NumeracyStudy.parse('০.৬ > ০.৫৮').equation, '0.6 > 0.58');
      expect(NumeracyStudy.parse('০.৫ = ০.৫০').equation, '0.5 = 0.50');
      expect(NumeracyStudy.parse('Decimal: ০.০৫ < ০.৫').relation, '<');
      expect(NumeracyStudy.parse('২.৫ × ৩.২').result!.text, '8');
      expect(NumeracyStudy.parse('১৫% of ৮০').result!.text, '12');
      final ratio = NumeracyStudy.parse('Ratio: ৩:২, total=৩৫');
      expect(ratio.result!.text, '21');
      expect(ratio.secondResult!.text, '14');
      expect(GeometryStudy.parse('Geometry: rectangle ৭ cm by ৪ cm').area, 28);
      for (final input in [
        '০.৬ < ০.৫৮',
        '০.৫ = ০.০৫',
        '০.৬ > ০.৫৮ > ০.১',
        'Ratio: ০:২',
        'Decimal: ২.৫ × ৩.২ kg',
        'Decimal: compare −০.৫ and ০.৫',
      ]) {
        expect(
          () => NumeracyStudy.parse(input),
          throwsFormatException,
          reason: input,
        );
      }
    },
  );

  test('formula preserves powers, grouping, signed values and unknown-language boundaries', () {
    final parser = FormulaParser();
    final quadratic = parser.parse('y = ২x²').model!;
    expect(quadratic.equation, 'y = 2*x^2');
    expect(quadratic.evaluate({'x': 3}), 18);
    expect(quadratic.evaluate({'x': -.5}), .5);
    expect(parser.parse('y = −০.৫*x').model!.evaluate({'x': 2}), -1);
    expect(parser.parse('y = ২ / ½').model!.evaluate({'x': 1}), 4);
    final work = parser.parse('W = ০ × .৫ × m × v²').model!;
    expect(work.scene, FormulaScene.generic);
    expect(work.evaluate({'m': 2, 'v': 3}), 0);
    for (final invalid in [
      'y = ১/০',
      'y = ২ ৩*x',
      'y = ২½*x',
      'y = ২x² বাংলা',
      'y = ২x₂',
    ]) {
      expect(parser.parse(invalid).valid, false, reason: invalid);
    }
    final snapshot = FormulaSnapshot.capture(
      source: 'y = ২x²',
      model: quadratic,
      values: {'x': -.5},
      axis: 'x',
      domainMin: -2,
      domainMax: 2,
    );
    final reopen = FormulaSnapshot.decode(snapshot.encode());
    expect(reopen.source, 'y = ২x²');
    expect(reopen.model.evaluate(reopen.values), .5);
  });

  test('recognized lines and related curriculum examples retain exact source and operands', () {
    const raw = 'গতি ও বল\n১/৩ + ১/৪\n০.৬ > ০.৫৮\ny = ২x²\n৮ + ৪';
    final candidates = recognizedCandidates(raw);
    expect(candidates.map((c) => c.lineNumber), [2, 3, 4, 5]);
    expect(candidates.map((c) => c.text), [
      '১/৩ + ১/৪',
      '০.৬ > ০.৫৮',
      'y = ২x²',
      '৮ + ৪',
    ]);
    expect(CurriculumExamples.find('১/৩ + ১/৪').first.id, 'g5-fractions');
    expect(CurriculumExamples.find('০.৬ > ০.৫৮').first.id, 'g4-decimal');
    expect(CurriculumExamples.find('৮+৪').first.id, 'g1-add');
    expect(
      CurriculumExamples.find('১/৩ − ১/৪').map((e) => e.id),
      isNot(contains('g5-fractions')),
    );
    expect(CurriculumExamples.find('গতি ও বল'), isEmpty);
    expect(
      VisualizationParser()
          .parse('Projectile at 20 m/s at 30 degrees অতিরিক্ত')
          .request,
      isNull,
    );
  });

  test('saved original decimal and fraction text is not replaced by normalized copy', () {
    const fraction = '১/৩ + ১/৪';
    const decimal = '০.৬ > ০.৫৮';
    final f = ExperimentSnapshot.decode(
      ExperimentSnapshot.fractions(
        source: fraction,
        study: FractionStudy.parse(fraction),
      ).encode(),
    );
    final n = ExperimentSnapshot.decode(
      ExperimentSnapshot.numeracy(
        source: decimal,
        study: NumeracyStudy.parse(decimal),
      ).encode(),
    );
    expect(f.source, fraction);
    expect(f.fractions!.result!.reduced.text, '7/12');
    expect(n.source, decimal);
    expect(n.numeracy!.equation, '0.6 > 0.58');
  });

  testWidgets(
    'reviewed Bangla fraction opens actual worksheet, permits Bangla edits and saves exact source',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <ExperimentSnapshot>[];
      const fraction = '১/৩ + ১/৪';
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: 'গতি ও বল\n$fraction',
            onSaveExperiment: (s) async {
              pins.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final line = find.byKey(const ValueKey('recognized-line-2'));
      await reveal(t, line);
      await t.tap(line);
      await t.pumpAndSettle();
      // Selecting a line from nonempty text may require explicit replacement.
      if (find.text('Replace input').evaluate().isNotEmpty) {
        await t.tap(find.text('Replace input'));
        await t.pumpAndSettle();
      }
      final field = find.byKey(const ValueKey('visualization-input'));
      expect(t.widget<TextField>(field).controller!.text, fraction);
      final preview = find.byKey(const ValueKey('bangla-numeral-preview'));
      expect(
        t.widget<Text>(preview).data,
        'Bangla digit interpretation: 1/3 + 1/4',
      );
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      expect(find.byType(FractionStudyScreen), findsOneWidget);
      expect(find.text('1/3 + 1/4 = 7/12'), findsOneWidget);
      final d = find.byKey(const ValueKey('fraction-b-d'));
      await reveal(t, d);
      await t.enterText(d, '৬');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      expect(find.text('1/3 + 1/6 = 1/2'), findsOneWidget);
      final save = find.byKey(const ValueKey('save-experiment-study'));
      await t.tap(save);
      await t.pumpAndSettle();
      expect(pins.single.source, fraction);
      expect(
        ExperimentSnapshot.decode(pins.single.encode())
            .fractions!
            .result!
            .reduced
            .text,
        '1/2',
      );
      await t.enterText(d, '০');
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(save).onPressed, isNull);
    },
  );

  testWidgets(
    'false decimal comparison and zero denominator do not enable visualize',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: '০.৬ < ০.৫৮'),
        ),
      );
      final submit = find.byKey(const ValueKey('visualize-submit'));
      final field = find.byKey(const ValueKey('visualization-input'));
      expect(t.widget<FilledButton>(submit).onPressed, isNull);
      expect(
        find.textContaining('written comparison does not match'),
        findsOneWidget,
      );
      await t.enterText(field, '১/০');
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(submit).onPressed, isNull);
      await t.enterText(field, '০.৬ > ০.৫৮');
      FocusManager.instance.primaryFocus?.unfocus();
      t.testTextInput.hide();
      await t.pumpAndSettle();
      expect(t.widget<FilledButton>(submit).onPressed, isNotNull);
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      expect(find.byType(NumeracyStudyScreen), findsOneWidget);
      expect(
        t
            .widget<SelectableText>(
              find.byKey(const ValueKey('numeracy-result')),
            )
            .data,
        '0.6 > 0.58',
      );
    },
  );

  testWidgets(
    'Bangla algebra uses exponent and accepts a signed Bangla variable value',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      FormulaSnapshot? saved;
      await t.pumpWidget(
        MaterialApp(
          home: TextVisualizationScreen(
            initialText: 'y = ২x²',
            onSaveFormula: (s) async {
              saved = s;
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final submit = find.byKey(const ValueKey('visualize-submit'));
      await reveal(t, submit);
      await t.tap(submit);
      await t.pumpAndSettle();
      expect(find.byType(FormulaVisualizationScreen), findsOneWidget);
      final x = find.byKey(const ValueKey('formula-input-x'));
      await reveal(t, x);
      await t.enterText(x, '−০.৫');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      final readout = find.byKey(const ValueKey('formula-readout'));
      expect(t.widget<Text>(readout).data, '0.5');
      await t.tap(find.byTooltip('Save visualization to notebook'));
      await t.pumpAndSettle();
      expect(saved!.source, 'y = ২x²');
      expect(saved!.model.evaluate(saved!.values), .5);
    },
  );
}
