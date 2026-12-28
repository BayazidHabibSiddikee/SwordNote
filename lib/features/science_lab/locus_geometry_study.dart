import 'block_algebra_study.dart';
import 'exact_control_coefficient.dart';
import 'frequency_response_study.dart' show FrequencyResponseStudy;
import 'routh_stability_study.dart';
import 'vector_span_study.dart';

SpanFraction _f(int n) => SpanFraction(BigInt.from(n), BigInt.one);
final _zero = _f(0), _one = _f(1), _two = _f(2);
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);
double locusNumber(SpanFraction v) {
  final n = v.n.toDouble(), d = v.d.toDouble();
  return n.isFinite && d.isFinite ? n / d : FrequencyResponseStudy.number(v);
}

BlockPolynomial _factor(SpanFraction x) => BlockPolynomial([_one, _zero - x]);
BlockPolynomial _product(Iterable<SpanFraction> roots) =>
    roots.fold(BlockPolynomial.one, (p, x) => p * _factor(x));
BlockPolynomial _derivative(BlockPolynomial p) => p.degree == 0
    ? BlockPolynomial.zero
    : p.withCoefficients(
        List.generate(p.degree, (i) => p.coefficients[i] * _f(p.degree - i)),
      );
BlockPolynomial _positiveNormalize(BlockPolynomial p) =>
    p.scale(SpanFraction(p.lead.d, p.lead.n.abs()));
SpanFraction _sum(Iterable<SpanFraction> values) =>
    values.fold(_zero, (a, b) => a + b);

class LocusAxisInterval {
  const LocusAxisInterval(
    this.lower,
    this.upper,
    this.rightCount,
    this.positiveGain,
  );
  final SpanFraction? lower, upper;
  final int rightCount;
  final bool positiveGain;
  String get label => '(${lower ?? "−∞"}, ${upper ?? "+∞"})';
}

class LocusStationaryPoint {
  const LocusStationaryPoint(
    this.lower,
    this.upper,
    this.exactGain,
    this.approxGain,
    this.kind,
  );
  final SpanFraction lower, upper;
  final SpanFraction? exactGain;
  final double approxGain;
  final String kind;
  String get gainLabel => exactGain != null
      ? 'K = $exactGain'
      : approxGain.isFinite && approxGain > 0
      ? 'K ≈ ${approxGain.toStringAsPrecision(8)}'
      : 'K > 0 (numeric gain withheld)';
  bool get exact => lower == upper;
  SpanFraction get midpoint => (lower + upper) / _two;
  String get location => exact
      ? 's = $lower'
      : 's ≈ ${locusNumber(midpoint).toStringAsPrecision(9)} (one exact isolated root)';
}

/// Exact signed-real Sturm sequence. Inputs are square-free before isolation;
/// variation at a root is its right-hand limit.
class _RealSturm {
  _RealSturm(BlockPolynomial raw)
    : p = raw.exactDivide(BlockPolynomial.gcd(raw, _derivative(raw))) {
    if (p.degree == 0) return;
    sequence.add(_positiveNormalize(p));
    sequence.add(_positiveNormalize(_derivative(p)));
    while (true) {
      final r = sequence[sequence.length - 2].divide(sequence.last).remainder;
      if (r.isZero) break;
      sequence.add(_positiveNormalize(r.scale(_zero - _one)));
    }
  }
  final BlockPolynomial p;
  final sequence = <BlockPolynomial>[];
  int variation(SpanFraction x) {
    var last = 0, count = 0;
    for (final v in sequence) {
      final s = v.at(x).n.sign;
      if (s == 0) continue;
      if (last != 0 && s != last) count++;
      last = s;
    }
    return count;
  }

  int count(SpanFraction a, SpanFraction b) => variation(a) - variation(b);
  bool rootAt(SpanFraction x) => p.at(x).isZero;
  List<({SpanFraction lo, SpanFraction hi})> isolate(
    SpanFraction a,
    SpanFraction b,
    BlockPolynomial original,
  ) {
    final result = <({SpanFraction lo, SpanFraction hi})>[];
    if (rootAt(a) || rootAt(b))
      throw const FormatException(
        'Stationary isolation endpoint was not removed.',
      );
    var budget = 8192;
    void split(SpanFraction lo, SpanFraction hi, int n, int depth) {
      if (n == 0) return;
      if (depth > 192 || --budget < 0)
        throw const FormatException(
          'Exact real-root isolation exceeded classroom bounds.',
        );
      if (n == 1 && rootAt(hi)) {
        result.add((lo: hi, hi: hi));
        return;
      }
      final mid = (lo + hi) / _two;
      if (n == 1 &&
          !rootAt(lo) &&
          !original.at(lo).isZero &&
          !original.at(hi).isZero &&
          _cmp((hi - lo) * _f(1000000000000), _one) <= 0 &&
          _cmp((hi - lo) * _f(1000000), lo - a) <= 0 &&
          _cmp((hi - lo) * _f(1000000), b - hi) <= 0) {
        result.add((lo: lo, hi: hi));
        return;
      }
      final left = count(lo, mid);
      if (left < 0 || left > n)
        throw const FormatException('Real-root count consistency failed.');
      split(lo, mid, left, depth + 1);
      split(mid, hi, n - left, depth + 1);
    }

    final total = count(a, b);
    split(a, b, total, 0);
    if (result.length != total)
      throw const FormatException('Real-root count mismatch.');
    return result;
  }
}

/// Bounded abstract real-factored rational model. No complex trajectory
/// solver: only certified real-axis intervals, stationary points and asymptotes.
class LocusGeometryStudy {
  LocusGeometryStudy._(
    Iterable<SpanFraction> p,
    Iterable<SpanFraction> z,
    this.scale,
    this.gain,
    this.probe,
  ) : poles = List.unmodifiable(p),
      zeros = List.unmodifiable(z) {
    if (poles.isEmpty ||
        poles.length > 5 ||
        zeros.length >= poles.length ||
        scale.isZero ||
        gain.n.sign < 0 ||
        [...poles, ...zeros, scale, gain, probe].any(
          (v) =>
              v.n.abs().toString().length > 8 ||
              v.d.toString().length > 8 ||
              locusNumber(v).abs() > 1000,
        )) {
      throw const FormatException(
        'Use 1–5 real poles, fewer real zeros, signed nonzero scale, nonnegative gain and bounded exact values (magnitude ≤ 1000, up to eight digits per fraction part).',
      );
    }
    reducedPoles;
    stationary;
    originalCounts;
    reducedCounts;
  }
  final List<SpanFraction> poles, zeros;
  final SpanFraction scale, gain, probe;
  static const maxSourceLength = 4096;
  static const quadraticExample =
      'Locus geometry: poles=[-1,-3]; zeros=[]; scale=1; gain=1; probe=-2';
  static const cubicExample =
      'Locus geometry: poles=[-1,-1,-1]; zeros=[]; scale=1; gain=8; probe=-2';
  static const zeroExample =
      'Locus geometry: poles=[-1,-3,-5]; zeros=[-2]; scale=1; gain=2; probe=-4';
  static const cancellationExample =
      'Locus geometry: poles=[1,-1,-3]; zeros=[1]; scale=1; gain=1; probe=1';
  static const negativeExample =
      'Locus geometry: poles=[-1,-3]; zeros=[]; scale=-1; gain=3; probe=0';
  static const separateExample =
      'Locus geometry: poles=[-1,-2,-4]; zeros=[]; scale=1; gain=1; probe=-3';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*locus geometry\s*:', caseSensitive: false).hasMatch(s);
  static LocusGeometryStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*locus geometry\s*:\s*poles\s*=\s*\[([^\[\]]*)\]\s*;\s*zeros\s*=\s*\[([^\[\]]*)\]\s*;\s*scale\s*=\s*([^;]+);\s*gain\s*=\s*([^;]+);\s*probe\s*=\s*([^;]+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Locus geometry: poles=[-1,-3]; zeros=[]; scale=1; gain=1; probe=-2.',
      );
    List<SpanFraction> parseList(String x) => x.trim().isEmpty
        ? []
        : x.split(',').map(parseExactControlCoefficient).toList();
    return LocusGeometryStudy._(
      parseList(m[1]!),
      parseList(m[2]!),
      parseExactControlCoefficient(m[3]!),
      parseExactControlCoefficient(m[4]!),
      parseExactControlCoefficient(m[5]!),
    );
  }

  String get request =>
      'Locus geometry: poles=[${poles.join(",")}]; zeros=[${zeros.join(",")}]; scale=$scale; gain=$gain; probe=$probe';
  late final canceled = () {
    final remaining = zeros.toList(), c = <SpanFraction>[];
    for (final p in poles) {
      if (remaining.remove(p)) c.add(p);
    }
    return List<SpanFraction>.unmodifiable(c);
  }();
  List<SpanFraction> _remove(List<SpanFraction> roots) {
    final result = roots.toList();
    for (final c in canceled) {
      result.remove(c);
    }
    return List.unmodifiable(result);
  }

  late final reducedPoles = _remove(poles), reducedZeros = _remove(zeros);
  late final d = _product(reducedPoles),
      n = _product(reducedZeros).scale(scale);
  late final originalD = _product(poles),
      originalN = _product(zeros).scale(scale);
  late final rawCharacteristic = RouthStabilityStudy(
    (originalD + originalN.scale(gain)).coefficients,
  );
  late final reducedCharacteristic = RouthStabilityStudy(
    (d + n.scale(gain)).coefficients,
  );
  late final originalCounts = rawCharacteristic.analysis,
      reducedCounts = reducedCharacteristic.analysis;
  int get branches => d.degree - n.degree;
  SpanFraction get centroid =>
      (_sum(reducedPoles) - _sum(reducedZeros)) / _f(branches);
  List<SpanFraction> get angles => List.generate(
    branches,
    (i) => _f((2 * i + (scale.n.sign > 0 ? 1 : 0)) * 180) / _f(branches),
  );
  late final intervals = () {
    final points = {...reducedPoles, ...reducedZeros}.toList()..sort(_cmp);
    return List<LocusAxisInterval>.unmodifiable(
      List.generate(points.length + 1, (i) {
        final lower = i == 0 ? null : points[i - 1],
            upper = i == points.length ? null : points[i];
        final right = upper == null
            ? 0
            : [
                ...reducedPoles,
                ...reducedZeros,
              ].where((v) => _cmp(v, upper) >= 0).length;
        return LocusAxisInterval(
          lower,
          upper,
          right,
          scale.n.sign > 0 ? right.isOdd : right.isEven,
        );
      }),
    );
  }();
  SpanFraction? gainAt(SpanFraction x) =>
      n.at(x).isZero ? null : (_zero - d.at(x)) / n.at(x);
  SpanFraction? get probeGain => gainAt(probe);
  bool get probeOriginalUndefined => originalD.at(probe).isZero;
  String get probeLabel => probeGain == null
      ? 'Undefined at reduced numerator zero'
      : probeGain!.n.sign > 0
      ? 'Positive gain: K=$probeGain'
      : probeGain!.isZero
      ? 'K=0 starting pole'
      : 'K=$probeGain is negative; not on positive-gain locus';
  String get summary =>
      'Order ${d.degree}/${n.degree} · ${intervals.where((v) => v.positiveGain).length} real-axis intervals · $branches asymptotes';
  String get nyquistRequest =>
      'Nyquist criterion: [${originalN.scale(gain).coefficients.join(",")}]/[${originalD.coefficients.join(",")}]; min=0.01; max=100; probe=1';
  late final stationaryPolynomial = _derivative(d) * n - d * _derivative(n);
  late final stationary = () {
    final w = stationaryPolynomial;
    var f = w;
    // Remove every boundary-root factor before interval isolation. An open
    // pole/zero is not a positive finite-gain stationary point.
    for (final x in {...reducedPoles, ...reducedZeros}) {
      while (f.degree > 0 && f.at(x).isZero) {
        f = f.exactDivide(_factor(x));
      }
    }
    if (f.degree == 0) return <LocusStationaryPoint>[];
    final st = _RealSturm(f);
    // Strict Cauchy bound containing every stationary root and all endpoints.
    var bound = BigInt.two;
    for (final a in f.coefficients.skip(1)) {
      final q = a / f.lead,
          ceil = (q.n.abs() + q.d - BigInt.one) ~/ q.d + BigInt.two;
      if (ceil > bound) bound = ceil;
    }
    for (final x in [...reducedPoles, ...reducedZeros]) {
      final ceil = (x.n.abs() + x.d - BigInt.one) ~/ x.d + BigInt.two;
      if (ceil > bound) bound = ceil;
    }
    final b = SpanFraction(bound, BigInt.one),
        result = <LocusStationaryPoint>[];
    for (final interval in intervals.where((i) => i.positiveGain)) {
      for (final r in st.isolate(
        interval.lower ?? (_zero - b),
        interval.upper ?? b,
        w,
      )) {
        final exact = r.lo == r.hi, x = (r.lo + r.hi) / _two, k = gainAt(x);
        if (k == null || k.n.sign <= 0)
          throw const FormatException(
            'Positive-gain stationary classification failed.',
          );
        int before, after;
        if (exact) {
          var derivative = w, m = 0;
          while (derivative.at(x).isZero) {
            derivative = _derivative(derivative);
            m++;
          }
          after = -derivative.at(x).n.sign;
          before = m.isOdd ? -after : after;
        } else {
          before = -w.at(r.lo).n.sign;
          after = -w.at(r.hi).n.sign;
        }
        final kind = before == after
            ? 'Stationary without sign change'
            : before > 0
            ? 'Local maximum of K(s)'
            : 'Local minimum of K(s)';
        result.add(
          LocusStationaryPoint(
            r.lo,
            r.hi,
            exact ? k : null,
            locusNumber(k),
            kind,
          ),
        );
      }
    }
    return List<LocusStationaryPoint>.unmodifiable(result);
  }();
}
