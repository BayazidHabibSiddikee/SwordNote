import 'dart:math' as math;

/// Abstract Michaelis–Menten initial-rate relationship. Not enzyme-specific,
/// not a time course, binding-occupancy model or experimental procedure.
class EnzymeStudy {
  EnzymeStudy({
    required this.substrate,
    required this.km,
    required this.vmax,
    required this.range,
  }) {
    if (!valid(substrate, 0, 1000) ||
        !valid(km, .01, 100) ||
        !valid(vmax, .01, 100) ||
        !valid(range, .1, 1000) ||
        substrate > range) {
      throw const FormatException(
        'Use S 0–range, Km 0.01–100 mM, Vmax 0.01–100 mM/s and range 0.1–1000 mM.',
      );
    }
  }
  final double substrate, km, vmax, range;
  static const example = 'Enzyme: S=2 mM, Km=2 mM, Vmax=8 mM/s, range=20 mM';
  static bool valid(double value, double min, double max) =>
      value.isFinite && value >= min && value <= max;
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*enzyme\s*:', caseSensitive: false).hasMatch(text);
  factory EnzymeStudy.parse(String text) {
    if (text.length > 512)
      throw const FormatException(
        'Choose one enzyme problem under 512 characters.',
      );
    const n = r'(\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|\.\d+(?:[eE][+-]?\d+)?)';
    final m = RegExp(
      r'^\s*[Ee]nzyme\s*:\s*S\s*=\s*' +
          n +
          r'\s*mM\s*,\s*Km\s*=\s*' +
          n +
          r'\s*mM\s*,\s*Vmax\s*=\s*' +
          n +
          r'\s*mM/s\s*,\s*range\s*=\s*' +
          n +
          r'\s*mM\s*$',
    ).firstMatch(text);
    if (m == null)
      throw const FormatException(
        'Use: Enzyme: S=2 mM, Km=2 mM, Vmax=8 mM/s, range=20 mM.',
      );
    return EnzymeStudy(
      substrate: double.parse(m[1]!),
      km: double.parse(m[2]!),
      vmax: double.parse(m[3]!),
      range: double.parse(m[4]!),
    );
  }
  ({double substrate, double rate, double fractionOfMax, double slope}) at(
    double s,
  ) {
    if (!valid(s, 0, 1000))
      throw const FormatException(
        'Use a substrate concentration from 0 to 1000 mM.',
      );
    final denominator = km + s;
    final fraction = s / denominator;
    return (
      substrate: s,
      rate: vmax * fraction,
      fractionOfMax: fraction,
      slope: vmax * km / (denominator * denominator),
    );
  }

  double get halfMaxSubstrate => km;
  double get ninetyPercentSubstrate => 9 * km;
  List<double> get plotSubstrates {
    final values = <double>{
      for (var i = 0; i <= 160; i++) range * (i / 160),
      substrate,
    };
    // Additional points around the rapid curvature near Km, even
    // when the axis extends far beyond the half-maximum point.
    for (var i = -8; i <= 10; i++) {
      final s = (km * math.pow(2, i)).toDouble();
      if (s > 0 && s < range) values.add(s);
    }
    if (ninetyPercentSubstrate < range) values.add(ninetyPercentSubstrate);
    return List.unmodifiable(values.toList()..sort());
  }
}
