/// Expected genotype proportions for the ideal Hardy–Weinberg model.
class HardyWeinbergStudy {
  HardyWeinbergStudy({required this.p}) {
    if (!p.isFinite || p < 0 || p > 1) {
      throw const FormatException('Allele frequency p must be from 0 to 1.');
    }
  }

  final double p;
  double get q => 1 - p;
  double get aa => p * p;
  double get heterozygous => 2 * p * q;
  double get smallAlleleHomozygous => q * q;

  static const example = 'Hardy-Weinberg: p=0.70';
  static final _prefix = RegExp(r'^\s*hardy\s*[-–]?\s*weinberg\b', caseSensitive: false);

  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static HardyWeinbergStudy parse(String input) {
    final match = RegExp(
      r'^\s*hardy\s*[-–]?\s*weinberg\s*:\s*p\s*=\s*(\d+(?:\.\d+)?)\s*$',
      caseSensitive: false,
    ).firstMatch(input);
    if (input.length > 512 || match == null) {
      throw const FormatException('Use: Hardy-Weinberg: p=0.70.');
    }
    return HardyWeinbergStudy(p: double.parse(match[1]!));
  }
}
