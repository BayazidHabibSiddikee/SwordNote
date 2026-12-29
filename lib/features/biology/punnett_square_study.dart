/// A single-gene cross with equal-probability gametes and complete dominance.
class PunnettSquareStudy {
  PunnettSquareStudy({required this.parent1, required this.parent2}) {
    if (!_validGenotype.hasMatch(parent1) || !_validGenotype.hasMatch(parent2)) {
      throw const FormatException('Each parent genotype must be AA, Aa or aa.');
    }
  }

  static const genotypes = ['AA', 'Aa', 'aa'];
  static final _validGenotype = RegExp(r'^(?:AA|Aa|aa)$');
  final String parent1;
  final String parent2;

  List<String> get parent1Gametes => _gametes(parent1);
  List<String> get parent2Gametes => _gametes(parent2);
  List<List<String>> get offspring => [
    for (final first in parent1Gametes)
      [for (final second in parent2Gametes) _combine(first, second)],
  ];

  int count(String genotype) =>
      offspring.expand((row) => row).where((value) => value == genotype).length;
  double get dominantTraitFraction => (count('AA') + count('Aa')) / 4;
  double get recessiveTraitFraction => count('aa') / 4;

  static List<String> _gametes(String genotype) => switch (genotype) {
    'AA' => const ['A', 'A'],
    'Aa' => const ['A', 'a'],
    'aa' => const ['a', 'a'],
    _ => throw const FormatException('Each parent genotype must be AA, Aa or aa.'),
  };

  static String _combine(String first, String second) =>
      first == second ? '$first$second' : 'Aa';

  static const example = 'Punnett: parent1=Aa, parent2=aa';
  static final _prefix = RegExp(r'^\s*punnett\b', caseSensitive: false);

  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static PunnettSquareStudy parse(String input) {
    // Match only the command keyword case-insensitively. Genotype case is
    // meaningful: folding the whole request would turn AA, Aa and aa alike.
    final prefix = input.length <= 128 ? _prefix.firstMatch(input) : null;
    final match = prefix == null
        ? null
        : RegExp(
            r'^\s*:\s*parent1\s*=\s*(AA|Aa|aa)\s*,\s*parent2\s*=\s*(AA|Aa|aa)\s*$',
          ).firstMatch(input.substring(prefix.end));
    if (match == null) {
      throw const FormatException(
        'Use: Punnett: parent1=Aa, parent2=aa.',
      );
    }
    return PunnettSquareStudy(parent1: match[1]!, parent2: match[2]!);
  }
}
