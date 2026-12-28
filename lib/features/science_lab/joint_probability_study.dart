import 'dart:math' as math;

import 'exact_control_coefficient.dart';
import 'frequency_response_study.dart' show ComplexFraction;
import 'vector_span_study.dart';

final _zero = SpanFraction.zero, _one = SpanFraction.one;
SpanFraction _sum(Iterable<SpanFraction> xs) => xs.fold(_zero, (a, b) => a + b);
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);
double probabilityNumber(SpanFraction v) {
  final n = v.n.toDouble(), d = v.d.toDouble();
  return n.isFinite && d.isFinite
      ? n / d
      : v.n.sign * math.exp(ComplexFraction.logAbs(v));
}

enum JointInputKind { probability, counts }

/// Exact discrete joint distribution. Rows are X outcomes; columns are Y.
/// Probabilities must sum to exactly one; counts are explicitly empirical
/// frequencies, not silently normalized invalid probability input.
class JointProbabilityStudy {
  JointProbabilityStudy(
    Iterable<SpanFraction> x,
    Iterable<SpanFraction> y,
    Iterable<Iterable<SpanFraction>> cells,
    this.kind,
    this.row,
    this.column,
  ) : x = List.unmodifiable(x),
      y = List.unmodifiable(y),
      cells = List.unmodifiable(
        cells.map((r) => List<SpanFraction>.unmodifiable(r)),
      ) {
    if (this.x.isEmpty ||
        this.x.length > 6 ||
        this.y.isEmpty ||
        this.y.length > 6 ||
        this.x.toSet().length != this.x.length ||
        this.y.toSet().length != this.y.length ||
        this.cells.length != this.x.length ||
        this.cells.any((r) => r.length != this.y.length) ||
        row < 0 ||
        row >= this.x.length ||
        column < 0 ||
        column >= this.y.length ||
        [...this.x, ...this.y, ...this.cells.expand((r) => r)].any(
          (v) => v.n.abs().toString().length > 12 || v.d.toString().length > 12,
        ) ||
        [
          ...this.x,
          ...this.y,
        ].any((v) => v.n.abs() > v.d * BigInt.from(1000000)) ||
        this.cells
            .expand((r) => r)
            .any(
              (v) =>
                  v.n.sign < 0 ||
                  (kind == JointInputKind.counts &&
                      (v.d != BigInt.one || v.n > BigInt.from(1000000))),
            )) {
      throw const FormatException(
        'Use distinct numeric X and Y supports (1–6 each), a matching nonnegative table, valid 1-based selected cell, bounded exact values, and integer counts ≤1,000,000.',
      );
    }
    if (kind == JointInputKind.probability && total != _one)
      throw const FormatException(
        'Joint probabilities must sum to exactly 1; use counts mode for a count table.',
      );
    if (total.isZero)
      throw const FormatException('At least one count must be positive.');
    if (_sum(marginalX) != _one || _sum(marginalY) != _one)
      throw const FormatException('Exact marginal verification failed.');
    if (covariance != crossMean - meanX * meanY)
      throw const FormatException('Exact covariance verification failed.');
    if (_cmp(covariance * covariance, varianceX * varianceY) > 0)
      throw const FormatException('Exact Cauchy–Schwarz verification failed.');
    independent;
    if ((conditionalY != null && _sum(conditionalY!) != _one) ||
        (conditionalX != null && _sum(conditionalX!) != _one))
      throw const FormatException('Exact conditional normalization failed.');
    correlation;
  }
  final List<SpanFraction> x, y;
  final List<List<SpanFraction>> cells;
  final JointInputKind kind;
  final int row, column;
  static const maxSourceLength = 4096;
  static const independentExample =
      'Joint: X=[0,1]; Y=[0,1]; p=[[1/6,1/3],[1/6,1/3]]; cell=(1,2)';
  static const positiveExample =
      'Joint: X=[0,1]; Y=[0,1]; p=[[1/2,0],[0,1/2]]; cell=(2,2)';
  static const negativeExample =
      'Joint: X=[0,1]; Y=[0,1]; p=[[0,1/2],[1/2,0]]; cell=(1,2)';
  static const uncorrelatedExample =
      'Joint: X=[-1,0,1]; Y=[0,1]; p=[[0,1/3],[1/3,0],[0,1/3]]; cell=(2,1)';
  static const zeroEvidenceExample =
      'Joint: X=[0,1]; Y=[0,1]; p=[[0,0],[1/4,3/4]]; cell=(1,2)';
  static const countsExample =
      'Joint: X=[0,1]; Y=[0,1]; counts=[[12,8],[3,7]]; cell=(2,2)';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*joint\s*:', caseSensitive: false).hasMatch(s);
  static JointProbabilityStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*joint\s*:\s*X\s*=\s*\[([^\[\]]+)\]\s*;\s*Y\s*=\s*\[([^\[\]]+)\]\s*;\s*(p|counts)\s*=\s*\[((?:\s*\[[^\[\]]+\]\s*,)*\s*\[[^\[\]]+\]\s*)\]\s*;\s*cell\s*=\s*\(\s*(\d+)\s*,\s*(\d+)\s*\)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Joint: X=[0,1]; Y=[0,1]; p=[[1/2,0],[0,1/2]]; cell=(1,1), or counts=[[…]].',
      );
    final i = int.tryParse(m[5]!), j = int.tryParse(m[6]!);
    if (i == null || j == null || i < 1 || j < 1)
      throw const FormatException('Use 1-based cell indices.');
    List<SpanFraction> list(String v) =>
        v.split(',').map(parseExactControlCoefficient).toList();
    return JointProbabilityStudy(
      list(m[1]!),
      list(m[2]!),
      RegExp(r'\[([^\[\]]+)\]').allMatches(m[4]!).map((r) => list(r[1]!)),
      m[3]!.toLowerCase() == 'p'
          ? JointInputKind.probability
          : JointInputKind.counts,
      i - 1,
      j - 1,
    );
  }

  String get request =>
      'Joint: X=[${x.join(",")}]; Y=[${y.join(",")}]; ${kind == JointInputKind.probability ? "p" : "counts"}=[${cells.map((r) => "[${r.join(",")}]").join(",")}]; cell=(${row + 1},${column + 1})';
  String get summary =>
      '${x.length} × ${y.length} joint ${kind == JointInputKind.counts ? "empirical distribution" : "probability distribution"}';
  late final total = _sum(cells.expand((r) => r));
  late final probabilities = List<List<SpanFraction>>.unmodifiable(
    cells.map((r) => List<SpanFraction>.unmodifiable(r.map((v) => v / total))),
  );
  late final marginalX = List<SpanFraction>.unmodifiable(
    probabilities.map(_sum),
  );
  late final marginalY = List<SpanFraction>.unmodifiable(
    List.generate(y.length, (j) => _sum(probabilities.map((r) => r[j]))),
  );
  late final meanX = _sum(List.generate(x.length, (i) => x[i] * marginalX[i]));
  late final meanY = _sum(List.generate(y.length, (j) => y[j] * marginalY[j]));
  late final crossMean = _sum([
    for (var i = 0; i < x.length; i++)
      for (var j = 0; j < y.length; j++) x[i] * y[j] * probabilities[i][j],
  ]);
  late final varianceX = _sum(
    List.generate(
      x.length,
      (i) => (x[i] - meanX) * (x[i] - meanX) * marginalX[i],
    ),
  );
  late final varianceY = _sum(
    List.generate(
      y.length,
      (j) => (y[j] - meanY) * (y[j] - meanY) * marginalY[j],
    ),
  );
  late final covariance = _sum([
    for (var i = 0; i < x.length; i++)
      for (var j = 0; j < y.length; j++)
        (x[i] - meanX) * (y[j] - meanY) * probabilities[i][j],
  ]);
  late final independent = () {
    for (var i = 0; i < x.length; i++)
      for (var j = 0; j < y.length; j++) {
        if (probabilities[i][j] != marginalX[i] * marginalY[j]) return false;
      }
    return true;
  }();
  late final double? correlation = () {
    if (varianceX.isZero || varianceY.isZero) return null;
    if (covariance.isZero) return 0.0;
    final square = covariance * covariance / (varianceX * varianceY);
    final result = covariance.n.sign * math.sqrt(probabilityNumber(square));
    return result.isFinite && result != 0 ? result.clamp(-1.0, 1.0) : null;
  }();
  SpanFraction get selected => probabilities[row][column];
  SpanFraction get independentProduct => marginalX[row] * marginalY[column];
  late final List<SpanFraction>? conditionalY = marginalX[row].isZero
      ? null
      : List.unmodifiable(probabilities[row].map((p) => p / marginalX[row]));
  late final List<SpanFraction>? conditionalX = marginalY[column].isZero
      ? null
      : List.unmodifiable(
          probabilities.map((r) => r[column] / marginalY[column]),
        );
  JointProbabilityStudy select(int i, int j) =>
      JointProbabilityStudy(x, y, cells, kind, i, j);
}
