import 'bangla_numerals.dart';
import 'vector_span_study.dart';
import 'vector_study.dart';

/// The exact typed decimal is independent of binary64 rounding. Bounds on
/// length and exponent are checked before constructing powers of ten.
SpanFraction parseExactControlCoefficient(String raw, {bool legacy = false}) {
  final token = normalizeBanglaNumerals(raw).trim().replaceAll('−', '-');
  final fraction = RegExp(r'^([+\-]?\d{1,128})(?:/(\d{1,128}))?$')
      .firstMatch(token);
  if (fraction != null) {
    return SpanFraction(
      BigInt.parse(fraction[1]!),
      BigInt.parse(fraction[2] ?? '1'),
    );
  }
  if (legacy) return SpanFraction.decimal(VectorStudy.parseComponent(token));
  // Preserve the decimal route's original magnitude and input length limits.
  if (token.length > VectorStudy.maxComponentTokenLength) {
    throw const FormatException('Decimal coefficient is too long.');
  }
  final m = RegExp(
    r'^([+\-]?)(?:(\d+)(?:\.(\d*))?|\.(\d+))(?:[eE]([+\-]?\d+))?$',
  ).firstMatch(token);
  if (m == null)
    throw const FormatException('Use a finite decimal, integer or fraction.');
  final tail = m[3] ?? m[4] ?? '';
  final digits = BigInt.parse((m[2] ?? '0') + tail);
  final exponent = int.tryParse(m[5] ?? '0');
  if (exponent == null || exponent < -128 || exponent > 128) {
    // A written zero remains zero, even with a very large exponent.
    if (digits == BigInt.zero && double.tryParse(token) == 0)
      return SpanFraction.zero;
    throw const FormatException('Decimal exponent exceeds the bounded lesson.');
  }
  final places = tail.length - exponent;
  final ten = BigInt.from(10);
  final signed = m[1] == '-' ? -digits : digits;
  final result = places < 0
      ? SpanFraction(signed * ten.pow(-places), BigInt.one)
      : SpanFraction(signed, ten.pow(places));
  if (!result.isZero &&
      (result.n.abs() * ten.pow(9) < result.d ||
          result.n.abs() > result.d * ten.pow(6))) {
    throw const FormatException(
      'Nonzero decimal coefficients must be in magnitude 1e-9 to 1e6. Use exact fractions for other bounded values.',
    );
  }
  return result;
}
