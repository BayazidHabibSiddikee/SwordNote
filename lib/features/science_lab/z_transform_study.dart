import 'dart:math' as math;

import 'exact_control_coefficient.dart';
import 'frequency_response_study.dart';
import 'vector_span_study.dart';

SpanFraction _int(int n) => SpanFraction(BigInt.from(n), BigInt.one);
final _zero = _int(0), _one = _int(1);
final _cz = ComplexFraction(_zero, _zero), _co = ComplexFraction(_one, _zero);
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);
double zNumber(SpanFraction v) =>
    v.n.toDouble().isFinite && v.d.toDouble().isFinite
    ? v.n.toDouble() / v.d.toDouble()
    : v.n.sign * math.exp(ComplexFraction.logAbs(v));
SpanFraction _abs(SpanFraction x) => SpanFraction(x.n.abs(), x.d);
SpanFraction _pow(SpanFraction x, int k) =>
    k < 0 ? _one / _pow(x, -k) : SpanFraction(x.n.pow(k), x.d.pow(k));
ComplexFraction _add(ComplexFraction a, ComplexFraction b) =>
    ComplexFraction(a.real + b.real, a.imaginary + b.imaginary);
ComplexFraction _sub(ComplexFraction a, ComplexFraction b) =>
    ComplexFraction(a.real - b.real, a.imaginary - b.imaginary);
ComplexFraction _mul(ComplexFraction a, ComplexFraction b) => ComplexFraction(
  a.real * b.real - a.imaginary * b.imaginary,
  a.real * b.imaginary + a.imaginary * b.real,
);
ComplexFraction _real(SpanFraction x) => ComplexFraction(x, _zero);
ComplexFraction _power(ComplexFraction a, int k) {
  if (k < 0) return _power(_co.divide(a), -k);
  var result = _co, base = a;
  while (k > 0) {
    if (k.isOdd) result = _mul(result, base);
    k ~/= 2;
    if (k > 0) base = _mul(base, base);
  }
  return result;
}

String exactComplexText(ComplexFraction? z) {
  if (z == null) return 'undefined';
  if (z.imaginary.isZero) return z.real.toString();
  return '${z.real} ${z.imaginary.n.sign < 0 ? "−" : "+"} ${_abs(z.imaginary)}i';
}

String briefExact(String text, [int max = 260]) => text.length <= max
    ? text
    : '${text.substring(0, max)}… [exact value in worksheet]';

enum ZSequenceKind { finite, right, left }

enum ZRocKind { whole, punctured, exterior, interior, puncturedInterior }

class ZSample {
  const ZSample(this.index, this.value);
  final int index;
  final SpanFraction value;
}

/// Exact bilateral Z transform for finite support and one-sided geometric
/// sequences. The region of convergence is part of the transform.
class ZTransformStudy {
  ZTransformStudy._(
    this.kind,
    Iterable<SpanFraction> values,
    this.a,
    this.amplitude,
    this.shift,
    this.from,
    this.to,
    this.z,
    this.index,
  ) : values = List.unmodifiable(values) {
    if (from < -24 ||
        to > 24 ||
        from >= to ||
        index < from ||
        index > to ||
        shift < -16 ||
        shift > 16 ||
        (kind == ZSequenceKind.finite &&
            (this.values.isEmpty ||
                this.values.length > 25 ||
                shift + this.values.length - 1 > 24)) ||
        (kind == ZSequenceKind.left && a.isZero) ||
        [...this.values, a, amplitude, z.real, z.imaginary].any(
          (v) =>
              v.n.abs().toString().length > 6 ||
              v.d.toString().length > 6 ||
              _cmp(_abs(v), _int(100)) > 0,
        )) {
      throw const FormatException(
        'Use bounded fractions (six digits per part, magnitude ≤100), shift −16…16, window −24…24, and nonzero base for left-sided sequences.',
      );
    }
    samples;
    probeValue;
    partial;
    omitted;
    selected;
  }
  final ZSequenceKind kind;
  final List<SpanFraction> values;
  final SpanFraction a, amplitude;
  final int shift, from, to, index;
  final ComplexFraction z;
  static const maxSourceLength = 4096;
  static const finiteExample =
      'Z transform: samples=[1,2,3]; start=-1; from=-4; to=5; z=(2,0); index=0';
  static const rightExample =
      'Z transform: right; a=1/2; amp=1; shift=0; from=-4; to=10; z=(2,0); index=3';
  static const leftExample =
      'Z transform: left; a=1/2; amp=-1; shift=0; from=-8; to=4; z=(1/4,0); index=-2';
  static const outsideExample =
      'Z transform: right; a=1/2; amp=1; shift=0; from=-4; to=10; z=(1/4,0); index=2';
  static const complexExample =
      'Z transform: right; a=-1/2; amp=1; shift=0; from=-3; to=8; z=(0,1); index=3';
  static const delayExample =
      'Z transform: left; a=2; amp=1; shift=2; from=-6; to=5; z=(0,0); index=1';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*z transform\s*:', caseSensitive: false).hasMatch(s);
  static ZTransformStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*z transform\s*:\s*(?:samples\s*=\s*\[([^\[\]]+)\]\s*;\s*start\s*=\s*([+\-]?\d+)|(right|left)\s*;\s*a\s*=\s*([^;]+);\s*amp\s*=\s*([^;]+);\s*shift\s*=\s*([+\-]?\d+))\s*;\s*from\s*=\s*([+\-]?\d+);\s*to\s*=\s*([+\-]?\d+);\s*z\s*=\s*\(([^,()]+),([^,()]+)\)\s*;\s*index\s*=\s*([+\-]?\d+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use finite samples=[…]; start=… or right/left; a=…; amp=…; shift=…; then from=…; to=…; z=(real,imaginary); index=….',
      );
    int idx(String x) {
      final n = int.tryParse(x);
      if (n == null)
        throw const FormatException('Use bounded integer indices.');
      return n;
    }

    final finite = m[1] != null;
    return ZTransformStudy._(
      finite
          ? ZSequenceKind.finite
          : m[3]!.toLowerCase() == 'right'
          ? ZSequenceKind.right
          : ZSequenceKind.left,
      finite ? m[1]!.split(',').map(parseExactControlCoefficient) : [],
      finite ? _zero : parseExactControlCoefficient(m[4]!),
      finite ? _zero : parseExactControlCoefficient(m[5]!),
      idx(m[2] ?? m[6]!),
      idx(m[7]!),
      idx(m[8]!),
      ComplexFraction(
        parseExactControlCoefficient(m[9]!),
        parseExactControlCoefficient(m[10]!),
      ),
      idx(m[11]!),
    );
  }

  String get request =>
      'Z transform: ${kind == ZSequenceKind.finite ? 'samples=[${values.join(",")}]; start=$shift' : '${kind.name}; a=$a; amp=$amplitude; shift=$shift'}; from=$from; to=$to; z=(${z.real},${z.imaginary}); index=$index';
  String get summary =>
      '${kind == ZSequenceKind.finite
          ? "Finite support"
          : kind == ZSequenceKind.right
          ? "Right-sided geometric"
          : "Left-sided geometric"} · ${to - from + 1} displayed samples';
  bool get finiteSupport =>
      kind == ZSequenceKind.finite ||
      amplitude.isZero ||
      (kind == ZSequenceKind.right && a.isZero);
  List<ZSample> get _support => kind == ZSequenceKind.finite
      ? [
          for (var i = 0; i < values.length; i++)
            if (!values[i].isZero) ZSample(shift + i, values[i]),
        ]
      : amplitude.isZero
      ? []
      : [ZSample(shift, amplitude)];
  SpanFraction sampleAt(int k) {
    if (kind == ZSequenceKind.finite) {
      final i = k - shift;
      return i >= 0 && i < values.length ? values[i] : _zero;
    }
    if (amplitude.isZero) return _zero;
    final n = k - shift;
    if (kind == ZSequenceKind.right && n < 0 ||
        kind == ZSequenceKind.left && n >= 0)
      return _zero;
    return amplitude * _pow(a, n);
  }

  late final samples = List.generate(
    to - from + 1,
    (i) => ZSample(from + i, sampleAt(from + i)),
    growable: false,
  );
  late final selected = sampleAt(index);
  SpanFraction? get radius => finiteSupport ? null : _abs(a);
  ZRocKind get roc => finiteSupport
      ? (_support.any((p) => p.index > 0) ? ZRocKind.punctured : ZRocKind.whole)
      : kind == ZSequenceKind.right
      ? ZRocKind.exterior
      : shift > 1
      ? ZRocKind.puncturedInterior
      : ZRocKind.interior;
  bool get originIncluded => roc == ZRocKind.whole || roc == ZRocKind.interior;
  bool get unitCircleIncluded => switch (roc) {
    ZRocKind.whole || ZRocKind.punctured => true,
    ZRocKind.exterior => _cmp(_one, radius!) > 0,
    _ => _cmp(_one, radius!) < 0,
  };
  String get rocLabel => switch (roc) {
    ZRocKind.whole => 'All finite z (including 0)',
    ZRocKind.punctured => 'All finite z except 0',
    ZRocKind.exterior => '|z| > $radius',
    ZRocKind.interior => '|z| < $radius (including 0)',
    ZRocKind.puncturedInterior => '0 < |z| < $radius',
  };
  bool get inRoc {
    if (z.isZero) return originIncluded;
    if (finiteSupport) return true;
    final r = radius!, c = _cmp(z.normSquared, r * r);
    return kind == ZSequenceKind.right ? c > 0 : c < 0;
  }

  bool get onBoundary =>
      !finiteSupport && _cmp(z.normSquared, radius! * radius!) == 0;
  String get formula {
    if (finiteSupport) {
      final list = _support;
      if (list.isEmpty) return 'X(z) = 0';
      return 'X(z) = ${list.map((s) => "(${s.value})·z^(${-s.index})").join(" + ")}';
    }
    return 'X(z) = (${kind == ZSequenceKind.right ? amplitude : _zero - amplitude})·z^(${1 - shift})/(z − ($a))';
  }

  ComplexFraction? _sum(Iterable<ZSample> entries) {
    var v = _cz;
    for (final p in entries) {
      if (p.value.isZero) continue;
      if (z.isZero) {
        if (p.index > 0) return null;
        if (p.index == 0) v = _add(v, _real(p.value));
        continue;
      }
      v = _add(v, _mul(_real(p.value), _power(z, -p.index)));
    }
    return v;
  }

  late final ComplexFraction? probeValue = () {
    if (!inRoc) return null;
    if (finiteSupport) return _sum(_support);
    if (z.isZero) return _real(sampleAt(0));
    final gain = kind == ZSequenceKind.right ? amplitude : _zero - amplitude;
    return _mul(_real(gain), _power(z, 1 - shift)).divide(_sub(z, _real(a)));
  }();
  late final partial = _sum(samples);
  late final ComplexFraction? omitted = probeValue == null || partial == null
      ? null
      : _sub(probeValue!, partial!);
  ZTransformStudy withIndex(int k) =>
      ZTransformStudy._(kind, values, a, amplitude, shift, from, to, z, k);
}
