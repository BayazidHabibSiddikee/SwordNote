import 'vector_study.dart';

/// Exact rational operations on each canonical stored decimal value.
/// This is not a tolerance-based numerical rank test; it distinguishes
/// genuinely distinct representable decimals even when nearly collinear.
class SpanFraction {
  factory SpanFraction(BigInt n, BigInt d) {
    if (d == BigInt.zero) throw const FormatException('Zero denominator.');
    if (d.isNegative) {
      n = -n;
      d = -d;
    }
    final gcd = n.gcd(d);
    n = n ~/ gcd;
    d = d ~/ gcd;
    if (n.bitLength > 4096 || d.bitLength > 4096) {
      throw const FormatException(
        'Exact intermediate is too large for this lesson.',
      );
    }
    return SpanFraction._(n, d);
  }
  const SpanFraction._(this.n, this.d);
  final BigInt n, d;
  static final zero = SpanFraction(BigInt.zero, BigInt.one);
  static final one = SpanFraction(BigInt.one, BigInt.one);
  bool get isZero => n == BigInt.zero;
  factory SpanFraction.decimal(double value) {
    final source = value.toString();
    final m = RegExp(r'^(-?)(\d+)(?:\.(\d+))?(?:e([+\-]?\d+))?$')
        .firstMatch(source);
    if (m == null) throw const FormatException('Invalid canonical decimal.');
    final tail = m[3] ?? '';
    final places = tail.length - int.parse(m[4] ?? '0');
    var n = BigInt.parse('${m[1]}${m[2]}$tail');
    if (places < 0) n *= BigInt.from(10).pow(-places);
    return SpanFraction(
      n,
      places > 0 ? BigInt.from(10).pow(places) : BigInt.one,
    );
  }
  SpanFraction operator +(SpanFraction b) =>
      SpanFraction(n * b.d + b.n * d, d * b.d);
  SpanFraction operator -(SpanFraction b) =>
      SpanFraction(n * b.d - b.n * d, d * b.d);
  SpanFraction operator *(SpanFraction b) => SpanFraction(n * b.n, d * b.d);
  SpanFraction operator /(SpanFraction b) => SpanFraction(n * b.d, d * b.n);
  @override
  bool operator ==(Object b) => b is SpanFraction && n == b.n && d == b.d;
  @override
  int get hashCode => Object.hash(n, d);
  @override
  String toString() => d == BigInt.one ? n.toString() : '$n/$d';
}

double _sum(Iterable<double> terms) {
  var sum = 0.0, correction = 0.0;
  for (final t in terms) {
    final next = sum + t;
    correction += sum.abs() >= t.abs() ? (sum - next) + t : (t - next) + sum;
    sum = next;
  }
  return sum + correction;
}

double _dot(List<double> a, List<double> b) =>
    _sum(List.generate(a.length, (i) => a[i] * b[i]));

/// A small collection of generators in a potentially large ambient space.
/// Exact row reduction operates on coordinate equations, not projected
/// pictures. Numerical Gram-Schmidt is used separately for orthonormal
/// geometry, with an explicit conservative near-dependence guard.
class VectorSpanStudy {
  VectorSpanStudy({
    required Iterable<StudyVector> generators,
    required this.target,
    required Iterable<double> coefficients,
  }) : generators = List.unmodifiable(generators),
       coefficients = List.unmodifiable(coefficients) {
    if (this.generators.isEmpty ||
        this.generators.length > maxGenerators ||
        this.generators.any((v) => v.dimensions != target.dimensions) ||
        this.coefficients.length != this.generators.length ||
        this.coefficients.any((v) => !StudyVector.validComponent(v))) {
      throw const FormatException(
        'Use 1–4 equal-dimensional generators, one target, and one finite scalar per generator.',
      );
    }
  }
  final List<StudyVector> generators;
  final StudyVector target;
  final List<double> coefficients;
  static const maxGenerators = 4;
  static const maxSourceLength = 65536;
  static const maxSnapshotLength = 150000;
  static const example = 'Span: [1,0,1]; [0,1,1] -> [2,3,5]; c=[2,3]';
  static const dependentExample =
      'Span: [1,2]; [2,4]; [0,0] -> [1,3]; c=[1,0,0]';
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*span\s*:', caseSensitive: false).hasMatch(text);
  int get dimensions => target.dimensions;
  int get count => generators.length;
  static String _array(List<double> v) =>
      '[${v.map((x) => x.toString()).join(',')}]';
  String get request =>
      'Span: ${generators.map((v) => _array(v.values)).join('; ')} -> ${_array(target.values)}; c=${_array(coefficients)}';

  factory VectorSpanStudy.fromPair(VectorStudy v) => VectorSpanStudy(
    generators: [v.a, v.b],
    target: v.a,
    coefficients: [1, v.scalar],
  );

  static List<double> _scalars(String raw) {
    final pieces = raw.split(',');
    if (pieces.isEmpty || pieces.length > maxGenerators)
      throw const FormatException('Use one scalar per generator.');
    return List.unmodifiable(pieces.map(VectorStudy.parseComponent));
  }

  static VectorSpanStudy parse(String text) {
    if (text.length > maxSourceLength || !looksLikeRequest(text))
      throw const FormatException(
        'Use a complete Span: [1,0]; [0,1] -> [2,3]; c=[2,3] request.',
      );
    final rest = text
        .replaceFirst(RegExp(r'^\s*span\s*:', caseSensitive: false), '')
        .trim();
    // Bracketed arrays only, strict delimiters; no guessed omitted coordinates.
    final sides = rest.split('->');
    if (sides.length != 2)
      throw const FormatException(
        'Separate generators and the target with ->.',
      );
    List<double> array(String raw, {bool scalar = false}) {
      final m = RegExp(r'^\s*\[([^\[\]]+)\]\s*$').firstMatch(raw);
      if (m == null)
        throw const FormatException('Use bracketed comma-separated vectors.');
      return scalar ? _scalars(m[1]!) : VectorStudy.parseComponents(m[1]!);
    }

    final rawGenerators = sides[0].split(';');
    if (rawGenerators.isEmpty || rawGenerators.length > maxGenerators)
      throw const FormatException(
        'Use 1–4 generators separated by semicolons.',
      );
    final g = rawGenerators
        .map((s) => StudyVector.components(array(s)))
        .toList();
    final end = sides[1].split(';');
    if (end.isEmpty || end.length > 2)
      throw const FormatException(
        'Use one target and optional ; c=[...] scalars.',
      );
    final t = StudyVector.components(array(end[0]));
    List<double> coefficients = List.filled(g.length, 0.0);
    if (end.length == 2) {
      final cm = RegExp(
        r'^\s*c\s*=\s*',
        caseSensitive: false,
      ).firstMatch(end[1]);
      if (cm == null)
        throw const FormatException(
          'Write optional coefficients as ; c=[...].',
        );
      coefficients = array(end[1].substring(cm.end), scalar: true);
    }
    return VectorSpanStudy(
      generators: g,
      target: t,
      coefficients: coefficients,
    );
  }

  late final List<List<SpanFraction>> _exactGenerators = List.unmodifiable(
    generators.map(
      (v) =>
          List<SpanFraction>.unmodifiable(v.values.map(SpanFraction.decimal)),
    ),
  );
  late final List<SpanFraction> _exactTarget = List.unmodifiable(
    target.values.map(SpanFraction.decimal),
  );

  late final SpanAnalysis analysis = _reduce();
  SpanAnalysis _reduce() {
    // Each row is one coordinate equation; final column is the target.
    final rows = [
      for (var i = 0; i < dimensions; i++)
        [
          for (var j = 0; j < count; j++) _exactGenerators[j][i],
          _exactTarget[i],
        ],
    ];
    final pivots = <int>[], steps = <String>[];
    var r = 0;
    for (var c = 0; c < count && r < dimensions; c++) {
      var p = r;
      while (p < dimensions && rows[p][c].isZero) p++;
      if (p == dimensions) continue;
      if (p != r) {
        final tmp = rows[r];
        rows[r] = rows[p];
        rows[p] = tmp;
      }
      final divisor = rows[r][c];
      for (var j = c; j <= count; j++) rows[r][j] = rows[r][j] / divisor;
      for (var i = 0; i < dimensions; i++) {
        if (i == r || rows[i][c].isZero) continue;
        final factor = rows[i][c];
        for (var j = c; j <= count; j++)
          rows[i][j] = rows[i][j] - factor * rows[r][j];
      }
      pivots.add(c);
      steps.add(
        'Generator v${c + 1}: pivot in reduced coordinate equation ${r + 1}${p != r ? "; exchanged rows ${r + 1} and ${p + 1}" : ""}.',
      );
      r++;
    }
    final inSpan = !rows.any(
      (row) => row.take(count).every((x) => x.isZero) && !row.last.isZero,
    );
    List<SpanFraction>? solution;
    if (inSpan) {
      solution = List.filled(count, SpanFraction.zero);
      for (final (i, p) in pivots.indexed) solution[p] = rows[i].last;
      // Independently verify exact reconstruction before teaching membership.
      for (var i = 0; i < dimensions; i++) {
        var sum = SpanFraction.zero;
        for (var j = 0; j < count; j++)
          sum = sum + solution[j] * _exactGenerators[j][i];
        if (sum != _exactTarget[i])
          throw const FormatException(
            'Exact span solution could not be verified.',
          );
      }
    }
    final dependencies = <int, List<SpanFraction>>{};
    for (var j = 0; j < count; j++) {
      if (pivots.contains(j)) continue;
      final terms = [for (var i = 0; i < pivots.length; i++) rows[i][j]];
      for (var i = 0; i < dimensions; i++) {
        var sum = SpanFraction.zero;
        for (final (k, p) in pivots.indexed)
          sum = sum + terms[k] * _exactGenerators[p][i];
        if (sum != _exactGenerators[j][i])
          throw const FormatException('Exact basis could not be verified.');
      }
      dependencies[j] = List.unmodifiable(terms);
    }
    return SpanAnalysis(
      pivots,
      steps,
      inSpan,
      solution,
      dependencies,
      _orthogonalize(pivots),
    );
  }

  /// Modified Gram-Schmidt, two passes. The exact rank never changes when
  /// a mathematically independent direction cannot be stably normalized.
  List<List<double>>? _orthogonalize(List<int> basis) {
    final q = <List<double>>[];
    for (final j in basis) {
      final v = generators[j].values;
      final original = vectorNorm(v);
      final residual = List<double>.of(v);
      for (var pass = 0; pass < 2; pass++) {
        for (final u in q) {
          final alpha = _dot(residual, u);
          for (var i = 0; i < dimensions; i++) residual[i] -= alpha * u[i];
        }
      }
      final norm = vectorNorm(residual);
      if (!norm.isFinite || norm <= 1e-10 * original) return null;
      final u = List<double>.unmodifiable(residual.map((x) => x / norm));
      if ((vectorNorm(u) - 1).abs() > 1e-8 ||
          q.any((other) => _dot(other, u).abs() > 1e-8))
        return null;
      q.add(u);
    }
    return List.unmodifiable(q);
  }

  late final List<double> combination = List.unmodifiable([
    for (var i = 0; i < dimensions; i++)
      _sum(
        List.generate(count, (j) => coefficients[j] * generators[j].values[i]),
      ),
  ]);
  late final bool combinationMatchesTarget = () {
    final c = coefficients.map(SpanFraction.decimal).toList();
    for (var i = 0; i < dimensions; i++) {
      var sum = SpanFraction.zero;
      for (var j = 0; j < count; j++) sum = sum + c[j] * _exactGenerators[j][i];
      if (sum != _exactTarget[i]) return false;
    }
    return true;
  }();
  late final List<double>? projection = () {
    final q = analysis.orthonormal;
    if (q == null) return null;
    final weights = q.map((u) => _dot(u, target.values)).toList();
    return List<double>.unmodifiable([
      for (var i = 0; i < dimensions; i++)
        _sum(List.generate(q.length, (j) => weights[j] * q[j][i])),
    ]);
  }();
  late final double? residualNorm = projection == null
      ? null
      : vectorNorm(
          List.generate(dimensions, (i) => target.values[i] - projection![i]),
        );
}

class SpanAnalysis {
  SpanAnalysis(
    List<int> pivots,
    List<String> steps,
    this.inSpan,
    List<SpanFraction>? solution,
    Map<int, List<SpanFraction>> dependencies,
    this.orthonormal,
  ) : basisIndices = List.unmodifiable(pivots),
      steps = List.unmodifiable(steps),
      solution = solution == null ? null : List.unmodifiable(solution),
      dependencies = Map.unmodifiable(dependencies);
  final List<int> basisIndices;
  final List<String> steps;
  final bool inSpan;
  final List<SpanFraction>? solution;
  final Map<int, List<SpanFraction>> dependencies;
  final List<List<double>>? orthonormal;
  int get rank => basisIndices.length;
}
