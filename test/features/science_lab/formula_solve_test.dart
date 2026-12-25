import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/formula_solve.dart';
import 'package:swordnote/features/science_lab/formula_solve_screen.dart';
import 'package:swordnote/features/science_lab/formula_visualization_screen.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

FormulaSolveResult solve(
  String formula,
  String axis,
  double target, {
  Map<String, double> values = const {},
  double? lo,
  double? hi,
}) {
  final m = FormulaParser().parse(formula).model!;
  final v = m.variables.firstWhere((v) => v.symbol == axis);
  return FormulaSolver.solve(
    model: m,
    axis: axis,
    values: {...m.samples, ...values},
    target: target,
    lower: lo ?? v.min,
    upper: hi ?? v.max,
  );
}

Finder key(String k) => find.byKey(ValueKey(k));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test('bounded roots cannot be manufactured by clamping', () {
    final outside = solve('y=x^2', 'x', 4, lo: 2.000000000000001, hi: 3);
    expect(
      outside.status,
      anyOf(FormulaSolveStatus.none, FormulaSolveStatus.uncertain),
    );
    expect(outside.solutions, isEmpty);
    final tiny = solve('y=x^2', 'x', 1e-40, lo: 0, hi: 1);
    expect(tiny.status, FormulaSolveStatus.unique);
    expect(tiny.solutions.single.value, closeTo(1e-20, 1e-35));
    for (final bounds in [(2.0, 3.0), (1.0, 2.0)]) {
      final exact = solve('y=x^2', 'x', 4, lo: bounds.$1, hi: bounds.$2);
      expect(exact.status, FormulaSolveStatus.unique);
      expect(exact.solutions.single.value, 2);
    }
    final rounded = solve('y=3*x', 'x', 1, lo: 1 / 3, hi: 1);
    expect(rounded.status, FormulaSolveStatus.uncertain);
    expect(rounded.solutions, isEmpty);
    final otherSide = solve('y=x^2', 'x', 4, lo: 1, hi: 1.999999999999999);
    expect(otherSide.solutions, isEmpty);
    expect(
      otherSide.status,
      anyOf(FormulaSolveStatus.none, FormulaSolveStatus.uncertain),
    );
  });

  test('physics inverses solve actual inputs and verify original output', () {
    final cases = [
      (
        formula: 'F=mg',
        axis: 'm',
        target: 98.1,
        values: {'g': 9.81},
        expected: 10.0,
      ),
      (
        formula: 'F=ma',
        axis: 'a',
        target: 12.0,
        values: {'m': 3.0},
        expected: 4.0,
      ),
      (
        formula: 'K=½mv²',
        axis: 'v',
        target: 24.0,
        values: {'m': 3.0},
        expected: 4.0,
      ),
      (
        formula: 'V=IR',
        axis: 'R',
        target: 10.0,
        values: {'I': 2.0},
        expected: 5.0,
      ),
      (
        formula: 'v=d/t',
        axis: 't',
        target: 6.0,
        values: {'d': 12.0},
        expected: 2.0,
      ),
      (
        formula: 'ρ=m/V',
        axis: 'V',
        target: 4.0,
        values: {'m': 8.0},
        expected: 2.0,
      ),
    ];
    for (final c in cases) {
      final s = solve(c.formula, c.axis, c.target, values: c.values);
      expect(s.status, FormulaSolveStatus.unique, reason: c.formula);
      expect(s.solutions.single.value, closeTo(c.expected, 1e-10));
      expect(s.solutions.single.output, closeTo(c.target, 1e-10));
    }
    expect(
      solve('F=ma', 'a', 12, values: {'m': -3}).status,
      FormulaSolveStatus.invalid,
    );
  });

  test('quadratic roots, repeated root, no roots, interval and identity are distinct', () {
    final two = solve('y=x^2', 'x', 4);
    expect(two.status, FormulaSolveStatus.multiple);
    expect(two.solutions.map((r) => r.value), [-2, 2]);
    final repeated = solve('y=(x-1)^2', 'x', 0);
    expect(repeated.status, FormulaSolveStatus.unique);
    expect(repeated.solutions.single.value, closeTo(1, 1e-12));
    final restricted = solve('y=x^2', 'x', 4, lo: 0, hi: 10);
    expect(restricted.status, FormulaSolveStatus.unique);
    expect(restricted.solutions.single.value, 2);
    expect(solve('y=x^2', 'x', -1).status, FormulaSolveStatus.none);
    expect(
      solve('y=x^2', 'x', 4, lo: 3, hi: 10).status,
      FormulaSolveStatus.none,
    );
    expect(
      solve('y=x^2', 'x', 4, lo: 5, hi: -5).status,
      FormulaSolveStatus.invalid,
    );
    expect(solve('y=3', 'x', 3).status, FormulaSolveStatus.identity);
    expect(solve('y=3', 'x', 4).status, FormulaSolveStatus.none);
    final linear = solve('y=3*x-1', 'x', 0);
    expect(linear.status, FormulaSolveStatus.unique);
    expect(linear.solutions.single.value, closeTo(1 / 3, 1e-12));
  });

  test('never report cross-multiplied poles, guesses for nonpolynomials, or numerical degeneracy', () {
    expect(solve('y=(x^2-1)/(x-1)', 'x', 2).status, FormulaSolveStatus.none);
    expect(solve('y=1/x', 'x', 0).status, FormulaSolveStatus.none);
    expect(solve('y=x/x', 'x', 1).status, FormulaSolveStatus.identity);
    expect(solve('y=tan(x)', 'x', 1).status, FormulaSolveStatus.unsupported);
    expect(solve('y=x^3', 'x', 8).status, FormulaSolveStatus.unsupported);
    expect(solve('y=sin(x)', 'x', 0).status, FormulaSolveStatus.unsupported);
    expect(solve('y=(x-1)^2', 'x', 1e-16).status, FormulaSolveStatus.uncertain);
    final tiny = solve('y=x^2', 'x', 1e-16);
    expect(tiny.status, FormulaSolveStatus.multiple);
    expect(tiny.solutions.first.value, closeTo(-1e-8, 1e-16));
    expect(tiny.solutions.last.value, closeTo(1e-8, 1e-16));
    final stable = solve('y=x^2+100000000*x+1', 'x', 0);
    expect(stable.status, FormulaSolveStatus.unique);
    expect(stable.solutions.single.value, closeTo(-1e-8, 1e-15));
  });

  testWidgets(
    'actual formula solver chooses unknown, uses student target, and applies only explicit root',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final saved = <FormulaSnapshot>[];
      await t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: TextVisualizationScreen(
            initialText: 'F=mg',
            onSaveFormula: (s) async {
              saved.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('visualize-submit'));
      await tap(t, key('solve-formula-input'));
      expect(find.byType(FormulaSolveScreen), findsOneWidget);
      await reveal(t, key('solve-target'));
      await t.enterText(key('solve-target'), '৯৮.১');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, key('solve-root-0'));
      expect(t.widget<SelectableText>(key('solve-root-0')).data, 'm ≈ 10.0 kg');
      expect(saved, isEmpty);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(t.widget<Text>(key('formula-readout')).data, '49.05 N');
      await tap(t, key('solve-formula-input'));
      await reveal(t, key('solve-target'));
      await t.enterText(key('solve-target'), '98.1');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(t, key('solve-use-0'));
      expect(find.byType(FormulaVisualizationScreen), findsOneWidget);
      expect(t.widget<Text>(key('formula-readout')).data, '98.1 N');
      await tap(t, find.byTooltip('Save visualization to notebook'));
      final r = FormulaSnapshot.decode(saved.single.encode());
      expect(r.source, 'F=mg');
      expect(r.values['m'], closeTo(10, 1e-12));
      expect(r.model.evaluate(r.values), closeTo(98.1, 1e-12));
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('choosing a different unknown keeps every other variable fixed', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      const MaterialApp(home: TextVisualizationScreen(initialText: 'F=mg')),
    );
    await t.pumpAndSettle();
    await tap(t, key('visualize-submit'));
    await tap(t, key('solve-formula-input'));
    await tap(t, key('solve-unknown'));
    await t.tap(find.text('g · Gravity m/s²').last);
    await t.pumpAndSettle();
    await reveal(t, key('solve-target'));
    await t.enterText(key('solve-target'), '50');
    t.testTextInput.hide();
    await t.pumpAndSettle();
    await reveal(t, key('solve-root-0'));
    expect(t.widget<SelectableText>(key('solve-root-0')).data, 'g ≈ 10.0 m/s²');
    await tap(t, key('solve-use-0'));
    await reveal(t, key('formula-input-g'));
    expect(
      double.parse(
        t.widget<TextField>(key('formula-input-g')).controller!.text,
      ),
      10,
    );
    expect(
      double.parse(
        t.widget<TextField>(key('formula-input-m')).controller!.text,
      ),
      5,
    );
    expect(t.widget<Text>(key('formula-readout')).data, '50 N');
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'multiple roots are selectable and invalid target clears stale candidates',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        const MaterialApp(home: TextVisualizationScreen(initialText: 'y=x^2')),
      );
      await t.pumpAndSettle();
      await tap(t, key('visualize-submit'));
      await tap(t, key('solve-formula-input'));
      await t.enterText(key('solve-target'), '4');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, key('solve-root-0'));
      expect(t.widget<SelectableText>(key('solve-root-0')).data, 'x ≈ -2.0');
      expect(key('solve-root-1'), findsOneWidget);
      await reveal(t, key('solve-target'));
      await t.enterText(key('solve-target'), '-1');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await reveal(t, key('solve-status'));
      expect(
        t.widget<Text>(key('solve-status')).data,
        contains('No admissible root'),
      );
      expect(key('solve-root-0'), findsNothing);
      await reveal(t, key('solve-target'));
      await t.enterText(key('solve-target'), '4');
      t.testTextInput.hide();
      await t.pumpAndSettle();
      await tap(t, key('solve-use-0'));
      await reveal(t, key('formula-input-x'));
      expect(
        double.parse(
          t.widget<TextField>(key('formula-input-x')).controller!.text,
        ),
        -2,
      );
      expect(t.widget<Text>(key('formula-readout')).data, '4');
      expect(t.takeException(), isNull);
    },
  );
}
