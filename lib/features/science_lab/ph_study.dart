import 'dart:math' as math;

enum PhKind {
  acid('Strong acid'),
  base('Strong base');

  const PhKind(this.label);
  final String label;
}

/// Ideal aqueous fully dissociated monoprotic acid or monobasic base at 25 °C.
/// Includes water autoionization (Kw = 1e-14), important at high dilution.
class PhStudy {
  PhStudy({
    required this.kind,
    required this.concentration,
    required this.dilution,
  }) {
    if (!concentration.isFinite ||
        concentration < 1e-9 ||
        concentration > .1 ||
        !dilution.isFinite ||
        dilution < 1 ||
        dilution > 1000) {
      throw const FormatException(
        'Use concentration 1e-9–0.1 mol/L and dilution factor 1–1000.',
      );
    }
  }
  final PhKind kind;
  final double concentration, dilution;
  static const kw = 1e-14;
  static const example = 'pH: strong acid, c=0.001 mol/L, dilution=10';
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*ph\s*:', caseSensitive: false).hasMatch(text);
  factory PhStudy.parse(String text) {
    const n = r'(\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|\.\d+(?:[eE][+-]?\d+)?)';
    final m = RegExp(
      r'^\s*[pP][hH]\s*:\s*[Ss]trong\s+([Aa]cid|[Bb]ase)\s*,\s*c\s*=\s*' +
          n +
          r'\s*mol/L\s*,\s*dilution\s*=\s*' +
          n +
          r'\s*$',
    ).firstMatch(text);
    if (text.length > 512 || m == null)
      throw const FormatException(
        'Use: pH: strong acid, c=0.001 mol/L, dilution=10 (or strong base).',
      );
    return PhStudy(
      kind: m[1]!.toLowerCase() == 'acid' ? PhKind.acid : PhKind.base,
      concentration: double.parse(m[2]!),
      dilution: double.parse(m[3]!),
    );
  }

  double get finalConcentration => concentration / dilution;
  static double _negativeLog10(double x) => -math.log(x) / math.ln10;
  ({double ph, double poh, double hydrogen, double hydroxide}) at(
    double factor,
  ) {
    if (!factor.isFinite || factor < 1 || factor > 1000)
      throw const FormatException('Choose factor 1–1000.');
    final c = concentration / factor;
    // Solve x - Kw/x = c for the dominant ion, then use Kw/x for the
    // minority ion. Avoid subtracting nearly equal floating-point values.
    final dominant = (c + math.sqrt(c * c + 4 * kw)) / 2;
    final minor = kw / dominant;
    final h = kind == PhKind.acid ? dominant : minor;
    final oh = kind == PhKind.base ? dominant : minor;
    return (
      ph: _negativeLog10(h),
      poh: _negativeLog10(oh),
      hydrogen: h,
      hydroxide: oh,
    );
  }
}
