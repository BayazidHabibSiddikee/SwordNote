import 'dart:math' as math;

import 'formula_change.dart';

class IntegralRectangle {
  const IntegralRectangle(this.left, this.right, this.height);
  final double left, right, height;
  double get signedArea => (right - left) * height;
}

class IntegralEstimate {
  const IntegralEstimate({
    required this.start,
    required this.end,
    required this.signed,
    required this.geometric,
    required this.disagreement,
    required this.midpointSigned,
    required this.midpointGeometric,
    required this.rectangles,
  });
  final double start, end, signed, geometric, disagreement;
  final double midpointSigned, midpointGeometric;
  final List<IntegralRectangle> rectangles;
  double get width => (end - start).abs();
}

/// Finite, bounded numerical quadrature for an already validated formula.
/// A result is a sampled estimate, not a proof of integrability or continuity.
class FormulaIntegralAnalyzer {
  const FormulaIntegralAnalyzer(this.relationship);
  final FormulaChangeAnalyzer relationship;
  static const subdivisions = [4, 8, 16, 32, 64];

  String get areaUnit {
    final input = relationship.variable?.unit ?? '';
    final output = relationship.model.unit;
    if (input.isEmpty || output.isEmpty) return '';
    String group(String unit) =>
        unit.contains('/') || unit.contains('⋅') ? '($unit)' : unit;
    return '${group(output)}·${group(input)}';
  }

  double? _sample(double coordinate) {
    final value = relationship.at(coordinate);
    return value == null || value.abs() > 1e10 ? null : value;
  }

  /// Composite Simpson estimates of f and |f| on two independent grids and
  /// successively refined grids. Samples include both endpoints. We reject
  /// invalid points and unstable convergence instead of returning a spurious
  /// integral (including typical poles between otherwise valid endpoints).
  ({double signed, double absolute})? _simpson(double lo, double hi, int n) {
    final h = (hi - lo) / n;
    var total = 0.0, absolute = 0.0;
    for (var i = 0; i <= n; i++) {
      final x = i == n ? hi : lo + (hi - lo) * (i / n);
      final y = _sample(x);
      if (y == null) return null;
      final weight = i == 0 || i == n
          ? 1
          : i.isOdd
          ? 4
          : 2;
      total += weight * y;
      absolute += weight * y.abs();
    }
    final s = total * h / 3, a = absolute * h / 3;
    return s.isFinite && a.isFinite ? (signed: s, absolute: a) : null;
  }

  // Shift away from rational grid points. Two-point Gauss quadrature on
  // 257 cells catches many periodic aliasing cases that can appear constant
  // on several uniform grids. It is another finite check, not a proof.
  ({double signed, double absolute})? _shifted(double lo, double hi) {
    const n = 257;
    const positions = [0.2113248654051871, 0.7886751345948129];
    var total = 0.0, absolute = 0.0;
    for (var i = 0; i < n; i++) {
      for (final position in positions) {
        final y = _sample(lo + (hi - lo) * ((i + position) / n));
        if (y == null) return null;
        total += y;
        absolute += y.abs();
      }
    }
    final factor = (hi - lo) / (2 * n);
    final s = total * factor, a = absolute * factor;
    return s.isFinite && a.isFinite ? (signed: s, absolute: a) : null;
  }

  IntegralEstimate? estimate(double start, double end, {int rectangles = 16}) {
    if (!relationship.validDomain ||
        !start.isFinite ||
        !end.isFinite ||
        !subdivisions.contains(rectangles))
      return null;
    final lo = math.min(start, end), hi = math.max(start, end);
    if (lo < relationship.min ||
        hi > relationship.max ||
        hi - lo <=
            32 *
                2.220446049250313e-16 *
                math.max(1, math.max(lo.abs(), hi.abs()))) {
      return null;
    }
    // This is an ordinary defined-interval worksheet, not an improper
    // integral. Do not silently integrate across a known removable hole.
    if (relationship.model.crossesKnownDomainBreak(
      relationship.axis,
      relationship.values,
      lo,
      hi,
    ))
      return null;
    final direction = start <= end ? 1 : -1;
    final results = [
      for (final n in [128, 256, 512, 510]) _simpson(lo, hi, n),
      _shifted(lo, hi),
    ];
    if (results.any((r) => r == null)) return null;
    final coarse = results[0]!,
        middle = results[1]!,
        fine = results[2]!,
        independent = results[3]!;
    double difference(
      ({double signed, double absolute}) a,
      ({double signed, double absolute}) b,
    ) => math.max((a.signed - b.signed).abs(), (a.absolute - b.absolute).abs());
    final disagreement = [
      difference(coarse, middle),
      difference(middle, fine),
      difference(fine, independent),
      difference(fine, results[4]!),
    ].reduce(math.max);
    // Scale to geometric area so cancellation near zero doesn't create a
    // falsely stringent relative test on signed area. This is an observed
    // disagreement threshold, not a rigorous error estimate.
    final tolerance = math.max(1e-10, fine.absolute * 0.0005);
    if (!disagreement.isFinite || disagreement > tolerance) return null;

    final boxes = <IntegralRectangle>[];
    var signed = 0.0, geometric = 0.0;
    for (var i = 0; i < rectangles; i++) {
      final left = lo + (hi - lo) * (i / rectangles);
      final right = i + 1 == rectangles
          ? hi
          : lo + (hi - lo) * ((i + 1) / rectangles);
      final y = _sample(left + (right - left) / 2);
      if (y == null || right <= left) return null;
      final box = IntegralRectangle(left, right, y);
      boxes.add(box);
      signed += box.signedArea;
      geometric += box.signedArea.abs();
    }
    if (!signed.isFinite || !geometric.isFinite) return null;
    return IntegralEstimate(
      start: start,
      end: end,
      signed: direction * fine.signed,
      geometric: fine.absolute,
      disagreement: disagreement,
      midpointSigned: direction * signed,
      midpointGeometric: geometric,
      rectangles: List.unmodifiable(boxes),
    );
  }
}
