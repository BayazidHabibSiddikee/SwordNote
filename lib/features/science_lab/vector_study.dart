import 'dart:math' as math;

class StudyVector {
  StudyVector(this.x, this.y) {
    if (!validComponent(x) || !validComponent(y)) {
      throw const FormatException(
        'Use finite components from −1000000 to 1000000; nonzero magnitude must be at least 0.000000001.',
      );
    }
  }
  final double x, y;
  static bool validComponent(double v) =>
      v.isFinite && v.abs() <= 1e6 && (v == 0 || v.abs() >= 1e-9);
  double get magnitude => math.sqrt(x * x + y * y);
  double? get directionDegrees =>
      x == 0 && y == 0 ? null : math.atan2(y, x) * 180 / math.pi;
}

/// Explicitly supplied Cartesian components, no inferred unit or physical
/// quantity. Derived values may exceed the input bound; they remain finite.
class VectorStudy {
  const VectorStudy(this.a, this.b);
  final StudyVector a, b;

  double get sumX => a.x + b.x;
  double get sumY => a.y + b.y;
  double get sumMagnitude => math.sqrt(sumX * sumX + sumY * sumY);
  double? get sumDirectionDegrees =>
      sumX == 0 && sumY == 0 ? null : math.atan2(sumY, sumX) * 180 / math.pi;
  double get diagramRange {
    final maxComponent = [
      a.x,
      a.y,
      b.x,
      b.y,
      sumX,
      sumY,
    ].map((x) => x.abs()).fold(0.0, math.max);
    return maxComponent == 0 ? 1 : maxComponent;
  }

  double get dot => a.x * b.x + a.y * b.y;
  double get crossZ => a.x * b.y - a.y * b.x;
  double? get angleBetweenDegrees => a.magnitude == 0 || b.magnitude == 0
      ? null
      : math.atan2(crossZ.abs(), dot) * 180 / math.pi;

  static final _prefix = RegExp(r'^vectors?\b', caseSensitive: false);
  static bool looksLikeRequest(String text) => _prefix.hasMatch(text.trim());

  static VectorStudy parse(String text) {
    if (text.length > 512) {
      throw const FormatException(
        'Use one vector expression under 512 characters.',
      );
    }
    const n = r'([+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)';
    final input = text.trim().replaceAll('−', '-');
    final pattern = RegExp(
      '^vectors?\\s*:?\\s*\\(\\s*$n\\s*,\\s*$n\\s*\\)\\s*\\+\\s*\\(\\s*$n\\s*,\\s*$n\\s*\\)\$',
      caseSensitive: false,
    );
    final m = pattern.firstMatch(input);
    if (m == null) {
      throw const FormatException(
        'Use “vectors (3, 4) + (-1, 2)” with two Cartesian component pairs.',
      );
    }
    final values = List.generate(
      4,
      (i) => double.tryParse(m[i + 1]!) ?? double.nan,
    );
    // Reject values that underflowed into an apparent zero.
    for (var i = 0; i < 4; i++) {
      final mantissa = m[i + 1]!.split(RegExp('[eE]')).first;
      if (values[i] == 0 && RegExp('[1-9]').hasMatch(mantissa)) {
        throw const FormatException(
          'Nonzero components must be at least 0.000000001.',
        );
      }
    }
    return VectorStudy(
      StudyVector(values[0], values[1]),
      StudyVector(values[2], values[3]),
    );
  }
}

String vectorNumber(double value) {
  if (value == 0) return '0';
  if (value.abs() < .001 || value.abs() >= 1e6) {
    return value.toStringAsExponential(4);
  }
  return double.parse(value.toStringAsPrecision(6))
      .toString()
      .replaceFirst(RegExp(r'\.0$'), '');
}
