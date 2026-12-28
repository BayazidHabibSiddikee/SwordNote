import 'dart:math' as math;

/// Lumped Newtonian thermal relaxation toward a constant ambient temperature.
/// A teaching model, not a material-specific heat transfer prediction.
class ThermalStudy {
  ThermalStudy({
    required this.initialTemperature,
    required this.ambientTemperature,
    required this.rateConstant,
    required this.duration,
  }) {
    if (!valid(initialTemperature, -100, 200) ||
        !valid(ambientTemperature, -100, 200) ||
        !valid(rateConstant, .0001, 5) ||
        !valid(duration, .1, 10000)) {
      throw const FormatException(
        'Use temperatures −100–200 °C, k 0.0001–5 1/s, and time 0.1–10000 s.',
      );
    }
  }
  final double initialTemperature, ambientTemperature, rateConstant, duration;
  static const example = 'Thermal: T0=80 °C, Ta=20 °C, k=0.05 1/s, time=60 s';
  static const heatingExample =
      'Thermal: T0=5 °C, Ta=25 °C, k=0.05 1/s, time=60 s';
  static bool valid(double value, double min, double max) =>
      value.isFinite && value >= min && value <= max;
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*thermal\s*:', caseSensitive: false).hasMatch(text);

  factory ThermalStudy.parse(String text) {
    if (text.length > 512)
      throw const FormatException(
        'Choose one thermal problem under 512 characters.',
      );
    const n = r'([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)';
    final m = RegExp(
      r'^\s*[Tt][Hh][Ee][Rr][Mm][Aa][Ll]\s*:\s*T[0₀]\s*=\s*' +
          n +
          r'\s*°C\s*,\s*Ta\s*=\s*' +
          n +
          r'\s*°C\s*,\s*k\s*=\s*' +
          n +
          r'\s*1/s\s*,\s*time\s*=\s*' +
          n +
          r'\s*s\s*$',
    ).firstMatch(text.replaceAll('−', '-'));
    if (m == null)
      throw const FormatException(
        'Use: Thermal: T0=80 °C, Ta=20 °C, k=0.05 1/s, time=60 s.',
      );
    return ThermalStudy(
      initialTemperature: double.parse(m[1]!),
      ambientTemperature: double.parse(m[2]!),
      rateConstant: double.parse(m[3]!),
      duration: double.parse(m[4]!),
    );
  }

  double get timeConstant => 1 / rateConstant;
  double get halfGapTime => math.ln2 / rateConstant;
  double get initialGap => initialTemperature - ambientTemperature;
  String get direction => initialGap > 0
      ? 'Cooling'
      : initialGap < 0
      ? 'Heating'
      : 'At equilibrium';
  ({
    double time,
    double temperature,
    double gap,
    double rate,
    double? remainingFraction,
  })
  at(double time) {
    if (!valid(time, 0, duration))
      throw const FormatException('Choose time within the observation window.');
    final decay = math.exp(-rateConstant * time);
    final gap = initialGap * decay;
    return (
      time: time,
      temperature: time == 0 ? initialTemperature : ambientTemperature + gap,
      gap: gap,
      rate: -rateConstant * gap,
      remainingFraction: initialGap == 0 ? null : decay,
    );
  }

  ({
    double time,
    double temperature,
    double gap,
    double rate,
    double? remainingFraction,
  })
  atFraction(double fraction) {
    if (!valid(fraction, 0, 1))
      throw const FormatException('Select a fraction from 0 to 1.');
    return at(duration * fraction);
  }

  List<double> get plotTimes {
    final times = <double>{for (var i = 0; i <= 160; i++) duration * (i / 160)};
    for (var i = -8; i <= 10; i++) {
      final t = (timeConstant * math.pow(2, i)).toDouble();
      if (t > 0 && t < duration) times.add(t);
    }
    if (halfGapTime < duration) times.add(halfGapTime);
    return List.unmodifiable(times.toList()..sort());
  }
}
