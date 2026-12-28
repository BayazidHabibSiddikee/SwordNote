import 'dart:math' as math;

import 'matrix_study.dart';
import 'vector_span_study.dart';
import 'vector_study.dart';

enum StateMode { continuous, discrete }

enum StateStability { asymptotic, marginal, unstable }

BigInt _sqrtFloor(BigInt n) {
  if (n <= BigInt.one) return n;
  var x = BigInt.one << ((n.bitLength + 1) ~/ 2);
  while (true) {
    final y = (x + n ~/ x) >> 1;
    if (y >= x) return x;
    x = y;
  }
}

SpanFraction? _sqrtExact(SpanFraction f) {
  if (f.n.isNegative) return null;
  final n = _sqrtFloor(f.n), d = _sqrtFloor(f.d);
  return n * n == f.n && d * d == f.d ? SpanFraction(n, d) : null;
}

final _two = SpanFraction.decimal(2);
final _four = SpanFraction.decimal(4);
double _d(SpanFraction v) => MatrixStudy.approximate(v);

class StateEigenvalue {
  const StateEigenvalue({
    required this.expression,
    required this.real,
    required this.imaginary,
    this.exactReal,
    this.exactDirection,
    this.symbolicDirection,
    this.direction,
  });
  final String expression;
  final double real, imaginary;
  final SpanFraction? exactReal;
  final List<SpanFraction>? exactDirection;
  final String? symbolicDirection;
  final List<double>? direction;
}

/// Exact 2×2 characteristic classification, with separate approximate
/// finite-horizon visualization. No controller or device integration.
class ControlStateStudy {
  ControlStateStudy({
    required this.a,
    required this.mode,
    required Iterable<double> initial,
    required this.horizon,
  }) : initial = List.unmodifiable(initial) {
    if (a.height != 2 ||
        a.width != 2 ||
        this.initial.length != 2 ||
        this.initial.any((v) => !StudyVector.validComponent(v)) ||
        !horizon.isFinite ||
        horizon < 0 ||
        horizon > 100 ||
        (mode == StateMode.discrete && horizon != horizon.roundToDouble())) {
      throw const FormatException(
        'Use a 2×2 matrix, two finite initial coordinates and 0–100 seconds or whole steps.',
      );
    }
  }
  final StudyMatrix a;
  final StateMode mode;
  final List<double> initial;
  final double horizon;
  static const maxSourceLength = 1024;
  static const stableExample =
      'State: continuous [[0,1],[-2,-3]]; x0=[1,0]; t=5';
  static const centerExample =
      'State: continuous [[0,-1],[1,0]]; x0=[1,0]; t=6';
  static const jordanExample = 'State: discrete [[1,1],[0,1]]; x0=[0,1]; n=6';
  static const discreteExample =
      'State: discrete [[0.5,0],[0,0.8]]; x0=[1,1]; n=10';
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*(state|eigen)\s*:', caseSensitive: false).hasMatch(text);
  static ControlStateStudy parse(String text) {
    if (!looksLikeRequest(text) || text.length > maxSourceLength)
      throw const FormatException(
        'Use State: continuous [[0,1],[-2,-3]]; x0=[1,0]; t=5.',
      );
    final prefix = RegExp(
      r'^\s*(state|eigen)\s*:',
      caseSensitive: false,
    ).firstMatch(text)!;
    final rest = text.substring(prefix.end).trim();
    if (prefix[1]!.toLowerCase() == 'eigen')
      return ControlStateStudy(
        a: StudyMatrix.parse(rest),
        mode: StateMode.continuous,
        initial: [1, 0],
        horizon: 5,
      );
    final m = RegExp(
      r'^(continuous|discrete)\s+(.+?)\s*;\s*x0\s*=\s*(\[[^\[\]]+\])\s*;\s*([tn])\s*=\s*(.+)$',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(rest);
    if (m == null)
      throw const FormatException(
        'Write State: continuous MATRIX; x0=[x,y]; t=seconds or State: discrete MATRIX; x0=[x,y]; n=steps.',
      );
    final mode = m[1]!.toLowerCase() == 'continuous'
        ? StateMode.continuous
        : StateMode.discrete;
    if (m[4]!.toLowerCase() != (mode == StateMode.continuous ? 't' : 'n'))
      throw const FormatException(
        'Use t for continuous time and n for discrete steps.',
      );
    final x = StudyMatrix.parseVector(m[3]!);
    return ControlStateStudy(
      a: StudyMatrix.parse(m[2]!),
      mode: mode,
      initial: x.rows.map((r) => r.single),
      horizon: VectorStudy.parseComponent(m[5]!),
    );
  }

  String get request =>
      'State: ${mode.name} ${a.literal}; x0=[${initial.join(',')}]; ${mode == StateMode.continuous ? 't' : 'n'}=$horizon';
  late final trace = a.exact[0][0] + a.exact[1][1];
  late final determinant =
      a.exact[0][0] * a.exact[1][1] - a.exact[0][1] * a.exact[1][0];
  late final discriminant = trace * trace - _four * determinant;
  late final halfTrace = trace / _two;
  bool get repeated => discriminant.isZero;
  bool get complex => discriminant.n.isNegative;
  bool get scalarMatrix =>
      a.exact[0][1].isZero &&
      a.exact[1][0].isZero &&
      a.exact[0][0] == a.exact[1][1];
  bool get defective => repeated && !scalarMatrix;

  String get rootKind => complex
      ? 'Complex conjugate roots'
      : repeated
      ? (defective
            ? 'Repeated root · one eigendirection'
            : 'Repeated root · all directions')
      : 'Distinct real roots';
  String get characteristic => 'λ² − ($trace)λ + ($determinant) = 0';
  late final List<StateEigenvalue> eigenvalues = _roots();

  List<StateEigenvalue> _roots() {
    final mu = _d(halfTrace);
    if (complex) {
      final abs = SpanFraction.zero - discriminant;
      final rt = _sqrtExact(abs);
      final h = rt == null ? null : rt / _two;
      final imag = math.sqrt(_d(abs)) / 2;
      final q = h?.toString() ?? '√($abs)/2';
      final first = SpanFraction.zero - a.exact[0][1];
      final second = a.exact[0][0] - halfTrace;
      return [
        StateEigenvalue(
          expression: '$halfTrace + ($q)i',
          symbolicDirection: '($first, $second − ($q)i)',
          real: mu,
          imaginary: imag,
        ),
        StateEigenvalue(
          expression: '$halfTrace − ($q)i',
          symbolicDirection: '($first, $second + ($q)i)',
          real: mu,
          imaginary: -imag,
        ),
      ];
    }
    final root = _sqrtExact(discriminant);
    if (root != null) {
      final plus = (trace + root) / _two, minus = (trace - root) / _two;
      if (repeated && scalarMatrix)
        return [
          StateEigenvalue(
            expression: plus.toString(),
            real: _d(plus),
            imaginary: 0,
            exactReal: plus,
            exactDirection: List.unmodifiable([
              SpanFraction.one,
              SpanFraction.zero,
            ]),
            direction: const [1, 0],
          ),
          StateEigenvalue(
            expression: plus.toString(),
            real: _d(plus),
            imaginary: 0,
            exactReal: plus,
            exactDirection: List.unmodifiable([
              SpanFraction.zero,
              SpanFraction.one,
            ]),
            direction: const [0, 1],
          ),
        ];
      return [_exactEigen(plus), if (!repeated) _exactEigen(minus)];
    }
    // Avoid subtractive cancellation for a tiny eigenvalue.
    final q = math.sqrt(_d(discriminant)) / 2;
    final far = mu >= 0 ? mu + q : mu - q;
    final near = far == 0 ? 0.0 : _d(determinant) / far;
    final plus = mu >= 0 ? far : near, minus = mu >= 0 ? near : far;
    return [
      _approxEigen('($trace + √($discriminant))/2', plus),
      _approxEigen('($trace − √($discriminant))/2', minus),
    ];
  }

  StateEigenvalue _exactEigen(SpanFraction lambda) {
    final rows = [
      [a.exact[0][0] - lambda, a.exact[0][1]],
      [a.exact[1][0], a.exact[1][1] - lambda],
    ];
    final row = rows.firstWhere((r) => r.any((v) => !v.isZero));
    final v = [SpanFraction.zero - row[1], row[0]];
    for (final r in rows) {
      if (!(r[0] * v[0] + r[1] * v[1]).isZero)
        throw const FormatException('Eigenvector verification failed.');
    }
    return StateEigenvalue(
      expression: lambda.toString(),
      real: _d(lambda),
      imaginary: 0,
      exactReal: lambda,
      exactDirection: List.unmodifiable(v),
      direction: _unit(_d(v[0]), _d(v[1])),
    );
  }

  List<double>? _unit(double x, double y) {
    final peak = math.max(x.abs(), y.abs());
    if (peak == 0 || !peak.isFinite) return null;
    final xx = x / peak, yy = y / peak, n = math.sqrt(xx * xx + yy * yy);
    return List.unmodifiable([xx / n, yy / n]);
  }

  StateEigenvalue _approxEigen(String expression, double lambda) {
    final r1 = [a.rows[0][0] - lambda, a.rows[0][1]],
        r2 = [a.rows[1][0], a.rows[1][1] - lambda];
    final r = vectorNorm(r1) >= vectorNorm(r2) ? r1 : r2;
    var v = _unit(-r[1], r[0]);
    if (v != null) {
      final residual = vectorNorm([
        a.rows[0][0] * v[0] + a.rows[0][1] * v[1] - lambda * v[0],
        a.rows[1][0] * v[0] + a.rows[1][1] * v[1] - lambda * v[1],
      ]);
      final scale = math.max(
        1.0,
        math.max(
          a.rows.expand((r) => r).map((x) => x.abs()).reduce(math.max),
          lambda.abs(),
        ),
      );
      if (!residual.isFinite || residual > 1e-9 * scale) v = null;
    }
    return StateEigenvalue(
      expression: expression,
      symbolicDirection:
          '(${SpanFraction.zero - a.exact[0][1]}, ${a.exact[0][0]} − ($expression))',
      real: lambda,
      imaginary: 0,
      direction: v,
    );
  }

  late final List<SpanFraction> schurTests = List.unmodifiable([
    SpanFraction.one - trace + determinant,
    SpanFraction.one + trace + determinant,
    SpanFraction.one - determinant,
  ]);
  StateStability get stability {
    if (mode == StateMode.continuous) {
      if (determinant.n.isNegative || trace.n.sign > 0)
        return StateStability.unstable;
      if (!determinant.isZero && trace.n.isNegative)
        return StateStability.asymptotic;
      if (trace.isZero && determinant.isZero && defective)
        return StateStability.unstable;
      return StateStability.marginal;
    }
    if (schurTests.any((v) => v.n.isNegative)) return StateStability.unstable;
    if (schurTests.every((v) => v.n.sign > 0)) return StateStability.asymptotic;
    if (defective &&
        (halfTrace == SpanFraction.one ||
            halfTrace == SpanFraction.zero - SpanFraction.one))
      return StateStability.unstable;
    return StateStability.marginal;
  }

  String get stabilityLabel => switch (stability) {
    StateStability.asymptotic => 'Asymptotically stable',
    StateStability.marginal =>
      'Marginally stable (bounded, not decaying for every state)',
    StateStability.unstable => 'Unstable',
  };
  String get stabilityEvidence => mode == StateMode.continuous
      ? 'Continuous: trace = $trace, det = $determinant. Hurwitz requires trace < 0 and det > 0. Boundary Jordan blocks at λ = 0 can grow.'
      : 'Discrete: 1 − trace + det = ${schurTests[0]}, 1 + trace + det = ${schurTests[1]}, 1 − det = ${schurTests[2]}. Strict positivity means both poles are inside the unit disk; repeated defective roots at ±1 can grow.';
  String get summary => '${mode.name} · $stabilityLabel';

  // Finite-horizon classroom samples. Fail visibly for oversized/nonfinite
  // values or undersampled fast oscillation. Exact spectral classification
  // remains available even when a numeric figure cannot be drawn.
  static const maxMagnitude = 1e100;
  bool _safe(List<double> v) =>
      v.every((x) => x.isFinite && x.abs() <= maxMagnitude);
  List<double> _multiply(List<double> x) => [
    a.rows[0][0] * x[0] + a.rows[0][1] * x[1],
    a.rows[1][0] * x[0] + a.rows[1][1] * x[1],
  ];
  late final _exactX = initial.map(SpanFraction.decimal).toList();
  late final _exactAx = List.generate(
    2,
    (i) => a.exact[i][0] * _exactX[0] + a.exact[i][1] * _exactX[1],
  );
  late final _bx = List.generate(
    2,
    (i) => _d(_exactAx[i] - halfTrace * _exactX[i]),
  );
  List<double>? _continuousAt(double t) {
    if (t == 0) return initial;
    if (initial.every((v) => v == 0)) return const [0, 0];
    final mu = _d(halfTrace);
    double c, s;
    if (repeated) {
      final e = math.exp(mu * t);
      c = e;
      s = e * t;
    } else if (complex) {
      final q = math.sqrt(-_d(discriminant)) / 2;
      final e = math.exp(mu * t);
      c = e * math.cos(q * t);
      s = e * math.sin(q * t) / q;
    } else {
      final plus = eigenvalues[0], minus = eigenvalues[1];
      if (plus.exactReal != null && minus.exactReal != null) {
        final gap = plus.exactReal! - minus.exactReal!;
        // Exact modal coefficients prevent cancellation/overflow for
        // initial states lying purely in one eigenspace.
        final p = List.generate(
          2,
          (i) => (_exactAx[i] - minus.exactReal! * _exactX[i]) / gap,
        );
        final q = List.generate(2, (i) => _exactX[i] - p[i]);
        double term(SpanFraction coeff, double lambda) =>
            coeff.isZero ? 0 : _d(coeff) * math.exp(lambda * t);
        final x = List.generate(
          2,
          (i) => term(p[i], plus.real) + term(q[i], minus.real),
        );
        return _safe(x) ? x : null;
      }
      final q = math.sqrt(_d(discriminant)) / 2;
      if ((q * t).abs() < 1e-4) {
        final e = math.exp(mu * t), u = q * t, u2 = u * u;
        c = e * (1 + u2 / 2 + u2 * u2 / 24);
        s = e * t * (1 + u2 / 6 + u2 * u2 / 120);
      } else {
        final ep = math.exp(plus.real * t), em = math.exp(minus.real * t);
        c = (ep + em) / 2;
        s = (ep - em) / (2 * q);
      }
    }
    final x = List.generate(2, (i) => c * initial[i] + s * _bx[i]);
    return _safe(x) ? x : null;
  }

  late final StateTrajectory trajectory = _trajectory();
  StateTrajectory _trajectory() {
    if (mode == StateMode.discrete) {
      final states = <List<double>>[initial];
      for (var k = 1; k <= horizon.toInt(); k++) {
        final next = _multiply(states.last);
        if (!_safe(next))
          return const StateTrajectory.unavailable(
            'State exceeds the numerical figure range; reduce the horizon or magnitude.',
          );
        states.add(List.unmodifiable(next));
      }
      return StateTrajectory(List.unmodifiable(states), 1, null);
    }
    if (horizon == 0) return StateTrajectory([initial], 0, null);
    var count = 120;
    if (complex) {
      final omega = math.sqrt(-_d(discriminant)) / 2;
      count = math.max(count, (omega * horizon * 12 / math.pi).ceil());
      if (count > 720)
        return const StateTrajectory.unavailable(
          'Oscillation is too fast for this plotted horizon; shorten time to resolve it.',
        );
    }
    // Stiff decay can also be under-resolved; show actual sampled points,
    // do not imply that the connecting segments resolve all fast transients.
    final states = <List<double>>[];
    for (var i = 0; i <= count; i++) {
      final x = _continuousAt(horizon * i / count);
      if (x == null)
        return const StateTrajectory.unavailable(
          'State exceeds the numerical figure range; reduce the horizon or magnitude.',
        );
      states.add(List.unmodifiable(x));
    }
    return StateTrajectory(List.unmodifiable(states), horizon / count, null);
  }
}

class StateTrajectory {
  const StateTrajectory(this.states, this.spacing, this.issue);
  const StateTrajectory.unavailable(String message)
    : states = const [],
      spacing = 0,
      issue = message;
  final List<List<double>> states;
  final double spacing;
  final String? issue;
}
