import 'dart:math' as math;

import 'exact_control_coefficient.dart';
import 'vector_span_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;

final _zero = SpanFraction.zero, _one = SpanFraction.one;
SpanFraction _int(int n) => SpanFraction(BigInt.from(n), BigInt.one);
SpanFraction _sum(Iterable<SpanFraction> xs) => xs.fold(_zero, (a, b) => a + b);
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);
BigInt _lcm(BigInt a, BigInt b) => a ~/ a.gcd(b) * b;

enum SamplingWeightKind { probability, counts }

class SamplingMeanPoint {
  const SamplingMeanPoint(this.mean, this.mass);
  final SpanFraction mean, mass;
}

/// IID finite sampling with replacement. Exact integer-lattice convolution
/// merges identical sums and does not enumerate ordered sample sequences.
class SamplingDistributionStudy {
  SamplingDistributionStudy(
    Iterable<SpanFraction> values,
    Iterable<SpanFraction> weights,
    this.kind,
    this.n,
    this.threshold,
  ) : values = List.unmodifiable(values),
      weights = List.unmodifiable(weights) {
    if (this.values.isEmpty ||
        this.values.length > 6 ||
        this.weights.length != this.values.length ||
        this.values.toSet().length != this.values.length ||
        n < 1 ||
        n > 12 ||
        [...this.values, ...this.weights].any(
          (v) => v.n.abs().toString().length > 12 || v.d.toString().length > 12,
        ) ||
        threshold.n.abs().toString().length > 90 ||
        threshold.d.toString().length > 90 ||
        [
          ...this.values,
          threshold,
        ].any((v) => v.n.abs() > v.d * BigInt.from(1000000)) ||
        this.weights.any(
          (v) =>
              v.n.sign < 0 ||
              (kind == SamplingWeightKind.counts &&
                  (v.d != BigInt.one || v.n > BigInt.from(1000000))),
        )) {
      throw const FormatException(
        'Use 1–6 distinct numeric population values, matching nonnegative weights, n=1–12, bounded fractions, and integer counts ≤1,000,000.',
      );
    }
    if (kind == SamplingWeightKind.probability && total != _one)
      throw const FormatException(
        'Probabilities must sum to exactly 1. Use counts mode for explicit population counts.',
      );
    if (total.isZero)
      throw const FormatException(
        'Population weights must have positive total.',
      );
    distribution;
    if (_sum(distribution.map((p) => p.mass)) != _one ||
        distributionMean != populationMean ||
        distributionVariance != expectedMeanVariance) {
      throw const FormatException(
        'Exact probability or moment verification failed.',
      );
    }
    if (atMost + atLeast != _one + atThreshold)
      throw const FormatException(
        'Exact tail probability verification failed.',
      );
  }
  final List<SpanFraction> values, weights;
  final SamplingWeightKind kind;
  final int n;
  final SpanFraction threshold;
  static const maxSourceLength = 4096;
  static const maxStates = 2048;
  static const coinExample = 'Sample mean: X=[0,1]; p=[1/2,1/2]; n=2; at=1/2';
  static const dieExample =
      'Sample mean: X=[1,2,3,4,5,6]; p=[1/6,1/6,1/6,1/6,1/6,1/6]; n=2; at=7/2';
  static const weightedExample =
      'Sample mean: X=[0,1]; p=[3/4,1/4]; n=4; at=1/2';
  static const rationalExample =
      'Sample mean: X=[-1,1/2,2]; p=[1/3,1/3,1/3]; n=2; at=1/2';
  static const countsExample =
      'Sample mean: X=[10,20]; counts=[1,3]; n=3; at=50/3';
  static const gapExample = 'Sample mean: X=[0,1]; p=[1/2,1/2]; n=2; at=1/4';
  static const constantExample =
      'Sample mean: X=[0,5,10]; p=[0,1,0]; n=12; at=5';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*sample mean\s*:', caseSensitive: false).hasMatch(s);
  static SamplingDistributionStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*sample mean\s*:\s*X\s*=\s*\[([^\[\]]+)\]\s*;\s*(p|counts)\s*=\s*\[([^\[\]]+)\]\s*;\s*n\s*=\s*(\d+)\s*;\s*at\s*=\s*([^;]+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Sample mean: X=[0,1]; p=[1/2,1/2]; n=2; at=1/2, or counts=[…].',
      );
    final n = int.tryParse(m[4]!);
    if (n == null)
      throw const FormatException('Use a bounded integer sample size.');
    List<SpanFraction> list(String v) =>
        v.split(',').map(parseExactControlCoefficient).toList();
    return SamplingDistributionStudy(
      list(m[1]!),
      list(m[3]!),
      m[2]!.toLowerCase() == 'p'
          ? SamplingWeightKind.probability
          : SamplingWeightKind.counts,
      n,
      parseExactControlCoefficient(m[5]!),
    );
  }

  String get request =>
      'Sample mean: X=[${values.join(",")}]; ${kind == SamplingWeightKind.probability ? "p" : "counts"}=[${weights.join(",")}]; n=$n; at=$threshold';
  String get summary =>
      'IID sample mean · n=$n · ${distribution.length} distinct means';
  late final total = _sum(weights);
  late final probabilities = List<SpanFraction>.unmodifiable(
    weights.map((v) => v / total),
  );
  late final populationMean = _sum(
    List.generate(values.length, (i) => values[i] * probabilities[i]),
  );
  late final populationVariance = _sum(
    List.generate(
      values.length,
      (i) =>
          (values[i] - populationMean) *
          (values[i] - populationMean) *
          probabilities[i],
    ),
  );
  SpanFraction get expectedMeanVariance => populationVariance / _int(n);
  double get standardError =>
      math.sqrt(probabilityNumber(expectedMeanVariance));
  late final distribution = () {
    final scale = values.fold(BigInt.one, (a, b) => _lcm(a, b.d)),
        weightScale = weights.fold(BigInt.one, (a, b) => _lcm(a, b.d));
    final key = values.map((v) => v.n * (scale ~/ v.d)).toList();
    final w = weights.map((v) => v.n * (weightScale ~/ v.d)).toList();
    final weightTotal = w.fold(BigInt.zero, (a, b) => a + b);
    var sums = <BigInt, BigInt>{BigInt.zero: BigInt.one};
    for (var k = 0; k < n; k++) {
      final next = <BigInt, BigInt>{};
      for (final entry in sums.entries) {
        for (var i = 0; i < w.length; i++) {
          if (w[i] == BigInt.zero) continue;
          final sum = entry.key + key[i];
          next[sum] = (next[sum] ?? BigInt.zero) + entry.value * w[i];
          if (next.length > maxStates)
            throw const FormatException(
              'This sample size has too many distinct sums for the exact worksheet. Reduce n or the support. No probabilities were truncated.',
            );
        }
      }
      sums = next;
    }
    final sorted = sums.keys.toList()..sort();
    final denom = weightTotal.pow(n), meanDenom = scale * BigInt.from(n);
    return List<SamplingMeanPoint>.unmodifiable(
      sorted.map(
        (k) => SamplingMeanPoint(
          SpanFraction(k, meanDenom),
          SpanFraction(sums[k]!, denom),
        ),
      ),
    );
  }();
  late final distributionMean = _sum(distribution.map((p) => p.mean * p.mass));
  late final distributionVariance = _sum(
    distribution.map(
      (p) => (p.mean - distributionMean) * (p.mean - distributionMean) * p.mass,
    ),
  );
  late final atThreshold = _sum(
    distribution.where((p) => p.mean == threshold).map((p) => p.mass),
  );
  late final atMost = _sum(
    distribution.where((p) => _cmp(p.mean, threshold) <= 0).map((p) => p.mass),
  );
  late final atLeast = _sum(
    distribution.where((p) => _cmp(p.mean, threshold) >= 0).map((p) => p.mass),
  );
  int get thresholdIndex {
    final i = distribution.indexWhere((p) => _cmp(p.mean, threshold) >= 0);
    return i < 0 ? distribution.length - 1 : i;
  }

  SamplingDistributionStudy withView({int? n, SpanFraction? threshold}) =>
      SamplingDistributionStudy(
        values,
        weights,
        kind,
        n ?? this.n,
        threshold ?? this.threshold,
      );
}
