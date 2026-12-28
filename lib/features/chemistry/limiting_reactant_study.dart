/// Classroom model for 2 H₂ + O₂ → 2 H₂O.
class LimitingReactantStudy {
  LimitingReactantStudy({required this.hydrogen, required this.oxygen}) {
    if (!hydrogen.isFinite || !oxygen.isFinite ||
        hydrogen < 0 || oxygen < 0 || hydrogen > 100 || oxygen > 100) {
      throw const FormatException('Each amount must be from 0 to 100 mol.');
    }
  }

  final double hydrogen;
  final double oxygen;

  // Reaction ratio: 2 mol H₂ reacts with 1 mol O₂ to make 2 mol H₂O.
  double get hydrogenReactionSets => hydrogen / 2;
  double get oxygenReactionSets => oxygen;
  double get reactionExtent =>
      hydrogenReactionSets < oxygenReactionSets
          ? hydrogenReactionSets
          : oxygenReactionSets;
  double get water => reactionExtent * 2;
  double get hydrogenLeft => hydrogen - reactionExtent * 2;
  double get oxygenLeft => oxygen - reactionExtent;
  String get limitingReactant => hydrogenReactionSets < oxygenReactionSets
      ? 'Hydrogen (H₂)'
      : oxygenReactionSets < hydrogenReactionSets
      ? 'Oxygen (O₂)'
      : 'Neither; the amounts match the ratio';

  static const example = 'Stoichiometry: H2=5 mol, O2=2 mol';
  static final _prefix = RegExp(r'^\s*stoichiometry\b', caseSensitive: false);

  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static LimitingReactantStudy parse(String input) {
    final match = RegExp(
      r'^\s*stoichiometry\s*:\s*H2\s*=\s*(\d+(?:\.\d+)?)\s*mol\s*,\s*O2\s*=\s*(\d+(?:\.\d+)?)\s*mol\s*$',
      caseSensitive: false,
    ).firstMatch(input);
    if (input.length > 256 || match == null) {
      throw const FormatException(
        'Use: Stoichiometry: H2=5 mol, O2=2 mol.',
      );
    }
    return LimitingReactantStudy(
      hydrogen: double.parse(match[1]!),
      oxygen: double.parse(match[2]!),
    );
  }
}
