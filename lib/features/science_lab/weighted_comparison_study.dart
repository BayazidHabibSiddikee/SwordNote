import 'exact_control_coefficient.dart';
import 'vector_span_study.dart';

final _zero = SpanFraction.zero, _one = SpanFraction.one;
SpanFraction _fraction(int a, int b) =>
    SpanFraction(BigInt.from(a), BigInt.from(b));
int _compare(SpanFraction a, SpanFraction b) =>
    (a.n * b.d).compareTo(b.n * a.d);

/// Preserve observation counts, not reduced fractions (9/10 ≠ 90/100 as data).
class ModelScoreCount {
  ModelScoreCount(this.correct, this.total) {
    if (correct < 0 || total < 0 || correct > total || total > 1000000)
      throw const FormatException(
        'Use 0 ≤ correct ≤ total ≤ 1,000,000. Missing groups are explicitly 0/0.',
      );
  }
  const ModelScoreCount._aggregate(this.correct, this.total);
  final int correct, total;
  SpanFraction? get rate => total == 0 ? null : _fraction(correct, total);
  static ModelScoreCount parse(String s) {
    final m = RegExp(r'^\s*(\d+)\s*/\s*(\d+)\s*$').firstMatch(s);
    if (m == null)
      throw const FormatException('Each group needs a correct/total count.');
    final a = int.tryParse(m[1]!), b = int.tryParse(m[2]!);
    if (a == null || b == null)
      throw const FormatException('Use bounded integer counts.');
    return ModelScoreCount(a, b);
  }

  @override
  String toString() => '$correct/$total';
}

enum ScoreOrder { a, b, tie, undefined }

ScoreOrder scoreOrder(SpanFraction? a, SpanFraction? b) {
  if (a == null || b == null) return ScoreOrder.undefined;
  final c = _compare(a, b);
  return c > 0
      ? ScoreOrder.a
      : c < 0
      ? ScoreOrder.b
      : ScoreOrder.tie;
}

String scoreOrderLabel(ScoreOrder order) => switch (order) {
  ScoreOrder.a => 'A higher',
  ScoreOrder.b => 'B higher',
  ScoreOrder.tie => 'Tie',
  ScoreOrder.undefined => 'Undefined',
};

class WeightedComparisonStudy {
  WeightedComparisonStudy(
    Iterable<String> groups,
    Iterable<ModelScoreCount> a,
    Iterable<ModelScoreCount> b,
    Iterable<SpanFraction> weights,
  ) : groups = List.unmodifiable(groups),
      a = List.unmodifiable(a),
      b = List.unmodifiable(b),
      weights = List.unmodifiable(weights) {
    if (this.groups.length < 2 ||
        this.groups.length > 6 ||
        this.a.length != this.groups.length ||
        this.b.length != this.groups.length ||
        this.weights.length != this.groups.length ||
        this.groups.toSet().length != this.groups.length ||
        this.groups.any(
          (g) => !RegExp(r'^[A-Za-z0-9][A-Za-z0-9 _-]{0,23}$').hasMatch(g),
        ) ||
        this.weights.any(
          (w) =>
              w.n.isNegative ||
              w.n > w.d ||
              w.d.toString().length > 12 ||
              w.n.toString().length > 12,
        ) ||
        this.weights.fold(_zero, (sum, w) => sum + w) != _one) {
      throw const FormatException(
        'Use 2–6 distinct group labels (1–24 characters), matching counts and nonnegative rational weights summing exactly to 1.',
      );
    }
  }
  final List<String> groups;
  final List<ModelScoreCount> a, b;
  final List<SpanFraction> weights;
  static const maxSourceLength = 4096;
  static const reversalExample =
      'Model comparison: groups=[one-step,multi-step]; A=[9/10,30/100]; B=[80/100,2/10]; weights=[1/2,1/2]';
  static const balancedExample =
      'Model comparison: groups=[easy,hard]; A=[18/20,6/20]; B=[16/20,4/20]; weights=[1/2,1/2]';
  static const missingExample =
      'Model comparison: groups=[easy,hard]; A=[9/10,0/0]; B=[8/10,2/10]; weights=[1/2,1/2]';
  static const zeroExample =
      'Model comparison: groups=[easy,hard]; A=[9/10,0/0]; B=[8/10,2/10]; weights=[1,0]';
  static const crossingExample =
      'Model comparison: groups=[easy,hard]; A=[9/10,3/10]; B=[7/10,5/10]; weights=[1/2,1/2]';
  static const threeExample =
      'Model comparison: groups=[one,two,three]; A=[6/10,7/10,8/10]; B=[5/10,8/10,7/10]; weights=[1/4,1/4,1/2]';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*model comparison\s*:', caseSensitive: false).hasMatch(s);
  static WeightedComparisonStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*model comparison\s*:\s*groups\s*=\s*\[([^\[\]]+)\]\s*;\s*A\s*=\s*\[([^\[\]]+)\]\s*;\s*B\s*=\s*\[([^\[\]]+)\]\s*;\s*weights\s*=\s*\[([^\[\]]+)\]\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Model comparison: groups=[easy,hard]; A=[9/10,3/10]; B=[8/10,2/10]; weights=[1/2,1/2].',
      );
    return WeightedComparisonStudy(
      m[1]!.split(',').map((x) => x.trim()),
      m[2]!.split(',').map(ModelScoreCount.parse),
      m[3]!.split(',').map(ModelScoreCount.parse),
      m[4]!.split(',').map(parseExactControlCoefficient),
    );
  }

  String get request =>
      'Model comparison: groups=[${groups.join(",")}]; A=[${a.join(",")}]; B=[${b.join(",")}]; weights=[${weights.join(",")}]';
  String get summary => 'Weighted model comparison · ${groups.length} groups';
  ModelScoreCount _pooled(List<ModelScoreCount> counts) =>
      ModelScoreCount._aggregate(
        counts.fold(0, (s, c) => s + c.correct),
        counts.fold(0, (s, c) => s + c.total),
      );
  late final pooledA = _pooled(a), pooledB = _pooled(b);
  SpanFraction? _weighted(List<ModelScoreCount> counts) {
    var sum = _zero;
    for (var i = 0; i < groups.length; i++) {
      if (weights[i].isZero) continue;
      final r = counts[i].rate;
      if (r == null) return null;
      sum += weights[i] * r;
    }
    return sum;
  }

  late final standardizedA = _weighted(a), standardizedB = _weighted(b);
  late final groupOrders = List<ScoreOrder>.unmodifiable(
    List.generate(groups.length, (i) => scoreOrder(a[i].rate, b[i].rate)),
  );
  ScoreOrder get pooledOrder => scoreOrder(pooledA.rate, pooledB.rate);
  ScoreOrder get standardizedOrder => scoreOrder(standardizedA, standardizedB);
  bool get reversal =>
      (groupOrders.every((r) => r == ScoreOrder.a) &&
          pooledOrder == ScoreOrder.b) ||
      (groupOrders.every((r) => r == ScoreOrder.b) &&
          pooledOrder == ScoreOrder.a);
  WeightedComparisonStudy withWeights(Iterable<SpanFraction> w) =>
      WeightedComparisonStudy(groups, a, b, w);
}
