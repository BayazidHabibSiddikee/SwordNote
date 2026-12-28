import 'dart:math' as math;

import 'unit_conversion.dart';

enum UncertaintyOperation {
  add('Addition', 'a + b'),
  subtract('Subtraction', 'a − b'),
  multiply('Product', 'a × b'),
  divide('Quotient', 'a ÷ b');

  const UncertaintyOperation(this.label, this.expression);
  final String label, expression;
  bool get nonlinear => this == multiply || this == divide;
}

/// Propagates explicitly supplied standard uncertainties, using first-order
/// derivatives and a user-supplied correlation coefficient. Not an estimate
/// of instrument uncertainty or a confidence interval.
class MeasurementUncertainty {
  MeasurementUncertainty({
    required this.operation,
    required this.a,
    required this.ua,
    required this.unitA,
    required this.b,
    required this.ub,
    required this.unitB,
    required this.rho,
  }) {
    if (!validNumber(a) ||
        !validNumber(b) ||
        !validNumber(ua) ||
        !validNumber(ub) ||
        ua < 0 ||
        ub < 0) {
      throw const FormatException(
        'Use finite zero or magnitudes 10⁻¹²–10¹²; standard uncertainties must be nonnegative.',
      );
    }
    if (!rho.isFinite || rho < -1 || rho > 1)
      throw const FormatException('Correlation ρ must be from −1 to 1.');
    if (unitA.quantity == UnitQuantity.absoluteTemperature ||
        unitB.quantity == UnitQuantity.absoluteTemperature)
      throw const FormatException(
        'Absolute temperature offsets are not supported here. Use explicit temperature differences (Δ units) where appropriate.',
      );
    if (!operation.nonlinear && unitA.quantity != unitB.quantity)
      throw const FormatException(
        'Addition and subtraction require the same quantity group.',
      );
    if (operation == UncertaintyOperation.divide && b == 0)
      throw const FormatException('Quotient denominator must be nonzero.');
    // Conservative worksheet boundary, not a guarantee of approximation quality.
    if (operation.nonlinear && (ua > .2 * a.abs() || ub > .2 * b.abs()))
      throw const FormatException(
        'For this first-order product or quotient worksheet, each standard uncertainty must be at most 20% of its absolute input. A zero value must have zero uncertainty.',
      );
  }
  final UncertaintyOperation operation;
  final double a, ua, b, ub, rho;
  final StudyUnit unitA, unitB;
  static const example =
      'Uncertainty: op=multiply, a=3 ± 0.1 m, b=4 ± 0.2 m, rho=0';
  static const additionExample =
      'Uncertainty: op=add, a=1 ± 0.02 m, b=20 ± 1 cm, rho=0';
  static const correlatedExample =
      'Uncertainty: op=subtract, a=8 ± 0.1 m, b=5 ± 0.1 m, rho=1';
  static bool validNumber(double n) =>
      n.isFinite && (n == 0 || (n.abs() >= 1e-12 && n.abs() <= 1e12));
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*uncertainty\s*:', caseSensitive: false).hasMatch(text);
  static const _number =
      r'([+-]?(?:[0-9০-৯]+(?:\.[0-9০-৯]*)?|\.[0-9০-৯]+)(?:[eE][+-]?[0-9০-৯]+)?)';
  static double parseNumber(String text) => UnitConversion.parseNumber(text);
  factory MeasurementUncertainty.parse(String text) {
    if (text.length > 512)
      throw const FormatException(
        'Choose one uncertainty problem under 512 characters.',
      );
    final m = RegExp(
      r'^\s*[Uu][Nn][Cc][Ee][Rr][Tt][Aa][Ii][Nn][Tt][Yy]\s*:\s*op\s*=\s*(add|subtract|multiply|divide)\s*,\s*a\s*=\s*' +
          _number +
          r'\s*(?:±|\+/-)\s*' +
          _number +
          r'\s+([^\s,]+)\s*,\s*b\s*=\s*' +
          _number +
          r'\s*(?:±|\+/-)\s*' +
          _number +
          r'\s+([^\s,]+)\s*,\s*(?:rho|ρ)\s*=\s*' +
          _number +
          r'\s*$',
    ).firstMatch(text.replaceAll('−', '-'));
    if (m == null)
      throw const FormatException(
        'Use: Uncertainty: op=multiply, a=3 ± 0.1 m, b=4 ± 0.2 m, rho=0.',
      );
    final unitA = StudyUnit.fromSymbol(m[4]!),
        unitB = StudyUnit.fromSymbol(m[7]!);
    if (unitA == null || unitB == null)
      throw const FormatException(
        'Unsupported measurement unit. Select an explicit supported unit.',
      );
    return MeasurementUncertainty(
      operation: UncertaintyOperation.values.byName(m[1]!),
      a: parseNumber(m[2]!),
      ua: parseNumber(m[3]!),
      unitA: unitA,
      b: parseNumber(m[5]!),
      ub: parseNumber(m[6]!),
      unitB: unitB,
      rho: parseNumber(m[8]!),
    );
  }
  double get canonicalA => a * unitA.scale;
  double get canonicalB => b * unitB.scale;
  double get canonicalUa => ua * unitA.scale;
  double get canonicalUb => ub * unitB.scale;
  String get resultUnit {
    final x = unitA.quantity.canonicalSymbol,
        y = unitB.quantity.canonicalSymbol;
    return switch (operation) {
      UncertaintyOperation.add || UncertaintyOperation.subtract => x,
      UncertaintyOperation.multiply => x == y ? '($x)²' : '($x)·($y)',
      UncertaintyOperation.divide =>
        unitA.quantity == unitB.quantity ? '1' : '($x)/($y)',
    };
  }

  double get result => switch (operation) {
    UncertaintyOperation.add => canonicalA + canonicalB,
    UncertaintyOperation.subtract => canonicalA - canonicalB,
    UncertaintyOperation.multiply => canonicalA * canonicalB,
    UncertaintyOperation.divide => canonicalA / canonicalB,
  };
  double get sensitivityA => switch (operation) {
    UncertaintyOperation.add || UncertaintyOperation.subtract => 1,
    UncertaintyOperation.multiply => canonicalB,
    UncertaintyOperation.divide => 1 / canonicalB,
  };
  double get sensitivityB => switch (operation) {
    UncertaintyOperation.add => 1,
    UncertaintyOperation.subtract => -1,
    UncertaintyOperation.multiply => canonicalA,
    UncertaintyOperation.divide => -canonicalA / (canonicalB * canonicalB),
  };
  double get contributionA => sensitivityA * canonicalUa;
  double get contributionB => sensitivityB * canonicalUb;
  double get varianceA => contributionA * contributionA;
  double get varianceB => contributionB * contributionB;
  double get covarianceTerm => 2 * rho * contributionA * contributionB;
  // Equivalent to cA² + cB² + 2ρ cA cB. The nonnegative decomposition
  // avoids a negative variance from cancellation when |ρ| is close to one.
  double get combinedUncertainty {
    final x = contributionA + rho * contributionB;
    final y = math.sqrt((1 - rho) * (1 + rho)) * contributionB;
    return math.sqrt(x * x + y * y);
  }

  double? get relativePercent =>
      result == 0 ? null : 100 * combinedUncertainty / result.abs();
}
