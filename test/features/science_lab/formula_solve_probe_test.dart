import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_solve_graph.dart';
import 'package:swordnote/features/science_lab/formula_solve_graph_view.dart';
import 'package:swordnote/features/science_lab/formula_solve_probe.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

Finder key(String k) => find.byKey(ValueKey(k));
Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> enter(WidgetTester t, String k, String value) async {
  await reveal(t, key(k));
  await t.enterText(key(k), value);
  FocusManager.instance.primaryFocus?.unfocus();
  t.testTextInput.hide();
  await t.pumpAndSettle();
}

FormulaSolveGraphPainter painted(WidgetTester t) =>
    t.widget<CustomPaint>(key('solve-graph-paint')).painter
        as FormulaSolveGraphPainter;

void main() {
  test(
    'verified very small roots can be probed without underflow or clamping',
    () {
      final m = FormulaParser()
          .parse('y=1000000000000000000000000000000*x')
          .model!;
      final g = FormulaSolveGraph.evaluate(
        model: m,
        axis: 'x',
        values: m.samples,
        target: 1e-60,
        lower: 0,
        upper: 1,
      );
      final root = g.result.solutions.single;
      expect(root.value, closeTo(1e-90, 1e-104));
      SolveProbe at(String input) => SolveProbe.evaluate(
        graph: g,
        model: m,
        axis: 'x',
        values: m.samples,
        input: input,
      );
      expect(at(root.value.toString()).verifiedRoot, isTrue);
      expect(at('1e-999').status, SolveProbeStatus.invalid);
      expect(at('1e999').status, SolveProbeStatus.invalid);
    },
  );
  test('probe calculates signed residual using actual fixed input and exact solver roots', () {
    final model = FormulaParser().parse('F=mg').model!;
    final values = {'m': 5.0, 'g': 8.0};
    final graph = FormulaSolveGraph.evaluate(
      model: model,
      axis: 'm',
      values: values,
      target: 40,
      lower: 1,
      upper: 10,
    );
    SolveProbe at(String input) => SolveProbe.evaluate(
      graph: graph,
      model: model,
      axis: 'm',
      values: values,
      input: input,
    );
    expect(at('৩').output, 24);
    expect(at('3').difference, -16);
    expect(at('3').verifiedRoot, isFalse);
    expect(at('5').difference, 0);
    expect(at('5').verifiedRoot, isTrue);
    expect(at('7').difference, 16);
    expect(at('11').status, SolveProbeStatus.invalid);
    expect(at('NaN').status, SolveProbeStatus.invalid);
    expect(values, {'m': 5.0, 'g': 8.0});
  });
  test('pole, clipped point and an unverified apparent coincidence are never root markers', () {
    final model = FormulaParser().parse('y=1/x').model!;
    final graph = FormulaSolveGraph.evaluate(
      model: model,
      axis: 'x',
      values: model.samples,
      target: 100,
      lower: -1,
      upper: 1,
    );
    SolveProbe at(String input) => SolveProbe.evaluate(
      graph: graph,
      model: model,
      axis: 'x',
      values: model.samples,
      input: input,
    );
    expect(at('0').status, SolveProbeStatus.undefined);
    expect(at('0').difference, isNull);
    expect(at('0').visibleIn(graph.plot), isFalse);
    expect(at('.01').verifiedRoot, isTrue);
    expect(at('.01').visibleIn(graph.plot), isFalse);
    expect(at('.5').output, 2);
    expect(at('.5').difference, -98);
    final identity = FormulaParser().parse('y=x/x').model!;
    final ig = FormulaSolveGraph.evaluate(
      model: identity,
      axis: 'x',
      values: identity.samples,
      target: 1,
      lower: -1,
      upper: 1,
    );
    final p = SolveProbe.evaluate(
      graph: ig,
      model: identity,
      axis: 'x',
      values: identity.samples,
      input: '.5',
    );
    expect(p.difference, 0);
    expect(p.verifiedRoot, isFalse);
  });
  testWidgets(
    'probe updates and marks evaluated point; selecting it never changes student solver inputs or save',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final saved = <ExperimentSnapshot>[];
      await t.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(1.2)),
            child: child!,
          ),
          home: TextVisualizationScreen(
            initialText: 'solve x²=4',
            onSaveExperiment: (s) async => saved.add(s),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-written-solver'));
      await enter(t, 'solve-probe-input', '3');
      await reveal(t, key('solve-probe-difference'));
      expect(
        t.widget<SelectableText>(key('solve-probe-output')).data,
        contains('9.0'),
      );
      expect(
        t.widget<SelectableText>(key('solve-probe-difference')).data,
        contains('5.0'),
      );
      await reveal(t, key('solve-graph-paint'));
      expect(painted(t).probe!.output, 9);
      await reveal(t, key('solve-probe-slider'));
      final sliderBounds = t.getRect(key('solve-probe-slider'));
      await t.tapAt(
        Offset(
          sliderBounds.left + sliderBounds.width * .25,
          sliderBounds.center.dy,
        ),
      );
      await t.pumpAndSettle();
      final moved = double.parse(
        t.widget<TextField>(key('solve-probe-input')).controller!.text,
      );
      expect(moved, isNot(3));
      await reveal(t, key('solve-graph-paint'));
      expect(painted(t).probe!.output, closeTo(moved * moved, 1e-10));

      await tap(t, key('solve-probe-root-0'));
      expect(
        t.widget<TextField>(key('solve-probe-input')).controller!.text,
        '-2.0',
      );
      expect(key('solve-probe-verified'), findsOneWidget);
      await tap(t, key('save-experiment-study'));
      expect(saved.single.solve!.target, 4);
      expect(saved.single.solve!.result.solutions.map((r) => r.value), [-2, 2]);
      expect(saved.single.solve!.formula.values['x'], 1);
      await enter(t, 'solve-target', '9');
      await reveal(t, key('solve-probe-difference'));
      expect(
        t.widget<SelectableText>(key('solve-probe-difference')).data,
        contains('-5.0'),
      );
      expect(key('solve-probe-verified'), findsNothing);
      await enter(t, 'solve-probe-input', 'bad');
      expect(key('solve-probe-difference'), findsNothing);
      await reveal(t, key('solve-graph-paint'));
      expect(painted(t).probe!.output, isNull);
      await tap(t, key('solve-probe-midpoint'));
      expect(
        t.widget<TextField>(key('solve-probe-input')).controller!.text,
        '0.0',
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets(
    'undefined reciprocal probe and clipped verified root are separately reported',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: TextVisualizationScreen(initialText: 'solve 1/x=100'),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-written-solver'));
      await enter(t, 'solve-lower', '-1');
      await enter(t, 'solve-upper', '1');
      await reveal(t, key('solve-probe-undefined'));
      expect(key('solve-probe-output'), findsNothing);
      await tap(t, key('solve-probe-root-0'));
      await reveal(t, key('solve-probe-hidden'));
      expect(key('solve-probe-verified'), findsOneWidget);
      await tap(t, key('solve-graph-fit'));
      await reveal(t, key('solve-graph-paint'));
      final p = painted(t);
      expect(p.probe!.visibleIn(p.graph.plot), isTrue);
      expect(p.probe!.verifiedRoot, isTrue);
      await enter(t, 'solve-upper', '.005');
      await reveal(t, key('solve-probe-input'));
      expect(
        double.parse(
          t.widget<TextField>(key('solve-probe-input')).controller!.text,
        ),
        closeTo(-.4975, 1e-12),
      );
      expect(key('solve-probe-verified'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );
}
