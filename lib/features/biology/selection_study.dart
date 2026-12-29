/// Deterministic one-locus selection model with constant relative success.
class SelectionStudy {
  SelectionStudy({
    required this.startingFrequency,
    required this.carrierSuccess,
    required this.otherSuccess,
    required this.generations,
  }) {
    if (!startingFrequency.isFinite ||
        startingFrequency < 0 ||
        startingFrequency > 1) {
      throw const FormatException('Starting frequency must be from 0 to 1.');
    }
    if (!_validSuccess(carrierSuccess) || !_validSuccess(otherSuccess)) {
      throw const FormatException(
        'Relative reproductive success must be from 0.5 to 2.',
      );
    }
    if (generations < 0 || generations > 20) {
      throw const FormatException('Choose from 0 to 20 generations.');
    }
  }

  final double startingFrequency;
  final double carrierSuccess;
  final double otherSuccess;
  final int generations;

  List<double> get frequencies {
    final values = <double>[startingFrequency];
    for (var i = 0; i < generations; i++) {
      final p = values.last;
      final next = p * carrierSuccess /
          (p * carrierSuccess + (1 - p) * otherSuccess);
      values.add(next);
    }
    return values;
  }

  static const example =
      'Selection: frequency=0.2, carrierSuccess=1.5, otherSuccess=1, generations=5';
  static final _prefix = RegExp(r'^\s*selection\b', caseSensitive: false);

  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static SelectionStudy parse(String input) {
    final match = RegExp(
      r'^\s*selection\s*:\s*frequency\s*=\s*(\d+(?:\.\d+)?)\s*,\s*carrierSuccess\s*=\s*(\d+(?:\.\d+)?)\s*,\s*otherSuccess\s*=\s*(\d+(?:\.\d+)?)\s*,\s*generations\s*=\s*(\d+)\s*$',
      caseSensitive: false,
    ).firstMatch(input);
    if (input.length > 256 || match == null) {
      throw const FormatException(
        'Use: Selection: frequency=0.2, carrierSuccess=1.5, otherSuccess=1, generations=5.',
      );
    }
    return SelectionStudy(
      startingFrequency: double.parse(match[1]!),
      carrierSuccess: double.parse(match[2]!),
      otherSuccess: double.parse(match[3]!),
      generations: int.parse(match[4]!),
    );
  }

  static bool _validSuccess(double value) =>
      value.isFinite && value >= 0.5 && value <= 2;
}
