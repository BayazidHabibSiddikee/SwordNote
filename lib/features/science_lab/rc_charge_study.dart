import 'dart:math' as math;

/// Ideal DC step into an initially uncharged series RC circuit.
/// Values are limited to an educational low-voltage model.
class RcChargeStudy {
  RcChargeStudy({
    required this.voltage,
    required this.resistance,
    required this.capacitanceUf,
  }) {
    if (!voltage.isFinite ||
        voltage < 0 ||
        voltage > 12 ||
        !resistance.isFinite ||
        resistance < 100 ||
        resistance > 10000 ||
        !capacitanceUf.isFinite ||
        capacitanceUf < 10 ||
        capacitanceUf > 10000) {
      throw const FormatException(
        'Use 0–12 V, 100–10000 ohm, and 10–10000 uF.',
      );
    }
  }
  final double voltage, resistance, capacitanceUf;
  static const example = 'RC: V=5 V, R=1000 ohm, C=1000 uF';
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*rc\s*:', caseSensitive: false).hasMatch(text);

  factory RcChargeStudy.parse(String text) {
    const n = r'(\d+(?:\.\d+)?|\.\d+)';
    final m = RegExp(
      r'^\s*[Rr][Cc]\s*:\s*V\s*=\s*' +
          n +
          r'\s*V\s*,\s*R\s*=\s*' +
          n +
          r'\s*(?:ohm|Ω)\s*,\s*C\s*=\s*' +
          n +
          r'\s*(?:uF|µF|μF)\s*$',
    ).firstMatch(text);
    if (text.length > 512 || m == null) {
      throw const FormatException('Use: RC: V=5 V, R=1000 ohm, C=1000 uF');
    }
    return RcChargeStudy(
      voltage: double.parse(m[1]!),
      resistance: double.parse(m[2]!),
      capacitanceUf: double.parse(m[3]!),
    );
  }

  double get capacitance => capacitanceUf * 1e-6;
  double get tau => resistance * capacitance;
  double get initialCurrentMa => 1000 * voltage / resistance;
  double get duration => 5 * tau;

  ({
    double time,
    double vc,
    double vr,
    double currentMa,
    double chargeUc,
    double energyMj,
  })
  at(double fraction) {
    if (!fraction.isFinite || fraction < 0 || fraction > 1) {
      throw const FormatException(
        'Choose a time between 0 and 5 time constants.',
      );
    }
    final remaining = math.exp(-5 * fraction);
    final vc = voltage * (1 - remaining);
    final vr = voltage * remaining;
    return (
      time: duration * fraction,
      vc: vc,
      vr: vr,
      currentMa: 1000 * vr / resistance,
      chargeUc: capacitanceUf * vc,
      energyMj: 500 * capacitance * vc * vc,
    );
  }
}
