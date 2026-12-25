import 'block_algebra_study.dart';
import 'transfer_response_study.dart' show polynomial;
import 'vector_span_study.dart';
import 'vector_study.dart';
import 'bangla_numerals.dart';

/// Polynomial in a positive infinitesimal ε, ascending powers. This is
/// private exact algebra, not a tiny floating-point replacement.
class _EPoly {
  factory _EPoly(Iterable<SpanFraction> values) {
    final c = values.toList();
    if (c.isEmpty || c.length > 129)
      throw const FormatException(
        'Symbolic epsilon degree exceeds classroom bounds.',
      );
    while (c.length > 1 && c.last.isZero) {
      c.removeLast();
    }
    return _EPoly._(List.unmodifiable(c));
  }
  const _EPoly._(this.c);
  final List<SpanFraction> c;
  int get degree => c.length - 1;
  bool get isZero => c.length == 1 && c.single.isZero;
  SpanFraction get lead => c.last;
  int get signNearZero => isZero ? 0 : c.firstWhere((v) => !v.isZero).n.sign;
  static final zero = _EPoly([SpanFraction.zero]),
      one = _EPoly([SpanFraction.one]);
  _EPoly scale(SpanFraction f) => _EPoly(c.map((x) => x * f));
  _EPoly operator +(_EPoly b) {
    final size = c.length > b.c.length ? c.length : b.c.length;
    return _EPoly(
      List.generate(
        size,
        (i) =>
            (i < c.length ? c[i] : SpanFraction.zero) +
            (i < b.c.length ? b.c[i] : SpanFraction.zero),
      ),
    );
  }

  _EPoly operator -(_EPoly b) =>
      this + b.scale(SpanFraction.zero - SpanFraction.one);
  _EPoly operator *(_EPoly b) {
    if (isZero || b.isZero) return zero;
    final result = List.filled(degree + b.degree + 1, SpanFraction.zero);
    if (result.length > 129)
      throw const FormatException(
        'Symbolic epsilon degree exceeds classroom bounds.',
      );
    for (var i = 0; i < c.length; i++)
      for (var j = 0; j < b.c.length; j++)
        result[i + j] = result[i + j] + c[i] * b.c[j];
    return _EPoly(result);
  }

  ({_EPoly q, _EPoly r}) divide(_EPoly b) {
    if (b.isZero) throw const FormatException('Symbolic zero denominator.');
    if (isZero || degree < b.degree) return (q: zero, r: this);
    final q = List.filled(degree - b.degree + 1, SpanFraction.zero);
    var r = this;
    while (!r.isZero && r.degree >= b.degree) {
      final old = r.degree, shift = r.degree - b.degree, f = r.lead / b.lead;
      q[shift] = f;
      r = r - b * _EPoly([...List.filled(shift, SpanFraction.zero), f]);
      if (!r.isZero && r.degree >= old)
        throw const FormatException(
          'Symbolic reduction did not decrease degree.',
        );
    }
    return (q: _EPoly(q), r: r);
  }

  _EPoly exactDivide(_EPoly b) {
    final pair = divide(b);
    if (!pair.r.isZero)
      throw const FormatException(
        'Symbolic common-factor verification failed.',
      );
    return pair.q;
  }

  _EPoly get monic => isZero ? this : scale(SpanFraction.one / lead);
  static _EPoly gcd(_EPoly a, _EPoly b) {
    var x = a, y = b;
    while (!y.isZero) {
      final r = x.divide(y).r;
      x = y;
      y = r;
    }
    return x.monic;
  }

  String get text => polynomial(c.reversed.toList(), variable: 'ε');
}

class _ERational {
  factory _ERational(_EPoly n, _EPoly d) {
    if (d.isZero) throw const FormatException('Symbolic zero divisor.');
    if (n.isZero) return zero;
    if (d.degree > 0 && n.degree > 0) {
      final g = _EPoly.gcd(n, d);
      n = n.exactDivide(g);
      d = d.exactDivide(g);
    }
    final k = SpanFraction.one / d.lead;
    return _ERational._(n.scale(k), d.scale(k));
  }
  const _ERational._(this.n, this.d);
  final _EPoly n, d;
  static final zero = _ERational._(_EPoly.zero, _EPoly.one);
  static final epsilon = _ERational._(
    _EPoly([SpanFraction.zero, SpanFraction.one]),
    _EPoly.one,
  );
  factory _ERational.constant(SpanFraction f) =>
      _ERational._(_EPoly([f]), _EPoly.one);
  bool get isZero => n.isZero;
  int get sign => n.signNearZero * d.signNearZero;
  _ERational operator -(_ERational b) => _ERational(n * b.d - b.n * d, d * b.d);
  _ERational operator *(_ERational b) => _ERational(n * b.n, d * b.d);
  _ERational operator /(_ERational b) => _ERational(n * b.d, d * b.n);
  String get text => d.degree == 0 ? n.text : '(${n.text})/(${d.text})';
}

class RouthRow {
  const RouthRow({
    required this.power,
    required this.cells,
    required this.firstSign,
    required this.explanation,
  });
  final int power, firstSign;
  final List<String> cells;
  final String explanation;
}

class RouthAnalysis {
  const RouthAnalysis({
    required this.rows,
    required this.right,
    required this.axis,
    required this.left,
    required this.origin,
    required this.zeroPivots,
    required this.zeroRows,
    required this.originalSignChanges,
    this.shiftLeftSigns,
    this.shiftRightSigns,
  });
  final List<RouthRow> rows;
  final int right,
      axis,
      left,
      origin,
      zeroPivots,
      zeroRows,
      originalSignChanges;
  final List<int>? shiftLeftSigns, shiftRightSigns;
  bool get strictHurwitz => right == 0 && axis == 0;
  String get classification => right > 0
      ? 'Unstable: right-half-plane roots'
      : axis > 0
      ? 'Boundary roots: not strictly Hurwitz'
      : 'Strictly Hurwitz: all roots in left half-plane';
}

class RouthStabilityStudy {
  RouthStabilityStudy(Iterable<SpanFraction> values)
    : coefficients = List.unmodifiable(values) {
    if (coefficients.length < 2 ||
        coefficients.length > 9 ||
        coefficients.first.isZero ||
        coefficients.any(
          (v) =>
              v.n.abs().toString().length > 128 || v.d.toString().length > 128,
        )) {
      throw const FormatException(
        'Use degree 1–8 with nonzero leading coefficient and bounded exact coefficients.',
      );
    }
  }
  final List<SpanFraction> coefficients;
  int get degree => coefficients.length - 1;
  static const maxSourceLength = 4096;
  static const stableExample = 'Routh: [1,6,11,6]';
  static const unstableExample = 'Routh: [1,2,-5,-6]';
  static const zeroPivotExample = 'Routh: [1,2,3,6,5]';
  static const zeroRowExample = 'Routh: [1,2,2,2,1]';
  static const originExample = 'Routh: [1,3,2,0,0]';
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*routh\s*:', caseSensitive: false).hasMatch(text);
  static RouthStabilityStudy parse(String input) {
    if (!looksLikeRequest(input) || input.length > maxSourceLength)
      throw const FormatException(
        'Use Routh: [1,6,11,6] in descending powers.',
      );
    final m = RegExp(
      r'^\s*routh\s*:\s*\[([^\[\]]+)\]\s*$',
      caseSensitive: false,
    ).firstMatch(input);
    if (m == null)
      throw const FormatException(
        'Write one complete bracketed coefficient list in descending powers.',
      );
    final parts = m[1]!.split(',');
    if (parts.length < 2 || parts.length > 9)
      throw const FormatException('Use degree 1–8.');
    return RouthStabilityStudy(
      parts.map((s) {
        final token = normalizeBanglaNumerals(s).trim().replaceAll('−', '-');
        final f = RegExp(r'^([+\-]?\d{1,128})(?:\/(\d{1,128}))?$')
            .firstMatch(token);
        if (f != null)
          return SpanFraction(BigInt.parse(f[1]!), BigInt.parse(f[2] ?? '1'));
        return SpanFraction.decimal(VectorStudy.parseComponent(token));
      }),
    );
  }

  factory RouthStabilityStudy.fromPolynomial(BlockPolynomial p) =>
      RouthStabilityStudy(p.coefficients);
  String get request => 'Routh: [${coefficients.join(',')}]';
  String get expression => 'P(s) = ${polynomial(coefficients)}';
  String get summary => 'Degree $degree · Routh–Hurwitz';
  late final analysis = _analyze();

  RouthAnalysis _analyze() {
    var origin = 0;
    while (origin < degree &&
        coefficients[coefficients.length - 1 - origin].isZero) {
      origin++;
    }
    final core = coefficients
        .take(coefficients.length - origin)
        .map((v) => v / coefficients.first)
        .toList();
    final table = _table(
      core.map(_ERational.constant).toList(),
      allowSpecial: true,
    );
    final changes = _changes(table.signs);
    int rhp = changes, axis = origin;
    List<int>? leftShift, rightShift;
    if (table.zeroPivots > 0 || table.zeroRows > 0) {
      // P(s+ε) shifts every root left; P(s−ε) shifts every root right.
      // For positive infinitesimal ε, strict RHP count of the former is
      // the original strict RHP count; difference counts axis roots.
      // No sampling epsilon value or approximate root solver is used.
      leftShift = _shiftSigns(core, 1);
      rightShift = _shiftSigns(core, -1);
      rhp = _changes(leftShift);
      axis += _changes(rightShift) - rhp;
    }
    final left = degree - rhp - axis;
    if (rhp < 0 || axis < 0 || left < 0)
      throw const FormatException('Root count verification failed.');
    return RouthAnalysis(
      rows: table.rows,
      right: rhp,
      axis: axis,
      left: left,
      origin: origin,
      zeroPivots: table.zeroPivots,
      zeroRows: table.zeroRows,
      originalSignChanges: changes,
      shiftLeftSigns: leftShift,
      shiftRightSigns: rightShift,
    );
  }

  static int _changes(List<int> signs) {
    var count = 0;
    for (var i = 1; i < signs.length; i++) {
      if (signs[i] != signs[i - 1]) count++;
    }
    return count;
  }

  static int _choose(int n, int k) {
    var result = 1;
    for (var i = 1; i <= k; i++) result = result * (n - i + 1) ~/ i;
    return result;
  }

  static List<_EPoly> _shift(List<SpanFraction> c, int direction) {
    final n = c.length - 1;
    return List.generate(c.length, (i) {
      final values = List.filled(i + 1, SpanFraction.zero);
      for (var j = 0; j <= i; j++) {
        final power = i - j,
            k = _choose(n - j, power) * (direction < 0 && power.isOdd ? -1 : 1);
        values[power] =
            values[power] + c[j] * SpanFraction(BigInt.from(k), BigInt.one);
      }
      return _EPoly(values);
    });
  }

  /// For the monic shifted polynomial the first Routh signs are
  /// sign(1), sign(Δ1), sign(Δ2/Δ1), ... . Compute all leading Hurwitz
  /// determinants with fraction-free Bareiss elimination over Q[ε].
  /// This avoids coefficient swell from reducing symbolic fractions.
  /// Leading minors are not identically zero: a sufficiently large
  /// real shift makes all roots strictly left or strictly right.
  static List<int> _shiftSigns(List<SpanFraction> core, int direction) {
    final shifted = _shift(core, direction), n = core.length - 1;
    final h = List.generate(
      n,
      (i) => List.generate(n, (j) {
        final k = 2 * j - i + 1;
        return k < 0 || k > n ? _EPoly.zero : shifted[k];
      }),
    );
    final signs = <int>[1];
    var previous = _EPoly.one;
    for (var k = 0; k < n; k++) {
      final pivot = h[k][k];
      if (pivot.isZero)
        throw const FormatException(
          'Unexpected identically zero shifted Hurwitz determinant.',
        );
      signs.add(pivot.signNearZero * previous.signNearZero);
      for (var i = k + 1; i < n; i++) {
        final below = h[i][k];
        for (var j = k + 1; j < n; j++) {
          h[i][j] = (h[i][j] * pivot - below * h[k][j]).exactDivide(previous);
        }
        h[i][k] = _EPoly.zero;
      }
      previous = pivot;
    }
    return List.unmodifiable(signs);
  }

  static ({List<RouthRow> rows, List<int> signs, int zeroRows, int zeroPivots})
  _table(List<_ERational> c, {required bool allowSpecial}) {
    final n = c.length - 1, width = (c.length + 1) ~/ 2;
    final values = List.generate(
      n + 1,
      (_) => List.filled(width, _ERational.zero),
    );
    for (var j = 0; j < width; j++) {
      if (2 * j < c.length) values[0][j] = c[2 * j];
      if (n >= 1 && 2 * j + 1 < c.length) values[1][j] = c[2 * j + 1];
    }
    final rows = <RouthRow>[], signs = <int>[];
    var zeroRows = 0, zeroPivots = 0;
    for (var i = 0; i <= n; i++) {
      var explanation = i == 0
          ? 'Even-indexed coefficients of the monic polynomial.'
          : i == 1
          ? 'Odd-indexed coefficients.'
          : 'Use (b₀aⱼ − a₀bⱼ)/b₀ from the two preceding rows.';
      if (values[i].every((v) => v.isZero)) {
        if (!allowSpecial || i == 0)
          throw const FormatException(
            'Unexpected identically zero symbolic shifted row.',
          );
        zeroRows++;
        final power = n - i + 1;
        final terms = <String>[];
        for (var j = 0; j < width; j++) {
          final exponent = power - 2 * j;
          final coefficient = values[i - 1][j];
          if (exponent >= 0 && !coefficient.isZero)
            terms.add('(${coefficient.text})s^$exponent');
          values[i][j] = exponent > 0
              ? coefficient *
                    _ERational.constant(
                      SpanFraction(BigInt.from(exponent), BigInt.one),
                    )
              : _ERational.zero;
        }
        explanation =
            'Entire zero row: form auxiliary A(s) = ${terms.join(" + ")} from s^$power row and replace the zero row with coefficients of A′(s).';
      }
      if (values[i][0].isZero) {
        if (!allowSpecial)
          throw const FormatException(
            'Unexpected identically zero symbolic shifted pivot.',
          );
        zeroPivots++;
        values[i][0] = _ERational.epsilon;
        explanation += ' First element is zero but row is nonzero: replace pivot with ε > 0 and take ε → 0⁺ after exact algebra.';
      }
      final sign = values[i][0].sign;
      if (sign == 0)
        throw const FormatException('Routh first-column sign unresolved.');
      signs.add(sign);
      rows.add(
        RouthRow(
          power: n - i,
          cells: List.unmodifiable(values[i].map((v) => v.text)),
          firstSign: sign,
          explanation: explanation,
        ),
      );
      if (i >= 1 && i < n) {
        final a = values[i - 1], b = values[i];
        for (var j = 0; j < width - 1; j++)
          values[i + 1][j] = (b[0] * a[j + 1] - a[0] * b[j + 1]) / b[0];
      }
    }
    return (
      rows: List.unmodifiable(rows),
      signs: List.unmodifiable(signs),
      zeroRows: zeroRows,
      zeroPivots: zeroPivots,
    );
  }
}
