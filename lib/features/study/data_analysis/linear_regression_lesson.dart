import 'dart:math' as math;

import 'data_study.dart';

/// An introductory batch-gradient-descent worksheet. The deterministic
/// positional split is visible; only training rows influence normalization
/// or updates. This is a local learning experiment, not a deployed predictor.
class LinearRegressionLesson {
  LinearRegressionLesson({
    required DataStudy data,
    required this.trainingCount,
    this.learningRate = .1,
  }) : points = List.unmodifiable(data.points) {
    if (points.length < 3 ||
        trainingCount < 2 ||
        trainingCount >= points.length ||
        !rates.contains(learningRate)) {
      throw const FormatException(
        'Use at least two training rows and one held-out row, with a supported learning rate.',
      );
    }
    final training = points.take(trainingCount).toList(growable: false);
    _originX = training.first.x;
    _offsetX =
        training.fold<double>(0, (sum, p) => sum + (p.x - _originX)) /
        trainingCount;
    final variance =
        training.fold<double>(0, (sum, p) {
          final d = (p.x - _originX) - _offsetX;
          return sum + d * d;
        }) /
        trainingCount;
    _scaleX = math.sqrt(variance);
    if (!_scaleX.isFinite || _scaleX <= 0) {
      throw const FormatException(
        'Training x values must vary. Choose a different split or data.',
      );
    }
    // Retain the original zero-output initialization on ordinary data.
    // For tightly clustered responses far from zero, use the first training
    // response as a numerical origin and initialize at that reference level.
    final candidateY = training.first.y;
    final deviation = training
        .map((p) => (p.y - candidateY).abs())
        .reduce(math.max);
    _originY = candidateY != 0 && deviation < candidateY.abs() / 1024
        ? candidateY
        : 0;
    _scaleY = training.map((p) => (p.y - _originY).abs()).reduce(math.max);
    referenceFit = data.prefix(trainingCount).fit!;
    if (_scaleY == 0) _scaleY = 1;
    _history.add(trainingLoss);
  }

  static const rates = [.02, .05, .1, .25, .45];
  static const maxSteps = 200;
  final List<Observation> points;
  final int trainingCount;
  final double learningRate;
  late final double _originX, _offsetX, _scaleX, _originY;
  late final LinearFit referenceFit;
  late double _scaleY;
  final _history = <double>[];
  double _weight = 0, _bias = 0;
  int _steps = 0;

  int get steps => _steps;
  double get weight => _weight;
  double get bias => _bias;
  double get xOrigin => _originX;
  double get xOffset => _offsetX;
  double get yOrigin => _originY;
  double get xCenter => _originX + _offsetX;
  double get xScale => _scaleX;
  double get yScale => _scaleY;
  int get holdoutCount => points.length - trainingCount;
  double get slope => _weight * _scaleY / _scaleX;
  double get intercept => _originY + _bias * _scaleY - slope * xCenter;
  List<double> get lossHistory => List.unmodifiable(_history);

  double _scaledX(double x) => ((x - _originX) - _offsetX) / _scaleX;
  double _prediction(double x) => _weight * _scaledX(x) + _bias;
  double predictRelative(double x) => _scaleY * _prediction(x);
  double predict(double x) => _originY + predictRelative(x);
  double residual(Observation p) => (p.y - _originY) - predictRelative(p.x);
  double _scaledY(double y) => (y - _originY) / _scaleY;
  double _referenceMse(Iterable<Observation> rows) {
    var total = 0.0, n = 0;
    for (final p in rows) {
      final r = referenceFit.residual(p);
      total += r * r;
      n++;
    }
    return total / n;
  }

  double get referenceTrainingMse => _referenceMse(points.take(trainingCount));
  double get referenceHoldoutMse => _referenceMse(points.skip(trainingCount));

  double _loss(Iterable<Observation> rows) {
    var total = 0.0, n = 0;
    for (final p in rows) {
      final e = _prediction(p.x) - _scaledY(p.y);
      total += e * e;
      n++;
    }
    return total / n;
  }

  /// The normalized MSE is used for optimization and the training plot.
  double get trainingLoss => _loss(points.take(trainingCount));
  double get trainingMse => trainingLoss * _scaleY * _scaleY;
  double get holdoutMse =>
      _loss(points.skip(trainingCount)) * _scaleY * _scaleY;

  /// A bounded number of actual simultaneous batch-gradient updates,
  /// never using held-out labels, even for early stopping.
  void train(int count) {
    if (count < 1 || count > 25) {
      throw const FormatException('Choose 1–25 training steps at a time.');
    }
    for (var n = 0; n < count && _steps < maxSteps; n++) {
      var dw = 0.0, db = 0.0;
      for (final p in points.take(trainingCount)) {
        final z = _scaledX(p.x);
        final e = _prediction(p.x) - _scaledY(p.y);
        dw += e * z;
        db += e;
      }
      final nextW = _weight - learningRate * 2 * dw / trainingCount;
      final nextB = _bias - learningRate * 2 * db / trainingCount;
      if (!nextW.isFinite || !nextB.isFinite) {
        throw StateError('Training became numerically unstable.');
      }
      _weight = nextW;
      _bias = nextB;
      _steps++;
      _history.add(trainingLoss);
    }
  }
}
