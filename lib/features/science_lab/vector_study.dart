import 'dart:math' as math;

import 'bangla_numerals.dart';

/// Exact dimensions, bounded finite input components. Calculations use
/// double precision, with compensated sums where cancellation matters.
class StudyVector {
  StudyVector(double x, double y, [double? z])
    : this.components([x, y, if (z != null) z]);

  StudyVector.components(Iterable<double> values)
    : values = List.unmodifiable(values) {
    if (this.values.length < 2 ||
        this.values.length > VectorStudy.maxDimensions ||
        this.values.any((v) => !validComponent(v))) {
      throw const FormatException(
        'Use 2–512 finite components up to ±1000000; nonzero inputs must be at least 0.000000001 in magnitude.',
      );
    }
  }

  final List<double> values;
  int get dimensions => values.length;
  double get x => values[0];
  double get y => values[1];
  double get z => dimensions >= 3 ? values[2] : 0;
  static bool validComponent(double v) =>
      v.isFinite && v.abs() <= 1e6 && (v == 0 || v.abs() >= 1e-9);
  double get magnitude => vectorNorm(values);
  double? get directionDegrees => dimensions != 2 || magnitude == 0
      ? null
      : math.atan2(y, x) * 180 / math.pi;
}

/// Neumaier sum to reduce accumulation error in dot products.
double _sum(Iterable<double> terms) {
  var sum = 0.0, correction = 0.0;
  for (final t in terms) {
    final next = sum + t;
    correction += sum.abs() >= t.abs() ? (sum - next) + t : (t - next) + sum;
    sum = next;
  }
  return sum + correction;
}

double vectorNorm(List<double> values) =>
    math.sqrt(_sum(values.map((v) => v * v)));

enum VectorOperation {
  add('Addition', '+'),
  subtract('Subtraction', '-'),
  dot('Dot product', 'dot'),
  cross('Cross product', 'cross'),
  project('Projection of A onto B', 'project'),
  scale('Scalar multiplication of A', 'scale'),
  line('Parametric line A + kB', 'line'),
  angle('Angle and cosine similarity', 'angle');

  const VectorOperation(this.label, this.token);
  final String label, token;
}

/// Explicit equal-length Cartesian vectors. 2D and 3D can represent
/// geometry; higher-dimensional arrays are numerical features, not a
/// physical space that a screen can fully depict.
class VectorStudy {
  VectorStudy(
    this.a,
    this.b, {
    this.scalar = 1,
    this.operation = VectorOperation.add,
  }) {
    if (a.dimensions != b.dimensions || !StudyVector.validComponent(scalar)) {
      throw const FormatException(
        'Both vectors need the same dimension and a finite bounded scalar.',
      );
    }
    if (operation == VectorOperation.cross && a.dimensions > 3) {
      throw const FormatException(
        'This cross-product worksheet supports only 2D and 3D vectors.',
      );
    }
  }
  final StudyVector a, b;
  final double scalar;
  final VectorOperation operation;
  static const maxDimensions = 512;
  static const maxSourceLength = 32768;
  static const maxComponentTokenLength = 32;
  int get dimensions => a.dimensions;
  bool get crossSupported => dimensions <= 3;
  List<double> _combine(double Function(double, double) f) => List.unmodifiable(
    List.generate(dimensions, (i) => f(a.values[i], b.values[i])),
  );
  List<double> get sum => _combine((x, y) => x + y);
  List<double> get difference => _combine((x, y) => x - y);
  List<double> get scaledA =>
      List.unmodifiable(a.values.map((v) => v * scalar));
  List<double> get linePoint => _combine((x, y) => x + scalar * y);
  double get sumX => a.x + b.x;
  double get sumY => a.y + b.y;
  double get sumMagnitude => vectorNorm(sum);
  double? get sumDirectionDegrees => dimensions != 2 || sumMagnitude == 0
      ? null
      : math.atan2(sumY, sumX) * 180 / math.pi;
  double get diagramRange {
    final maxComponent = [
      ...a.values,
      ...b.values,
      ...sum,
    ].map((x) => x.abs()).fold(0.0, math.max);
    return maxComponent == 0 ? 1 : maxComponent;
  }

  double get dot =>
      _sum(List.generate(dimensions, (i) => a.values[i] * b.values[i]));
  List<double>? get cross => !crossSupported
      ? null
      : List.unmodifiable([
          a.y * b.z - a.z * b.y,
          a.z * b.x - a.x * b.z,
          a.x * b.y - a.y * b.x,
        ]);
  // Legacy planar API. Higher-dimensional callers must use the nullable cross.
  double? get crossZ => cross?[2];
  double? get cosineSimilarity {
    final ma = a.magnitude, mb = b.magnitude;
    if (ma == 0 || mb == 0) return null;
    return (dot / (ma * mb)).clamp(-1.0, 1.0);
  }

  List<double>? _unit(StudyVector v) {
    final length = v.magnitude;
    return length == 0
        ? null
        : List.unmodifiable(v.values.map((x) => x / length));
  }

  List<double>? get unitA => _unit(a);
  List<double>? get unitB => _unit(b);
  double? get angleBetweenDegrees {
    final ua = unitA, ub = unitB;
    if (ua == null || ub == null) return null;
    if (crossSupported)
      return math.atan2(vectorNorm(cross!), dot) * 180 / math.pi;
    // Stable half-angle identity avoids acos losing tiny angular changes
    // near parallel/opposite vectors; valid for any Euclidean dimension.
    final minus = List.generate(dimensions, (i) => ua[i] - ub[i]);
    final plus = List.generate(dimensions, (i) => ua[i] + ub[i]);
    return 2 * math.atan2(vectorNorm(minus), vectorNorm(plus)) * 180 / math.pi;
  }

  double? get scalarProjection => b.magnitude == 0 ? null : dot / b.magnitude;
  List<double>? get projection {
    final unit = unitB;
    final length = scalarProjection;
    return unit == null || length == null
        ? null
        : List.unmodifiable(unit.map((u) => length * u));
  }

  List<double>? get rejection {
    final p = projection;
    return p == null
        ? null
        : List.unmodifiable(
            List.generate(dimensions, (i) => a.values[i] - p[i]),
          );
  }

  double get distance => vectorNorm(difference);

  static final _prefix = RegExp(r'^vectors?\b', caseSensitive: false);
  static bool looksLikeRequest(String text) => _prefix.hasMatch(text.trim());
  static const _numeric = r'[+\-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+\-]?\d+)?';
  static double parseComponent(String raw) {
    final s = normalizeBanglaNumerals(raw).trim().replaceAll('−', '-');
    if (s.length > maxComponentTokenLength ||
        !RegExp('^$_numeric\$').hasMatch(s)) {
      throw const FormatException(
        'Use finite decimal or scientific-notation components.',
      );
    }
    final v = double.tryParse(s);
    if (v == null ||
        !StudyVector.validComponent(v) ||
        (v == 0 && RegExp(r'[1-9]').hasMatch(s.split(RegExp('[eE]')).first))) {
      throw const FormatException(
        'Nonzero components must be at least 1e-9 and at most 1e6 in magnitude.',
      );
    }
    return v;
  }

  static List<double> parseComponents(String raw) {
    if (raw.length > maxSourceLength)
      throw const FormatException('Vector input is too long.');
    final parts = raw.split(',');
    if (parts.length < 2 || parts.length > maxDimensions) {
      throw const FormatException(
        'Use 2–512 comma-separated components in each vector.',
      );
    }
    return List.unmodifiable(parts.map(parseComponent));
  }

  static VectorStudy parse(String text) {
    if (text.length > maxSourceLength)
      throw const FormatException(
        'Use one vector expression under 32768 characters.',
      );
    final input = normalizeBanglaNumerals(text)
        .trim()
        .replaceAll('−', '-')
        .replaceAllMapped(RegExp(r'\[([^\[\]()]*)\]'), (m) => '(${m[1]})');
    if (input.contains('[') || input.contains(']')) {
      throw const FormatException(
        'Use matching parentheses or square brackets for each vector.',
      );
    }
    final pattern = RegExp(
      r'^vectors?\s*:?\s*\(([^()]+)\)\s*(\+|-|dot|·|cross|×|project|scale|line|angle)\s*\(([^()]+)\)\s*(?:;\s*k\s*=\s*([^;]+))?$',
      caseSensitive: false,
    );
    final m = pattern.firstMatch(input);
    if (m == null)
      throw const FormatException(
        'Use Vectors (3,4) + (-1,2) or two equal-length comma-separated vectors with +, -, dot, cross, project, scale, line or angle. Optional ; k=2.',
      );
    final op = switch (m[2]!.toLowerCase()) {
      '+' => VectorOperation.add,
      '-' => VectorOperation.subtract,
      'dot' || '·' => VectorOperation.dot,
      'cross' || '×' => VectorOperation.cross,
      'project' => VectorOperation.project,
      'scale' => VectorOperation.scale,
      'line' => VectorOperation.line,
      'angle' => VectorOperation.angle,
      _ => throw const FormatException('Unsupported vector operation.'),
    };
    return VectorStudy(
      StudyVector.components(parseComponents(m[1]!)),
      StudyVector.components(parseComponents(m[3]!)),
      scalar: m[4] == null ? 1 : parseComponent(m[4]!),
      operation: op,
    );
  }
}

String vectorNumber(double value) {
  if (value == 0) return '0';
  if (value.abs() < .001 || value.abs() >= 1e6)
    return value.toStringAsExponential(4);
  return double.parse(value.toStringAsPrecision(6))
      .toString()
      .replaceFirst(RegExp(r'\.0$'), '');
}

/// Display a bounded preview for large arrays; full components are retained
/// in the editable vector editor and snapshot, never implied by an ellipsis.
String vectorText(
  List<double>? values, {
  int preview = 12,
  bool exact = false,
}) {
  if (values == null) return 'Undefined';
  String item(double v) => exact ? v.toString() : vectorNumber(v);
  if (values.length <= preview) return '(${values.map(item).join(', ')})';
  return '(${values.take(preview - 3).map(item).join(', ')}, …, ${values.skip(values.length - 3).map(item).join(', ')}) [${values.length} components]';
}
