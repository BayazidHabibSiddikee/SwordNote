import 'dart:math' as math;

typedef Observation = ({double x, double y});

class LinearFit {
  const LinearFit({
    required this.originX,
    required this.offsetX,
    required this.meanY,
    required this.slope,
    required this.rSquared,
  });
  final double originX, offsetX, meanY, slope;
  double get meanX => originX + offsetX;
  final double? rSquared;
  double get intercept => meanY - slope * meanX;

  /// Centered evaluation avoids unnecessary cancellation at the observed x's.
  double predict(double x) => meanY + slope * ((x - originX) - offsetX);
}

/// An explicit set of measured pairs, not inferred units, a causal model,
/// or fabricated measurements.
class DataStudy {
  DataStudy._(List<Observation> values) : points = List.unmodifiable(values);
  final List<Observation> points;
  static const example = 'Data: (1, 2), (2, 4), (3, 6), (4, 7)';
  static const maxPoints = 80;
  static final _prefix = RegExp(r'^\s*data\s*:', caseSensitive: false);
  static bool looksLikeRequest(String text) => _prefix.hasMatch(text);
  static final _pair = RegExp(
    r'\(\s*([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)\s*,\s*([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)\s*\)',
  );

  factory DataStudy.parse(String text) {
    if (text.length > 4096 || !looksLikeRequest(text)) {
      throw const FormatException('Use Data: (x, y), (x, y), … (2–80 pairs).');
    }
    final rest = text.replaceFirst(_prefix, '').trim();
    final values = <Observation>[];
    var previous = 0;
    for (final match in _pair.allMatches(rest)) {
      final separator = rest.substring(previous, match.start).trim();
      if (values.isEmpty ? separator.isNotEmpty : separator != ',') {
        throw const FormatException(
          'Separate complete (x, y) pairs with commas.',
        );
      }
      final x = double.tryParse(match[1]!);
      final y = double.tryParse(match[2]!);
      bool valid(double? v) =>
          v != null &&
          v.isFinite &&
          v.abs() <= 1e9 &&
          (v == 0 || v.abs() >= 1e-9);
      bool nonzeroUnderflow(String token, double? value) =>
          value == 0 &&
          RegExp(r'[1-9]').hasMatch(token.split(RegExp('[eE]')).first);
      if (!valid(x) ||
          !valid(y) ||
          nonzeroUnderflow(match[1]!, x) ||
          nonzeroUnderflow(match[2]!, y)) {
        throw const FormatException(
          'Use finite values: zero or magnitudes from 10⁻⁹ to 10⁹.',
        );
      }
      values.add((x: x!, y: y!));
      if (values.length > maxPoints) {
        throw const FormatException('Use at most 80 observations.');
      }
      previous = match.end;
    }
    if (values.length < 2 || rest.substring(previous).trim().isNotEmpty) {
      throw const FormatException('Enter 2–80 complete (x, y) pairs only.');
    }
    return DataStudy._(values);
  }

  double get minX => points.map((p) => p.x).reduce(math.min);
  double get maxX => points.map((p) => p.x).reduce(math.max);
  double get minY => points.map((p) => p.y).reduce(math.min);
  double get maxY => points.map((p) => p.y).reduce(math.max);
  double get meanX => points.fold<double>(0, (a, p) => a + p.x) / points.length;
  double get meanY => points.fold<double>(0, (a, p) => a + p.y) / points.length;

  LinearFit? get fit {
    if (minX == maxX) return null;
    final ox = points.first.x, oy = points.first.y;
    final mx = points.fold<double>(0, (a, p) => a + (p.x - ox)) / points.length;
    final my = points.fold<double>(0, (a, p) => a + (p.y - oy)) / points.length;
    var xx = 0.0, yy = 0.0, xy = 0.0;
    for (final p in points) {
      final dx = (p.x - ox) - mx, dy = (p.y - oy) - my;
      xx += dx * dx;
      yy += dy * dy;
      xy += dx * dy;
    }
    final slope = minY == maxY ? 0.0 : xy / xx;
    final r2 = minY == maxY ? null : (xy * xy / (xx * yy)).clamp(0.0, 1.0);
    return LinearFit(
      originX: ox,
      offsetX: mx,
      meanY: oy + my,
      slope: slope,
      rSquared: r2,
    );
  }
}
