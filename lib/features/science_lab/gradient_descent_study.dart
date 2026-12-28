import 'exact_control_coefficient.dart';
import 'vector_span_study.dart';

final _zero = SpanFraction.zero, _one = SpanFraction.one;
final _two = SpanFraction(BigInt.two, BigInt.one);
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);
SpanFraction _abs(SpanFraction x) => x.n.isNegative ? _zero - x : x;

enum GradientAxisBehavior {
  flat,
  stationary,
  frozen,
  monotone,
  oneStep,
  alternating,
  cycle,
  divergent,
}

String gradientBehaviorLabel(GradientAxisBehavior b) => switch (b) {
  GradientAxisBehavior.flat => 'Flat direction (unchanged)',
  GradientAxisBehavior.stationary => 'Already at minimum on this axis',
  GradientAxisBehavior.frozen => 'Zero step (nonstationary)',
  GradientAxisBehavior.monotone => 'Monotonic contraction',
  GradientAxisBehavior.oneStep => 'Reaches minimum in one step',
  GradientAxisBehavior.alternating => 'Alternating contraction',
  GradientAxisBehavior.cycle => 'Two-cycle (no contraction)',
  GradientAxisBehavior.divergent => 'Divergence',
};

class GradientIteration {
  GradientIteration(
    this.index,
    Iterable<SpanFraction> position,
    Iterable<SpanFraction> gradient,
    this.loss,
  ) : position = List.unmodifiable(position),
      gradient = List.unmodifiable(gradient);
  final int index;
  final List<SpanFraction> position, gradient;
  final SpanFraction loss;
}

/// Separable nonnegative classroom quadratic. Exact arithmetic is used for
/// iterates, gradients and losses; only the plot and decimal labels approximate.
class GradientDescentStudy {
  GradientDescentStudy(
    Iterable<SpanFraction> curvature,
    Iterable<SpanFraction> center,
    Iterable<SpanFraction> start,
    this.rate,
    this.steps,
    this.selected,
  ) : curvature = List.unmodifiable(curvature),
      center = List.unmodifiable(center),
      start = List.unmodifiable(start) {
    if (this.curvature.isEmpty ||
        this.curvature.length > 2 ||
        this.center.length != this.curvature.length ||
        this.start.length != this.curvature.length ||
        this.curvature.any((a) => a.n.isNegative) ||
        rate.n.isNegative ||
        steps < 1 ||
        steps > 20 ||
        selected < 0 ||
        selected > steps ||
        [...this.curvature, ...this.center, ...this.start, rate].any(
          (v) =>
              v.n.abs().toString().length > 6 ||
              v.d.toString().length > 6 ||
              v.n.abs() > v.d * BigInt.from(1000),
        )) {
      throw const FormatException(
        'Use 1–2 matching coordinates, nonnegative curvature and rate, rational values bounded by 1000 and six digits per part, steps 1–20 and a valid selected iteration.',
      );
    }
    trajectory;
  }
  final List<SpanFraction> curvature, center, start;
  final SpanFraction rate;
  final int steps, selected;
  int get dimension => curvature.length;
  static const maxSourceLength = 4096;
  static const monotoneExample =
      'Gradient descent: a=[2]; center=[1]; start=[5]; rate=1/4; steps=6; at=2';
  static const alternatingExample =
      'Gradient descent: a=[2]; center=[1]; start=[5]; rate=3/4; steps=6; at=2';
  static const cycleExample =
      'Gradient descent: a=[2]; center=[1]; start=[5]; rate=1; steps=6; at=3';
  static const divergentExample =
      'Gradient descent: a=[2]; center=[1]; start=[5]; rate=5/4; steps=6; at=2';
  static const anisotropicExample =
      'Gradient descent: a=[1,4]; center=[0,0]; start=[4,4]; rate=1/4; steps=8; at=1';
  static const flatExample =
      'Gradient descent: a=[2,0]; center=[1,3]; start=[5,9]; rate=1/2; steps=4; at=1';
  static const frozenExample =
      'Gradient descent: a=[2]; center=[1]; start=[5]; rate=0; steps=4; at=4';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*gradient descent\s*:', caseSensitive: false).hasMatch(s);
  static GradientDescentStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*gradient descent\s*:\s*a\s*=\s*\[([^\[\]]+)\]\s*;\s*center\s*=\s*\[([^\[\]]+)\]\s*;\s*start\s*=\s*\[([^\[\]]+)\]\s*;\s*rate\s*=\s*([^;]+)\s*;\s*steps\s*=\s*(\d+)\s*;\s*at\s*=\s*(\d+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Gradient descent: a=[2]; center=[1]; start=[5]; rate=1/4; steps=6; at=2.',
      );
    final n = int.tryParse(m[5]!), k = int.tryParse(m[6]!);
    if (n == null || k == null)
      throw const FormatException('Use bounded iteration counts.');
    List<SpanFraction> list(String raw) =>
        raw.split(',').map(parseExactControlCoefficient).toList();
    return GradientDescentStudy(
      list(m[1]!),
      list(m[2]!),
      list(m[3]!),
      parseExactControlCoefficient(m[4]!),
      n,
      k,
    );
  }

  String get request =>
      'Gradient descent: a=[${curvature.join(",")}]; center=[${center.join(",")}]; start=[${start.join(",")}]; rate=$rate; steps=$steps; at=$selected';
  String get summary =>
      'Quadratic gradient descent · ${dimension}D · $steps updates';
  late final factors = List<SpanFraction>.unmodifiable(
    curvature.map((a) => _one - rate * a),
  );
  late final minimizer = List<SpanFraction>.unmodifiable(
    List.generate(dimension, (i) => curvature[i].isZero ? start[i] : center[i]),
  );
  SpanFraction? get globalRateLimit {
    final max = curvature.reduce((a, b) => _cmp(a, b) >= 0 ? a : b);
    return max.isZero ? null : _two / max;
  }

  late final behaviors = List<GradientAxisBehavior>.unmodifiable(
    List.generate(dimension, (i) {
      if (curvature[i].isZero) return GradientAxisBehavior.flat;
      if (start[i] == center[i]) return GradientAxisBehavior.stationary;
      if (rate.isZero) return GradientAxisBehavior.frozen;
      final f = factors[i];
      if (f.isZero) return GradientAxisBehavior.oneStep;
      final c = _cmp(_abs(f), _one);
      if (c > 0) return GradientAxisBehavior.divergent;
      if (c == 0) return GradientAxisBehavior.cycle;
      return f.n.isNegative
          ? GradientAxisBehavior.alternating
          : GradientAxisBehavior.monotone;
    }),
  );
  bool get initiallyOptimal => trajectory.first.loss.isZero;
  bool get convergesToMinimum => behaviors.every(
    (b) =>
        b == GradientAxisBehavior.flat ||
        b == GradientAxisBehavior.stationary ||
        b == GradientAxisBehavior.monotone ||
        b == GradientAxisBehavior.alternating ||
        b == GradientAxisBehavior.oneStep,
  );
  String get outcome => initiallyOptimal
      ? 'Already at a minimum'
      : behaviors.contains(GradientAxisBehavior.divergent)
      ? 'Diverges on an active axis'
      : behaviors.contains(GradientAxisBehavior.cycle)
      ? 'Persistent two-cycle on an active axis'
      : behaviors.contains(GradientAxisBehavior.frozen)
      ? 'Frozen away from minimum'
      : 'Converges to a minimum';
  late final trajectory = () {
    final rows = <GradientIteration>[];
    var x = List<SpanFraction>.of(start);
    for (var k = 0; k <= steps; k++) {
      final d = List.generate(dimension, (i) => x[i] - center[i]);
      final g = List.generate(dimension, (i) => curvature[i] * d[i]);
      final loss = List.generate(
        dimension,
        (i) => g[i] * d[i] / _two,
      ).fold(_zero, (sum, v) => sum + v);
      rows.add(GradientIteration(k, x, g, loss));
      if (k < steps) x = List.generate(dimension, (i) => x[i] - rate * g[i]);
    }
    return List<GradientIteration>.unmodifiable(rows);
  }();
  GradientIteration get current => trajectory[selected];
  GradientDescentStudy withView({SpanFraction? rate, int? selected}) =>
      GradientDescentStudy(
        curvature,
        center,
        start,
        rate ?? this.rate,
        steps,
        selected ?? this.selected,
      );
}
