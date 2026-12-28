import 'formula_engine.dart';

enum DcTopology { series, parallel }

/// Ideal low-voltage classroom circuit, with exactly two positive resistors.
/// No wiring instructions, component ratings, thermal effects or source limits
/// are inferred. All internal quantities are SI.
class DcCircuitStudy {
  DcCircuitStudy({
    required this.voltage,
    required this.r1,
    required this.r2,
    required this.topology,
  }) {
    if (!voltage.isFinite ||
        voltage < 0 ||
        voltage > 12 ||
        !validResistance(r1) ||
        !validResistance(r2)) {
      throw const FormatException('Use 0–12 V and resistances 1–1000000 Ω.');
    }
  }

  final double voltage, r1, r2;
  final DcTopology topology;
  static const example = 'Circuit: series, V=6 V, R1=3 ohm, R2=6 ohm';
  static const voltageAxis = FormulaVariable(
    'V',
    'Supply voltage',
    'V',
    6,
    0,
    12,
  );
  static bool validResistance(double value) =>
      value.isFinite && value >= 1 && value <= 1e6;
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*(?:dc\s+)?circuit\s*:', caseSensitive: false).hasMatch(text);

  factory DcCircuitStudy.parse(String text) {
    const n = r'(\d+(?:\.\d+)?|\.\d+)';
    const unit = r'(ohm|Ω|kohm|kΩ|Mohm|MΩ)';
    // Prefix is case insensitive; SI prefixes are intentionally not.
    final normalized = text.replaceFirst(
      RegExp(r'^\s*(?:dc\s+)?circuit\s*:', caseSensitive: false),
      'Circuit:',
    );
    final match = RegExp(
      r'^Circuit:\s*(series|parallel)\s*,\s*V\s*=\s*' +
          n +
          r'\s*V\s*,\s*R1\s*=\s*' +
          n +
          r'\s*' +
          unit +
          r'\s*,\s*R2\s*=\s*' +
          n +
          r'\s*' +
          unit +
          r'\s*$',
    ).firstMatch(normalized);
    if (text.length > 512 || match == null) {
      throw const FormatException(
        'Use: Circuit: series, V=6 V, R1=3 ohm, R2=6 ohm (or parallel).',
      );
    }
    double resistance(int number, int suffix) {
      final u = match[suffix]!;
      final scale = u.startsWith('k')
          ? 1e3
          : u.startsWith('M')
          ? 1e6
          : 1.0;
      return double.parse(match[number]!) * scale;
    }

    return DcCircuitStudy(
      voltage: double.parse(match[2]!),
      r1: resistance(3, 4),
      r2: resistance(5, 6),
      topology: match[1] == 'series' ? DcTopology.series : DcTopology.parallel,
    );
  }

  double get seriesResistance => r1 + r2;
  double get parallelResistance => 1 / (1 / r1 + 1 / r2);
  bool get isSeries => topology == DcTopology.series;
  double get equivalentResistance =>
      isSeries ? seriesResistance : parallelResistance;
  double get totalCurrent => voltage / equivalentResistance;
  double get totalPower => voltage * totalCurrent;
  ({double current, double voltage, double power}) branch(double resistance) {
    final current = isSeries ? totalCurrent : voltage / resistance;
    final drop = isSeries ? current * resistance : voltage;
    return (current: current, voltage: drop, power: drop * current);
  }

  ({double current, double voltage, double power}) get first => branch(r1);
  ({double current, double voltage, double power}) get second => branch(r2);

  /// Fix the Y scale to the largest parallel current at 12 V, so switching
  /// topology does not misleadingly rescale the apparent slope.
  FormulaPlot get plot => FormulaPlot(
    [
      [(x: 0.0, y: 0.0), (x: 12.0, y: 12 / equivalentResistance)],
    ],
    0,
    12,
    0,
    12 / parallelResistance,
    false,
  );

  DcCircuitStudy copyWith({
    double? voltage,
    double? r1,
    double? r2,
    DcTopology? topology,
  }) => DcCircuitStudy(
    voltage: voltage ?? this.voltage,
    r1: r1 ?? this.r1,
    r2: r2 ?? this.r2,
    topology: topology ?? this.topology,
  );
}
