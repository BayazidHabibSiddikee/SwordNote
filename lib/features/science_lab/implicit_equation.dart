import 'formula_engine.dart';

/// A bounded two-variable relation, plotted as verified approximate zeroes
/// of left minus right. Never interpreted as an explicit function of x.
class ImplicitEquation {
  ImplicitEquation._(this.source, this.residual);

  final String source;
  final FormulaModel residual;

  static ImplicitEquation? tryParse(String input) {
    final parts = input.trim().split('=');
    if (parts.length != 2 || input.length > 140) return null;
    final left = parts.first.trim(), right = parts.last.trim();
    if (left != 'y' || right.isEmpty) return null;
    final model = FormulaParser().parse('relation=($left)-($right)').model;
    if (model == null ||
        model.variables.map((v) => v.symbol).toSet().length != 2 ||
        !model.variables.any((v) => v.symbol == 'x') ||
        !model.variables.any((v) => v.symbol == 'y')) {
      return null;
    }
    return ImplicitEquation._('$left = $right', model);
  }

  double? evaluate(double x, double y) => residual.evaluate({'x': x, 'y': y});

  /// Trace both orientations so vertical branches are not systematically lost.
  /// Samples are deliberately not connected; discontinuities and unresolved
  /// tangent contacts must not be invented as curves.
  List<FormulaPoint> sample({double extent = 5, int subdivisions = 100}) {
    if (extent <= 0 ||
        extent > 10 ||
        !extent.isFinite ||
        subdivisions < 20 ||
        subdivisions > 160)
      return const [];
    final points = <FormulaPoint>[];
    final spacing = 2 * extent / subdivisions;
    for (final horizontal in [false, true]) {
      for (var i = 0; i <= subdivisions; i++) {
        final fixed = -extent + i * spacing;
        double? at(double axis) =>
            horizontal ? evaluate(axis, fixed) : evaluate(fixed, axis);
        void add(double axis) {
          final value = at(axis);
          if (value != null && value.abs() <= 1e-7) {
            points.add(horizontal ? (x: axis, y: fixed) : (x: fixed, y: axis));
          }
        }

        var a = -extent;
        var fa = at(a);
        if (fa != null && fa.abs() <= 1e-7) add(a);
        for (var j = 1; j <= subdivisions; j++) {
          final b = -extent + j * spacing;
          final fb = at(b);
          if (fb != null && fb.abs() <= 1e-7) {
            add(b);
          } else if (fa != null &&
              fb != null &&
              fa.abs() > 1e-7 &&
              fa.sign != fb.sign) {
            var low = a, high = b, fl = fa;
            var valid = true;
            for (var k = 0; k < 27; k++) {
              final mid = (low + high) / 2;
              final fm = at(mid);
              if (fm == null) {
                valid = false;
                break;
              }
              if (fm.abs() <= 1e-9) {
                low = high = mid;
                break;
              }
              if (fm.sign == fl.sign) {
                low = mid;
                fl = fm;
              } else {
                high = mid;
              }
            }
            if (valid) add((low + high) / 2);
          }
          a = b;
          fa = fb;
        }
      }
    }
    return List.unmodifiable(points);
  }
}
