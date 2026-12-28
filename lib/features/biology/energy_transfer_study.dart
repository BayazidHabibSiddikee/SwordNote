/// A classroom estimate of energy passed from one trophic level to the next.
/// The percentage is an input, not a universal ecological constant.
class EnergyTransferStudy {
  EnergyTransferStudy({required this.energyKj, required this.transferPercent}) {
    if (!energyKj.isFinite || !transferPercent.isFinite ||
        energyKj < 0 || energyKj > 20000 ||
        transferPercent < 0 || transferPercent > 100) {
      throw const FormatException(
        'Use energy from 0–20,000 kJ and transfer from 0–100%.',
      );
    }
  }

  final double energyKj;
  final double transferPercent;

  static const example = 'Food chain energy: 8000 kJ, transfer 10%';
  static final _prefix = RegExp(r'^\s*food\s+chain\s+energy\b', caseSensitive: false);

  static bool looksLikeRequest(String input) => _prefix.hasMatch(input);

  static EnergyTransferStudy parse(String input) {
    final match = RegExp(
      r'^\s*food\s+chain\s+energy\s*:\s*(\d+(?:\.\d+)?)\s*kJ\s*,\s*transfer\s+(\d+(?:\.\d+)?)\s*%\s*$',
      caseSensitive: false,
    ).firstMatch(input);
    if (input.length > 512 || match == null) {
      throw const FormatException(
        'Use: Food chain energy: 8000 kJ, transfer 10%.',
      );
    }
    return EnergyTransferStudy(
      energyKj: double.parse(match[1]!),
      transferPercent: double.parse(match[2]!),
    );
  }

  double get passedOnKj => energyKj * transferPercent / 100;
  double get notPassedOnKj => energyKj - passedOnKj;
}
