/// Exact discrete model (up to floating-point rounding), not sampled data.
class BinomialStudy {
  BinomialStudy({
    required this.trials,
    required this.probability,
    required this.lower,
    required this.upper,
  }) {
    if (trials < 1 ||
        trials > maxTrials ||
        !probability.isFinite ||
        probability < 0 ||
        probability > 1 ||
        lower < 0 ||
        upper < lower ||
        upper > trials) {
      throw const FormatException(
        'Use 1–100 trials, p from 0 to 1, and 0 ≤ lower ≤ upper ≤ n.',
      );
    }
  }

  static const maxTrials = 100;
  static const example = 'Binomial: n=10, p=0.5';
  final int trials, lower, upper;
  final double probability;

  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*binomial\s*:', caseSensitive: false).hasMatch(text);

  factory BinomialStudy.parse(String text) {
    final match = RegExp(
      r'^\s*binomial\s*:\s*n\s*=\s*(\d{1,3})\s*,\s*p\s*=\s*(\d+(?:\.\d+)?|\.\d+)\s*$',
      caseSensitive: false,
    ).firstMatch(text);
    if (text.length > 512 || match == null) {
      throw const FormatException(
        'Use: Binomial: n=10, p=0.5 (probability, not percent).',
      );
    }
    final n = int.parse(match[1]!);
    final p = double.parse(match[2]!);
    return BinomialStudy(trials: n, probability: p, lower: 0, upper: n);
  }

  double get mean => trials * probability;
  double get variance => mean * (1 - probability);

  /// Repeated Bernoulli convolution avoids factorial overflow and division
  /// by zero at p=0 or p=1. Each update runs backwards to keep old values.
  late final List<double> probabilities = _distribution();
  List<double> _distribution() {
    final values = List<double>.filled(trials + 1, 0);
    values[0] = 1;
    for (var i = 1; i <= trials; i++) {
      for (var k = i; k > 0; k--) {
        values[k] = values[k] * (1 - probability) + values[k - 1] * probability;
      }
      values[0] *= 1 - probability;
    }
    final total = values.fold<double>(0, (sum, x) => sum + x);
    return List.unmodifiable(values.map((x) => x / total));
  }

  double get intervalProbability => probabilities
      .getRange(lower, upper + 1)
      .fold<double>(0, (sum, x) => sum + x)
      .clamp(0.0, 1.0)
      .toDouble();
}
