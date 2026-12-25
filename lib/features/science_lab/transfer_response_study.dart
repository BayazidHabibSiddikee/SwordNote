import 'dart:math' as math;

import 'control_state_study.dart' show StateStability;
import 'matrix_study.dart';
import 'vector_span_study.dart';
import 'vector_study.dart';

enum TransferInput { step, impulse, free }

double _d(SpanFraction x) => MatrixStudy.approximate(x);
final _two = SpanFraction.decimal(2), _four = SpanFraction.decimal(4);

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

String polynomial(List<SpanFraction> c, {String variable = 's'}) {
  final terms = <String>[];
  for (var i = 0; i < c.length; i++) {
    final v = c[i], power = c.length - i - 1;
    if (v.isZero) continue;
    final mag = v.n.isNegative ? SpanFraction.zero - v : v;
    final term = power == 0
        ? mag.toString()
        : '${mag == SpanFraction.one ? '' : '($mag)'}$variable${power == 1 ? '' : '^$power'}';
    terms.add(
      terms.isEmpty
          ? (v.n.isNegative ? '−$term' : term)
          : (v.n.isNegative ? ' − $term' : ' + $term'),
    );
  }
  return terms.isEmpty ? '0' : terms.join();
}

class TransferPole {
  const TransferPole(this.expression, this.real, this.imaginary);
  final String expression;
  final double real, imaginary;
}

class PoleAnalysis {
  PoleAnalysis(this.den);
  final List<SpanFraction> den;
  int get order => den.length - 1;
  SpanFraction get p => den[1] / den[0];
  SpanFraction get q => order == 2 ? den[2] / den[0] : SpanFraction.zero;
  SpanFraction get discriminant => p * p - _four * q;
  late final List<TransferPole> poles = _calculate();
  List<TransferPole> _calculate() {
    if (order == 0) return const [];
    if (order == 1) {
      final r = SpanFraction.zero - p;
      return [TransferPole(r.toString(), _d(r), 0)];
    }
    final tr = SpanFraction.zero - p, mu = tr / _two, disc = discriminant;
    if (disc.n.isNegative) {
      final abs = SpanFraction.zero - disc, rt = _sqrtExact(abs);
      final im = math.sqrt(_d(abs)) / 2;
      final label = rt == null ? '√($abs)/2' : (rt / _two).toString();
      return [
        TransferPole('$mu + ($label)i', _d(mu), im),
        TransferPole('$mu − ($label)i', _d(mu), -im),
      ];
    }
    final root = _sqrtExact(disc);
    if (root != null) {
      final r1 = (tr + root) / _two, r2 = (tr - root) / _two;
      return [
        TransferPole(r1.toString(), _d(r1), 0),
        TransferPole(r2.toString(), _d(r2), 0),
      ];
    }
    final m = _d(mu), g = math.sqrt(_d(disc)) / 2;
    final far = m >= 0 ? m + g : m - g;
    final near = far == 0 ? 0.0 : _d(q) / far;
    return [
      TransferPole('($tr + √($disc))/2', m >= 0 ? far : near, 0),
      TransferPole('($tr − √($disc))/2', m >= 0 ? near : far, 0),
    ];
  }

  String get rootKind => order == 0
      ? 'No external poles'
      : order == 1
      ? 'First-order real pole'
      : discriminant.n.isNegative
      ? 'Complex conjugate poles'
      : discriminant.isZero
      ? 'Repeated real pole'
      : 'Distinct real poles';
  StateStability get stability {
    if (order == 0) return StateStability.asymptotic;
    if (order == 1)
      return p.n.sign > 0
          ? StateStability.asymptotic
          : p.isZero
          ? StateStability.marginal
          : StateStability.unstable;
    if (q.n.isNegative || p.n.isNegative || p.isZero && q.isZero)
      return StateStability.unstable;
    if (p.n.sign > 0 && q.n.sign > 0) return StateStability.asymptotic;
    return StateStability.marginal;
  }

  String get stabilityLabel => switch (stability) {
    StateStability.asymptotic => 'Asymptotically stable',
    StateStability.marginal => 'Marginal (bounded free modes, not asymptotic)',
    StateStability.unstable => 'Unstable',
  };
}

class TransferResponseStudy {
  TransferResponseStudy({
    required Iterable<double> numerator,
    required Iterable<double> denominator,
    required this.input,
    required this.amplitude,
    required Iterable<double> initial,
    required this.horizon,
  }) : numerator = List.unmodifiable(numerator),
       denominator = List.unmodifiable(denominator),
       initial = List.unmodifiable(initial) {
    if (this.denominator.length < 2 ||
        this.denominator.length > 3 ||
        this.denominator.first == 0 ||
        this.numerator.isEmpty ||
        this.numerator.length >= this.denominator.length ||
        this.initial.length != this.denominator.length - 1 ||
        [
          ...this.numerator,
          ...this.denominator,
          ...this.initial,
          amplitude,
        ].any((v) => !StudyVector.validComponent(v)) ||
        !horizon.isFinite ||
        horizon < 0 ||
        horizon > 100 ||
        (input == TransferInput.free && amplitude != 0)) {
      throw const FormatException(
        'Use denominator degree 1 or 2 with nonzero leading coefficient, a strictly proper numerator, matching initial values, 0–100 s, and amplitude 0 for free response.',
      );
    }
  }
  final List<double> numerator, denominator, initial;
  final TransferInput input;
  final double amplitude, horizon;
  int get order => denominator.length - 1;
  static const maxSourceLength = 1024;
  static const firstExample =
      'Transfer: [1] / [1,2]; input=step; amplitude=1; initial=[0]; t=5';
  static const secondExample =
      'Transfer: [4] / [1,2,4]; input=step; amplitude=1; initial=[0,0]; t=8';
  static const criticalExample =
      'Transfer: [1] / [1,2,1]; input=impulse; amplitude=1; initial=[0,0]; t=6';
  static const cancellationExample =
      'Transfer: [1,-1] / [1,1,-2]; input=step; amplitude=1; initial=[1,0]; t=4';
  static const freeExample =
      'Transfer: [1] / [1,0,4]; input=free; amplitude=0; initial=[1,0]; t=6';
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*(transfer|tf)\s*:', caseSensitive: false).hasMatch(text);
  static TransferResponseStudy parse(String text) {
    if (!looksLikeRequest(text) || text.length > maxSourceLength)
      throw const FormatException(
        'Use Transfer: [1] / [1,2]; input=step; amplitude=1; initial=[0]; t=5.',
      );
    final m = RegExp(
      r'^\s*(?:transfer|tf)\s*:\s*(\[[^\[\]]+\])\s*/\s*(\[[^\[\]]+\])\s*;\s*input\s*=\s*(step|impulse|free)\s*;\s*amplitude\s*=\s*([^;]+)\s*;\s*initial\s*=\s*(\[[^\[\]]+\])\s*;\s*t\s*=\s*(.+)$',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(text);
    if (m == null)
      throw const FormatException(
        'Write coefficients in descending powers, then input=step/impulse/free; amplitude=...; initial=[...]; t=seconds.',
      );
    List<double> arr(int i) =>
        StudyMatrix.parseVector(m[i]!).rows.map((r) => r.single).toList();
    return TransferResponseStudy(
      numerator: arr(1),
      denominator: arr(2),
      input: TransferInput.values.byName(m[3]!.toLowerCase()),
      amplitude: VectorStudy.parseComponent(m[4]!),
      initial: arr(5),
      horizon: VectorStudy.parseComponent(m[6]!),
    );
  }

  String get request =>
      'Transfer: [${numerator.join(',')}] / [${denominator.join(',')}]; input=${input.name}; amplitude=$amplitude; initial=[${initial.join(',')}]; t=$horizon';
  late final numExact = List<SpanFraction>.unmodifiable(
    numerator.map(SpanFraction.decimal),
  );
  late final denExact = List<SpanFraction>.unmodifiable(
    denominator.map(SpanFraction.decimal),
  );
  late final initExact = List<SpanFraction>.unmodifiable(
    initial.map(SpanFraction.decimal),
  );
  late final original = PoleAnalysis(denExact);
  bool get zeroTransfer => numExact.every((v) => v.isZero);
  SpanFraction? get zero => numExact.length == 2 && !numExact[0].isZero
      ? (SpanFraction.zero - numExact[1]) / numExact[0]
      : null;
  late final bool canceled =
      zero != null &&
      order == 2 &&
      (denExact[0] * zero! * zero! + denExact[1] * zero! + denExact[2]).isZero;
  late final List<SpanFraction> reducedDen = List.unmodifiable(
    zeroTransfer
        ? [SpanFraction.one]
        : canceled
        ? [denExact[0], denExact[1] + denExact[0] * zero!]
        : denExact,
  );
  late final List<SpanFraction> reducedNum = List.unmodifiable(
    zeroTransfer
        ? [SpanFraction.zero]
        : canceled
        ? [numExact[0]]
        : numExact,
  );
  late final external = PoleAnalysis(reducedDen);
  String get transfer =>
      'G(s) = (${polynomial(numExact)}) / (${polynomial(denExact)})';
  String get reducedTransfer =>
      'G(s) = (${polynomial(reducedNum)}) / (${polynomial(reducedDen)})';
  String get ode => order == 1
      ? '(${denExact[0]})y′ + (${denExact[1]})y = (${numExact.last})u'
      : '(${denExact[0]})y″ + (${denExact[1]})y′ + (${denExact[2]})y = ${numExact.length == 2 ? '(${numExact[0]})u′ + ' : ''}(${numExact.last})u';
  String get laplaceInitial {
    final extra = order == 1
        ? [denExact[0] * initExact[0]]
        : [
            denExact[0] * initExact[0],
            denExact[0] * initExact[1] + denExact[1] * initExact[0],
          ];
    return '(${polynomial(denExact)})Y(s) = (${polynomial(numExact)})U(s) + (${polynomial(extra)})';
  }

  String get impulseExpression {
    if (zeroTransfer) return 'h(t) = 0';
    final d = external;
    final b0 = reducedNum.last / reducedDen.first;
    final b1 = reducedNum.length == 2
        ? reducedNum.first / reducedDen.first
        : SpanFraction.zero;
    if (d.order == 1) {
      final r = SpanFraction.zero - d.p;
      return 'h(t) = ($b0)e^(($r)t)';
    }
    final mu = (SpanFraction.zero - d.p) / _two, disc = d.discriminant;
    if (disc.isZero) return 'h(t) = e^(($mu)t)[($b1) + (${b0 + b1 * mu})t]';
    if (disc.n.isNegative) {
      final abs = SpanFraction.zero - disc, root = _sqrtExact(abs);
      final beta = root == null ? '√($abs)/2' : (root / _two).toString();
      return 'h(t) = e^(($mu)t)[($b1)cos(βt) + (${b0 + b1 * mu}) sin(βt)/β], β = $beta';
    }
    final root = _sqrtExact(disc);
    if (root != null) {
      final r1 = mu + root / _two, r2 = mu - root / _two;
      final k1 = (b1 * r1 + b0) / (r1 - r2), k2 = (b1 * r2 + b0) / (r2 - r1);
      return 'h(t) = ($k1)e^(($r1)t) + ($k2)e^(($r2)t)';
    }
    return 'h(t) = R₁e^(λ₁t) + R₂e^(λ₂t), Rᵢ = (($b1)λᵢ + ($b0))/(λᵢ − λⱼ), j ≠ i';
  }

  String get inputTransform => switch (input) {
    TransferInput.step => 'U(s) = ${SpanFraction.decimal(amplitude)}/s',
    TransferInput.impulse => 'U(s) = ${SpanFraction.decimal(amplitude)}',
    TransferInput.free => 'U(s) = 0',
  };
  SpanFraction? get dcGain =>
      reducedDen.last.isZero ? null : reducedNum.last / reducedDen.last;
  bool get biboStable => external.stability == StateStability.asymptotic;
  SpanFraction? get stepFinal =>
      input == TransferInput.step && biboStable && dcGain != null
      ? dcGain! * SpanFraction.decimal(amplitude)
      : null;
  String get summary =>
      '${order == 1 ? 'First' : 'Second'}-order · ${input.name} · ${biboStable ? 'BIBO stable' : 'not BIBO stable'}';

  // Exact poles/zero cancellation and IC derive from rational canonical
  // decimals. Numeric inverse Laplace response uses matrix exponential of
  // a bounded companion realization, including a constant-input state
  // for the step. No finite-difference integration of the differential
  // equation (and no assumptions about canceled internal modes).
  late final ResponseCurve curve = _curve();
  ResponseCurve _curve() {
    if (horizon == 0) {
      final z = input == TransferInput.impulse && !zeroTransfer
          ? _d(
                  reducedNum.length == reducedDen.length - 1
                      ? reducedNum.first / reducedDen.first
                      : SpanFraction.zero,
                ) *
                amplitude
          : 0.0;
      return ResponseCurve([ResponsePoint(0, z, initial[0])], null);
    }
    int count = 120;
    for (final analysis in [original, external]) {
      for (final p in analysis.poles) {
        count = math.max(
          count,
          (p.imaginary.abs() * horizon * 12 / math.pi).ceil(),
        );
      }
    }
    if (count > 720)
      return const ResponseCurve(
        [],
        'Oscillation too rapid for this horizon; shorten the plotted interval.',
      );
    final points = <ResponsePoint>[];
    try {
      final origA = _companion(denExact);
      final extA = zeroTransfer ? null : _companion(reducedDen);
      final extB = extA == null
          ? null
          : List.generate(extA.length, (i) => i == extA.length - 1 ? 1.0 : 0.0);
      final extC = extA == null
          ? null
          : List.generate(extA.length, (i) {
              final j = reducedNum.length - i - 1;
              return j < 0 ? 0.0 : _d(reducedNum[j] / reducedDen[0]);
            });
      for (var k = 0; k <= count; k++) {
        final t = horizon * k / count;
        var free = 0.0, forced = 0.0;
        if (initial.any((x) => x != 0)) free = _dot(_exp(origA, t)[0], initial);
        if (input != TransferInput.free && amplitude != 0 && extA != null) {
          List<double> state;
          if (input == TransferInput.impulse) {
            state = _exp(
              extA,
              t,
            ).map((r) => _dot(r, extB!) * amplitude).toList();
          } else {
            final aug = List.generate(
              extA.length + 1,
              (i) => i == extA.length
                  ? List.filled(extA.length + 1, 0.0)
                  : [...extA[i], extB![i]],
            );
            final e = _exp(aug, t);
            state = List.generate(extA.length, (i) => e[i].last * amplitude);
          }
          forced = _dot(extC!, state);
        }
        final point = ResponsePoint(t, forced, free);
        if ([
          forced,
          free,
          point.total,
        ].any((v) => !v.isFinite || v.abs() > 1e100))
          throw const FormatException(
            'Response exceeds numerical figure range.',
          );
        points.add(point);
      }
      return ResponseCurve(List.unmodifiable(points), null);
    } on FormatException catch (e) {
      return ResponseCurve(
        const [],
        '${e.message} Exact transfer and pole results remain available; reduce coefficients or horizon.',
      );
    }
  }

  static List<List<double>> _companion(List<SpanFraction> d) {
    final a = d.map((v) => _d(v / d.first)).toList();
    if (a.any((v) => !v.isFinite || v.abs() > 1e6))
      throw const FormatException(
        'Normalized coefficients exceed classroom numerical range.',
      );
    return a.length == 2
        ? [
            [-a[1]],
          ]
        : [
            [0, 1],
            [-a[2], -a[1]],
          ];
  }

  static double _dot(List<double> a, List<double> b) {
    var sum = 0.0;
    for (var i = 0; i < a.length; i++) sum += a[i] * b[i];
    return sum;
  }

  static List<List<double>> _mul(List<List<double>> a, List<List<double>> b) {
    final n = a.length;
    final c = List.generate(
      n,
      (i) => List.generate(n, (j) {
        var sum = 0.0;
        for (var k = 0; k < n; k++) sum += a[i][k] * b[k][j];
        if (!sum.isFinite || sum.abs() > 1e100)
          throw const FormatException(
            'Matrix exponential exceeds numerical figure range.',
          );
        return sum;
      }),
    );
    return c;
  }

  static List<List<double>> _exp(List<List<double>> a, double t) {
    final n = a.length;
    final identity = List.generate(
      n,
      (i) => List.generate(n, (j) => i == j ? 1.0 : 0.0),
    );
    if (t == 0) return identity;
    var norm = a
        .map((r) => r.fold(0.0, (sum, x) => sum + x.abs()) * t)
        .reduce(math.max);
    var scale = 1.0, squares = 0;
    while (norm > .5) {
      norm /= 2;
      scale *= 2;
      squares++;
      if (squares > 48)
        throw const FormatException(
          'Matrix exponential scale exceeds classroom range.',
        );
    }
    final m = a.map((r) => r.map((x) => x * t / scale).toList()).toList();
    var term = identity, result = identity;
    // At infinity norm <= 0.5 the tail after 24 terms is negligible
    // compared with double precision. Squaring can still amplify
    // conditioning errors; the curves are explicitly numeric estimates.
    for (var k = 1; k <= 24; k++) {
      term = _mul(term, m).map((r) => r.map((x) => x / k).toList()).toList();
      result = List.generate(
        n,
        (i) => List.generate(n, (j) => result[i][j] + term[i][j]),
      );
    }
    for (var k = 0; k < squares; k++) result = _mul(result, result);
    return result;
  }
}

class ResponsePoint {
  const ResponsePoint(this.time, this.forced, this.free);
  final double time, forced, free;
  double get total => forced + free;
}

class ResponseCurve {
  const ResponseCurve(this.points, this.issue);
  final List<ResponsePoint> points;
  final String? issue;
}
