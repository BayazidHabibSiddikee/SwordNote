import 'dart:math' as math;

import 'exact_control_coefficient.dart';
import 'routh_stability_study.dart';
import 'vector_span_study.dart';

SpanFraction _f(int n) => SpanFraction(BigInt.from(n), BigInt.one);
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d - b.n * a.d).sign;
double _num(SpanFraction a) => a.n.toDouble() / a.d.toDouble();

class LocusPole {
  const LocusPole(this.real, this.imaginary, this.expression);
  final double real, imaginary;
  final String expression;
}

/// Classroom families only: D(s)+K=0, not a general polynomial root solver.
/// Exact rational event gains and Routh counts are independent of the plot.
class RootLocusStudy {
  RootLocusStudy._(this.cubic, this.b, this.c, this.min, this.max, this.gain) {
    if (_cmp(min, _f(0)) < 0 ||
        _cmp(max, min) <= 0 ||
        _cmp(gain, min) < 0 ||
        _cmp(gain, max) > 0 ||
        (cubic && b.n.sign <= 0)) {
      throw const FormatException(
        'Use 0 ≤ min < max, selected gain within range, and positive cubic shift.',
      );
    }
    for (final value in [b, c, min, max]) {
      if (value.n.abs().toString().length > 16 ||
          value.d.toString().length > 16 ||
          _num(value).abs() > 1e6 ||
          (!value.isZero && _num(value).abs() < 1e-6)) {
        throw const FormatException(
          'Use bounded classroom inputs (nonzero magnitude 1e-6 to 1e6).',
        );
      }
    }
    if (gain.n.abs().toString().length > 60 || gain.d.toString().length > 60) {
      throw const FormatException('Selected gain has too many exact digits.');
    }
    if (_num(max) <= _num(min))
      throw const FormatException('Gain interval is too narrow to display.');
  }
  final bool cubic;
  // Quadratic: b, c; cubic: b is the positive shift a, c=0.
  final SpanFraction b, c, min, max, gain;
  static const maxSourceLength = 4096;
  static const quadraticExample =
      'Root locus: quadratic [1,4,3]; min=0; max=4; gain=1';
  static const cubicExample =
      'Root locus: cubic shift=1; min=0; max=27; gain=1';
  static const boundaryExample =
      'Root locus: cubic shift=1; min=0; max=27; gain=8';
  static const rightExample =
      'Root locus: cubic shift=1; min=0; max=27; gain=27';
  static const originExample =
      'Root locus: quadratic [1,2,-3]; min=0; max=6; gain=3';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*root locus\s*:', caseSensitive: false).hasMatch(s);
  static RootLocusStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request is too long.');
    final m = RegExp(
      r'^\s*root locus\s*:\s*(?:quadratic\s*\[\s*1\s*,([^,\]]+),([^,\]]+)\]|cubic\s+shift\s*=\s*([^;]+))\s*;\s*min\s*=\s*([^;]+);\s*max\s*=\s*([^;]+);\s*gain\s*=\s*([^;]+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (s.length > maxSourceLength || m == null)
      throw const FormatException(
        'Use a monic quadratic [1,b,c] or cubic shift=a, then min=…; max=…; gain=….',
      );
    SpanFraction p(String s) => parseExactControlCoefficient(s);
    return RootLocusStudy._(
      m[3] != null,
      p(m[3] ?? m[1]!),
      m[3] != null ? _f(0) : p(m[2]!),
      p(m[4]!),
      p(m[5]!),
      p(m[6]!),
    );
  }

  String get family => cubic ? 'Shifted cubic' : 'Monic quadratic';
  String get request =>
      'Root locus: ${cubic ? 'cubic shift=$b' : 'quadratic [1,$b,$c]'}; min=$min; max=$max; gain=$gain';
  List<SpanFraction> get denominator =>
      cubic ? [_f(1), _f(3) * b, _f(3) * b * b, b * b * b] : [_f(1), b, c];
  RouthStabilityStudy get characteristic => RouthStabilityStudy([
    ...denominator.take(denominator.length - 1),
    denominator.last + gain,
  ]);
  late final analysis = characteristic.analysis;
  String get summary => '$family · K=$gain · ${analysis.classification}';
  SpanFraction get meeting => cubic ? _f(0) : b * b / _f(4) - c;
  SpanFraction get boundary => cubic ? _f(8) * b * b * b : _f(0) - c;
  String get boundaryLabel => cubic
      ? 'Imaginary-axis pair at K=$boundary'
      : b.isZero
      ? 'For b=0, complex roots remain on the imaginary axis; origin at K=$boundary'
      : 'Origin root at K=$boundary';
  String get meetingLabel => cubic
      ? 'Triple starting pole at K=0'
      : 'Repeated root at K=$meeting (if K ≥ 0)';
  RootLocusStudy withGain(SpanFraction k) =>
      RootLocusStudy._(cubic, b, c, min, max, k);
  String get nyquistRequest =>
      'Nyquist criterion: [$gain]/[${denominator.join(",")}]; min=0.01; max=100; probe=1';
  List<LocusPole> polesAt(SpanFraction k) {
    if (k.n.sign < 0) throw const FormatException('Gain must be nonnegative.');
    if (cubic) {
      final r = math.pow(_num(k), 1 / 3).toDouble(), a = _num(b);
      if (k.isZero) return List.filled(3, LocusPole(-a, 0, '−($b)'));
      final display = '∛($k)';
      final re = _num(k - boundary) / (2 * (r * r + 2 * a * r + 4 * a * a));
      return [
        LocusPole(-a - r, 0, '−($b) − $display'),
        LocusPole(
          re,
          math.sqrt(3) * r / 2,
          '−($b) + $display/2 + i√3·$display/2',
        ),
        LocusPole(
          re,
          -math.sqrt(3) * r / 2,
          '−($b) + $display/2 − i√3·$display/2',
        ),
      ];
    }
    final center = (_f(0) - b) / _f(2), delta = meeting - k, x = _num(center);
    if (delta.isZero) return List.filled(2, LocusPole(x, 0, '$center'));
    final q = math.sqrt(_num(delta).abs());
    if (delta.n.sign < 0)
      return [
        LocusPole(x, q, '$center + i√(${_f(0) - delta})'),
        LocusPole(x, -q, '$center − i√(${_f(0) - delta})'),
      ];
    // Use the product to avoid catastrophic subtraction near an origin root.
    var plus = x + q, minus = x - q;
    final product = _num(c + k);
    if (x >= 0 && plus != 0) minus = product / plus;
    if (x < 0 && minus != 0) plus = product / minus;
    return [
      LocusPole(plus, 0, '$center + √($delta)'),
      LocusPole(minus, 0, '$center − √($delta)'),
    ];
  }

  List<LocusPole> get poles => polesAt(gain);
  SpanFraction gainAt(int step) {
    if (step < 0 || step > 120)
      throw const FormatException('Gain step is outside the interval.');
    return min + (max - min) * _f(step) / _f(120);
  }

  late final tracks = () {
    final values = <SpanFraction>{
      for (var i = 0; i <= 120; i++) gainAt(i),
      gain,
      if (_cmp(meeting, min) >= 0 && _cmp(meeting, max) <= 0) meeting,
      if (_cmp(boundary, min) >= 0 && _cmp(boundary, max) <= 0) boundary,
    }.toList()..sort(_cmp);
    final points = values.map(polesAt).toList();
    return List.generate(
      denominator.length - 1,
      (i) => points.map((p) => p[i]).toList(),
    );
  }();
}
