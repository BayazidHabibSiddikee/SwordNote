/// Simplified chromosome-count model for one mitotic cell division.
class MitosisStudy {
  MitosisStudy({required this.parentChromosomes}) {
    if (parentChromosomes < 2 || parentChromosomes > 100) {
      throw const FormatException('Use a chromosome count from 2 to 100.');
    }
  }

  final int parentChromosomes;
  int get daughterCellCount => 2;
  int get chromosomesPerDaughter => parentChromosomes;

  static const example = 'Mitosis: chromosomes=12';
  static final _prefix = RegExp(r'^\s*mitosis\b', caseSensitive: false);

  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static MitosisStudy parse(String input) {
    final match = RegExp(
      r'^\s*mitosis\s*:\s*chromosomes\s*=\s*(\d+)\s*$',
      caseSensitive: false,
    ).firstMatch(input);
    if (input.length > 128 || match == null) {
      throw const FormatException('Use: Mitosis: chromosomes=12.');
    }
    return MitosisStudy(parentChromosomes: int.parse(match[1]!));
  }
}
