import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_balance_graph.dart';
import 'package:swordnote/features/science_lab/formula_balance_graph_view.dart';
import 'package:swordnote/features/science_lab/formula_solve.dart';
import 'package:swordnote/features/science_lab/formula_solve_graph.dart';
import 'package:swordnote/features/science_lab/formula_solve_graph_view.dart';
import 'package:swordnote/features/science_lab/written_solve_problem.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';

import 'chemical_composition_screen_test.dart' show reveal;

FormulaBalanceGraph graph(
  String input, {
  double lower = -10,
  double upper = 10,
}) {
  final q = WrittenSolveProblem.tryParse(input)!;
  final solver = FormulaSolveGraph.evaluate(
    model: q.model,
    axis: q.unknown,
    values: q.values,
    target: q.target,
    lower: lower,
    upper: upper,
  );
  return FormulaBalanceGraph.evaluate(q, solver);
}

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

void main() {
  test(
    'independent side samples and exact anchors agree with original residual',
    () {
      final g = graph('solve x²=2x+3');
      expect(g.drawable, isTrue);
      expect(g.intersections, [
        (x: -1.0, left: 1.0, right: 1.0),
        (x: 3.0, left: 9.0, right: 9.0),
      ]);
      expect(g.points.first.x, -10);
      expect(g.points.last.x, 10);
      for (final p in g.points) {
        expect(p.left, closeTo(p.x * p.x, 1e-10));
        expect(p.right, closeTo(2 * p.x + 3, 1e-10));
        expect(p.left - p.right, g.problem.model.evaluate({'x': p.x}));
        expect(p.left, inInclusiveRange(g.minY!, g.maxY!));
        expect(p.right, inInclusiveRange(g.minY!, g.maxY!));
      }
      expect(g.probe(0), (x: 0.0, left: 0.0, right: 3.0));
      expect(g.probe(20), isNull);
      expect(g.probe(double.nan), isNull);
      final linear = graph('solve 2x+3=x+7');
      expect(linear.intersections.single, (x: 4.0, left: 11.0, right: 11.0));
      final bangla = graph('solve ৩y²=৬y-৩');
      expect(bangla.intersections.single, (x: 1.0, left: 3.0, right: 3.0));
    },
  );

  test('root anchors include tangencies and irrational candidates without averaging', () {
    final tangent = graph('solve 9x²-6x+x=x-1');
    expect(tangent.solver.result.status, FormulaSolveStatus.unique);
    final t = tangent.intersections.single;
    expect(t.x, closeTo(1 / 3, 1e-15));
    expect(tangent.points.contains(t), isTrue);
    final irrational = graph('solve x²+x=x+2');
    expect(irrational.solver.result.status, FormulaSolveStatus.multiple);
    for (final r in irrational.intersections) {
      expect(r.left, r.x * r.x + r.x);
      expect(r.right, r.x + 2);
      expect(irrational.points.contains(r), isTrue);
    }
    expect(irrational.intersections.length, 2);
  });

  test('identity, none, interval restriction and unavailable graph never fabricate intersections', () {
    final identity = graph('solve x+1=x+1');
    expect(identity.solver.result.status, FormulaSolveStatus.identity);
    expect(identity.intersections, isEmpty);
    expect(identity.points.every((p) => p.left == p.right), isTrue);
    final none = graph('solve x+1=x+2');
    expect(none.solver.result.status, FormulaSolveStatus.none);
    expect(none.intersections, isEmpty);
    expect(none.points.every((p) => p.right - p.left == 1), isTrue);
    final restricted = graph('solve x²=2x+3', lower: 0, upper: 4);
    expect(restricted.intersections.single.x, 3);
    final tiny = graph('solve 2x+3=x+7', lower: 4, upper: 4.00000001);
    expect(tiny.drawable, isFalse);
    expect(tiny.intersections.single.x, 4);
    expect(tiny.probe(4)!.left, 11);
    final invalid = graph('solve 2x+3=x+7', lower: 4, upper: 3);
    expect(invalid.drawable, isFalse);
    expect(invalid.intersections, isEmpty);
  });

  test('shared extent does not clip large original side values or independently normalize', () {
    final g = graph('solve 999999x²+999999x+999999=x');
    expect(g.drawable, isTrue);
    expect(g.points.last.left, 110999889);
    expect(g.maxY!, greaterThan(g.points.last.left));
    expect(g.minY!, lessThan(g.points.first.right));
    expect(g.intersections, isEmpty);
  });

  test(
    'each quadratic stationary point is sampled even between grid steps',
    () {
      final g = graph('solve 9x²-6x=x²+x');
      expect(g.points.any((p) => p.x == 1 / 3), isTrue);
      expect(g.points.any((p) => p.x == -.5), isTrue);
      expect(
        g.points.singleWhere((p) => p.x == 1 / 3).left,
        closeTo(-1, 1e-13),
      );
    },
  );

  test('fractional and decimal identities use exact algebra and plot raw evaluations', () {
    final g = graph('solve x/2=(x+1)/3');
    expect(g.intersections.single.x, 2);
    expect(g.intersections.single.left, 1);
    expect(g.intersections.single.right, 1);
    expect(g.points.any((p) => p.x == 2), isTrue);
    final q = graph('solve .1x+.2x=.3x');
    expect(q.solver.result.status, FormulaSolveStatus.identity);
    expect(q.intersections, isEmpty);
    expect(q.probe(1)!.left, .1 + .2);
    expect(q.probe(1)!.right, .3);
    final noRoot = graph('solve .1x+.2x=.3x+.000001');
    expect(noRoot.solver.result.status, FormulaSolveStatus.none);
    expect(noRoot.intersections, isEmpty);
    final vertex = graph('solve .3x²-.2x=x-x');
    expect(vertex.points.any((p) => p.x == 1 / 3), isTrue);
  });

  testWidgets(
    'both sides and residual share the probe, save and reopen preserve original equality',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      const source = 'solve x²=2x+3';
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(1.2)),
            child: child!,
          ),
          home: VisualStudyLibraryScreen(
            noteTitle: 'Algebra',
            initialText: source,
            load: () async => List.of(pins),
            save: (_) async => throw StateError('Wrong route'),
            saveExperiment: (s) async => pins.add(
              SavedFormulaPin(
                id: 'b',
                payload: s.encode(),
                createdAt: DateTime.utc(2026),
              ),
            ),
            remove: (id) async => pins.removeWhere((p) => p.id == id),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, find.text('New visualization'));
      await tap(t, key('open-written-solver'));
      await reveal(t, key('balance-graph-paint'));
      FormulaBalanceGraphPainter sides() =>
          t.widget<CustomPaint>(key('balance-graph-paint')).painter
              as FormulaBalanceGraphPainter;
      expect(sides().graph.intersections.length, 2);
      expect(sides().probe, (x: 0.0, left: 0.0, right: 3.0));
      await enter(t, 'solve-probe-input', '2');
      await reveal(t, key('balance-probe-left'));
      expect(
        t.widget<SelectableText>(key('balance-probe-left')).data,
        'Left side = 4.0',
      );
      expect(
        t.widget<SelectableText>(key('balance-probe-right')).data,
        'Right side = 7.0',
      );
      await tap(t, key('balance-show-residual'));
      await reveal(t, key('solve-graph-paint'));
      final residual =
          t.widget<CustomPaint>(key('solve-graph-paint')).painter
              as FormulaSolveGraphPainter;
      expect(residual.probe!.output, -3);
      await tap(t, key('balance-show-sides'));
      await reveal(t, key('balance-graph-paint'));
      expect(sides().probe, (x: 2.0, left: 4.0, right: 7.0));
      await tap(t, key('solve-probe-root-1'));
      await reveal(t, key('balance-graph-paint'));
      expect(sides().probe, (x: 3.0, left: 9.0, right: 9.0));
      await enter(t, 'solve-lower', '0');
      await reveal(t, key('balance-graph-paint'));
      expect(sides().graph.intersections.single.x, 3);
      expect(sides().probe!.x, 5);
      await tap(t, key('save-experiment-study'));
      expect(pins.single.experimentSnapshot!.source, source);
      expect(pins.single.experimentSnapshot!.solve!.lower, 0);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(key('visualization-input')).controller!.text,
        source,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Equation solving study'));
      await reveal(t, key('balance-graph-paint'));
      expect(sides().graph.intersections.single.x, 3);
      expect(sides().probe!.x, 5);
      expect(t.takeException(), isNull);
    },
  );
}
