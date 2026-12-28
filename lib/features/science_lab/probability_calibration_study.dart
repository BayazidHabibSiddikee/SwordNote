import 'exact_control_coefficient.dart';
import 'vector_span_study.dart';
import 'binary_classification_study.dart';
import 'ranking_curves_study.dart';

final _zero = SpanFraction.zero, _one = SpanFraction.one;
SpanFraction _fraction(int a, int b) =>
    SpanFraction(BigInt.from(a), BigInt.from(b));
SpanFraction _abs(SpanFraction v) => v.n.isNegative ? _zero - v : v;
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);

class ReliabilityBin {
  const ReliabilityBin(
    this.index,
    this.lower,
    this.upper,
    this.includesUpper,
    this.count,
    this.positives,
    this.meanForecast,
  );
  final int index, count, positives;
  final SpanFraction lower, upper;
  final bool includesUpper;
  final SpanFraction? meanForecast;
  SpanFraction? get observed => count == 0 ? null : _fraction(positives, count);
  SpanFraction? get gap => observed == null ? null : meanForecast! - observed!;
  String get label => '[$lower, $upper${includesUpper ? "]" : ")"}';
}

class CalibrationMetrics {
  CalibrationMetrics(
    List<SpanFraction> probabilities,
    List<int> actual,
    int binCount,
  ) : probabilities = List.unmodifiable(probabilities),
      actual = List.unmodifiable(actual),
      ranking = RankingCurvesStudy(probabilities, actual, 0),
      classification = BinaryClassificationStudy(
        probabilities,
        actual,
        _fraction(1, 2),
      ) {
    final counts = List.filled(binCount, 0),
        positives = List.filled(binCount, 0),
        sums = List.filled(binCount, _zero);
    var squared = _zero, sum = _zero;
    for (var i = 0; i < this.probabilities.length; i++) {
      final p = this.probabilities[i], y = _fraction(actual[i], 1), e = p - y;
      squared += e * e;
      sum += p;
      final bin = p == _one
          ? binCount - 1
          : (p.n * BigInt.from(binCount) ~/ p.d).toInt();
      counts[bin]++;
      positives[bin] += actual[i];
      sums[bin] += p;
    }
    brier = squared / _fraction(this.probabilities.length, 1);
    meanForecast = sum / _fraction(this.probabilities.length, 1);
    bins = List.unmodifiable(
      List.generate(
        binCount,
        (i) => ReliabilityBin(
          i,
          _fraction(i, binCount),
          _fraction(i + 1, binCount),
          i == binCount - 1,
          counts[i],
          positives[i],
          counts[i] == 0 ? null : sums[i] / _fraction(counts[i], 1),
        ),
      ),
    );
    if (counts.fold(0, (a, b) => a + b) != actual.length ||
        positives.fold(0, (a, b) => a + b) != ranking.positives)
      throw const FormatException(
        'Reliability groups failed count verification.',
      );
    _ece = bins
        .where((b) => b.count > 0)
        .fold(
          _zero,
          (total, b) =>
              total + _fraction(b.count, actual.length) * _abs(b.gap!),
        );
  }
  final List<SpanFraction> probabilities;
  final List<int> actual;
  final RankingCurvesStudy ranking;
  final BinaryClassificationStudy classification;
  late final List<ReliabilityBin> bins;
  late final SpanFraction brier, meanForecast, _ece;
  SpanFraction get ece => _ece;
  SpanFraction get signedBias => meanForecast - ranking.prevalence;
}

class ProbabilityCalibrationStudy {
  ProbabilityCalibrationStudy(
    Iterable<SpanFraction> a,
    Iterable<SpanFraction> b,
    Iterable<int> actual,
    this.binCount,
    this.selected,
  ) : a = List.unmodifiable(a),
      b = List.unmodifiable(b),
      actual = List.unmodifiable(actual) {
    if (this.actual.length < 2 ||
        this.actual.length > 80 ||
        this.a.length != this.actual.length ||
        this.b.length != this.actual.length ||
        this.actual.any((y) => y != 0 && y != 1) ||
        binCount < 2 ||
        binCount > 10 ||
        selected < 0 ||
        selected >= binCount ||
        [...this.a, ...this.b].any(
          (p) =>
              _cmp(p, _zero) < 0 ||
              _cmp(p, _one) > 0 ||
              p.n.toString().length > 6 ||
              p.d.toString().length > 6,
        )) {
      throw const FormatException(
        'Use 2–80 matched probabilities A and B in [0,1], binary labels, 2–10 bins and valid selected bin. Fractions have at most six digits per part.',
      );
    }
    metricsA;
    metricsB;
  }
  final List<SpanFraction> a, b;
  final List<int> actual;
  final int binCount, selected;
  static const maxSourceLength = 4096;
  static const confidenceExample =
      'Calibration: A=[1/4,1/4,1/4,1/4,3/4,3/4,3/4,3/4]; B=[1/20,1/20,1/20,1/20,19/20,19/20,19/20,19/20]; actual=[0,0,0,1,0,1,1,1]; bins=4; at=1';
  static const perfectExample =
      'Calibration: A=[0,0,1,1]; B=[1/4,1/4,3/4,3/4]; actual=[0,0,1,1]; bins=4; at=3';
  static const constantExample =
      'Calibration: A=[1/2,1/2,1/2,1/2]; B=[1/4,1/4,1/4,1/4]; actual=[0,0,1,1]; bins=4; at=2';
  static const emptyExample =
      'Calibration: A=[0,1]; B=[0,1]; actual=[0,1]; bins=10; at=5';
  static const oneClassExample =
      'Calibration: A=[0,0,0]; B=[1/10,1/2,9/10]; actual=[0,0,0]; bins=4; at=0';
  static const coarseExample =
      'Calibration: A=[1/10,2/10,3/10,4/10]; B=[1/10,2/10,3/10,4/10]; actual=[0,1,0,0]; bins=2; at=0';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*calibration\s*:', caseSensitive: false).hasMatch(s);
  static ProbabilityCalibrationStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*calibration\s*:\s*A\s*=\s*\[([^\[\]]+)\]\s*;\s*B\s*=\s*\[([^\[\]]+)\]\s*;\s*actual\s*=\s*\[([^\[\]]+)\]\s*;\s*bins\s*=\s*(\d+)\s*;\s*at\s*=\s*(\d+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Calibration: A=[0,1]; B=[1/4,3/4]; actual=[0,1]; bins=4; at=0.',
      );
    final n = int.tryParse(m[4]!), k = int.tryParse(m[5]!);
    if (n == null || k == null)
      throw const FormatException('Use bounded bin count and selected index.');
    int label(String s) {
      final v = s.trim();
      if (v != '0' && v != '1')
        throw const FormatException('Actual labels must be 0 or 1.');
      return int.parse(v);
    }

    return ProbabilityCalibrationStudy(
      m[1]!.split(',').map(parseExactControlCoefficient),
      m[2]!.split(',').map(parseExactControlCoefficient),
      m[3]!.split(',').map(label),
      n,
      k,
    );
  }

  String get request =>
      'Calibration: A=[${a.join(",")}]; B=[${b.join(",")}]; actual=[${actual.join(",")}]; bins=$binCount; at=$selected';
  String get summary =>
      'Probability reliability · ${actual.length} observations · $binCount bins';
  late final metricsA = CalibrationMetrics(a, actual, binCount),
      metricsB = CalibrationMetrics(b, actual, binCount);
  ProbabilityCalibrationStudy withView({int? bins, int? at}) =>
      ProbabilityCalibrationStudy(
        a,
        b,
        actual,
        bins ?? binCount,
        at ?? selected,
      );
}
