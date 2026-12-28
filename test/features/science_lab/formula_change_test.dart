import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/science_lab/formula_change.dart';
import 'package:swordnote/features/science_lab/formula_engine.dart';

FormulaChangeAnalyzer analyzer(
  String formula,
  String axis, {
  Map<String, double>? values,
  double? min,
  double? max,
}) {
  final model = FormulaParser().parse(formula).model!;
  final v = model.variables.firstWhere((v) => v.symbol == axis);
  return FormulaChangeAnalyzer(
    model: model,
    axis: axis,
    values: values ?? model.samples,
    min: min ?? v.min,
    max: max ?? v.max,
  );
}

void main() {
  test(
    'weight endpoint samples, exact average, local estimate, immutable inputs',
    () {
      final values = {'m': 5.0, 'g': 8.0};
      final a = analyzer('F=mg', 'm', values: values, min: 1, max: 10);
      final c = a.compare(2, 5)!;
      expect(c.fa, 16);
      expect(c.fb, 40);
      expect(c.dx, 3);
      expect(c.dy, 24);
      expect(c.slope, 8);
      expect(a.compare(5, 2)!.slope, 8);
      expect(a.localRate(5)!.estimate, closeTo(8, 1e-8));
      expect(a.rateUnit, 'N/kg');
      expect(values, {'m': 5.0, 'g': 8.0});
    },
  );
  test(
    'net work from rest and generic polynomial have different local and average rates',
    () {
      final work = analyzer(
        'W=1/2mv^2',
        'v',
        values: {'m': 2, 'v': 3},
        min: 0,
        max: 10,
      );
      expect(work.compare(2, 4)!.slope, 6);
      expect(work.localRate(2)!.estimate, closeTo(4, 1e-7));
      expect(work.rateUnit, 'J/(m/s)');
      final poly = analyzer('y=x^2', 'x');
      expect(poly.compare(3, 5)!.slope, 8);
      expect(poly.localRate(3)!.estimate, closeTo(6, 1e-7));
      expect(poly.localRate(0)!.estimate, closeTo(0, 1e-7));
      expect(poly.rateUnit, isEmpty);
    },
  );
  test(
    'domain edges, poles, cusp, invalid fixed variables and unsafe steps are refused',
    () {
      final reciprocal = analyzer('y=1/x', 'x', min: -4, max: 4);
      expect(reciprocal.at(0), isNull);
      expect(reciprocal.localRate(0), isNull);
      expect(reciprocal.localRate(.000000001), isNull);
      expect(
        reciprocal.compare(-1, 1)!.slope,
        1,
      ); // endpoints only, not continuous
      expect(reciprocal.localRate(2)!.estimate, closeTo(-.25, 1e-4));
      final cusp = analyzer('y=abs(x)', 'x');
      expect(cusp.localRate(0), isNull);
      expect(cusp.localRate(2)!.estimate, closeTo(1, 1e-8));
      expect(analyzer('y=sqrt(x)', 'x').localRate(0), isNull);
      expect(
        analyzer('y=sin(x)', 'x').localRate(0)!.estimate,
        closeTo(1, 1e-5),
      );
      final poly = analyzer('y=x^2', 'x', min: -2, max: 2);
      expect(poly.localRate(-2), isNull);
      expect(poly.localRate(2), isNull);
      expect(poly.localRate(2 - 1e-10), isNull);
      expect(poly.compare(2, 2), isNull);
      expect(poly.compare(1, 1 + 1e-15), isNull);
      expect(poly.compare(-3, 1), isNull);
      expect(poly.at(double.nan), isNull);
      expect(analyzer('F=mg', 'm', values: {'m': 5, 'g': -8}).at(5), isNull);
    },
  );
}
