import 'dart:math' as math;

import 'bangla_numerals.dart';

enum GeometryKind {
  rectangle('Rectangle'),
  rightTriangle('Right triangle'),
  circle('Circle'),
  angle('Angle');

  const GeometryKind(this.label);
  final String label;
}

/// Euclidean worksheet. Lengths are in cm, angles in degrees. No inferred
/// scale, unmeasured side, or arbitrary handwritten shape recognition.
class GeometryStudy {
  GeometryStudy({required this.kind, required this.a, this.b}) {
    if (kind == GeometryKind.angle) {
      if (!a.isFinite || a < 0 || a > 360 || b != null)
        throw const FormatException('Angle must be between 0 and 360 degrees.');
    } else {
      bool valid(double v) => v.isFinite && v >= 0.1 && v <= 1000;
      if (!valid(a))
        throw const FormatException('Use lengths from 0.1 to 1000 cm.');
      final needsB =
          kind == GeometryKind.rectangle || kind == GeometryKind.rightTriangle;
      if (needsB ? (b == null || !valid(b!)) : b != null)
        throw const FormatException(
          'Enter the required lengths from 0.1 to 1000 cm.',
        );
    }
  }
  final GeometryKind kind;
  final double a;
  final double? b;
  double? get area => switch (kind) {
    GeometryKind.rectangle => a * b!,
    GeometryKind.rightTriangle => a * b! / 2,
    GeometryKind.circle => math.pi * a * a,
    GeometryKind.angle => null,
  };
  double? get hypotenuse =>
      kind == GeometryKind.rightTriangle ? math.sqrt(a * a + b! * b!) : null;
  double? get perimeter => switch (kind) {
    GeometryKind.rectangle => 2 * (a + b!),
    GeometryKind.rightTriangle => a + b! + hypotenuse!,
    GeometryKind.circle => 2 * math.pi * a,
    GeometryKind.angle => null,
  };
  String? get angleType => kind != GeometryKind.angle
      ? null
      : a == 0
      ? 'Zero'
      : a < 90
      ? 'Acute'
      : a == 90
      ? 'Right'
      : a < 180
      ? 'Obtuse'
      : a == 180
      ? 'Straight'
      : a < 360
      ? 'Reflex'
      : 'Full turn';
  static const rectangleExample = 'Geometry: rectangle 7 cm by 4 cm';
  static const triangleExample = 'Geometry: right triangle 6 cm by 8 cm';
  static const circleExample = 'Geometry: circle radius 4 cm';
  static const angleExample = 'Geometry: angle 120 degrees';
  static final _prefix = RegExp(r'^\s*geometry\s*:', caseSensitive: false);
  static bool looksLikeRequest(String text) => _prefix.hasMatch(text);
  static const _num = r'(\d{1,4}(?:\.\d{1,6})?)';
  factory GeometryStudy.parse(String source) {
    if (source.length > 128 || !looksLikeRequest(source))
      throw const FormatException(
        'Use Geometry: rectangle 7 cm by 4 cm, or another supported shape.',
      );
    final text = normalizeBanglaNumerals(source)
        .replaceFirst(_prefix, '')
        .trim();
    final pair = RegExp(
      '^(rectangle|right triangle)\\s+$_num\\s*cm\\s+by\\s+$_num\\s*cm\$',
      caseSensitive: false,
    ).firstMatch(text);
    if (pair != null)
      return GeometryStudy(
        kind: pair[1]!.toLowerCase() == 'rectangle'
            ? GeometryKind.rectangle
            : GeometryKind.rightTriangle,
        a: double.parse(pair[2]!),
        b: double.parse(pair[3]!),
      );
    final circle = RegExp(
      '^circle\\s+radius\\s+$_num\\s*cm\$',
      caseSensitive: false,
    ).firstMatch(text);
    if (circle != null)
      return GeometryStudy(
        kind: GeometryKind.circle,
        a: double.parse(circle[1]!),
      );
    final angle = RegExp(
      '^angle\\s+$_num\\s*(?:degrees?|°)\$',
      caseSensitive: false,
    ).firstMatch(text);
    if (angle != null)
      return GeometryStudy(
        kind: GeometryKind.angle,
        a: double.parse(angle[1]!),
      );
    throw const FormatException(
      'Enter a rectangle, right triangle, circle radius or angle with explicit cm/degrees.',
    );
  }
}
