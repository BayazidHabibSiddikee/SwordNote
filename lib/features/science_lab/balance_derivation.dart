import 'dart:math' as math;

import 'formula_domain.dart';
import 'formula_solve.dart';
import 'written_solve_problem.dart';

class BalanceStep {
  const BalanceStep(this.title, this.expression, this.explanation);
  final String title, expression, explanation;
}

/// A worked solution generated only from the exact structural coefficients
/// of an accepted written balance. The algebraic candidates are global to that
/// polynomial; the bounded numerical solver remains authoritative for
/// accepting a candidate in the student's current interval.
class BalanceDerivation {
  BalanceDerivation._(List<BalanceStep> steps, List<String> exactRoots)
    : steps = List.unmodifiable(steps),
      exactRoots = List.unmodifiable(exactRoots);

  final List<BalanceStep> steps;
  final List<String> exactRoots;
  List<String> get reportLines => [
    'Worked algebra and bounded verification:',
    for (final step in steps) ...[
      '${step.title}: ${step.expression}',
      step.explanation,
    ],
  ];

  static String _signed(BigInt n) =>
      n.isNegative ? '−${n.abs()}' : n.toString();

  static String _fraction(BigInt numerator, BigInt denominator) {
    if (denominator.isNegative) {
      numerator = -numerator;
      denominator = -denominator;
    }
    final g = numerator.gcd(denominator);
    final n = numerator ~/ g, d = denominator ~/ g;
    return d == BigInt.one ? _signed(n) : '${_signed(n)}/$d';
  }

  static String _polynomial(List<double> coefficients, int scale, String axis) {
    final parts = <String>[];
    for (var i = 2; i >= 0; i--) {
      final n = BigInt.from(coefficients[i]);
      if (n == BigInt.zero) continue;
      final variable = i == 2
          ? '${axis}²'
          : i == 1
          ? axis
          : '';
      final magnitude = _fraction(n.abs(), BigInt.from(scale));
      final term = variable.isEmpty
          ? magnitude
          : magnitude == '1'
          ? variable
          : magnitude.contains('/')
          ? '($magnitude)$variable'
          : '$magnitude$variable';
      parts.add(
        parts.isEmpty
            ? (n.isNegative ? '−$term' : term)
            : (n.isNegative ? ' − $term' : ' + $term'),
      );
    }
    return parts.isEmpty ? '0' : parts.join();
  }

  static String _poly(ExactPolynomial p, String axis) =>
      _polynomial(p.scaled, p.denominator, axis);

  static BalanceDerivation? tryBuild({
    required WrittenSolveProblem? problem,
    required FormulaSolveResult result,
    required double lower,
    required double upper,
  }) {
    final sides = problem?.sides;
    if (problem == null ||
        sides == null ||
        problem.target != 0 ||
        result.status == FormulaSolveStatus.invalid ||
        result.status == FormulaSolveStatus.unsupported ||
        !lower.isFinite ||
        !upper.isFinite ||
        lower >= upper ||
        lower < problem.lower ||
        upper > problem.upper)
      return null;
    final axis = problem.unknown;
    final aSide = sides.left.exactQuadratic(axis);
    final bSide = sides.right.exactQuadratic(axis);
    final p = problem.model.exactQuadratic(axis);
    final solved = result.coefficients;
    if (aSide == null ||
        bSide == null ||
        p == null ||
        solved == null ||
        solved.length != 3 ||
        result.balanceDenominator != p.denominator)
      return null;
    // Independently check the printed side subtraction against the exact
    // residual and the authoritative solver's cleared integer coefficients.
    for (var i = 0; i < 3; i++) {
      final la = BigInt.from(aSide.scaled[i]),
          lb = BigInt.from(bSide.scaled[i]);
      final da = BigInt.from(aSide.denominator),
          db = BigInt.from(bSide.denominator);
      final dp = BigInt.from(p.denominator), c = BigInt.from(p.scaled[i]);
      if ((la * db - lb * da) * dp != c * da * db || solved[i] != p.scaled[i])
        return null;
    }
    final left = sides.left.equation.split(' = ').last;
    final right = sides.right.equation.split(' = ').last;
    final l = _poly(aSide, axis), r = _poly(bSide, axis);
    final steps = <BalanceStep>[
      BalanceStep(
        'Original equation',
        '$left = $right',
        'Keep the learner’s original two expressions; no new terms are inferred.',
      ),
      BalanceStep(
        'Collect like terms',
        '$l = $r',
        'Expand and collect exact rational coefficients on each side.',
      ),
      BalanceStep(
        'Subtract the right side',
        '($l) − ($r) = 0',
        'Subtract the same expression on both sides, preserving equality.',
      ),
      BalanceStep(
        'Combine coefficients',
        '${_poly(p, axis)} = 0',
        'Combine corresponding constant, linear and quadratic terms.',
      ),
      if (p.denominator > 1)
        BalanceStep(
          'Clear constant denominators',
          '${_polynomial(p.scaled, 1, axis)} = 0',
          'Multiply both sides by the same positive nonzero number, ${p.denominator}.',
        ),
    ];
    final c = BigInt.from(p.scaled[0]);
    final b = BigInt.from(p.scaled[1]);
    final a = BigInt.from(p.scaled[2]);
    final zero = BigInt.zero;
    final roots = <String>[];
    if (a == zero && b == zero) {
      steps.add(
        BalanceStep(
          c == zero ? 'Identity' : 'Contradiction',
          '${_signed(c)} = 0',
          c == zero
              ? 'True for every admissible real input; the equation has no isolated root.'
              : 'A nonzero constant cannot equal zero; there are no real solutions.',
        ),
      );
    } else if (a == zero) {
      steps.add(
        BalanceStep(
          'Isolate the unknown',
          '${_polynomial([0, b.toDouble(), 0], 1, axis)} = ${_signed(-c)}',
          'Subtract the constant term from both sides.',
        ),
      );
      final root = _fraction(-c, b);
      roots.add(root);
      steps.add(
        BalanceStep(
          'Divide by the linear coefficient',
          '$axis = $root',
          'Divide both sides by the nonzero coefficient ${_signed(b)}. This is the exact algebraic candidate.',
        ),
      );
    } else {
      final delta = b * b - BigInt.from(4) * a * c;
      steps.add(
        BalanceStep(
          'Calculate the discriminant',
          'Δ = (${_signed(b)})² − 4(${_signed(a)})(${_signed(c)}) = ${_signed(delta)}',
          'Use Δ = b² − 4ac for the cleared polynomial. Its sign gives the number of real algebraic roots.',
        ),
      );
      if (delta.isNegative) {
        steps.add(
          const BalanceStep(
            'No real roots',
            'Δ < 0',
            'A negative discriminant has no real square root.',
          ),
        );
      } else {
        final den = BigInt.two * a;
        final n = -b;
        steps.add(
          BalanceStep(
            'Substitute in the quadratic formula',
            '$axis = (${_signed(n)} ± √$delta) / (${_signed(den)})',
            'Use the exact coefficients in (−b ± √Δ)/(2a); a zero discriminant gives a repeated root.',
          ),
        );
        // The discriminant is a bounded integer (<=5e12). The approximate
        // square root is used only to propose an integer, verified exactly.
        final square = BigInt.from(math.sqrt(delta.toDouble()).round());
        if (square * square == delta) {
          final numerators = delta == zero
              ? [n]
              : a.isNegative
              ? [n + square, n - square]
              : [n - square, n + square];
          roots.addAll(numerators.map((v) => _fraction(v, den)));
        } else {
          // Normalize a negative denominator. The ± pair remains equivalent.
          final top = den.isNegative ? -n : n, bottom = den.abs();
          roots.addAll([
            '(${_signed(top)} − √$delta)/$bottom',
            '(${_signed(top)} + √$delta)/$bottom',
          ]);
        }
        steps.add(
          BalanceStep(
            delta == zero
                ? 'Repeated exact root'
                : 'Exact algebraic candidates',
            roots.map((s) => '$axis = $s').join(' or '),
            square * square == delta
                ? 'Reduce the resulting rational fraction(s).'
                : 'Keep the radical exact rather than rounding it to decide equality.',
          ),
        );
      }
    }
    final verified = result.solutions
        .map((v) => '$axis ≈ ${v.value}')
        .join(' or ');
    final explanation = switch (result.status) {
      FormulaSolveStatus.unique || FormulaSolveStatus.multiple =>
        'Verified numerically in this interval: $verified. Algebraic candidates above are not automatically accepted outside the selected interval.',
      FormulaSolveStatus.none => 'The bounded numerical solver found no admissible root in this interval.',
      FormulaSolveStatus.identity => 'All admissible inputs in this interval satisfy the algebraic identity; no isolated root.',
      _ => 'Numerical verification could not reliably resolve every candidate in this interval. The exact algebra above does not certify a bounded numerical solution.',
    };
    steps.add(
      BalanceStep(
        'Check the selected interval',
        '[$lower, $upper]',
        explanation,
      ),
    );
    return BalanceDerivation._(steps, roots);
  }
}
