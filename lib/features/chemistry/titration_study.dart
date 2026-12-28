/// Ideal equivalence volume for a strong monoprotic acid and base (1:1).
class TitrationStudy {
  TitrationStudy({
    required this.acidVolumeMl,
    required this.acidConcentration,
    required this.baseConcentration,
  }) {
    if (!acidVolumeMl.isFinite || acidVolumeMl < 1 || acidVolumeMl > 100) {
      throw const FormatException('Acid volume must be from 1 to 100 mL.');
    }
    if (!_validConcentration(acidConcentration) ||
        !_validConcentration(baseConcentration)) {
      throw const FormatException(
        'Each concentration must be from 0.01 to 1 mol/L.',
      );
    }
  }

  final double acidVolumeMl;
  final double acidConcentration;
  final double baseConcentration;

  double get acidMoles => acidConcentration * acidVolumeMl / 1000;
  double get baseVolumeAtEquivalenceMl => acidMoles / baseConcentration * 1000;

  static bool _validConcentration(double value) =>
      value.isFinite && value >= 0.01 && value <= 1;

  static const example =
      'Titration: acidVolume=25 mL, acidC=0.1 mol/L, baseC=0.1 mol/L';
  static final _prefix = RegExp(r'^\s*titration\b', caseSensitive: false);

  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static TitrationStudy parse(String input) {
    final match = RegExp(
      r'^\s*titration\s*:\s*acidVolume\s*=\s*(\d+(?:\.\d+)?)\s*mL\s*,\s*acidC\s*=\s*(\d+(?:\.\d+)?)\s*mol/L\s*,\s*baseC\s*=\s*(\d+(?:\.\d+)?)\s*mol/L\s*$',
      caseSensitive: false,
    ).firstMatch(input);
    if (input.length > 256 || match == null) {
      throw const FormatException(
        'Use: Titration: acidVolume=25 mL, acidC=0.1 mol/L, baseC=0.1 mol/L.',
      );
    }
    return TitrationStudy(
      acidVolumeMl: double.parse(match[1]!),
      acidConcentration: double.parse(match[2]!),
      baseConcentration: double.parse(match[3]!),
    );
  }
}
