import 'block_algebra_study.dart';
import 'exact_control_coefficient.dart';
import 'routh_stability_study.dart';
import 'transfer_response_study.dart' show polynomial;
import 'vector_span_study.dart';

final _zero = SpanFraction.zero, _one = SpanFraction.one;
final _minusOne = _zero - _one;
SpanFraction _abs(SpanFraction x) => SpanFraction(x.n.abs(), x.d);
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);
BlockPolynomial _factor(SpanFraction r) => BlockPolynomial([_one, _zero - r]);
BlockPolynomial _pow(BlockPolynomial p, int n) {
  var result = BlockPolynomial.one;
  for (var i = 0; i < n; i++) {
    result = result * p;
  }
  return result;
}

class SchurReductionRow {
  const SchurReductionRow(
    this.coefficients,
    this.lead,
    this.constant,
    this.passes,
  );
  final List<SpanFraction> coefficients;
  final SpanFraction lead, constant;
  final bool passes;
  int get degree => coefficients.length - 1;
}

class UnitCircleCounts {
  const UnitCircleCounts(
    this.inside,
    this.boundary,
    this.outside,
    this.minusOne,
    this.plusOne,
    this.zero,
  );
  final int inside, boundary, outside, minusOne, plusOne, zero;
  bool get strict => boundary == 0 && outside == 0;
  String get classification => outside > 0
      ? 'Outside-disk roots present'
      : boundary > 0
      ? 'Unit-circle roots present: not strict Schur'
      : 'Strict Schur: all roots inside the unit disk';
}

/// Real polynomial root-count lesson. The exact projective transform
/// P((1+s)/(1−s))*(1−s)^n maps the interior to the open left half-plane.
/// Remove z=−1 before mapping because that root maps to infinity.
class UnitCircleStudy {
  UnitCircleStudy(Iterable<SpanFraction> values)
    : coefficients = List.unmodifiable(values) {
    if (coefficients.isEmpty ||
        coefficients.length > 9 ||
        coefficients.first.isZero ||
        coefficients.any(
          (x) => x.n.abs().toString().length > 24 || x.d.toString().length > 24,
        )) {
      throw const FormatException(
        'Use degree 0–8, nonzero leading coefficient and at most 24 digits per exact fraction part.',
      );
    }
    counts;
    rows;
    if (counts.strict != rows.every((r) => r.passes))
      throw const FormatException(
        'Independent exact Schur and transformed root-count results disagree.',
      );
  }
  final List<SpanFraction> coefficients;
  int get degree => coefficients.length - 1;
  static const maxSourceLength = 4096;
  static const stableExample = 'Schur: [1,-3/4,1/8]';
  static const outsideExample = 'Schur: [1,-5/2,1]';
  static const conjugateExample = 'Schur: [1,0,1]';
  static const repeatedExample = 'Schur: [1,1,-1,-1]';
  static const mixedExample = 'Schur: [1,-1/2,-1,1/2]';
  static const zeroExample = 'Schur: [1,-1/2,0,0]';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*schur\s*:', caseSensitive: false).hasMatch(s);
  static UnitCircleStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*schur\s*:\s*\[([^\[\]]+)\]\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Schur: [1,-3/4,1/8] with descending powers of z.',
      );
    return UnitCircleStudy(m[1]!.split(',').map(parseExactControlCoefficient));
  }

  String get request => 'Schur: [${coefficients.join(",")}]';
  String get expression => 'P(z) = ${polynomial(coefficients, variable: "z")}';
  String get summary => 'Degree $degree · unit-circle roots';
  late final original = BlockPolynomial(coefficients);
  static ({BlockPolynomial residual, int count}) _strip(
    BlockPolynomial p,
    SpanFraction root,
  ) {
    var n = 0;
    while (p.degree > 0 && p.at(root).isZero) {
      p = p.exactDivide(_factor(root));
      n++;
    }
    return (residual: p, count: n);
  }

  late final negative = _strip(original, _minusOne);
  late final mapped = () {
    final p = negative.residual, n = p.degree;
    final plus = BlockPolynomial([_one, _one]),
        minus = BlockPolynomial([_minusOne, _one]);
    var transformed = BlockPolynomial.zero;
    for (var i = 0; i <= n; i++) {
      transformed =
          transformed +
          (_pow(plus, n - i) * _pow(minus, i)).scale(p.coefficients[i]);
    }
    if (transformed.degree != n || transformed.isZero)
      throw const FormatException('Projective polynomial degree check failed.');
    final atOne = transformed.at(_one),
        expected = p.lead * SpanFraction(BigInt.two.pow(n), BigInt.one);
    if (atOne != expected)
      throw const FormatException('Projective map verification failed.');
    return transformed;
  }();
  late final RouthStabilityStudy? routh = mapped.degree == 0
      ? null
      : RouthStabilityStudy.fromPolynomial(mapped);
  late final counts = () {
    final a = routh?.analysis;
    final c = UnitCircleCounts(
      a?.left ?? 0,
      (a?.axis ?? 0) + negative.count,
      a?.right ?? 0,
      negative.count,
      _strip(original, _one).count,
      _strip(original, _zero).count,
    );
    if (c.inside + c.boundary + c.outside != degree ||
        c.minusOne + c.plusOne > c.boundary ||
        c.zero > c.inside)
      throw const FormatException('Root-count consistency failed.');
    return c;
  }();

  /// Strict real Schur recursion. Equality fails the strict test but does
  /// not itself tell us whether roots are on or outside the circle.
  late final rows = () {
    var p = original.monic;
    final result = <SchurReductionRow>[];
    while (p.degree > 0) {
      final lead = p.lead,
          last = p.coefficients.last,
          ok = _cmp(_abs(last), _abs(lead)) < 0;
      result.add(SchurReductionRow(p.coefficients, lead, last, ok));
      if (!ok) break;
      final c = p.coefficients;
      final next = List.generate(
        p.degree + 1,
        (i) => lead * c[i] - last * c[c.length - 1 - i],
      );
      if (!next.last.isZero || next.first.isZero)
        throw const FormatException('Schur reduction consistency failed.');
      p = BlockPolynomial(next.take(next.length - 1)).monic;
    }
    return List<SchurReductionRow>.unmodifiable(result);
  }();
}
