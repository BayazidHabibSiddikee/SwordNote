import 'dart:math' as math;

enum KineticsOrder {
  zero(0, 'Zero order', 'mol/L/s', '[A] = max(0, [A]₀ − kt)'),
  first(1, 'First order', '1/s', '[A] = [A]₀ exp(−kt)'),
  second(2, 'Second order', 'L/mol/s', '[A] = [A]₀ / (1 + k[A]₀t)');

  const KineticsOrder(
    this.number,
    this.label,
    this.rateConstantUnit,
    this.equation,
  );
  final int number;
  final String label, rateConstantUnit, equation;
}

/// Abstract irreversible A → B with 1:1 stoichiometry and fixed volume.
/// Analytic rate laws only: not a chemical-specific mechanism or lab protocol.
class KineticsStudy {
  KineticsStudy({
    required this.order,
    required this.initialConcentration,
    required this.rateConstant,
    required this.duration,
  }) {
    if (!valid(initialConcentration, .01, 10) ||
        !valid(rateConstant, .0001, 10) ||
        !valid(duration, .1, 10000)) {
      throw const FormatException(
        'Use A0 0.01–10 mol/L, k 0.0001–10 in the order-specific units, and time 0.1–10000 s.',
      );
    }
  }
  final KineticsOrder order;
  final double initialConcentration, rateConstant, duration;
  static const example = 'Kinetics: order=1, A0=1 mol/L, k=0.2 1/s, time=20 s';
  static const zeroExample =
      'Kinetics: order=0, A0=1 mol/L, k=0.2 mol/L/s, time=10 s';
  static const secondExample =
      'Kinetics: order=2, A0=1 mol/L, k=0.2 L/mol/s, time=20 s';
  static bool valid(double value, double min, double max) =>
      value.isFinite && value >= min && value <= max;
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*kinetics\s*:', caseSensitive: false).hasMatch(text);
  factory KineticsStudy.parse(String text) {
    if (text.length > 512)
      throw const FormatException(
        'Choose one kinetics problem under 512 characters.',
      );
    const n = r'(\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|\.\d+(?:[eE][+-]?\d+)?)';
    final m = RegExp(
      r'^\s*[Kk]inetics\s*:\s*order\s*=\s*([012])\s*,\s*A[0₀]\s*=\s*' +
          n +
          r'\s*mol/L\s*,\s*k\s*=\s*' +
          n +
          r'\s*(mol/L/s|1/s|L/mol/s)\s*,\s*time\s*=\s*' +
          n +
          r'\s*s\s*$',
    ).firstMatch(text);
    if (m == null)
      throw const FormatException(
        'Use: Kinetics: order=1, A0=1 mol/L, k=0.2 1/s, time=20 s.',
      );
    final order = KineticsOrder.values[int.parse(m[1]!)];
    if (m[4] != order.rateConstantUnit)
      throw FormatException(
        'Order ${order.number} requires k units ${order.rateConstantUnit}.',
      );
    return KineticsStudy(
      order: order,
      initialConcentration: double.parse(m[2]!),
      rateConstant: double.parse(m[3]!),
      duration: double.parse(m[5]!),
    );
  }
  double get halfLife => switch (order) {
    KineticsOrder.zero => initialConcentration / (2 * rateConstant),
    KineticsOrder.first => math.ln2 / rateConstant,
    KineticsOrder.second => 1 / (rateConstant * initialConcentration),
  };
  double? get depletionTime =>
      order == KineticsOrder.zero ? initialConcentration / rateConstant : null;
  ({double time, double reactant, double product, double rate}) at(
    double time,
  ) {
    if (!valid(time, 0, duration))
      throw const FormatException(
        'Choose time within the configured observation interval.',
      );
    final c0 = initialConcentration, k = rateConstant;
    final reactant = switch (order) {
      KineticsOrder.zero => time >= c0 / k ? 0.0 : math.max(0.0, c0 - k * time),
      KineticsOrder.first => c0 * math.exp(-k * time),
      KineticsOrder.second => c0 / (1 + k * c0 * time),
    };
    final rate = switch (order) {
      KineticsOrder.zero => reactant > 0 ? k : 0.0,
      KineticsOrder.first => k * reactant,
      KineticsOrder.second => k * reactant * reactant,
    };
    return (time: time, reactant: reactant, product: c0 - reactant, rate: rate);
  }

  ({double time, double reactant, double product, double rate}) atFraction(
    double fraction,
  ) {
    if (!valid(fraction, 0, 1))
      throw const FormatException('Select a fraction from 0 to 1.');
    return at(duration * fraction);
  }

  /// Extra samples near the initial decay/depletion avoid omitting a rapid
  /// transient when the observation interval is much longer than half-life.
  List<double> get plotTimes {
    final times = <double>{for (var i = 0; i <= 160; i++) duration * (i / 160)};
    for (var i = -8; i <= 10; i++) {
      final t = (halfLife * math.pow(2, i)).toDouble();
      if (t > 0 && t < duration) times.add(t);
    }
    final depletion = depletionTime;
    if (depletion != null && depletion < duration) times.add(depletion);
    return List.unmodifiable(times.toList()..sort());
  }
}
