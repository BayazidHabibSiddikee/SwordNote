import 'exact_control_coefficient.dart';
import 'vector_span_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;

final _zero = SpanFraction.zero, _one = SpanFraction.one;
final _two = SpanFraction(BigInt.two, BigInt.one);
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);

/// Exact dyadic enclosure, not an assertion that an irrational root is rational.
class IntervalEndpoint {
  const IntervalEndpoint(this.low, this.high);
  final SpanFraction low, high;
  double get approximate => probabilityNumber((low + high) / _two);
  String get bracket => low == high ? '$low' : '[$low, $high]';
}

class BinomialCoveragePoint {
  const BinomialCoveragePoint(this.successes, this.mass, this.includesProbe);
  final int successes;
  final SpanFraction mass;
  final bool includesProbe;
}

/// Equal-tailed Clopper–Pearson interval for a fixed number of IID Bernoulli trials.
/// All tail comparisons use integers; only the displayed root midpoint is approximate.
class BinomialIntervalStudy {
  BinomialIntervalStudy(this.n, this.k, this.confidence, this.probe) {
    if (n < 1 ||
        n > 60 ||
        k < 0 ||
        k > n ||
        _cmp(confidence, _zero) <= 0 ||
        _cmp(confidence, _one) >= 0 ||
        _cmp(probe, _zero) < 0 ||
        _cmp(probe, _one) > 0 ||
        [confidence, probe].any(
          (v) => v.n.abs().toString().length > 12 || v.d.toString().length > 12,
        )) {
      throw const FormatException(
        'Use integer n=1–60, 0≤k≤n, confidence strictly between 0 and 1, and probe in [0,1]. Fractions have at most 12 digits per part.',
      );
    }
  }
  final int n, k;
  final SpanFraction confidence, probe;
  static const maxSourceLength = 4096;
  static const coverageExample =
      'Binomial interval: n=4; k=1; confidence=19/20; probe=1/4';
  static const balancedExample =
      'Binomial interval: n=10; k=5; confidence=19/20; probe=1/2';
  static const zeroExample =
      'Binomial interval: n=10; k=0; confidence=19/20; probe=1/10';
  static const allExample =
      'Binomial interval: n=10; k=10; confidence=19/20; probe=9/10';
  static const boundaryExample =
      'Binomial interval: n=1; k=0; confidence=1/2; probe=3/4';
  static const outsideExample =
      'Binomial interval: n=1; k=0; confidence=1/2; probe=4/5';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*binomial interval\s*:', caseSensitive: false).hasMatch(s);
  static BinomialIntervalStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*binomial interval\s*:\s*n\s*=\s*(\d+)\s*;\s*k\s*=\s*(\d+)\s*;\s*confidence\s*=\s*([^;]+)\s*;\s*probe\s*=\s*([^;]+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Binomial interval: n=10; k=5; confidence=19/20; probe=1/2.',
      );
    final n = int.tryParse(m[1]!), k = int.tryParse(m[2]!);
    if (n == null || k == null)
      throw const FormatException('Use bounded integer counts.');
    return BinomialIntervalStudy(
      n,
      k,
      parseExactControlCoefficient(m[3]!),
      parseExactControlCoefficient(m[4]!),
    );
  }

  String get request =>
      'Binomial interval: n=$n; k=$k; confidence=$confidence; probe=$probe';
  String get summary =>
      'Binomial confidence interval · $k/$n successes · confidence $confidence';
  SpanFraction get estimate => SpanFraction(BigInt.from(k), BigInt.from(n));
  late final tailCutoff = (_one - confidence) / _two;
  late final List<BigInt> _choose = () {
    final c = [BigInt.one];
    for (var j = 1; j <= n; j++) {
      c.add(c.last * BigInt.from(n - j + 1) ~/ BigInt.from(j));
    }
    return c;
  }();
  List<BigInt> _massNumerators(BigInt a, BigInt b) {
    final ap = [BigInt.one], qp = [BigInt.one], q = b - a;
    for (var j = 1; j <= n; j++) {
      ap.add(ap.last * a);
      qp.add(qp.last * q);
    }
    return List.generate(n + 1, (j) => _choose[j] * ap[j] * qp[n - j]);
  }

  BigInt _sum(Iterable<BigInt> values) =>
      values.fold(BigInt.zero, (a, b) => a + b);
  int _tailSign(BigInt a, BigInt b, bool lowerEndpoint) {
    final mass = _massNumerators(a, b);
    final tail = _sum(lowerEndpoint ? mass.skip(k) : mass.take(k + 1));
    return (tail * tailCutoff.d).compareTo(tailCutoff.n * b.pow(n));
  }

  IntervalEndpoint _root(bool lowerEndpoint) {
    if (lowerEndpoint && k == 0) return IntervalEndpoint(_zero, _zero);
    if (!lowerEndpoint && k == n) return IntervalEndpoint(_one, _one);
    final scale = BigInt.one << 40;
    var lo = BigInt.zero, hi = scale;
    while (hi - lo > BigInt.one) {
      final mid = (lo + hi) >> 1;
      final sign = _tailSign(mid, scale, lowerEndpoint);
      if (sign == 0) {
        final v = SpanFraction(mid, scale);
        return IntervalEndpoint(v, v);
      }
      if (lowerEndpoint ? sign < 0 : sign > 0) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return IntervalEndpoint(SpanFraction(lo, scale), SpanFraction(hi, scale));
  }

  late final lower = _root(true);
  late final upper = _root(false);
  late final _probeNumerators = _massNumerators(probe.n, probe.d);
  late final _denom = probe.d.pow(n);
  late final points = () {
    if (_sum(_probeNumerators) != _denom)
      throw const FormatException('Exact binomial mass verification failed.');
    var cumulative = BigInt.zero;
    return List<BinomialCoveragePoint>.unmodifiable(
      List.generate(n + 1, (j) {
        final m = _probeNumerators[j], upperTail = _denom - cumulative;
        cumulative += m;
        final includes =
            (j == 0 || upperTail * tailCutoff.d >= tailCutoff.n * _denom) &&
            (j == n || cumulative * tailCutoff.d >= tailCutoff.n * _denom);
        return BinomialCoveragePoint(j, SpanFraction(m, _denom), includes);
      }),
    );
  }();
  bool get includesProbe => points[k].includesProbe;
  late final coverage = () {
    final result = SpanFraction(
      _sum(
        points
            .where((p) => p.includesProbe)
            .map((p) => _probeNumerators[p.successes]),
      ),
      _denom,
    );
    if (_cmp(result, confidence) < 0)
      throw const FormatException('Exact coverage verification failed.');
    return result;
  }();
  SpanFraction get lowerTailAtProbe =>
      SpanFraction(_sum(_probeNumerators.take(k + 1)), _denom);
  SpanFraction get upperTailAtProbe =>
      SpanFraction(_sum(_probeNumerators.skip(k)), _denom);
  BinomialIntervalStudy withView({int? k, SpanFraction? probe}) =>
      BinomialIntervalStudy(n, k ?? this.k, confidence, probe ?? this.probe);
}
