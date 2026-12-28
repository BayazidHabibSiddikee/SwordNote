enum GasAxis {
  volume('Volume', 'L', 5, 100),
  temperature('Temperature', 'K', 250, 600),
  amount('Amount', 'mol', .1, 2);

  const GasAxis(this.label, this.unit, this.min, this.max);
  final String label, unit;
  final double min, max;
}

/// Equilibrium ideal-gas equation; absolute temperature and pressure only.
/// 1 kPa L = 1 J, so the SI gas constant also works in these units.
class IdealGasStudy {
  IdealGasStudy({
    required this.amount,
    required this.temperature,
    required this.volume,
  }) {
    for (final axis in GasAxis.values) {
      final v = value(axis);
      if (!v.isFinite || v < axis.min || v > axis.max) {
        throw const FormatException('Use 0.1–2 mol, 250–600 K, and 5–100 L.');
      }
    }
  }
  final double amount, temperature, volume;
  static const gasConstant = 8.31446261815324;
  static const example = 'Ideal gas: n=1 mol, T=300 K, V=24 L';
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*ideal\s+gas\s*:', caseSensitive: false).hasMatch(text);
  factory IdealGasStudy.parse(String text) {
    const n = r'(\d+(?:\.\d+)?|\.\d+)';
    final m = RegExp(
      r'^\s*[Ii][Dd][Ee][Aa][Ll]\s+[Gg][Aa][Ss]\s*:\s*n\s*=\s*' +
          n +
          r'\s*mol\s*,\s*T\s*=\s*' +
          n +
          r'\s*K\s*,\s*V\s*=\s*' +
          n +
          r'\s*L\s*$',
    ).firstMatch(text);
    if (text.length > 512 || m == null)
      throw const FormatException('Use: Ideal gas: n=1 mol, T=300 K, V=24 L');
    return IdealGasStudy(
      amount: double.parse(m[1]!),
      temperature: double.parse(m[2]!),
      volume: double.parse(m[3]!),
    );
  }
  double get pressure => amount * gasConstant * temperature / volume;
  double value(GasAxis axis) => switch (axis) {
    GasAxis.volume => volume,
    GasAxis.temperature => temperature,
    GasAxis.amount => amount,
  };
  IdealGasStudy withValue(GasAxis axis, double v) => IdealGasStudy(
    amount: axis == GasAxis.amount ? v : amount,
    temperature: axis == GasAxis.temperature ? v : temperature,
    volume: axis == GasAxis.volume ? v : volume,
  );
  double pressureAt(GasAxis axis, double v) => withValue(axis, v).pressure;
}
