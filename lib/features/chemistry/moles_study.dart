/// Amount-of-substance calculation using n = m / M.
class MolesStudy {
  MolesStudy({required this.massGrams, required this.molarMass}) {
    if (!massGrams.isFinite || massGrams < 1 || massGrams > 100) {
      throw const FormatException('Mass must be from 1 to 100 g.');
    }
    if (!molarMass.isFinite || molarMass < 1 || molarMass > 100) {
      throw const FormatException('Molar mass must be from 1 to 100 g/mol.');
    }
  }

  final double massGrams;
  final double molarMass;
  double get amountMoles => massGrams / molarMass;

  static const example = 'Moles: mass=36 g, molarMass=18 g/mol';
  static final _prefix = RegExp(r'^\s*moles\b', caseSensitive: false);

  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static MolesStudy parse(String input) {
    final match = RegExp(
      r'^\s*moles\s*:\s*mass\s*=\s*(\d+(?:\.\d+)?)\s*g\s*,\s*molarMass\s*=\s*(\d+(?:\.\d+)?)\s*g/mol\s*$',
      caseSensitive: false,
    ).firstMatch(input);
    if (input.length > 256 || match == null) {
      throw const FormatException(
        'Use: Moles: mass=36 g, molarMass=18 g/mol.',
      );
    }
    return MolesStudy(
      massGrams: double.parse(match[1]!),
      molarMass: double.parse(match[2]!),
    );
  }
}
