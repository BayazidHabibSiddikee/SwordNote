import 'dart:math' as math;

/// Ideal horizontal mass-spring system, released from rest at +A.
class SpringOscillator {
  SpringOscillator({
    required this.mass,
    required this.stiffness,
    required this.amplitude,
  }) {
    if (!mass.isFinite ||
        mass < .1 ||
        mass > 10 ||
        !stiffness.isFinite ||
        stiffness < 1 ||
        stiffness > 100 ||
        !amplitude.isFinite ||
        amplitude < 0 ||
        amplitude > 1) {
      throw const FormatException(
        'Use mass 0.1–10 kg, spring constant 1–100 N/m and amplitude 0–1 m.',
      );
    }
  }
  final double mass, stiffness, amplitude;
  static const example = 'Spring: m=2 kg, k=8 N/m, A=0.5 m';
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*spring\s*:', caseSensitive: false).hasMatch(text);

  factory SpringOscillator.parse(String text) {
    const n = r'(\d+(?:\.\d+)?|\.\d+)';
    final match = RegExp(
      r'^\s*[Ss][Pp][Rr][Ii][Nn][Gg]\s*:\s*m\s*=\s*' +
          n +
          r'\s*kg\s*,\s*k\s*=\s*' +
          n +
          r'\s*N/m\s*,\s*A\s*=\s*' +
          n +
          r'\s*m\s*$',
    ).firstMatch(text);
    if (text.length > 512 || match == null) {
      throw const FormatException('Use: Spring: m=2 kg, k=8 N/m, A=0.5 m');
    }
    return SpringOscillator(
      mass: double.parse(match[1]!),
      stiffness: double.parse(match[2]!),
      amplitude: double.parse(match[3]!),
    );
  }

  double get omega => math.sqrt(stiffness / mass);
  double get period => 2 * math.pi / omega;
  double get totalEnergy => .5 * stiffness * amplitude * amplitude;

  ({
    double time,
    double position,
    double velocity,
    double acceleration,
    double kinetic,
    double potential,
  })
  at(double fraction) {
    if (!fraction.isFinite || fraction < 0 || fraction > 1) {
      throw const FormatException('Choose a phase between 0 and 1 cycle.');
    }
    final phase = 2 * math.pi * fraction;
    final x = amplitude * math.cos(phase);
    final v = -amplitude * omega * math.sin(phase);
    return (
      time: fraction * period,
      position: x,
      velocity: v,
      acceleration: -omega * omega * x,
      kinetic: .5 * mass * v * v,
      potential: .5 * stiffness * x * x,
    );
  }
}
