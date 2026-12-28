import 'dart:math' as math;

import 'exact_control_coefficient.dart';
import 'vector_span_study.dart';
import 'joint_probability_study.dart' show probabilityNumber;
import 'binary_classification_study.dart' show ClassificationCell;

final _zero = SpanFraction.zero, _one = SpanFraction.one;
SpanFraction? _ratio(int a, int b) =>
    b == 0 ? null : SpanFraction(BigInt.from(a), BigInt.from(b));
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);

/// Stable sigmoid and binary cross entropy evaluated directly in logits.
/// Avoid taking log of rounded 0/1 probabilities or subtracting nearly
/// equal large logits. For tiny exp terms the series retains the tail.
double logisticSigmoid(double z) {
  final e = math.exp(-z.abs());
  return z >= 0 ? 1 / (1 + e) : e / (1 + e);
}

double logisticCrossEntropy(double z, int y) {
  final margin = y == 1 ? -z : z;
  final e = math.exp(-margin.abs());
  final tail = e < 1e-8 ? e * (1 - e / 2) : math.log(1 + e);
  return math.max(margin, 0.0) + tail;
}

double _gradientError(double z, int y) =>
    y == 1 ? -logisticSigmoid(-z) : logisticSigmoid(z);

class LogisticEvaluation {
  const LogisticEvaluation(this.tp, this.tn, this.fp, this.fn, this.loss);
  final int tp, tn, fp, fn;
  final double loss;
  int get count => tp + tn + fp + fn;
  SpanFraction get accuracy => _ratio(tp + tn, count)!;
  SpanFraction? get precision => _ratio(tp, tp + fp);
  SpanFraction? get recall => _ratio(tp, tp + fn);
  SpanFraction? get f1 => _ratio(2 * tp, 2 * tp + fp + fn);
}

class LogisticRow {
  const LogisticRow(
    this.index,
    this.x,
    this.actual,
    this.standardized,
    this.logit,
    this.probability,
    this.predicted,
  );
  final int index, actual, predicted;
  final SpanFraction x;
  final double standardized, logit, probability;
  ClassificationCell get cell => actual == 1
      ? (predicted == 1 ? ClassificationCell.tp : ClassificationCell.fn)
      : (predicted == 1 ? ClassificationCell.fp : ClassificationCell.tn);
}

/// A deterministic 1-feature, 2-parameter sigmoid classifier. Training
/// prefix alone determines scaling and simultaneous batch updates.
class LogisticTrainingStudy {
  LogisticTrainingStudy(
    Iterable<SpanFraction> x,
    Iterable<int> actual,
    this.trainingCount,
    this.rate,
    this.steps,
    this.threshold,
  ) : x = List.unmodifiable(x),
      actual = List.unmodifiable(actual) {
    if (this.x.length < 3 ||
        this.x.length > 80 ||
        this.actual.length != this.x.length ||
        trainingCount < 2 ||
        trainingCount >= this.x.length ||
        this.actual.any((v) => v != 0 && v != 1) ||
        this.actual.take(trainingCount).toSet().length != 2 ||
        steps < 0 ||
        steps > 200 ||
        _cmp(rate, _zero) <= 0 ||
        _cmp(rate, _one) > 0 ||
        _cmp(threshold, _zero) < 0 ||
        _cmp(threshold, _one) > 0 ||
        [...this.x, rate, threshold].any(
          (v) =>
              v.n.abs().toString().length > 9 ||
              v.d.toString().length > 9 ||
              v.n.abs() > v.d * BigInt.from(1000000),
        )) {
      throw const FormatException(
        'Use 3–80 matching features and binary labels, a varying training prefix with both labels and at least one held-out row, rate in (0,1], threshold in [0,1], steps 0–200, inputs bounded by 10⁶ and 9-digit rational parts.',
      );
    }
    final relative = this.x
        .take(trainingCount)
        .map((v) => probabilityNumber(v - origin))
        .toList();
    offset = relative.fold<double>(0, (a, b) => a + b) / trainingCount;
    scale = math.sqrt(
      relative.fold<double>(0, (a, b) => a + (b - offset) * (b - offset)) /
          trainingCount,
    );
    if (!scale.isFinite || scale <= 0)
      throw const FormatException(
        'Training features must have usable variation.',
      );
    final z = List<double>.generate(
      trainingCount,
      (i) => standardized(this.x[i]),
    );
    var w = 0.0, b = 0.0;
    double loss() =>
        List.generate(
          trainingCount,
          (i) => logisticCrossEntropy(w * z[i] + b, this.actual[i]),
        ).fold<double>(0, (a, b) => a + b) /
        trainingCount;
    final history = <double>[loss()];
    for (var k = 0; k < steps; k++) {
      var dw = 0.0, db = 0.0;
      for (var i = 0; i < trainingCount; i++) {
        final e = _gradientError(w * z[i] + b, this.actual[i]);
        dw += e * z[i];
        db += e;
      }
      w -= probabilityNumber(rate) * dw / trainingCount;
      b -= probabilityNumber(rate) * db / trainingCount;
      if (!w.isFinite || !b.isFinite)
        throw const FormatException('Training became numerically unstable.');
      history.add(loss());
    }
    weight = w;
    bias = b;
    lossHistory = List.unmodifiable(history);
  }
  final List<SpanFraction> x;
  final List<int> actual;
  final int trainingCount, steps;
  final SpanFraction rate, threshold;
  SpanFraction get origin => x.first;
  late final double offset, scale, weight, bias;
  late final List<double> lossHistory;
  static const maxSourceLength = 4096;
  static const balancedExample =
      'Logistic training: x=[-2,-1,1,2,-3,3]; actual=[0,0,1,1,0,1]; train=4; rate=1/2; steps=1; threshold=1/2';
  static const shiftedExample =
      'Logistic training: x=[999996,999997,999998,999999,999995,1000000]; actual=[0,0,1,1,0,1]; train=4; rate=1/2; steps=10; threshold=1/2';
  static const imbalanceExample =
      'Logistic training: x=[-3,-2,-1,3,0,2]; actual=[0,0,0,1,0,1]; train=4; rate=1/2; steps=10; threshold=1/2';
  static const zeroExample =
      'Logistic training: x=[-2,-1,1,2,-3,3]; actual=[0,0,1,1,0,1]; train=4; rate=1/2; steps=0; threshold=1/2';
  static const singleExample =
      'Logistic training: x=[-1,1,2]; actual=[0,1,1]; train=2; rate=1; steps=1; threshold=1/2';
  static const contradictoryExample =
      'Logistic training: x=[-1,-1,1,1,0,2]; actual=[0,1,0,1,0,1]; train=4; rate=1; steps=10; threshold=1/2';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*logistic training\s*:', caseSensitive: false).hasMatch(s);
  static LogisticTrainingStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*logistic training\s*:\s*x\s*=\s*\[([^\[\]]+)\]\s*;\s*actual\s*=\s*\[([^\[\]]+)\]\s*;\s*train\s*=\s*(\d+)\s*;\s*rate\s*=\s*([^;]+)\s*;\s*steps\s*=\s*(\d+)\s*;\s*threshold\s*=\s*([^;]+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Logistic training: x=[-1,1,2]; actual=[0,1,1]; train=2; rate=1; steps=1; threshold=1/2.',
      );
    final n = int.tryParse(m[3]!), k = int.tryParse(m[5]!);
    if (n == null || k == null)
      throw const FormatException(
        'Use bounded integer training count and steps.',
      );
    int label(String s) {
      final v = s.trim();
      if (v != '0' && v != '1')
        throw const FormatException('Use actual labels 0 or 1.');
      return int.parse(v);
    }

    return LogisticTrainingStudy(
      m[1]!.split(',').map(parseExactControlCoefficient),
      m[2]!.split(',').map(label),
      n,
      parseExactControlCoefficient(m[4]!),
      k,
      parseExactControlCoefficient(m[6]!),
    );
  }

  String get request =>
      'Logistic training: x=[${x.join(",")}]; actual=[${actual.join(",")}]; train=$trainingCount; rate=$rate; steps=$steps; threshold=$threshold';
  String get summary =>
      'Logistic regression · $trainingCount training · ${x.length - trainingCount} held-out';
  double standardized(SpanFraction v) =>
      (probabilityNumber(v - origin) - offset) / scale;
  double logitAt(double z) => weight * z + bias;
  double get cutoff {
    if (threshold.isZero) return double.negativeInfinity;
    if (threshold == _one) return double.infinity;
    // Compute log of odds from the exact rational numerator/denominator.
    return math.log(threshold.n.toDouble()) -
        math.log((threshold.d - threshold.n).toDouble());
  }

  int predictLogit(double logit) => logit >= cutoff ? 1 : 0;
  late final rows = List<LogisticRow>.unmodifiable(
    List.generate(x.length, (i) {
      final z = standardized(x[i]), l = logitAt(z);
      return LogisticRow(
        i,
        x[i],
        actual[i],
        z,
        l,
        logisticSigmoid(l),
        predictLogit(l),
      );
    }),
  );
  LogisticEvaluation _evaluate(Iterable<LogisticRow> values) {
    var tp = 0, tn = 0, fp = 0, fn = 0;
    var loss = 0.0;
    for (final row in values) {
      switch (row.cell) {
        case ClassificationCell.tp:
          tp++;
        case ClassificationCell.tn:
          tn++;
        case ClassificationCell.fp:
          fp++;
        case ClassificationCell.fn:
          fn++;
      }
      loss += logisticCrossEntropy(row.logit, row.actual);
    }
    return LogisticEvaluation(tp, tn, fp, fn, loss / (tp + tn + fp + fn));
  }

  late final training = _evaluate(rows.take(trainingCount)),
      holdout = _evaluate(rows.skip(trainingCount));
  LogisticTrainingStudy withView({int? steps, SpanFraction? threshold}) =>
      LogisticTrainingStudy(
        x,
        actual,
        trainingCount,
        rate,
        steps ?? this.steps,
        threshold ?? this.threshold,
      );
}
