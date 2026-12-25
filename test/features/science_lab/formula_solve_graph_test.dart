import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_solve.dart';
import 'package:swordnote/features/science_lab/formula_solve_graph.dart';
import 'package:swordnote/features/science_lab/formula_solve_graph_view.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/text_visualization_screen.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';

import 'chemical_composition_screen_test.dart' show reveal;

FormulaSolveGraph graph(
  String source,
  double target,
  double lo,
  double hi, {
  bool fit = false,
}) {
  final m = FormulaParser().parse(source).model!;
  return FormulaSolveGraph.evaluate(
    model: m,
    axis: 'x',
    values: m.samples,
    target: target,
    lower: lo,
    upper: hi,
    fit: fit,
  );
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

FormulaSolveGraph painted(WidgetTester t) =>
    (t.widget<CustomPaint>(key('solve-graph-paint')).painter
            as FormulaSolveGraphPainter)
        .graph;

void main() {
  test(
    'both roots use original evaluated coordinates and exact sample anchors',
    () {
      final g = graph('y=x^2', 4, -10, 10);
      expect(g.result.status, FormulaSolveStatus.multiple);
      expect(g.targetVisible, isTrue);
      expect(g.visibleRoots, [
        (value: -2.0, output: 4.0),
        (value: 2.0, output: 4.0),
      ]);
      final points = g.plot!.segments.expand((s) => s);
      for (final r in g.visibleRoots) {
        expect(points, contains((x: r.value, y: r.output)));
      }
      expect(g.hiddenRootCount, 0);
      expect(g.canFit, isFalse);
    },
  );
  test(
    'repeated root touches reference between grid samples and is not lost',
    () {
      final m = FormulaParser().parse('y=(x-0.15625)^2').model!;
      final ordinary = m.plot('x', m.samples, domainMin: -1, domainMax: 1)!;
      expect(
        ordinary.segments.expand((s) => s).any((p) => p.x == .15625),
        isFalse,
      );
      final g = graph('y=(x-0.15625)^2', 0, -1, 1);
      expect(g.result.status, FormulaSolveStatus.unique);
      expect(g.visibleRoots.single, (value: .15625, output: 0.0));
      expect(g.plot!.segments.expand((s) => s), contains((x: .15625, y: 0.0)));
    },
  );
  test(
    'clipped reciprocal remains in root list and fits without joining pole',
    () {
      final g = graph('y=1/x', 100, -1, 1);
      expect(g.result.status, FormulaSolveStatus.unique);
      expect(g.result.solutions.single.value, closeTo(.01, 1e-15));
      expect(g.targetVisible, isFalse);
      expect(g.visibleRoots, isEmpty);
      expect(g.hiddenRootCount, 1);
      expect(g.canFit, isTrue);
      final fitted = graph('y=1/x', 100, -1, 1, fit: true);
      expect(fitted.fitted, isTrue);
      expect(fitted.targetVisible, isTrue);
      expect(fitted.visibleRoots, fitted.result.solutions);
      expect(fitted.result.solutions, g.result.solutions);
      expect(fitted.plot!.minX, -1);
      expect(fitted.plot!.maxX, 1);
      expect(fitted.plot!.hasGaps, isTrue);
      for (final segment in fitted.plot!.segments) {
        expect(
          segment.every((p) => p.x < 0) || segment.every((p) => p.x > 0),
          isTrue,
        );
      }
      expect(
        fitted.plot!.segments.expand((s) => s),
        contains((x: .01, y: 100.0)),
      );
    },
  );
  test('identity gaps, absent and uncertain roots, tiny domains and extreme y are explicit', () {
    final id = graph('y=x/x', 1, -1, 1);
    expect(id.result.status, FormulaSolveStatus.identity);
    expect(id.visibleRoots, isEmpty);
    expect(id.plot!.hasGaps, isTrue);
    expect(id.plot!.segments.length, 2);
    for (final segment in id.plot!.segments) {
      expect(
        segment.every((p) => p.x < 0) || segment.every((p) => p.x > 0),
        isTrue,
      );
    }
    final none = graph('y=x^2', -1, -1, 1);
    expect(none.result.status, FormulaSolveStatus.none);
    expect(none.visibleRoots, isEmpty);
    final unsupported = graph('y=sin(x)', 0, -10, 10);
    expect(unsupported.result.status, FormulaSolveStatus.unsupported);
    expect(unsupported.visibleRoots, isEmpty);
    final uncertain = graph('y=x^2', 4, 2.000000000000001, 3);
    expect(uncertain.result.status, FormulaSolveStatus.uncertain);
    expect(uncertain.visibleRoots, isEmpty);
    final tiny = graph('y=x^2', 1e-40, 0, 1e-19);
    expect(tiny.result.status, FormulaSolveStatus.unique);
    expect(tiny.result.solutions.single.value, closeTo(1e-20, 1e-35));
    expect(tiny.plot, isNull);
    expect(tiny.hiddenRootCount, 1);
    final extreme = graph('y=1/x', 1e10, -1, 1, fit: true);
    expect(extreme.result.status, FormulaSolveStatus.unique);
    expect(extreme.canFit, isFalse);
    expect(extreme.hiddenRootCount, 1);
    final bad = graph('y=x^2', 4, 1, -1);
    expect(bad.result.status, FormulaSolveStatus.invalid);
    expect(bad.plot, isNull);
  });

  testWidgets(
    'compact live graph distinguishes actual markers and clipped/invalid results',
    (t) async {
      t.view.physicalSize = const Size(360, 760);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const TextVisualizationScreen(initialText: 'solve x²=4'),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, key('open-written-solver'));
      await reveal(t, key('solve-graph-paint'));
      expect(painted(t).visibleRoots.map((r) => r.value), [-2, 2]);
      await enter(t, 'solve-target', '-1');
      await reveal(t, key('solve-graph-paint'));
      expect(painted(t).visibleRoots, isEmpty);
      await enter(t, 'solve-target', '1e-40');
      await enter(t, 'solve-lower', '0');
      await enter(t, 'solve-upper', '1e-19');
      await reveal(t, key('solve-graph-description'));
      expect(
        t.widget<Text>(key('solve-graph-description')).data,
        contains('Graph unavailable'),
      );
      await reveal(t, key('solve-root-0'));
      expect(key('solve-root-0'), findsOneWidget);
      await enter(t, 'solve-upper', 'invalid');
      expect(key('solve-graph-paint'), findsNothing);
      expect(key('solve-root-0'), findsNothing);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'fit is view-only; saved and reopened clipped root remains exact',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final pins = <SavedFormulaPin>[];
      await t.pumpWidget(
        MaterialApp(
          home: VisualStudyLibraryScreen(
            noteTitle: 'Reciprocal',
            initialText: 'solve 1/x=100',
            load: () async => List.of(pins),
            save: (_) async => throw StateError('wrong save'),
            saveExperiment: (ExperimentSnapshot s) async => pins.add(
              SavedFormulaPin(
                id: 's',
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
      await enter(t, 'solve-lower', '-1');
      await enter(t, 'solve-upper', '1');
      await reveal(t, key('solve-graph-hidden'));
      expect(painted(t).hiddenRootCount, 1);
      await tap(t, key('solve-graph-fit'));
      expect(painted(t).fitted, isTrue);
      expect(painted(t).visibleRoots.single.value, closeTo(.01, 1e-15));
      await tap(t, key('save-experiment-study'));
      final saved = pins.single.experimentSnapshot!.solve!;
      expect(saved.target, 100);
      expect(saved.lower, -1);
      expect(saved.upper, 1);
      expect(saved.result.solutions.single.value, closeTo(.01, 1e-15));
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, find.text('Equation solving study'));
      await reveal(t, key('solve-graph-hidden'));
      expect(painted(t).hiddenRootCount, 1);
      expect(painted(t).fitted, isFalse);
      await tap(t, key('solve-graph-fit'));
      expect(painted(t).targetVisible, isTrue);
      expect(pins.single.experimentSnapshot!.solve!.upper, 1);
      expect(t.takeException(), isNull);
    },
  );
}
