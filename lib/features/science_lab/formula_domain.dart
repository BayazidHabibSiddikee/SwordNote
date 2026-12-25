import 'dart:math' as math;

import 'package:math_expressions/math_expressions.dart';

typedef _Range = ({double low, double high});

/// Bounded exact rational polynomial, multiplied by a common positive
/// denominator so the existing numeric solver can use exact small integers.
class ExactPolynomial {
  ExactPolynomial(this.denominator, List<double> scaled, List<double> reference)
    : scaled = List.unmodifiable(scaled),
      reference = List.unmodifiable(reference);
  final int denominator;
  final List<double> scaled, reference;
  List<double> get coefficients => scaled.map((n) => n / denominator).toList();
  double magnitudeAt(double x) =>
      reference[0] + reference[1] * x.abs() + reference[2] * x * x;
}

class _Rational {
  factory _Rational(BigInt n, BigInt d) {
    if (d == BigInt.zero) throw const FormatException('Zero denominator');
    if (d.isNegative) {
      n = -n;
      d = -d;
    }
    final gcd = n.gcd(d);
    return _Rational._(n ~/ gcd, d ~/ gcd);
  }
  const _Rational._(this.n, this.d);
  final BigInt n, d;
  static final zero = _Rational(BigInt.zero, BigInt.one);
  static final one = _Rational(BigInt.one, BigInt.one);
  static final limit = BigInt.from(1000000);
  bool get isZero => n == BigInt.zero;
  bool get bounded => d <= limit && n.abs() <= limit * d;
  double get value => n.toDouble() / d.toDouble();
  _Rational operator -() => _Rational(-n, d);
  _Rational operator +(_Rational other) =>
      _Rational(n * other.d + other.n * d, d * other.d);
  _Rational operator -(_Rational other) => this + (-other);
  _Rational operator *(_Rational other) => _Rational(n * other.n, d * other.d);
  _Rational operator /(_Rational other) => _Rational(n * other.d, d * other.n);
}

/// Real-domain guards inspect the existing parsed tree without simplifying it.
/// In particular, cancellation must not erase a forbidden denominator.
class FormulaDomain {
  FormulaDomain(Expression expression) {
    _visit(expression);
  }

  final _denominators = <Expression>[];
  final _tangents = <Expression>[];
  final _powers = <Power>[];
  final _logs = <Log>[];
  static const _epsilon = 2.220446049250313e-16;

  Expression _unwrap(Expression e) =>
      e is BoundVariable ? _unwrap(e.value as Expression) : e;

  void _visit(Expression expression) {
    final e = _unwrap(expression);
    if (e is Divide) _denominators.add(e.second);
    if (e is Tan) _tangents.add(e.arg);
    if (e is Power) _powers.add(e);
    if (e is Log) _logs.add(e);
    if (e is BinaryOperator) {
      _visit(e.first);
      _visit(e.second);
    } else if (e is UnaryOperator) {
      _visit(e.exp);
    } else if (e is DefaultFunction) {
      for (final arg in e.args) {
        _visit(arg);
      }
    }
  }

  double? _value(Expression e, ContextModel c) {
    try {
      final n = _unwrap(e).evaluate(EvaluationType.REAL, c);
      return n is num && n.isFinite ? n.toDouble() : null;
    } catch (_) {
      return null;
    }
  }

  // A floating representation of an odd half-turn is not a finite tangent.
  // Allow distinguishable nearby values, but conservatively reject within
  // two machine-epsilon-scaled units of a pole (argument-reduction resolution).
  static bool _nearTanPole(double x) {
    final k = (x / math.pi - .5).roundToDouble();
    final pole = (k + .5) * math.pi;
    return !pole.isFinite ||
        (x - pole).abs() <= 2 * _epsilon * math.max(1.0, x.abs());
  }

  bool allows(ContextModel c) {
    for (final e in _denominators) {
      final n = _value(e, c);
      if (n == null || n == 0) return false;
    }
    for (final e in _tangents) {
      final n = _value(e, c);
      if (n == null || _nearTanPole(n)) return false;
    }
    for (final p in _powers) {
      final base = _value(p.first, c), exponent = _value(p.second, c);
      if (base == null || exponent == null) return false;
      // Use the real school-maths convention: 0^0 is undefined here.
      if (base == 0 && exponent <= 0) return false;
      if (base < 0 && exponent != exponent.truncateToDouble()) return false;
    }
    for (final log in _logs) {
      final base = _value(log.base, c), arg = _value(log.arg, c);
      if (base == null || arg == null || base <= 0 || base == 1 || arg <= 0) {
        return false;
      }
    }
    return true;
  }

  ContextModel _context(Map<String, double> values, String axis, double x) {
    final c = ContextModel();
    for (final entry in values.entries) {
      if (entry.key != axis) c.bindVariableName(entry.key, Number(entry.value));
    }
    c.bindVariableName(axis, Number(x));
    return c;
  }

  // Coefficients c0+c1*x+c2*x². This is intentionally limited, not a
  // general symbolic solver. Fixed variables are actual student inputs.
  List<double>? _quadratic(
    Expression expression,
    String axis,
    Map<String, double> values,
  ) {
    final e = _unwrap(expression);
    List<double>? finite(List<double> p) =>
        p.every((v) => v.isFinite) ? p : null;
    bool constant(List<double> p) => p[1] == 0 && p[2] == 0;
    List<double>? product(List<double> a, List<double> b) {
      final p = List<double>.filled(5, 0);
      for (var i = 0; i < 3; i++) {
        for (var j = 0; j < 3; j++) {
          p[i + j] += a[i] * b[j];
        }
      }
      return p[3] == 0 && p[4] == 0 ? finite(p.take(3).toList()) : null;
    }

    if (e is Number) return finite([e.getConstantValue(), 0, 0]);
    if (e is Variable) {
      if (e.name == axis) return [0, 1, 0];
      final v = values[e.name];
      return v == null ? null : finite([v, 0, 0]);
    }
    if (e is UnaryMinus) {
      final p = _quadratic(e.exp, axis, values);
      return p == null ? null : finite(p.map((n) => -n).toList());
    }
    if (e is BinaryOperator) {
      final a = _quadratic(e.first, axis, values);
      final b = _quadratic(e.second, axis, values);
      if (a == null || b == null) return null;
      if (e is Plus || e is Minus) {
        return finite([
          for (var i = 0; i < 3; i++) a[i] + (e is Plus ? b[i] : -b[i]),
        ]);
      }
      if (e is Times) return product(a, b);
      if (e is Divide && constant(b) && b[0] != 0) {
        return finite(a.map((n) => n / b[0]).toList());
      }
      if (e is Power && constant(b)) {
        if (b[0] == 1) return a;
        if (b[0] == 2) return product(a, a);
      }
      if (constant(a) && constant(b)) {
        final n = _value(e, _context(values, axis, 0));
        return n == null ? null : finite([n, 0, 0]);
      }
    }
    if (e is DefaultFunction &&
        e.args.every((arg) {
          final p = _quadratic(arg, axis, values);
          return p != null && constant(p);
        })) {
      final n = _value(e, _context(values, axis, 0));
      return n == null ? null : finite([n, 0, 0]);
    }
    return null;
  }

  /// For the written balance grammar (bounded decimal literals checked by
  /// FormulaModel), recover decimal literals exactly, not their binary64
  /// approximations. Each literal has at most six fractional digits, so
  /// toStringAsFixed(6) unambiguously recovers its decimal value. Subsequent
  /// operations use reduced BigInt fractions. Variable denominators and
  /// exponents, forbidden powers, and high-degree terms stay unsupported.
  ExactPolynomial? exactQuadratic(Expression expression, String axis) {
    final zero = _Rational.zero, one = _Rational.one;
    final limit = _Rational.limit;
    List<_Rational>? check(List<_Rational> p) =>
        p.every((n) => n.bounded) ? p : null;
    bool constant(List<_Rational> p) => p[1].isZero && p[2].isZero;
    List<_Rational>? product(List<_Rational> a, List<_Rational> b) {
      final p = List<_Rational>.filled(5, zero);
      for (var i = 0; i < 3; i++) {
        for (var j = 0; j < 3; j++) {
          p[i + j] = p[i + j] + a[i] * b[j];
        }
      }
      return p[3].isZero && p[4].isZero ? check(p.take(3).toList()) : null;
    }

    List<_Rational>? visit(Expression input) {
      final e = _unwrap(input);
      if (e is Number) {
        final n = e.getConstantValue();
        if (!n.isFinite || n.abs() > 1000000) return null;
        final text = n.toStringAsFixed(6);
        if (double.parse(text) != n) return null;
        final value = _Rational(BigInt.parse(text.replaceAll('.', '')), limit);
        return [value, zero, zero];
      }
      if (e is Variable) return e.name == axis ? [zero, one, zero] : null;
      if (e is UnaryMinus) return visit(e.exp)?.map((n) => -n).toList();
      if (e is BinaryOperator) {
        final a = visit(e.first), b = visit(e.second);
        if (a == null || b == null) return null;
        if (e is Plus || e is Minus) {
          return check([
            for (var i = 0; i < 3; i++) a[i] + (e is Plus ? b[i] : -b[i]),
          ]);
        }
        if (e is Times) return product(a, b);
        if (e is Divide &&
            constant(b) &&
            !b[0].isZero &&
            !_containsVariable(e.second)) {
          return check(a.map((n) => n / b[0]).toList());
        }
        if (e is Power && constant(b) && !_containsVariable(e.second)) {
          if (b[0].n == b[0].d) return a;
          if (b[0].n == BigInt.two * b[0].d) return product(a, a);
        }
      }
      return null;
    }

    final exact = visit(expression);
    if (exact == null) return null;
    var denominator = BigInt.one;
    for (final c in exact) {
      denominator = denominator ~/ denominator.gcd(c.d) * c.d;
    }
    if (denominator > limit) return null;
    final scaled = [for (final c in exact) c.n * (denominator ~/ c.d)];
    if (scaled.any((n) => n.abs() > limit)) return null;
    // At a balance root the raw residual is evaluated in floating point.
    // Include the sizes of the original two polynomials before subtraction;
    // their cancellation is not a reason to certify extra roots.
    final e = _unwrap(expression);
    final a = e is Minus ? visit(e.first) : null;
    final b = e is Minus ? visit(e.second) : null;
    return ExactPolynomial(
      denominator.toInt(),
      scaled.map((n) => n.toDouble()).toList(),
      [
        for (var i = 0; i < 3; i++)
          a != null && b != null
              ? a[i].value.abs() + b[i].value.abs()
              : exact[i].value.abs(),
      ],
    );
  }

  bool _containsVariable(Expression expression) {
    final e = _unwrap(expression);
    if (e is Variable) return true;
    if (e is BinaryOperator) {
      return _containsVariable(e.first) || _containsVariable(e.second);
    }
    if (e is UnaryOperator) return _containsVariable(e.exp);
    if (e is DefaultFunction) return e.args.any(_containsVariable);
    return false;
  }

  /// Structural polynomial or a single rational quotient. No sampled
  /// fitting or cancellation through original denominators.
  ({List<double> numerator, List<double> denominator})? rationalQuadratic(
    Expression expression,
    String axis,
    Map<String, double> values,
  ) {
    final p = _quadratic(expression, axis, values);
    if (p != null) {
      return (numerator: List.unmodifiable(p), denominator: const [1, 0, 0]);
    }
    final e = _unwrap(expression);
    if (e is! Divide) return null;
    final a = _quadratic(e.first, axis, values);
    final b = _quadratic(e.second, axis, values);
    return a == null || b == null
        ? null
        : (numerator: List.unmodifiable(a), denominator: List.unmodifiable(b));
  }

  _Range? _range(
    Expression e,
    String axis,
    Map<String, double> values,
    double a,
    double b,
  ) {
    final p = _quadratic(e, axis, values);
    if (p != null) {
      double f(double x) => (p[2] * x + p[1]) * x + p[0];
      final vertex = p[2] == 0 ? double.nan : -.5 * (p[1] / p[2]);
      final ys = [f(a), f(b), if (vertex > a && vertex < b) f(vertex)];
      if (ys.every((v) => v.isFinite)) {
        // Near a polynomial root, allow for rounding of Horner evaluation.
        final x = math.max(a.abs(), b.abs());
        final error =
            8 * _epsilon * (p[0].abs() + p[1].abs() * x + p[2].abs() * x * x);
        if (error.isFinite) {
          return (
            low: ys.reduce(math.min) - error,
            high: ys.reduce(math.max) + error,
          );
        }
      }
    }
    // General functions: bounded sample-based evidence, not a proof of
    // continuity. Undefined intermediate values also prevent joining.
    final samples = [
      for (var i = 0; i <= 4; i++)
        _value(e, _context(values, axis, a + (b - a) * i / 4)),
    ];
    if (samples.any((n) => n == null)) return null;
    final ys = samples.cast<double>();
    return (low: ys.reduce(math.min), high: ys.reduce(math.max));
  }

  static bool _containsPeriodic(_Range? r, double offset) {
    if (r == null || !r.low.isFinite || !r.high.isFinite) return true;
    final first = ((r.low - offset) / math.pi).ceilToDouble();
    final last = ((r.high - offset) / math.pi).floorToDouble();
    return first <= last;
  }

  bool _zeroBetween(
    Expression expr,
    String axis,
    Map<String, double> values,
    double a,
    double b,
  ) {
    final e = _unwrap(expr);
    // Factor structure detects even-multiplicity and removable holes without
    // depending on a sign flip or flattening the equation by simplification.
    if (e is Times) {
      return _zeroBetween(e.first, axis, values, a, b) ||
          _zeroBetween(e.second, axis, values, a, b);
    }
    if (e is UnaryMinus) return _zeroBetween(e.exp, axis, values, a, b);
    if (e is Abs) return _zeroBetween(e.arg, axis, values, a, b);
    if (e is Power) return _zeroBetween(e.first, axis, values, a, b);
    if (e is Root) return _zeroBetween(e.arg, axis, values, a, b);
    if (e is Divide) return _zeroBetween(e.first, axis, values, a, b);
    if (e is Sin)
      return _containsPeriodic(_range(e.arg, axis, values, a, b), 0);
    if (e is Cos)
      return _containsPeriodic(_range(e.arg, axis, values, a, b), math.pi / 2);
    if (e is Tan)
      return _containsPeriodic(_range(e.arg, axis, values, a, b), 0);
    final r = _range(e, axis, values, a, b);
    return r == null || (r.low <= 0 && r.high >= 0);
  }

  /// Known forbidden points or bounded evidence of crossing one. The generic
  /// fallback samples five values and can miss complicated narrow holes.
  bool crosses(String axis, Map<String, double> values, double a, double b) {
    for (final e in _denominators) {
      if (_zeroBetween(e, axis, values, a, b)) return true;
    }
    for (final e in _tangents) {
      if (_containsPeriodic(_range(e, axis, values, a, b), math.pi / 2))
        return true;
    }
    for (final p in _powers) {
      final exp = _range(p.second, axis, values, a, b);
      if (exp == null) return true;
      // Exact positive exponents are continuous at zero (real branch where
      // defined). A zero/nonpositive exponent may create a forbidden point.
      if (exp.low <= 0 && _zeroBetween(p.first, axis, values, a, b))
        return true;
    }
    for (final log in _logs) {
      if (_zeroBetween(log.arg, axis, values, a, b)) return true;
    }
    return false;
  }
}
