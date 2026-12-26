import 'exact_control_coefficient.dart';
import 'vector_span_study.dart';

final _zero = SpanFraction.zero;
SpanFraction _int(int n) => SpanFraction(BigInt.from(n), BigInt.one);
SpanFraction _square(SpanFraction v) => v * v;
SpanFraction _sum(Iterable<SpanFraction> values) =>
    values.fold(_zero, (a, b) => a + b);
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);

class RidgeCandidate {
  const RidgeCandidate(
    this.lambda,
    this.slope,
    this.intercept,
    this.trainingMse,
    this.validationMse,
    this.penalty,
  );
  final SpanFraction lambda,
      slope,
      intercept,
      trainingMse,
      validationMse,
      penalty;
  SpanFraction get objective => trainingMse + penalty;
}

/// Exact one-feature ridge regression, with unpenalized intercept.
/// Only training rows fit parameters; only validation errors select lambda.
/// The final test is evaluated solely for that fixed selected candidate.
class RidgeRegressionStudy {
  RidgeRegressionStudy(
    Iterable<SpanFraction> x,
    Iterable<SpanFraction> y,
    this.trainingCount,
    this.validationCount,
    Iterable<SpanFraction> lambdas,
    this.selected,
    this.revealed,
  ) : x = List.unmodifiable(x),
      y = List.unmodifiable(y),
      lambdas = List.unmodifiable(lambdas) {
    if (this.x.length < 4 ||
        this.x.length > 32 ||
        this.y.length != this.x.length ||
        trainingCount < 2 ||
        trainingCount >= this.x.length ||
        validationCount < 1 ||
        validationCount >= this.x.length ||
        trainingCount + validationCount >= this.x.length ||
        this.lambdas.isEmpty ||
        this.lambdas.length > 10 ||
        this.lambdas.first != _zero ||
        selected < 0 ||
        selected >= this.lambdas.length ||
        this.lambdas.any((v) => v.n.isNegative) ||
        this.lambdas.indexed.any(
          (v) => v.$1 > 0 && _cmp(this.lambdas[v.$1 - 1], v.$2) >= 0,
        ) ||
        [...this.x, ...this.y, ...this.lambdas].any(
          (v) =>
              v.n.abs().toString().length > 6 ||
              v.d.toString().length > 6 ||
              v.n.abs() > v.d * BigInt.from(1000),
        )) {
      throw const FormatException(
        'Use 4–32 matching coordinates, at least 2 training, 1 validation and 1 final test row, 1–10 increasing nonnegative lambdas starting at zero, six-digit fraction parts and magnitude ≤1000.',
      );
    }
    if (variance.isZero)
      throw const FormatException(
        'Training features must vary for the unregularized reference.',
      );
    candidates;
    if (revealed) finalTestMse;
  }
  final List<SpanFraction> x, y, lambdas;
  final int trainingCount, validationCount, selected;
  final bool revealed;
  int get testCount => x.length - trainingCount - validationCount;
  static const maxSourceLength = 4096;
  static const shrinkExample =
      'Ridge: x=[-1,1,1,2]; y=[-2,2,1,2]; train=2; validation=1; lambdas=[0,1,3]; at=1; test=0';
  static const unregularizedExample =
      'Ridge: x=[-1,1,1,2]; y=[-2,2,2,4]; train=2; validation=1; lambdas=[0,1,3]; at=0; test=0';
  static const tieExample =
      'Ridge: x=[-1,1,1,2]; y=[-2,2,3/2,3]; train=2; validation=1; lambdas=[0,1]; at=1; test=0';
  static const centeredExample =
      'Ridge: x=[9,11,12,8]; y=[8,12,12,8]; train=2; validation=1; lambdas=[0,1,3]; at=1; test=0';
  static const inverseExample =
      'Ridge: x=[-1,1,1,2]; y=[2,-2,-1,-2]; train=2; validation=1; lambdas=[0,1,3]; at=1; test=0';
  static const unrelatedTestExample =
      'Ridge: x=[-1,1,1,2]; y=[-2,2,1,4]; train=2; validation=1; lambdas=[0,1,3]; at=1; test=0';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*ridge\s*:', caseSensitive: false).hasMatch(s);
  static RidgeRegressionStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*ridge\s*:\s*x\s*=\s*\[([^\[\]]+)\]\s*;\s*y\s*=\s*\[([^\[\]]+)\]\s*;\s*train\s*=\s*(\d+)\s*;\s*validation\s*=\s*(\d+)\s*;\s*lambdas\s*=\s*\[([^\[\]]+)\]\s*;\s*at\s*=\s*(\d+)\s*;\s*test\s*=\s*([01])\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Ridge: x=[-1,1,1,2]; y=[-2,2,1,2]; train=2; validation=1; lambdas=[0,1,3]; at=1; test=0.',
      );
    final n = int.tryParse(m[3]!),
        v = int.tryParse(m[4]!),
        i = int.tryParse(m[6]!);
    if (n == null || v == null || i == null)
      throw const FormatException(
        'Use bounded integer training count, validation count and candidate index.',
      );
    List<SpanFraction> list(String s) =>
        s.split(',').map(parseExactControlCoefficient).toList();
    return RidgeRegressionStudy(
      list(m[1]!),
      list(m[2]!),
      n,
      v,
      list(m[5]!),
      i,
      m[7] == '1',
    );
  }

  String get request =>
      'Ridge: x=[${x.join(",")}]; y=[${y.join(",")}]; train=$trainingCount; validation=$validationCount; lambdas=[${lambdas.join(",")}]; at=$selected; test=${revealed ? 1 : 0}';
  String get summary =>
      'Ridge regression · $trainingCount train · $validationCount validation · $testCount test';
  late final meanX = _sum(x.take(trainingCount)) / _int(trainingCount);
  late final meanY = _sum(y.take(trainingCount)) / _int(trainingCount);
  late final variance =
      _sum(x.take(trainingCount).map((v) => _square(v - meanX))) /
      _int(trainingCount);
  late final covariance =
      _sum(
        List.generate(trainingCount, (i) => (x[i] - meanX) * (y[i] - meanY)),
      ) /
      _int(trainingCount);
  SpanFraction prediction(SpanFraction slope, SpanFraction input) =>
      meanY + slope * (input - meanX);
  SpanFraction _mse(SpanFraction slope, int start, int count) =>
      _sum(
        List.generate(
          count,
          (i) => _square(y[start + i] - prediction(slope, x[start + i])),
        ),
      ) /
      _int(count);
  late final candidates = List<RidgeCandidate>.unmodifiable(
    lambdas.map((lambda) {
      final w = covariance / (variance + lambda), b = meanY - w * meanX;
      return RidgeCandidate(
        lambda,
        w,
        b,
        _mse(w, 0, trainingCount),
        _mse(w, trainingCount, validationCount),
        lambda * _square(w),
      );
    }),
  );
  late final int bestIndex = () {
    var best = 0;
    for (var i = 1; i < candidates.length; i++) {
      if (_cmp(candidates[i].validationMse, candidates[best].validationMse) < 0)
        best = i;
    }
    return best;
  }();
  RidgeCandidate get chosen => candidates[bestIndex];
  RidgeCandidate get current => candidates[selected];
  late final SpanFraction? finalTestMse = revealed
      ? _mse(chosen.slope, trainingCount + validationCount, testCount)
      : null;
  RidgeRegressionStudy withView({int? at, bool? revealed}) =>
      RidgeRegressionStudy(
        x,
        y,
        trainingCount,
        validationCount,
        lambdas,
        at ?? selected,
        revealed ?? this.revealed,
      );
}
