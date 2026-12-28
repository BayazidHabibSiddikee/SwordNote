import 'dart:math' as math;

import 'exact_control_coefficient.dart';
import 'vector_span_study.dart';
import 'z_transform_study.dart' show zNumber;

SpanFraction _f(int n) => SpanFraction(BigInt.from(n), BigInt.one);
final _zero = _f(0), _one = _f(1);
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);

enum RcSamplingMethod {
  forward('Forward Euler'),
  backward('Backward Euler'),
  trapezoid('Trapezoidal');

  const RcSamplingMethod(this.label);
  final String label;
}

class RcSamplingPoint {
  const RcSamplingPoint(
    this.index,
    this.time,
    this.ideal,
    this.forward,
    this.backward,
    this.trapezoid,
  );
  final int index;
  final SpanFraction time, forward, backward, trapezoid;
  final double ideal;
  SpanFraction value(RcSamplingMethod method) => switch (method) {
    RcSamplingMethod.forward => forward,
    RcSamplingMethod.backward => backward,
    RcSamplingMethod.trapezoid => trapezoid,
  };
  double error(RcSamplingMethod method) => zNumber(value(method)) - ideal;
}

/// Ideal classroom scalar decay toward constant target. Exact rational
/// arithmetic for sample times and three numerical recurrences; the
/// analytic exponential is evaluated approximately in binary64.
class RcSamplingStudy {
  RcSamplingStudy(
    this.resistance,
    this.capacitanceUf,
    this.period,
    this.initial,
    this.target,
    this.horizon,
    this.index,
    this.method,
  ) {
    if ([resistance, capacitanceUf, period, initial, target].any(
          (v) => v.n.abs().toString().length > 8 || v.d.toString().length > 8,
        ) ||
        _cmp(resistance, _f(100)) < 0 ||
        _cmp(resistance, _f(10000)) > 0 ||
        _cmp(capacitanceUf, _f(10)) < 0 ||
        _cmp(capacitanceUf, _f(10000)) > 0 ||
        period.n.sign <= 0 ||
        _cmp(initial, _zero) < 0 ||
        _cmp(initial, _f(12)) > 0 ||
        _cmp(target, _zero) < 0 ||
        _cmp(target, _f(12)) > 0 ||
        horizon < 1 ||
        horizon > 32 ||
        index < 0 ||
        index > horizon ||
        _cmp(ratio, _one / _f(1000000)) < 0 ||
        _cmp(ratio, _f(10)) > 0) {
      throw const FormatException(
        'Use R=100–10000 ohm, C=10–10000 µF, T/τ between 1e−6 and 10, initial/target 0–12 V, 1–32 intervals, and bounded exact fractions (eight digits per part).',
      );
    }
    samples;
  }
  final SpanFraction resistance, capacitanceUf, period, initial, target;
  final int horizon, index;
  final RcSamplingMethod method;
  static const maxSourceLength = 4096;
  static const oneTauExample =
      'Sampling: R=1000; C=100; T=1/10; initial=0; target=1; n=10; index=1; method=forward';
  static const boundaryExample =
      'Sampling: R=1000; C=100; T=1/5; initial=0; target=1; n=10; index=2; method=forward';
  static const unstableExample =
      'Sampling: R=1000; C=100; T=1/4; initial=0; target=1; n=10; index=2; method=forward';
  static const backwardExample =
      'Sampling: R=1000; C=100; T=1/4; initial=0; target=1; n=10; index=1; method=backward';
  static const trapezoidExample =
      'Sampling: R=1000; C=100; T=1/4; initial=0; target=1; n=10; index=1; method=trapezoid';
  static const initialExample =
      'Sampling: R=1000; C=100; T=1/20; initial=5; target=1; n=12; index=1; method=forward';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*sampling\s*:', caseSensitive: false).hasMatch(s);
  static RcSamplingStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*sampling\s*:\s*R\s*=\s*([^;]+);\s*C\s*=\s*([^;]+);\s*T\s*=\s*([^;]+);\s*initial\s*=\s*([^;]+);\s*target\s*=\s*([^;]+);\s*n\s*=\s*(\d+)\s*;\s*index\s*=\s*(\d+)\s*;\s*method\s*=\s*(forward|backward|trapezoid)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Sampling: R=1000; C=100; T=1/10; initial=0; target=1; n=10; index=1; method=forward (R in ohm, C in µF, T in seconds).',
      );
    final n = int.tryParse(m[6]!), i = int.tryParse(m[7]!);
    if (n == null || i == null)
      throw const FormatException('Use bounded integer sample indices.');
    return RcSamplingStudy(
      parseExactControlCoefficient(m[1]!),
      parseExactControlCoefficient(m[2]!),
      parseExactControlCoefficient(m[3]!),
      parseExactControlCoefficient(m[4]!),
      parseExactControlCoefficient(m[5]!),
      n,
      i,
      RcSamplingMethod.values.byName(m[8]!.toLowerCase()),
    );
  }

  String get request =>
      'Sampling: R=$resistance; C=$capacitanceUf; T=$period; initial=$initial; target=$target; n=$horizon; index=$index; method=${method.name}';
  String get summary => 'RC sample comparison · T/τ=$ratio · ${method.label}';
  SpanFraction get tau => resistance * capacitanceUf / _f(1000000);
  SpanFraction get ratio => period / tau;
  SpanFraction coefficient(RcSamplingMethod m) => switch (m) {
    RcSamplingMethod.forward => _one - ratio,
    RcSamplingMethod.backward => _one / (_one + ratio),
    RcSamplingMethod.trapezoid => (_f(2) - ratio) / (_f(2) + ratio),
  };
  String classification(RcSamplingMethod m) {
    final a = coefficient(m),
        abs = SpanFraction(a.n.abs(), a.d),
        c = _cmp(abs, _one);
    if (c > 0) return 'Outside unit disk: growing deviation';
    if (c == 0) return 'Unit-circle boundary: deviation does not decay';
    if (a.n.sign < 0) return 'Inside unit disk: alternating decay';
    if (a.isZero) return 'Inside unit disk: zero pole';
    return 'Inside unit disk: non-alternating decay';
  }

  double get idealPole => math.exp(-zNumber(ratio));
  // Cancellation-safe evaluation of 1−exp(−x) for small x.
  static double _oneMinusExp(double x) {
    if (x >= 1e-4) return 1 - math.exp(-x);
    return x * (1 + x * (-.5 + x * (1 / 6 + x * (-1 / 24 + x / 120))));
  }

  double idealAt(double sampleIndex) {
    if (!sampleIndex.isFinite || sampleIndex < 0 || sampleIndex > horizon)
      throw const FormatException(
        'Sample coordinate outside displayed interval.',
      );
    final x = zNumber(ratio) * sampleIndex,
        i = zNumber(initial),
        u = zNumber(target);
    return x < .5 ? i + (u - i) * _oneMinusExp(x) : u + (i - u) * math.exp(-x);
  }

  late final samples = () {
    final values = [initial, initial, initial],
        poles = RcSamplingMethod.values.map(coefficient).toList();
    final list = <RcSamplingPoint>[];
    for (var k = 0; k <= horizon; k++) {
      if (k > 0) {
        for (var i = 0; i < poles.length; i++) {
          final a = poles[i];
          values[i] = a * values[i] + (_one - a) * target;
          // Check against the independently evaluated closed-form recurrence.
          final expected =
              target +
              (initial - target) * SpanFraction(a.n.pow(k), a.d.pow(k));
          if (values[i] != expected)
            throw const FormatException(
              'Exact recurrence verification failed.',
            );
        }
      }
      final p = RcSamplingPoint(
        k,
        period * _f(k),
        idealAt(k.toDouble()),
        values[0],
        values[1],
        values[2],
      );
      if (!p.ideal.isFinite ||
          RcSamplingMethod.values.any(
            (m) => !zNumber(p.value(m)).isFinite || !p.error(m).isFinite,
          ))
        throw const FormatException('Sample outside numeric display bounds.');
      list.add(p);
    }
    return List<RcSamplingPoint>.unmodifiable(list);
  }();
  RcSamplingPoint get selected => samples[index];
  RcSamplingStudy withView({int? index, RcSamplingMethod? method}) =>
      RcSamplingStudy(
        resistance,
        capacitanceUf,
        period,
        initial,
        target,
        horizon,
        index ?? this.index,
        method ?? this.method,
      );
  double maxError(RcSamplingMethod m) =>
      samples.fold(0.0, (v, p) => math.max(v, p.error(m).abs()));
}
