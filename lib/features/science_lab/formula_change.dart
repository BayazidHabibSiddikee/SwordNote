import 'dart:math' as math;

import 'formula_engine.dart';

class FormulaChange {
  const FormulaChange(this.a, this.b, this.fa, this.fb);
  final double a, b, fa, fb;
  double get dx => b - a;
  double get dy => fb - fa;
  double get slope => dy / dx;
}

class LocalRate {
  const LocalRate(this.estimate, this.step, this.disagreement);
  final double estimate, step, disagreement;
}

/// Bounded, deterministic numerical analysis of an already validated model.
/// Fixed inputs are copied; this never changes the original formula state.
class FormulaChangeAnalyzer {
  FormulaChangeAnalyzer({
    required this.model,
    required this.axis,
    required Map<String, double> values,
    required this.min,
    required this.max,
  }) : values = Map.unmodifiable(values);

  final FormulaModel model;
  final String axis;
  final Map<String, double> values;
  final double min, max;

  FormulaVariable? get variable =>
      model.variables.where((v) => v.symbol == axis).firstOrNull;
  bool get validDomain {
    final v = variable;
    return v != null &&
        min.isFinite &&
        max.isFinite &&
        max > min &&
        min >= v.min &&
        max <= v.max &&
        model.variables.every((input) {
          final n = values[input.symbol];
          return n != null && n.isFinite && n >= input.min && n <= input.max;
        });
  }

  double? at(double x) {
    if (!validDomain || !x.isFinite || x < min || x > max) return null;
    return model.evaluate({...values, axis: x});
  }

  FormulaChange? compare(double a, double b) {
    final fa = at(a), fb = at(b);
    if (fa == null || fb == null || a == b) return null;
    // A near-identical pair cannot reliably represent finite change using
    // floating-point subtraction, even when the encoded doubles differ.
    final scale = math.max(1.0, math.max(a.abs(), b.abs()));
    if ((b - a).abs() <= 32 * 2.220446049250313e-16 * scale) {
      return null;
    }
    final result = FormulaChange(a, b, fa, fb);
    return result.dx.isFinite && result.dy.isFinite && result.slope.isFinite
        ? result
        : null;
  }

  String get rateUnit {
    final input = variable?.unit ?? '';
    if (input.isEmpty || model.unit.isEmpty) return '';
    final denominator = input.contains('/') || input.contains('⋅')
        ? '($input)'
        : input;
    return '${model.unit}/$denominator';
  }

  LocalRate? localRate(double x) {
    final center = at(x);
    if (center == null || center.abs() > 1e12) return null;
    final scale = math.max(1.0, x.abs());
    final distance = math.min(x - min, max - x);
    final h0 = math.min(scale * .001, distance / 4);
    if (!h0.isFinite || h0 / 8 < scale * 1e-8) return null;

    final left = <double>[], right = <double>[];
    var maxRoundoff = 0.0;
    for (var i = 0; i < 4; i++) {
      final h = h0 / (1 << i);
      final xl = x - h, xr = x + h;
      if (model.crossesKnownDomainBreak(axis, values, xl, xr)) return null;
      final yl = at(xl), yr = at(xr);
      if (xl == x ||
          xr == x ||
          yl == null ||
          yr == null ||
          yl.abs() > 1e12 ||
          yr.abs() > 1e12)
        return null;
      final l = (center - yl) / (x - xl);
      final r = (yr - center) / (xr - x);
      if (!l.isFinite || !r.isFinite || l.abs() > 1e12 || r.abs() > 1e12) {
        return null;
      }
      left.add(l);
      right.add(r);
      // Estimate floating point cancellation scale, not a rigorous bound.
      final magnitude = math.max(center.abs(), math.max(yl.abs(), yr.abs()));
      maxRoundoff = math.max(
        maxRoundoff,
        16 * 2.220446049250313e-16 * magnitude / h,
      );
    }
    // Richardson-style first-order correction for each one-sided difference.
    // Comparing extrapolated sides avoids incorrectly rejecting smooth extrema
    // merely because uncorrected left/right slopes have opposite signs.
    final l1 = 2 * left[2] - left[1], r1 = 2 * right[2] - right[1];
    final l2 = 2 * left[3] - left[2], r2 = 2 * right[3] - right[2];
    final estimate = (l2 + r2) / 2;
    final disagreement = [
      (l2 - r2).abs(),
      (l2 - l1).abs(),
      (r2 - r1).abs(),
      maxRoundoff,
    ].reduce(math.max);
    final tolerance = math.max(1e-7, estimate.abs() * .005);
    if (!estimate.isFinite ||
        !disagreement.isFinite ||
        disagreement > tolerance) {
      return null;
    }
    return LocalRate(estimate, h0 / 8, disagreement);
  }
}
