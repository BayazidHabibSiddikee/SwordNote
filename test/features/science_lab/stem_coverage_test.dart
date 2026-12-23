import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/stoichiometry.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/visualization_request.dart';

void main() {
  final parser = FormulaParser();
  test(
    'pressure, wave speed, period and chemical relationships have known units and values',
    () {
      final examples = <String, (double, String)>{
        'P=F/A': (40, 'Pa'),
        'v=fλ': (10, 'm/s'),
        'f=1/T': (2, 'Hz'),
        'c=n/V': (2, 'mol/L'),
        'n=m/M': (1, 'mol'),
        'm=nM': (36, 'g'),
      };
      for (final e in examples.entries) {
        final model = parser.parse(e.key).model!;
        expect(
          model.evaluate(model.samples),
          closeTo(e.value.$1, 1e-8),
          reason: e.key,
        );
        expect(model.unit, e.value.$2);
        expect(model.scene, isNot(FormulaScene.generic));
        final varying = model.variables.first;
        expect(model.plot(varying.symbol, model.samples), isNotNull);
        final pin = FormulaSnapshot.capture(
          source: e.key,
          model: model,
          values: model.samples,
          axis: varying.symbol,
          domainMin: varying.min,
          domainMax: varying.max,
        );
        expect(
          FormulaSnapshot.decode(pin.encode()).model.evaluate(model.samples),
          closeTo(e.value.$1, 1e-8),
        );
      }
      for (final e in {
        'P=F/A': 'A',
        'f=1/T': 'T',
        'c=n/V': 'V',
        'n=m/M': 'M',
      }.entries) {
        final m = parser.parse(e.key).model!;
        expect(m.evaluate({...m.samples, e.value: 0.0}), isNull);
      }
      final p = parser.parse('P=F/A').model!;
      expect(p.evaluate({'F': 100, 'A': 2}), 50);
      final c = parser.parse('c=n/V').model!;
      expect(c.evaluate({'n': 0.5, 'V': 1}), 0.5);
    },
  );

  test(
    'stoichiometric coefficients give theoretical product, limiting and excess',
    () {
      final calc = Stoichiometry(BalancedReaction.parse('N2 + 3H2 -> 2NH3'));
      final result = calc.calculate({'N2': 2, 'H2': 3});
      expect(result.extent, 1);
      expect(result.limiting, ['H2']);
      expect(result.remaining, {'N2': 1, 'H2': 0});
      expect(result.products, {'NH3': 2});
      final tied = calc.calculate({'N2': 1, 'H2': 3});
      expect(tied.limiting, ['N2', 'H2']);
      expect(tied.remaining.values, everyElement(0));
      final zero = calc.calculate({'N2': 0, 'H2': 3});
      expect(zero.products['NH3'], 0);
      expect(zero.remaining['H2'], 3);
    },
  );

  test(
    'stoichiometry rejects invalid inputs, unbalanced and duplicate-net equations',
    () {
      final calc = Stoichiometry(BalancedReaction.parse('2H2 + O2 -> 2H2O'));
      for (final values in <Map<String, double>>[
        {'H2': -1, 'O2': 1},
        {'H2': double.nan, 'O2': 1},
        {'H2': 1},
        {'H2': 1, 'O2': 1, 'N2': 3},
        {'H2': 10001, 'O2': 1},
      ]) {
        expect(() => calc.calculate(values), throwsFormatException);
      }
      expect(
        () => BalancedReaction.parse('H2 + O2 -> H2O'),
        throwsFormatException,
      );
      expect(
        () => Stoichiometry(BalancedReaction.parse('H2 + H2 + O2 -> 2H2O')),
        throwsFormatException,
      );
      expect(
        () =>
            Stoichiometry(BalancedReaction.parse('2H2 + O2 + N2 -> 2H2O + N2')),
        throwsFormatException,
      );
    },
  );

  testWidgets('typed reaction opens actual editable theoretical mole ratios', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        home: TextVisualizationScreen(initialText: '2H2 + O2 -> 2H2O'),
      ),
    );
    final submit = find.byKey(const ValueKey('visualize-submit'));
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Explore mole ratios'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore mole ratios'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('reactant-H2')), '5');
    await tester.enterText(find.byKey(const ValueKey('reactant-O2')), '2');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    expect(find.text('Limiting: O2'), findsOneWidget);
    expect(find.text('H2: 1 mol remaining'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('product-H2O')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('product-H2O'))).data,
      '4 mol',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('reactant-O2')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('reactant-O2')), '-1');
    await tester.pumpAndSettle();
    expect(find.text('Fix the reactant amounts to calculate.'), findsOneWidget);
    expect(find.byKey(const ValueKey('product-H2O')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'molar concentration renders chemistry, live result and numeric table',
    (tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'c = n/V'),
        ),
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('visualize-submit')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('visualize-submit')));
      await tester.pumpAndSettle();
      expect(find.text('CHEMISTRY / VALIDATED RELATIONSHIP'), findsOneWidget);
      expect(find.text('2 mol/L'), findsOneWidget);
      final volume = find.byKey(const ValueKey('formula-input-V'));
      await tester.scrollUntilVisible(
        volume,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(volume, '1');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      expect(find.text('0.5 mol/L'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Computed value table'),
        175,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Computed value table'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('n = 5 mol'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('c = 5 mol/L'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
