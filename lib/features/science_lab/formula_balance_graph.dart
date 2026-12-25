import 'dart:math' as math;

import 'formula_solve.dart';
import 'formula_solve_graph.dart';
import 'written_solve_problem.dart';

/// Actual evaluations of the two original sides, not an averaged point or
/// an intersection recovered from a sampled line.
typedef BalancePoint = ({double x, double left, double right});

/// Only the exact, bounded polynomial balance subset accepted by the written
/// parser reaches this view. The solver, not the drawing, establishes roots.
class FormulaBalanceGraph {
  FormulaBalanceGraph._(
    this.problem,
    this.solver,
    this.points,
    this.intersections,
    this.minY,
    this.maxY,
  );

  final WrittenSolveProblem problem;
  final FormulaSolveGraph solver;
  final List<BalancePoint> points, intersections;
  final double? minY, maxY;
  double get minX => solver.lower;
  double get maxX => solver.upper;
  bool get drawable => minY != null && maxY != null;

  BalancePoint? probe(double x) {
    final sides = problem.sides;
    if (sides == null || !x.isFinite || x < minX || x > maxX) return null;
    final values = {...problem.values, problem.unknown: x};
    final a = sides.left.evaluate(values), b = sides.right.evaluate(values);
    if (a == null || b == null) return null;
    return (x: x, left: a, right: b);
  }

  factory FormulaBalanceGraph.evaluate(
    WrittenSolveProblem problem,
    FormulaSolveGraph solver,
  ) {
    final unplotted = FormulaBalanceGraph._(
      problem,
      solver,
      const [],
      const [],
      null,
      null,
    );
    if (!problem.isBalance ||
        solver.target != 0 ||
        solver.result.status == FormulaSolveStatus.invalid ||
        !solver.lower.isFinite ||
        !solver.upper.isFinite ||
        solver.lower < problem.lower ||
        solver.upper > problem.upper ||
        solver.lower >= solver.upper)
      return unplotted;
    // Never infer more intersections from rounded or apparent crossings.
    final intersections = <BalancePoint>[];
    for (final root in solver.result.solutions) {
      final p = unplotted.probe(root.value);
      if (p != null && p.left - p.right == root.output) {
        intersections.add(p);
      }
    }
    final roots = List<BalancePoint>.unmodifiable(intersections);
    if (solver.upper - solver.lower < 1e-6) {
      return FormulaBalanceGraph._(
        problem,
        solver,
        const [],
        roots,
        null,
        null,
      );
    }
    const count = 161;
    final coordinates = <double>{
      for (var i = 0; i < count; i++)
        i == count - 1
            ? solver.upper
            : solver.lower + (solver.upper - solver.lower) * i / (count - 1),
      for (final p in roots) p.x,
    };
    // The known stationary point of each quadratic is additional exact
    // input evidence, so a narrow extremum cannot disappear between samples.
    final sides = problem.sides!;
    for (final model in [sides.left, sides.right]) {
      final c = model
          .rationalQuadratic(problem.unknown, problem.values)!
          .numerator;
      if (c[2] == 0) continue;
      final x = -c[1] / (2 * c[2]);
      if (x.isFinite && x >= solver.lower && x <= solver.upper)
        coordinates.add(x);
    }
    final sorted = coordinates.toList()..sort();
    final points = <BalancePoint>[];
    for (final x in sorted) {
      final p = unplotted.probe(x);
      // Accepted balances are continuous bounded polynomials. If any original
      // side cannot actually be evaluated, suppress the chart rather than
      // join over a missing point or invent a value.
      if (p == null) {
        return FormulaBalanceGraph._(
          problem,
          solver,
          const [],
          roots,
          null,
          null,
        );
      }
      points.add(p);
    }
    var lo = double.infinity, hi = -double.infinity;
    for (final p in points) {
      lo = math.min(lo, math.min(p.left, p.right));
      hi = math.max(hi, math.max(p.left, p.right));
    }
    // Both sides share complete sampled extents; do not trim either series
    // independently or allow the scale to conceal evaluated intersections.
    final margin = math.max((hi - lo) * .08, .001);
    return FormulaBalanceGraph._(
      problem,
      solver,
      List.unmodifiable(points),
      roots,
      lo - margin,
      hi + margin,
    );
  }
}
