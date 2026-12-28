import 'dart:math' as math;

import 'block_algebra_study.dart';
import 'exact_control_coefficient.dart';
import 'vector_span_study.dart';

class ComplexFraction {
  const ComplexFraction(this.real, this.imaginary);
  final SpanFraction real, imaginary;
  bool get isZero => real.isZero && imaginary.isZero;
  SpanFraction get normSquared => real * real + imaginary * imaginary;
  ComplexFraction divide(ComplexFraction b) {
    final norm = b.normSquared;
    return ComplexFraction(
      (real * b.real + imaginary * b.imaginary) / norm,
      (imaginary * b.real - real * b.imaginary) / norm,
    );
  }

  static double _logInteger(BigInt n) {
    final shift = math.max(0, n.bitLength - 52);
    return math.log((n >> shift).toDouble()) + shift * math.ln2;
  }

  static double logAbs(SpanFraction f) => f.isZero
      ? double.negativeInfinity
      : _logInteger(f.n.abs()) - _logInteger(f.d);
  double get magnitude => isZero ? 0 : math.exp(logMagnitude);
  double get logMagnitude {
    final a = logAbs(real), b = logAbs(imaginary), largest = math.max(a, b);
    if (largest == double.negativeInfinity) return largest;
    return largest +
        .5 *
            math.log(math.exp(2 * (a - largest)) + math.exp(2 * (b - largest)));
  }

  double get decibels => 20 * logMagnitude / math.ln10;
  double? get phaseDegrees {
    if (isZero) return null;
    final a = logAbs(real), b = logAbs(imaginary), largest = math.max(a, b);
    return math.atan2(
          imaginary.n.sign * math.exp(b - largest),
          real.n.sign * math.exp(a - largest),
        ) *
        180 /
        math.pi;
  }
}

ComplexFraction polynomialAtJw(BlockPolynomial p, SpanFraction w) {
  var real = SpanFraction.zero, imaginary = SpanFraction.zero;
  for (final c in p.coefficients) {
    final next = c - imaginary * w;
    imaginary = real * w;
    real = next;
  }
  return ComplexFraction(real, imaginary);
}

/// Exact positive-frequency zeros: gcd of the real and imaginary
/// polynomials in t=ω². A square-free Sturm sequence counts roots
/// between samples, including repeated zeros and poles.
class FrequencyBreaks {
  FrequencyBreaks(BlockPolynomial p) {
    if (p.isZero) {
      everywhere = true;
      return;
    }
    final even = List.filled(p.degree ~/ 2 + 1, SpanFraction.zero);
    final odd = List.filled(
      math.max(1, (p.degree + 1) ~/ 2),
      SpanFraction.zero,
    );
    for (var i = 0; i < p.coefficients.length; i++) {
      final k = p.degree - i, half = k ~/ 2;
      final c = half.isEven
          ? p.coefficients[i]
          : SpanFraction.zero - p.coefficients[i];
      final target = k.isEven ? even : odd;
      target[target.length - 1 - half] = c;
    }
    final common = BlockPolynomial.gcd(
      BlockPolynomial(even),
      BlockPolynomial(odd),
    );
    if (common.degree == 0) return;
    final squareFree = common.exactDivide(
      BlockPolynomial.gcd(common, _derivative(common)),
    );
    _sequence.add(squareFree);
    _sequence.add(_derivative(squareFree));
    while (!_sequence.last.isZero) {
      final remainder = _sequence[_sequence.length - 2]
          .divide(_sequence.last)
          .remainder;
      if (remainder.isZero) break;
      final next = remainder.scale(SpanFraction.zero - SpanFraction.one);
      final lead = next.lead;
      _sequence.add(next.scale(SpanFraction(lead.d, lead.n.abs())));
    }
  }
  bool everywhere = false;
  final _sequence = <BlockPolynomial>[];
  static BlockPolynomial _derivative(BlockPolynomial p) => p.degree == 0
      ? BlockPolynomial.zero
      : BlockPolynomial(
          List.generate(
            p.degree,
            (i) =>
                p.coefficients[i] *
                SpanFraction(BigInt.from(p.degree - i), BigInt.one),
          ),
        );
  int _variation(SpanFraction x) {
    var count = 0, last = 0;
    for (final p in _sequence) {
      final sign = p.at(x).n.sign;
      if (sign == 0) continue;
      if (last != 0 && sign != last) count++;
      last = sign;
    }
    return count;
  }

  bool intersects(SpanFraction a, SpanFraction b) {
    if (everywhere) return true;
    if (_sequence.isEmpty) return false;
    final left = a * a, right = b * b;
    return _sequence.first.at(left).isZero ||
        _sequence.first.at(right).isZero ||
        _variation(left) > _variation(right);
  }
}

class FrequencyPoint {
  const FrequencyPoint({
    required this.omega,
    required this.frequency,
    required this.poleBreakBefore,
    required this.response,
    required this.originalDefined,
    required this.breakBefore,
    this.unwrappedPhase,
  });
  final double omega;
  final SpanFraction frequency;
  final bool poleBreakBefore;
  final ComplexFraction? response;
  final bool originalDefined, breakBefore;
  final double? unwrappedPhase;
}

class FrequencyResponseStudy {
  FrequencyResponseStudy({
    required this.numerator,
    required this.denominator,
    required this.minimum,
    required this.maximum,
    required this.probe,
  }) {
    if (denominator.isZero ||
        numerator.degree > 8 ||
        denominator.degree > 8 ||
        (!numerator.isZero && numerator.degree > denominator.degree) ||
        [
          ...numerator.coefficients,
          ...denominator.coefficients,
          minimum,
          maximum,
          probe,
        ].any(
          (v) =>
              v.n.abs().toString().length > 128 || v.d.toString().length > 128,
        )) {
      throw const FormatException(
        'Use proper rational transfer coefficients of order 0–8, with bounded exact values.',
      );
    }
    if (_compare(minimum, SpanFraction(BigInt.one, BigInt.from(1000000))) < 0 ||
        _compare(maximum, SpanFraction(BigInt.from(1000000), BigInt.one)) > 0 ||
        _compare(
              maximum,
              minimum *
                  SpanFraction(BigInt.from(1000001), BigInt.from(1000000)),
            ) <
            0 ||
        _compare(probe, SpanFraction.zero) < 0 ||
        _compare(probe, SpanFraction(BigInt.from(1000000), BigInt.one)) > 0 ||
        math.log(number(maximum)) <= math.log(number(minimum))) {
      throw const FormatException(
        'Use 1e-6 ≤ min < max ≤ 1e6 rad/s, a range ratio of at least 1.000001, and 0 ≤ probe ≤ 1e6.',
      );
    }
    common;
    reducedNumerator;
    reducedDenominator;
    at(probe);
  }
  final BlockPolynomial numerator, denominator;
  final SpanFraction minimum, maximum, probe;
  static const maxSourceLength = 6000;
  static const rcExample = 'Bode: [1] / [0.1,1]; min=0.1; max=1000; probe=10';
  static const integratorExample =
      'Bode: [1] / [1,0]; min=0.01; max=100; probe=1';
  static const allPassExample =
      'Bode: [-1,1] / [1,1]; min=0.01; max=100; probe=1';
  static const poleExample = 'Bode: [1] / [1,0,2]; min=0.1; max=10; probe=1';
  static const cancelExample =
      'Bode: [1,0,1] / [1,0,1]; min=0.01; max=100; probe=1';
  static bool looksLikeRequest(String s) => RegExp(
    r'^\s*(?:bode|nyquist(?:\s+criterion)?|resonance|margins)\s*:',
    caseSensitive: false,
  ).hasMatch(s);
  static bool isMarginRequest(String s) =>
      RegExp(r'^\s*margins\s*:', caseSensitive: false).hasMatch(s);
  static bool isResonanceRequest(String s) =>
      RegExp(r'^\s*resonance\s*:', caseSensitive: false).hasMatch(s);
  static bool isCriterionRequest(String s) =>
      RegExp(r'^\s*nyquist\s+criterion\s*:', caseSensitive: false).hasMatch(s);
  static bool isNyquistRequest(String s) =>
      RegExp(r'^\s*nyquist\s*:', caseSensitive: false).hasMatch(s);
  static FrequencyResponseStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Bode request too long.');
    final m = RegExp(
      r'^\s*(?:bode|nyquist(?:\s+criterion)?|resonance|margins)\s*:\s*\[([^\[\]]+)\]\s*/\s*\[([^\[\]]+)\]\s*;\s*min\s*=\s*([^;]+);\s*max\s*=\s*([^;]+);\s*probe\s*=\s*([^;]+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Bode: [1] / [1,1]; min=0.01; max=100; probe=1.',
      );
    BlockPolynomial parsePoly(String raw, {bool denominator = false}) {
      final tokens = raw.split(',');
      if (tokens.length > 9)
        throw const FormatException('Use at most nine coefficients.');
      final cs = tokens.map(parseExactControlCoefficient).toList();
      if (denominator && cs.first.isZero)
        throw const FormatException(
          'Denominator leading coefficient must be nonzero.',
        );
      return BlockPolynomial(cs);
    }

    return FrequencyResponseStudy(
      numerator: parsePoly(m[1]!),
      denominator: parsePoly(m[2]!, denominator: true),
      minimum: parseExactControlCoefficient(m[3]!),
      maximum: parseExactControlCoefficient(m[4]!),
      probe: parseExactControlCoefficient(m[5]!),
    );
  }

  static int _compare(SpanFraction a, SpanFraction b) =>
      (a.n * b.d).compareTo(b.n * a.d);
  static double number(SpanFraction v) =>
      v.n.sign * math.exp(ComplexFraction.logAbs(v));
  String get request =>
      'Bode: [${numerator.coefficients.join(",")}] / [${denominator.coefficients.join(",")}]; min=$minimum; max=$maximum; probe=$probe';
  String get summary => 'Order ${denominator.degree} · Bode frequency response';
  late final common = BlockPolynomial.gcd(numerator, denominator);
  late final reducedNumerator = numerator.exactDivide(common);
  late final reducedDenominator = denominator.exactDivide(common);
  bool get canceled => common.degree > 0;
  ComplexFraction? at(SpanFraction w) {
    final d = polynomialAtJw(reducedDenominator, w);
    return d.isZero ? null : polynomialAtJw(reducedNumerator, w).divide(d);
  }

  bool originalDefinedAt(SpanFraction w) =>
      !polynomialAtJw(denominator, w).isZero;
  late final _poles = FrequencyBreaks(reducedDenominator);
  late final _zeros = FrequencyBreaks(reducedNumerator);
  late final samples = _sample();
  List<FrequencyPoint> _sample() {
    final result = <FrequencyPoint>[];
    SpanFraction? prior;
    double? previousPhase;
    final lo = math.log(number(minimum)), hi = math.log(number(maximum));
    for (var i = 0; i <= 120; i++) {
      final w = i == 0
          ? minimum
          : i == 120
          ? maximum
          : SpanFraction.decimal(math.exp(lo + (hi - lo) * i / 120));
      final response = at(w);
      final poleBreak = prior != null && _poles.intersects(prior, w);
      final broken =
          poleBreak ||
          (prior != null &&
              !reducedNumerator.isZero &&
              _zeros.intersects(prior, w));
      var phase = response?.phaseDegrees;
      if (broken || phase == null) previousPhase = null;
      if (phase != null && previousPhase != null) {
        var adjusted = phase;
        while (adjusted - previousPhase > 180) adjusted -= 360;
        while (adjusted - previousPhase < -180) adjusted += 360;
        phase = adjusted;
      }
      result.add(
        FrequencyPoint(
          omega: number(w),
          frequency: w,
          poleBreakBefore: poleBreak,
          response: response,
          originalDefined: originalDefinedAt(w),
          breakBefore: broken,
          unwrappedPhase: phase,
        ),
      );
      previousPhase = phase;
      prior = w;
    }
    return List.unmodifiable(result);
  }
}
