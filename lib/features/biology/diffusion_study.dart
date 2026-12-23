import 'dart:math' as math;

/// A two-compartment, equal-volume exchange model. One model step is not a
/// physical time interval; each side contains one litre of a fixed solute.
class DiffusionStudy {
  DiffusionStudy({
    required this.left,
    required this.right,
    required this.exchange,
  }) {
    if (![left, right, exchange].every((v) => v.isFinite) ||
        left < 0 ||
        left > 1000 ||
        right < 0 ||
        right > 1000 ||
        exchange < 0 ||
        exchange > .5) {
      throw const FormatException(
        'Concentrations must be 0–1000 mmol/L and exchange 0–50% per step.',
      );
    }
  }

  final double left, right, exchange;
  static const maxStep = 20;
  static const example = 'Diffusion: left 80, right 20 mmol/L';
  static final _prefix = RegExp(r'^\s*diffusion\b', caseSensitive: false);
  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static DiffusionStudy parse(String input) {
    final match = RegExp(
      r'^\s*diffusion\s*:\s*left\s+(\d+(?:\.\d+)?),\s*right\s+(\d+(?:\.\d+)?)\s+(mmol/L)\s*$',
      caseSensitive: false,
    ).firstMatch(input);
    if (input.length > 512 || match == null || match[3] != 'mmol/L') {
      throw const FormatException(
        'Use one explicit model: Diffusion: left 80, right 20 mmol/L.',
      );
    }
    return DiffusionStudy(
      left: double.parse(match[1]!),
      right: double.parse(match[2]!),
      exchange: .15,
    );
  }

  double get totalMmol => left + right;
  double get equilibrium => totalMmol / 2;

  ({double left, double right}) at(int step) {
    if (step < 0 || step > maxStep) {
      throw RangeError.range(step, 0, maxStep, 'step');
    }
    if (step == 0) return (left: left, right: right);
    final gradient = (left - right) * math.pow(1 - 2 * exchange, step);
    final a = equilibrium + gradient / 2;
    return (left: a, right: totalMmol - a);
  }
}
