import 'dart:math' as math;
import 'dart:typed_data';

import 'formula_engine.dart';

enum FormulaSolveStatus {
  invalid,
  unsupported,
  uncertain,
  none,
  unique,
  multiple,
  identity,
}

typedef FormulaSolution = ({double value, double output});

class FormulaSolveResult {
  FormulaSolveResult(
    this.status,
    this.message, {
    List<FormulaSolution> solutions = const [],
    this.coefficients,
    this.balanceDenominator,
  }) : solutions = List.unmodifiable(solutions);
  final FormulaSolveStatus status;
  final String message;
  final List<FormulaSolution> solutions;

  /// Coefficients in order constant, linear, quadratic, after moving target
  /// to the left and (for a rational equation) multiplying by the denominator.
  final List<double>? coefficients;
  final int? balanceDenominator;
}

/// Solve a structurally recognized polynomial of degree <=2, or one quotient
/// of such polynomials. Never infer polynomial degree from sampled points.
class FormulaSolver {
  static const _eps = 2.220446049250313e-16;

  // Exact dyadic arithmetic on the already extracted binary64 coefficients.
  // In particular, an endpoint whose rounded evaluation is zero need not
  // be an exact root of those coefficients. This is not symbolic arithmetic
  // on the original expression, which is checked separately.
  static (BigInt, int) _dyadic(double x) {
    final bytes = ByteData(8)..setFloat64(0, x);
    final hi = bytes.getUint32(0), lo = bytes.getUint32(4);
    final exponent = (hi >> 20) & 0x7ff;
    var mantissa = (BigInt.from(hi & 0xfffff) << 32) | BigInt.from(lo);
    if (exponent != 0) mantissa |= BigInt.one << 52;
    if ((hi & 0x80000000) != 0) mantissa = -mantissa;
    return (mantissa, (exponent == 0 ? 1 : exponent) - 1023 - 52);
  }

  static bool _exactZero(List<double> c, double x) {
    final (m, e) = _dyadic(x);
    final terms = <(BigInt, int)>[];
    var power = BigInt.one;
    for (var i = 0; i < 3; i++) {
      final (coefficient, exponent) = _dyadic(c[i]);
      final term = coefficient * power;
      if (term != BigInt.zero) terms.add((term, exponent + i * e));
      power *= m;
    }
    if (terms.isEmpty) return true;
    final shift = terms.map((t) => t.$2).reduce(math.min);
    var sum = BigInt.zero;
    for (final (mantissa, exponent) in terms) {
      sum += mantissa << (exponent - shift);
    }
    return sum == BigInt.zero;
  }

  static FormulaSolveResult solve({
    required FormulaModel model,
    required String axis,
    required Map<String, double> values,
    required double target,
    required double lower,
    required double upper,
  }) {
    final exact = model.output == 'difference' && target == 0
        ? model.exactQuadratic(axis)
        : null;
    FormulaSolveResult result(
      FormulaSolveStatus s,
      String m, {
      List<FormulaSolution> roots = const [],
      List<double>? coefficients,
    }) => FormulaSolveResult(
      s,
      m,
      solutions: roots,
      coefficients: coefficients,
      balanceDenominator: exact?.denominator,
    );

    final variable = model.variables.where((v) => v.symbol == axis).firstOrNull;
    if (variable == null ||
        !target.isFinite ||
        !lower.isFinite ||
        !upper.isFinite ||
        lower < variable.min ||
        upper > variable.max ||
        lower >= upper) {
      return result(
        FormulaSolveStatus.invalid,
        'Enter a finite target and a valid interval within the model bounds.',
      );
    }
    final fixedValid = model.variables.where((v) => v.symbol != axis).every((
      v,
    ) {
      final n = values[v.symbol];
      return n != null && n.isFinite && n >= v.min && n <= v.max;
    });
    if (!fixedValid)
      return result(
        FormulaSolveStatus.invalid,
        'Correct the fixed input values in the original worksheet.',
      );
    final form = exact == null
        ? model.rationalQuadratic(axis, values)
        : (numerator: exact.coefficients, denominator: const [1.0, 0.0, 0.0]);
    if (form == null) {
      return result(
        FormulaSolveStatus.unsupported,
        'This solver handles polynomial relationships up to degree two, or one quotient of them. No roots are guessed for other expressions.',
      );
    }
    final n = form.numerator, d = form.denominator;
    if (d.every((x) => x == 0)) {
      return result(
        FormulaSolveStatus.invalid,
        'The denominator is zero throughout this interval.',
      );
    }
    final c = <double>[];
    for (var i = 0; i < 3; i++) {
      if (exact != null) {
        c.add(exact.scaled[i]);
        continue;
      }
      final product = target * d[i], delta = n[i] - product;
      if (!product.isFinite ||
          !delta.isFinite ||
          (target != 0 && d[i] != 0 && product == 0) ||
          (product != 0 && delta == n[i]) ||
          (n[i] != 0 && delta == -product)) {
        return result(
          FormulaSolveStatus.uncertain,
          'The coefficients lose significant information at this numerical scale.',
        );
      }
      c.add(delta);
    }
    final coefficients = List<double>.unmodifiable(c);
    double? evaluate(double x) => model.evaluate({...values, axis: x});
    if (c.every((x) => x == 0)) {
      if (![
        lower,
        (lower + upper) / 2,
        upper,
      ].any((x) => evaluate(x) != null)) {
        return result(
          FormulaSolveStatus.uncertain,
          'The algebraic identity has no verified defined sample in this interval.',
          coefficients: coefficients,
        );
      }
      return result(
        FormulaSolveStatus.identity,
        'The equation is an identity for admissible inputs in this interval; there is no unique solution. Original domain restrictions still apply.',
        coefficients: coefficients,
      );
    }
    final scale = c.map((x) => x.abs()).reduce(math.max);
    final a = c[2] / scale, b = c[1] / scale, k = c[0] / scale;
    if (![a, b, k].every((x) => x.isFinite) ||
        (a == 0 && c[2] != 0) ||
        (b == 0 && c[1] != 0) ||
        (k == 0 && c[0] != 0)) {
      return result(
        FormulaSolveStatus.uncertain,
        'The scaled equation is below supported numerical precision.',
        coefficients: coefficients,
      );
    }
    final candidates = <double>[];
    if (a == 0) {
      if (b != 0) candidates.add(-k / b);
    } else {
      final bb = b * b, fourac = 4 * a * k;
      // Small integral coefficients have an exactly representable unscaled
      // discriminant. Avoid creating a false repeated root or splitting a
      // genuine repeated root just by normalizing the coefficients.
      final integral = c.every(
        (n) => n.abs() <= 1000000 && n == n.truncateToDouble(),
      );
      final discriminant = integral
          ? (c[1] * c[1] - 4 * c[2] * c[0]) / (scale * scale)
          : bb - fourac;
      if ((b != 0 && bb == 0) ||
          (a != 0 && k != 0 && fourac == 0) ||
          !discriminant.isFinite ||
          (!integral &&
              discriminant != 0 &&
              discriminant.abs() <= 8 * _eps * (bb.abs() + fourac.abs()))) {
        return result(
          FormulaSolveStatus.uncertain,
          'The discriminant is too close to numerical cancellation to distinguish the roots reliably.',
          coefficients: coefficients,
        );
      }
      if (discriminant == 0) {
        candidates.add(-b / (2 * a));
      } else if (discriminant > 0) {
        final root = math.sqrt(discriminant);
        final q = -.5 * (b + (b < 0 ? -root : root));
        if (q == 0) {
          return result(
            FormulaSolveStatus.uncertain,
            'The roots are below supported numerical precision.',
            coefficients: coefficients,
          );
        }
        candidates.addAll([q / a, k / q]);
      }
    }
    if (candidates.any((x) => !x.isFinite)) {
      return result(
        FormulaSolveStatus.uncertain,
        'A candidate lies outside finite numerical precision.',
        coefficients: coefficients,
      );
    }
    candidates.sort();
    final solutions = <FormulaSolution>[];
    var uncertain = false;
    for (final candidate in candidates) {
      // Never promote an out-of-bounds root to a verified endpoint by
      // rounding/clamping. A relative margin flags ambiguous membership
      // without swallowing distinct, very small roots across zero.
      if (candidate < lower || candidate > upper) {
        final bound = candidate < lower ? lower : upper;
        final margin = 16 * _eps * math.max(candidate.abs(), bound.abs());
        if ((candidate - bound).abs() <= margin) uncertain = true;
        continue;
      }
      final x = candidate;
      // Near an interval edge, a merely rounded candidate cannot establish
      // membership. Exact dyadic roots retain endpoint and near-edge controls.
      bool near(double bound) =>
          (x - bound).abs() <= 16 * _eps * math.max(x.abs(), bound.abs());
      if ((near(lower) || near(upper)) && !_exactZero(c, x)) {
        uncertain = true;
        continue;
      }
      // Cross multiplication can create roots at a zero denominator. Verify
      // the original equation and its domain; never accept these candidates.
      final output = evaluate(x);
      if (output == null) {
        // Accepted exact balances have no variable-dependent domain holes.
        // A failed original evaluation is uncertainty, not proof of no root.
        if (exact != null) uncertain = true;
        continue;
      }
      if (exact == null && (x == lower || x == upper) && output != target) {
        uncertain = true;
        continue;
      }
      if (model.crossesKnownDomainBreak(axis, values, x, x)) {
        uncertain = true;
        continue;
      }
      // Verify the original (not cross-multiplied) relation; polynomial
      // cancellation tolerance comes from numerator term scale and denominator.
      final ax = x.abs(), den = (d[2] * x + d[1]) * x + d[0];
      final numMagnitude = n[0].abs() + n[1].abs() * ax + n[2].abs() * ax * ax;
      final outputScale = math.max(
        math.max(output.abs(), target.abs()),
        math.max(numMagnitude / den.abs(), exact?.magnitudeAt(x) ?? 0),
      );
      final tolerance = 128 * _eps * outputScale;
      if (!tolerance.isFinite || (output - target).abs() > tolerance) {
        uncertain = true;
        continue;
      }
      if (solutions.any((s) => s.value == x)) {
        uncertain = true;
        continue;
      }
      solutions.add((value: x, output: output));
    }
    if (uncertain)
      return result(
        FormulaSolveStatus.uncertain,
        'Numerical verification could not reliably resolve every candidate.',
        coefficients: coefficients,
      );
    if (solutions.isEmpty)
      return result(
        FormulaSolveStatus.none,
        'No admissible root in the selected bounded interval for this supported equation.',
        coefficients: coefficients,
      );
    return result(
      solutions.length == 1
          ? FormulaSolveStatus.unique
          : FormulaSolveStatus.multiple,
      solutions.length == 1
          ? 'One verified numerical solution in the selected interval.'
          : '${solutions.length} verified numerical solutions in the selected interval.',
      roots: solutions,
      coefficients: coefficients,
    );
  }
}
