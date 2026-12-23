import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';
import 'package:swordnote/features/science_lab/formula_comparison.dart';

FormulaComparison pair(
  String a,
  String b,
  String axis, {
  Map<String, double>? first,
  Map<String, double>? second,
  double? min,
  double? max,
}) {
  final m = FormulaParser().parse(a).model!,
      n = FormulaParser().parse(b).model!;
  final v = m.variables.firstWhere((v) => v.symbol == axis);
  return FormulaComparison(
    primary: m,
    secondary: n,
    axis: axis,
    firstValues: first ?? m.samples,
    secondValues: second ?? n.samples,
    requestedMin: min ?? v.min,
    requestedMax: max ?? v.max,
  );
}

void main() {
  test(
    'same physical formula retains independent scenarios and shared scale',
    () {
      final values = {'m': 5.0, 'g': 8.0};
      final c = pair(
        'F=mg',
        'F=mg',
        'm',
        first: values,
        second: {'m': 5, 'g': 9.81},
        min: 1,
        max: 10,
      );
      expect(c.issue, isNull);
      final p = c.probe(5)!;
      expect(p.a, 40);
      expect(p.b, closeTo(49.05, 1e-10));
      expect(p.difference, closeTo(9.05, 1e-10));
      final plot = c.plot()!;
      expect(plot.minX, 1);
      expect(plot.maxX, 10);
      for (final graph in [plot.a!, plot.b!]) {
        expect(plot.minY, lessThanOrEqualTo(graph.minY));
        expect(plot.maxY, greaterThanOrEqualTo(graph.maxY));
      }
      expect(plot.contains((x: 5.0, y: 40.0)), isTrue);
      expect(values, {'m': 5.0, 'g': 8.0});
      expect(c.probe(11), isNull);
    },
  );
  test(
    'two pure mathematical curves, exact probe and discontinuous segments',
    () {
      final c = pair('y=x^2', 'y=x', 'x', min: -4, max: 4);
      expect(c.issue, isNull);
      expect(c.probe(3)!.a, 9);
      expect(c.probe(3)!.b, 3);
      expect(c.probe(3)!.difference, -6);
      final gap = pair('y=1/x', 'y=x', 'x', min: -4, max: 4);
      expect(gap.probe(0)!.a, isNull);
      expect(gap.probe(0)!.b, 0);
      expect(gap.probe(0)!.difference, isNull);
      expect(gap.plot()!.a!.hasGaps, isTrue);
      expect(
        gap.plot()!.a!.segments.every(
          (s) => s.every((p) => p.x < 0) || s.every((p) => p.x > 0),
        ),
        isTrue,
      );
    },
  );
  test('unit, axis, domain and nonfinite fixed inputs fail closed', () {
    for (final c in [
      pair('F=mg', 'y=m', 'm'),
      pair('F=mg', 'p=mv', 'm'),
      pair('y=x', 'y=t', 'x'),
      pair('F=mg', 'F=mg', 'm', second: {'m': 5, 'g': -1}),
      pair('y=x', 'y=x', 'x', min: -11, max: 5),
    ]) {
      expect(c.issue, isNotNull);
      expect(c.plot(), isNull);
      expect(c.probe(1), isNull);
    }
  });
}
