import 'dart:math' as math;

/// Two ideal, co-propagating sine waves with a common wavelength and frequency.
/// All displacements are in cm; position is in m and elapsed time is in s.
class WaveSuperposition {
  WaveSuperposition({
    required this.amplitudeA,
    required this.amplitudeB,
    required this.wavelength,
    required this.frequency,
    required this.phaseDegrees,
  }) {
    if (!validAmplitude(amplitudeA) ||
        !validAmplitude(amplitudeB) ||
        !valid(wavelength, .1, 20) ||
        !valid(frequency, .1, 5) ||
        !valid(phaseDegrees, 0, 360)) {
      throw const FormatException(
        'Use amplitudes 0 or 0.000001–10 cm, wavelength 0.1–20 m, frequency 0.1–5 Hz and phase 0–360 degrees.',
      );
    }
  }
  final double amplitudeA, amplitudeB, wavelength, frequency, phaseDegrees;
  static const example =
      'Waves: A1=2 cm, A2=2 cm, wavelength=1 m, f=1 Hz, phase=180 deg';
  static const inPhaseExample =
      'Waves: A1=2 cm, A2=2 cm, wavelength=1 m, f=1 Hz, phase=0 deg';
  static bool valid(double value, double min, double max) =>
      value.isFinite && value >= min && value <= max;
  static bool validAmplitude(double value) =>
      value == 0 || valid(value, .000001, 10);
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*waves\s*:', caseSensitive: false).hasMatch(text);
  factory WaveSuperposition.parse(String text) {
    if (text.length > 512) {
      throw const FormatException(
        'Choose one wave problem under 512 characters.',
      );
    }
    const n = r'([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)';
    final m = RegExp(
      r'^\s*[Ww][Aa][Vv][Ee][Ss]\s*:\s*A[1₁]\s*=\s*' +
          n +
          r'\s*cm\s*,\s*A[2₂]\s*=\s*' +
          n +
          r'\s*cm\s*,\s*(?:wavelength|λ)\s*=\s*' +
          n +
          r'\s*m\s*,\s*f\s*=\s*' +
          n +
          r'\s*Hz\s*,\s*phase\s*=\s*' +
          n +
          r'\s*(?:deg|°)\s*$',
    ).firstMatch(text.replaceAll('−', '-'));
    if (m == null) {
      throw const FormatException(
        'Use: Waves: A1=2 cm, A2=2 cm, wavelength=1 m, f=1 Hz, phase=180 deg.',
      );
    }
    double number(int i) {
      final token = m[i]!, value = double.parse(token);
      if (value == 0 &&
          RegExp(r'[1-9]').hasMatch(token.split(RegExp('[eE]')).first)) {
        throw const FormatException(
          'A nonzero value is too small to represent.',
        );
      }
      return value;
    }

    return WaveSuperposition(
      amplitudeA: number(1),
      amplitudeB: number(2),
      wavelength: number(3),
      frequency: number(4),
      phaseDegrees: number(5),
    );
  }
  double get period => 1 / frequency;
  double get speed => wavelength * frequency;
  double get span => 2 * wavelength;
  // Canonical cardinal angles avoid spurious residuals at exact cancellation.
  static ({double sine, double cosine}) _trig(double degrees) {
    final d = degrees % 360;
    return switch (d) {
      0 => (sine: 0.0, cosine: 1.0),
      90 => (sine: 1.0, cosine: 0.0),
      180 => (sine: 0.0, cosine: -1.0),
      270 => (sine: -1.0, cosine: 0.0),
      _ => (
        sine: math.sin(d * math.pi / 180),
        cosine: math.cos(d * math.pi / 180),
      ),
    };
  }

  double get resultantAmplitude {
    final p = _trig(phaseDegrees);
    final real = amplitudeA + amplitudeB * p.cosine;
    final imaginary = amplitudeB * p.sine;
    return math.sqrt(real * real + imaginary * imaginary);
  }

  String get interference {
    if (amplitudeA == 0 || amplitudeB == 0) return 'No two-wave interference';
    if (phaseDegrees == 0 || phaseDegrees == 360)
      return 'Constructive (in phase)';
    if (phaseDegrees == 180)
      return amplitudeA == amplitudeB
          ? 'Complete cancellation'
          : 'Destructive (unequal amplitudes)';
    return 'Partial interference';
  }

  ({double x, double time, double a, double b, double sum}) atFractions(
    double positionFraction,
    double timeFraction,
  ) {
    if (!valid(positionFraction, 0, 1) || !valid(timeFraction, 0, 1)) {
      throw const FormatException(
        'Choose position and time fractions from 0 to 1.',
      );
    }
    final theta = _trig(360 * (2 * positionFraction - timeFraction));
    final phase = _trig(phaseDegrees);
    final a = amplitudeA * theta.sine;
    final b =
        amplitudeB * (theta.sine * phase.cosine + theta.cosine * phase.sine);
    return (
      x: span * positionFraction,
      time: period * timeFraction,
      a: a,
      b: b,
      sum: a + b,
    );
  }
}
