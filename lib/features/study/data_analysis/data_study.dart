import 'dart:math' as math;

typedef Observation = ({double x, double y});

/// Neumaier summation reduces cancellation when positive and negative terms
/// nearly balance. All inputs are already finite and bounded by the parser.
double _sum(Iterable<double> values) {
  var total = 0.0, correction = 0.0;
  for (final v in values) {
    final next = total + v;
    correction += total.abs() >= v.abs()
        ? (total - next) + v
        : (v - next) + total;
    total = next;
  }
  return total + correction;
}

class DescriptiveSummary {
  const DescriptiveSummary._(
    this.count,
    this.minimum,
    this.maximum,
    this.mean,
    this.median,
    this.sampleVariance,
  );
  final int count;
  final double minimum, maximum, mean, median, sampleVariance;
  double get range => maximum - minimum;
  double get sampleStandardDeviation => math.sqrt(sampleVariance);

  factory DescriptiveSummary.fromValues(Iterable<double> observations) {
    final sorted = observations.toList()..sort();
    final count = sorted.length;
    if (count < 2 || sorted.any((v) => !v.isFinite)) {
      throw const FormatException(
        'Summary requires at least two finite observations.',
      );
    }
    final origin = sorted.first;
    final offset = _sum(sorted.map((v) => v - origin)) / count;
    // Use shifted deviations: subtracting a rounded absolute mean from a
    // large, closely spaced value can introduce avoidable variance error.
    final ss = _sum(
      sorted.map((v) {
        final d = (v - origin) - offset;
        return d * d;
      }),
    );
    final middle = count ~/ 2;
    final median = count.isOdd
        ? sorted[middle]
        : sorted[middle - 1] + (sorted[middle] - sorted[middle - 1]) / 2;
    return DescriptiveSummary._(
      count,
      sorted.first,
      sorted.last,
      _sum(sorted) / count,
      median,
      ss / (count - 1),
    );
  }
}

class LinearFit {
  const LinearFit({
    required this.originX,
    required this.offsetX,
    required this.originY,
    required this.offsetY,
    required this.slope,
    required this.rSquared,
    required this.correlation,
  });
  final double originX, offsetX, originY, offsetY, slope;
  double get meanX => originX + offsetX;
  double get meanY => originY + offsetY;
  final double? rSquared, correlation;
  double get intercept => meanY - slope * meanX;

  /// Work in centered coordinates. Residuals are evaluated before adding
  /// the large absolute Y origin, preserving small model errors where possible.
  double relativePrediction(double x) =>
      offsetY + slope * ((x - originX) - offsetX);
  double predict(double x) => originY + relativePrediction(x);
  double residual(Observation p) => (p.y - originY) - relativePrediction(p.x);
}

typedef ResidualObservation = ({
  double x,
  double observedY,
  double? fittedY,
  double? residual,
});

class DataDiagnostics {
  DataDiagnostics._(this.x, this.y, this.fit, List<ResidualObservation> rows)
    : rows = List.unmodifiable(rows);
  final DescriptiveSummary x, y;
  final LinearFit? fit;
  final List<ResidualObservation> rows;
  double? get sumSquaredErrors =>
      fit == null ? null : _sum(rows.map((p) => p.residual! * p.residual!));
  double? get rootMeanSquaredError =>
      fit == null ? null : math.sqrt(sumSquaredErrors! / rows.length);
  double? get meanAbsoluteError => fit == null
      ? null
      : _sum(rows.map((p) => p.residual!.abs())) / rows.length;
  double? get maxAbsoluteResidual =>
      fit == null ? null : rows.map((p) => p.residual!.abs()).reduce(math.max);

  /// Fixed neutral column headings avoid executing user-entered spreadsheet
  /// labels as formulas. Undefined calculated values remain empty fields.
  String toCsv() => [
    'row,x_observed,y_observed,y_fitted,residual_y_minus_fitted',
    for (final (i, r) in rows.indexed)
      '${i + 1},${r.x},${r.observedY},${r.fittedY ?? ''},${r.residual ?? ''}',
  ].join('\n');
}

/// An explicit set of measured pairs, not inferred units, a causal model,
/// or fabricated measurements.
class DataStudy {
  DataStudy._(List<Observation> values) : points = List.unmodifiable(values);
  final List<Observation> points;
  static const example = 'Data: (1, 2), (2, 4), (3, 6), (4, 7)';
  static const shiftedRegressionExample =
      'Data: (999999996,999999990),(999999997,999999992),(999999998,999999994),(999999999,999999996)';
  static const maxPoints = 80;
  static final _prefix = RegExp(r'^\s*data\s*:', caseSensitive: false);
  static bool looksLikeRequest(String text) => _prefix.hasMatch(text);

  /// Canonical exact decimal identity for detecting distinct source values
  /// that collapse to a single binary64 coordinate. No huge powers of ten
  /// are constructed, and equivalent spellings (1, 1.0, 1e0) remain duplicates.
  static String _decimalIdentity(String token) {
    final pieces = token.toLowerCase().split('e');
    final mantissa = pieces.first;
    final sign = mantissa.startsWith('-') ? '-' : '';
    final unsigned = mantissa.replaceFirst(RegExp(r'^[+-]'), '');
    final dot = unsigned.indexOf('.');
    final places = dot < 0 ? 0 : unsigned.length - dot - 1;
    final digits = unsigned
        .replaceAll('.', '')
        .replaceFirst(RegExp(r'^0+'), '');
    if (digits.isEmpty) return '0';
    final exponent = pieces.length == 2
        ? BigInt.parse(pieces.last)
        : BigInt.zero;
    final normalized = digits.replaceFirst(RegExp(r'0+$'), '');
    final power =
        exponent -
        BigInt.from(places) +
        BigInt.from(digits.length - normalized.length);
    return '$sign${normalized}e$power';
  }

  /// Input tokens have already passed the finite decimal/range checks.
  static void validateCoordinatePrecision(
    Iterable<({String x, String y})> rows,
  ) {
    final xIdentities = <double, String>{}, yIdentities = <double, String>{};
    void check(Map<double, String> seen, String raw, String axis) {
      final value = double.parse(raw),
          identity = _decimalIdentity(raw),
          prior = seen[value];
      if (prior != null && prior != identity)
        throw FormatException(
          'Distinct $axis coordinates round to the same stored floating-point value. Use smaller offsets or fewer significant digits; no data was merged.',
        );
      seen[value] = identity;
    }

    for (final row in rows) {
      check(xIdentities, row.x, 'x');
      check(yIdentities, row.y, 'y');
    }
  }

  static final _pair = RegExp(
    r'\(\s*([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)\s*,\s*([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)\s*\)',
  );

  factory DataStudy.parse(String text) {
    if (text.length > 4096 || !looksLikeRequest(text)) {
      throw const FormatException('Use Data: (x, y), (x, y), … (2–80 pairs).');
    }
    final rest = text.replaceFirst(_prefix, '').trim();
    final values = <Observation>[];
    final originalTokens = <({String x, String y})>[];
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
      originalTokens.add((x: match[1]!, y: match[2]!));
      values.add((x: x!, y: y!));
      if (values.length > maxPoints) {
        throw const FormatException('Use at most 80 observations.');
      }
      previous = match.end;
    }
    if (values.length < 2 || rest.substring(previous).trim().isNotEmpty) {
      throw const FormatException('Enter 2–80 complete (x, y) pairs only.');
    }
    validateCoordinatePrecision(originalTokens);
    return DataStudy._(values);
  }

  DataStudy prefix(int count) {
    if (count < 2 || count > points.length)
      throw const FormatException('Choose at least two existing rows.');
    return DataStudy._(points.take(count).toList());
  }

  double get minX => points.map((p) => p.x).reduce(math.min);
  double get maxX => points.map((p) => p.x).reduce(math.max);
  double get minY => points.map((p) => p.y).reduce(math.min);
  double get maxY => points.map((p) => p.y).reduce(math.max);
  late final DescriptiveSummary summaryX = DescriptiveSummary.fromValues(
    points.map((p) => p.x),
  );
  late final DescriptiveSummary summaryY = DescriptiveSummary.fromValues(
    points.map((p) => p.y),
  );
  double get meanX => summaryX.mean;
  double get meanY => summaryY.mean;

  late final LinearFit? fit = _computeFit();
  LinearFit? _computeFit() {
    if (minX == maxX) return null;
    final ox = points.first.x, oy = points.first.y;
    final mx = _sum(points.map((p) => p.x - ox)) / points.length;
    final my = _sum(points.map((p) => p.y - oy)) / points.length;
    final dx = points.map((p) => (p.x - ox) - mx).toList();
    final dy = points.map((p) => (p.y - oy) - my).toList();
    final xx = _sum(dx.map((v) => v * v)), yy = _sum(dy.map((v) => v * v));
    final xy = _sum(List.generate(points.length, (i) => dx[i] * dy[i]));
    final slope = minY == maxY ? 0.0 : xy / xx;
    final correlation = minY == maxY
        ? null
        : (xy / math.sqrt(xx * yy)).clamp(-1.0, 1.0);
    final r2 = correlation == null
        ? null
        : (correlation * correlation).clamp(0.0, 1.0);
    return LinearFit(
      originX: ox,
      offsetX: mx,
      originY: oy,
      offsetY: my,
      slope: slope,
      rSquared: r2,
      correlation: correlation,
    );
  }

  late final DataDiagnostics diagnostics = DataDiagnostics._(
    summaryX,
    summaryY,
    fit,
    [
      for (final p in points)
        (
          x: p.x,
          observedY: p.y,
          fittedY: fit?.predict(p.x),
          residual: fit?.residual(p),
        ),
    ],
  );
}
