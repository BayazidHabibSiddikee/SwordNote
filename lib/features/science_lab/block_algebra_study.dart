import 'matrix_study.dart';
import 'transfer_response_study.dart';
import 'vector_span_study.dart';
import 'vector_study.dart';

enum BlockConnection {
  series('Series', 'G · H'),
  parallel('Parallel sum', 'G + H'),
  negative('Negative feedback', 'G / (1 + GH)'),
  positive('Positive feedback', 'G / (1 − GH)');

  const BlockConnection(this.label, this.formula);
  final String label, formula;
  bool get feedback => this == negative || this == positive;
}

/// Small exact rational polynomial, descending powers. Long division and
/// Euclidean GCD retain exact canonical decimal coefficients, not a
/// numerical root cancellation tolerance.
class BlockPolynomial {
  factory BlockPolynomial(Iterable<SpanFraction> input) =>
      BlockPolynomial._bounded(input, 8);

  /// Extended bound for internal products such as magnitude derivatives.
  factory BlockPolynomial.extended(Iterable<SpanFraction> input) =>
      BlockPolynomial._bounded(input, 16);
  factory BlockPolynomial._bounded(Iterable<SpanFraction> input, int limit) {
    final values = input.toList();
    if (values.isEmpty || values.length > limit + 1)
      throw const FormatException(
        'Polynomial order exceeds the bounded worksheet.',
      );
    var start = 0;
    while (start < values.length - 1 && values[start].isZero) {
      start++;
    }
    return BlockPolynomial._(List.unmodifiable(values.skip(start)), limit);
  }
  const BlockPolynomial._(this.coefficients, this._limit);
  final int _limit;
  BlockPolynomial withCoefficients(Iterable<SpanFraction> values) =>
      BlockPolynomial._bounded(values, _limit);
  int _combinedLimit(BlockPolynomial other) =>
      _limit > other._limit ? _limit : other._limit;
  final List<SpanFraction> coefficients;
  static final zero = BlockPolynomial([SpanFraction.zero]);
  static final one = BlockPolynomial([SpanFraction.one]);
  bool get isZero => coefficients.length == 1 && coefficients.single.isZero;
  int get degree => coefficients.length - 1;
  SpanFraction get lead => coefficients.first;
  String get text => polynomial(coefficients);
  String get literal => '[${coefficients.join(', ')}]';
  SpanFraction at(SpanFraction x) {
    var value = SpanFraction.zero;
    for (final c in coefficients) {
      value = value * x + c;
    }
    return value;
  }

  BlockPolynomial scale(SpanFraction k) =>
      withCoefficients(coefficients.map((v) => v * k));
  BlockPolynomial get monic => isZero ? this : scale(SpanFraction.one / lead);
  BlockPolynomial operator +(BlockPolynomial b) {
    final n = coefficients.length > b.coefficients.length
        ? coefficients.length
        : b.coefficients.length;
    SpanFraction get(List<SpanFraction> a, int i) =>
        i < n - a.length ? SpanFraction.zero : a[i - (n - a.length)];
    return BlockPolynomial._bounded(
      List.generate(n, (i) => get(coefficients, i) + get(b.coefficients, i)),
      _combinedLimit(b),
    );
  }

  BlockPolynomial operator -(BlockPolynomial b) =>
      this + b.scale(SpanFraction.zero - SpanFraction.one);
  BlockPolynomial operator *(BlockPolynomial b) {
    if (isZero || b.isZero) return zero;
    final limit = _combinedLimit(b);
    if (degree + b.degree > limit)
      throw const FormatException(
        'Combined polynomial order exceeds the bounded worksheet.',
      );
    final c = List.filled(degree + b.degree + 1, SpanFraction.zero);
    for (var i = 0; i < coefficients.length; i++) {
      for (var j = 0; j < b.coefficients.length; j++) {
        c[i + j] = c[i + j] + coefficients[i] * b.coefficients[j];
      }
    }
    return BlockPolynomial._bounded(c, limit);
  }

  ({BlockPolynomial quotient, BlockPolynomial remainder}) divide(
    BlockPolynomial b,
  ) {
    if (b.isZero)
      throw const FormatException('Polynomial denominator cannot be zero.');
    if (isZero || degree < b.degree) return (quotient: zero, remainder: this);
    final q = List.filled(degree - b.degree + 1, SpanFraction.zero);
    var rem = this;
    while (!rem.isZero && rem.degree >= b.degree) {
      final before = rem.degree,
          shift = rem.degree - b.degree,
          k = rem.lead / b.lead;
      q[q.length - 1 - shift] = k;
      final next =
          rem -
          b *
              BlockPolynomial._bounded([
                k,
                ...List.filled(shift, SpanFraction.zero),
              ], _combinedLimit(b));
      if (!next.isZero && next.degree >= before)
        throw const FormatException('Exact polynomial reduction failed.');
      rem = next;
    }
    return (
      quotient: BlockPolynomial._bounded(q, _combinedLimit(b)),
      remainder: rem,
    );
  }

  BlockPolynomial exactDivide(BlockPolynomial b) {
    final r = divide(b);
    if (!r.remainder.isZero)
      throw const FormatException('Common factor verification failed.');
    return r.quotient;
  }

  static BlockPolynomial gcd(BlockPolynomial a, BlockPolynomial b) {
    var x = a, y = b;
    while (!y.isZero) {
      final r = x.divide(y).remainder;
      x = y;
      y = r;
    }
    return x.monic;
  }
}

class BlockTransfer {
  BlockTransfer({
    required Iterable<double> numerator,
    required Iterable<double> denominator,
  }) : numerator = List.unmodifiable(numerator),
       denominator = List.unmodifiable(denominator) {
    if (this.numerator.isEmpty ||
        this.denominator.isEmpty ||
        this.numerator.length > 5 ||
        this.denominator.length > 5 ||
        this.denominator.first == 0 ||
        [
          ...this.numerator,
          ...this.denominator,
        ].any((v) => !StudyVector.validComponent(v)) ||
        n.degree > d.degree) {
      throw const FormatException(
        'Use finite proper blocks of order 0–4, with nonzero leading denominator coefficient.',
      );
    }
  }
  final List<double> numerator, denominator;
  late final n = BlockPolynomial(numerator.map(SpanFraction.decimal));
  late final d = BlockPolynomial(denominator.map(SpanFraction.decimal));
  String get literal => '[${numerator.join(',')}] / [${denominator.join(',')}]';
  String get text => '(${n.text}) / (${d.text})';
  SpanFraction? at(SpanFraction s) {
    final den = d.at(s);
    return den.isZero ? null : n.at(s) / den;
  }

  static BlockTransfer parse(String text) {
    final m = RegExp(r'^\s*(\[[^\[\]]+\])\s*/\s*(\[[^\[\]]+\])\s*$')
        .firstMatch(text);
    if (m == null)
      throw const FormatException(
        'Write each transfer as [numerator coefficients] / [denominator coefficients].',
      );
    List<double> vector(int i) =>
        StudyMatrix.parseVector(m[i]!).rows.map((r) => r.single).toList();
    return BlockTransfer(numerator: vector(1), denominator: vector(2));
  }
}

class BlockAlgebraStudy {
  BlockAlgebraStudy({
    required this.connection,
    required this.g,
    required this.h,
    required this.probe,
  }) {
    if (!StudyVector.validComponent(probe))
      throw const FormatException('Use a bounded finite real probe s.');
    rawDenominator;
    if (rawDenominator.isZero)
      throw const FormatException(
        'Feedback algebra is undefined: characteristic denominator is identically zero.',
      );
    // With proper blocks, a leading cancellation in feedback denominator
    // means the direct-feedthrough algebraic loop is singular. Do not
    // silently convert an ill-posed loop into a lower-order transfer.
    if (connection.feedback && rawDenominator.degree < productDen.degree)
      throw const FormatException(
        'Feedback is ill-posed: direct-feedthrough algebraic loop is singular (1 ± G∞H∞ = 0).',
      );
    if (rawNumerator.degree > rawDenominator.degree && !rawNumerator.isZero)
      throw const FormatException('Result is improper.');
    final direct = directAt, reduced = reducedAt;
    if (direct != null && (reduced == null || direct != reduced))
      throw const FormatException('Exact probe verification failed.');
  }
  final BlockConnection connection;
  final BlockTransfer g, h;
  final double probe;
  static const maxSourceLength = 2048;
  static const seriesExample =
      'Block: series [1] / [1,1]; [2] / [1,2]; probe=1';
  static const parallelExample =
      'Block: parallel [1] / [1,1]; [1] / [1,2]; probe=1';
  static const negativeExample =
      'Block: negative [2] / [1,1]; [1] / [1,2]; probe=1';
  static const positiveExample =
      'Block: positive [2] / [1,1]; [1] / [1]; probe=0';
  static const cancelExample =
      'Block: series [1,-1] / [1,1,-2]; [1] / [1]; probe=1';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*block\s*:', caseSensitive: false).hasMatch(s);
  static BlockAlgebraStudy parse(String text) {
    if (!looksLikeRequest(text) || text.length > maxSourceLength)
      throw const FormatException(
        'Use Block: series [1] / [1,1]; [2] / [1,2]; probe=1.',
      );
    final m = RegExp(
      r'^\s*block\s*:\s*(series|parallel|negative|positive)\s+([^;]+);\s*([^;]+);\s*probe\s*=\s*([^;]+)\s*$',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(text);
    if (m == null)
      throw const FormatException(
        'Specify series, parallel, negative or positive, two bracketed transfers, and probe=real s.',
      );
    return BlockAlgebraStudy(
      connection: BlockConnection.values.byName(m[1]!.toLowerCase()),
      g: BlockTransfer.parse(m[2]!),
      h: BlockTransfer.parse(m[3]!),
      probe: VectorStudy.parseComponent(m[4]!),
    );
  }

  String get request =>
      'Block: ${connection.name} ${g.literal}; ${h.literal}; probe=$probe';
  late final productDen = g.d * h.d;
  late final productNum = g.n * h.n;
  late final crossG = g.n * h.d;
  late final crossH = h.n * g.d;
  late final BlockPolynomial rawNumerator = switch (connection) {
    BlockConnection.series => productNum,
    BlockConnection.parallel => crossG + crossH,
    _ => crossG,
  };
  late final BlockPolynomial rawDenominator = switch (connection) {
    BlockConnection.series || BlockConnection.parallel => productDen,
    BlockConnection.negative => productDen + productNum,
    BlockConnection.positive => productDen - productNum,
  };
  late final common = BlockPolynomial.gcd(rawNumerator, rawDenominator);
  late final _reducedD = rawDenominator.exactDivide(common);
  late final _reducedN = rawNumerator.exactDivide(common);
  late final reducedDenominator = _reducedD.monic;
  late final reducedNumerator = _reducedN.scale(
    SpanFraction.one / _reducedD.lead,
  );
  bool get canceled => common.degree > 0;
  String get rawTransfer => '(${rawNumerator.text}) / (${rawDenominator.text})';
  String get reducedTransfer =>
      '(${reducedNumerator.text}) / (${reducedDenominator.text})';
  String get summary =>
      '${connection.label} · order ${rawDenominator.degree} → ${reducedDenominator.degree}';
  String get substitution => switch (connection) {
    BlockConnection.series => 'N_G N_H / (D_G D_H)',
    BlockConnection.parallel => '(N_G D_H + N_H D_G) / (D_G D_H)',
    BlockConnection.negative => 'N_G D_H / (D_G D_H + N_G N_H)',
    BlockConnection.positive => 'N_G D_H / (D_G D_H − N_G N_H)',
  };
  String get signalEquation => switch (connection) {
    BlockConnection.series => 'Y = H(GR)',
    BlockConnection.parallel => 'Y = GR + HR',
    BlockConnection.negative => 'E = R − HY; Y = GE',
    BlockConnection.positive => 'E = R + HY; Y = GE',
  };
  PoleAnalysis? get originalPoles => rawDenominator.degree <= 2
      ? PoleAnalysis(rawDenominator.coefficients)
      : null;
  PoleAnalysis? get externalPoles => reducedDenominator.degree <= 2
      ? PoleAnalysis(reducedDenominator.coefficients)
      : null;
  SpanFraction? get dcGain {
    final n = reducedDenominator.at(SpanFraction.zero);
    return n.isZero ? null : reducedNumerator.at(SpanFraction.zero) / n;
  }

  late final _s = SpanFraction.decimal(probe);
  SpanFraction? get gAt => g.at(_s);
  SpanFraction? get hAt => h.at(_s);
  SpanFraction? get directAt {
    final a = gAt, b = hAt;
    if (a == null || b == null) return null;
    return switch (connection) {
      BlockConnection.series => a * b,
      BlockConnection.parallel => a + b,
      BlockConnection.negative =>
        (SpanFraction.one + a * b).isZero
            ? null
            : a / (SpanFraction.one + a * b),
      BlockConnection.positive =>
        (SpanFraction.one - a * b).isZero
            ? null
            : a / (SpanFraction.one - a * b),
    };
  }

  SpanFraction? get reducedAt {
    final d = reducedDenominator.at(_s);
    return d.isZero ? null : reducedNumerator.at(_s) / d;
  }

  bool get probeVerified =>
      directAt == null || reducedAt == null ? false : directAt == reducedAt;

  /// Preserve the original denominator's modes. Hand off only when a
  /// *common* exact integer scaling produces a representable Stage 108
  /// strictly proper first/second-order model.
  TransferResponseStudy? get responseLesson {
    if (rawDenominator.degree < 1 ||
        rawDenominator.degree > 2 ||
        (!rawNumerator.isZero && rawNumerator.degree >= rawDenominator.degree))
      return null;
    final all = [...rawNumerator.coefficients, ...rawDenominator.coefficients];
    var lcm = BigInt.one;
    for (final f in all) {
      lcm = (lcm ~/ lcm.gcd(f.d)) * f.d;
    }
    final ints = all.map((v) => v.n * (lcm ~/ v.d)).toList();
    var gcd = BigInt.zero;
    for (final n in ints) {
      gcd = gcd.gcd(n.abs());
    }
    if (gcd == BigInt.zero) return null;
    final scaled = ints.map((v) => v ~/ gcd).toList();
    if (scaled.any((v) => v.abs() > BigInt.from(1000000))) return null;
    final values = scaled.map((v) => v.toDouble()).toList();
    return TransferResponseStudy(
      numerator: values.take(rawNumerator.coefficients.length),
      denominator: values.skip(rawNumerator.coefficients.length),
      input: TransferInput.step,
      amplitude: 1,
      initial: List.filled(rawDenominator.degree, 0),
      horizon: 5,
    );
  }
}
