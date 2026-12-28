import 'dart:math' as math;

import 'frequency_crossover_study.dart';
import 'frequency_response_study.dart';
import 'vector_span_study.dart';

class NyquistCoordinate {
  const NyquistCoordinate(this.real, this.imaginary);
  final double real, imaginary;
  NyquistCoordinate get conjugate => NyquistCoordinate(real, -imaginary);
  static NyquistCoordinate? fromExact(ComplexFraction? value) {
    if (value == null) return null;
    final r = FrequencyResponseStudy.number(value.real),
        i = FrequencyResponseStudy.number(value.imaginary);
    if (!r.isFinite ||
        !i.isFinite ||
        r.abs() > 1e100 ||
        i.abs() > 1e100 ||
        (r == 0 && !value.real.isZero) ||
        (i == 0 && !value.imaginary.isZero))
      return null;
    return NyquistCoordinate(r, i);
  }
}

class NyquistSample {
  const NyquistSample(this.point, this.coordinate);
  final FrequencyPoint point;
  final NyquistCoordinate? coordinate;
  bool get breakBefore => point.poleBreakBefore;
}

class NyquistSegment {
  const NyquistSegment(this.from, this.to);
  final NyquistSample from, to;
}

class NyquistViewport {
  const NyquistViewport(this.centerReal, this.halfExtent);
  final double centerReal, halfExtent;
  bool includes(NyquistCoordinate p) =>
      (p.real - centerReal).abs() <= halfExtent &&
      p.imaginary.abs() <= halfExtent;
}

class NyquistStudy {
  NyquistStudy(this.response);
  final FrequencyResponseStudy response;
  static const semicircleExample =
      'Nyquist: [1]/[1,1]; min=0.01; max=100; probe=1';
  static const integratorExample =
      'Nyquist: [1]/[1,0]; min=0.1; max=10; probe=1';
  static const criticalExample =
      'Nyquist: [8]/[1,3,3,1]; min=0.1; max=10; probe=1';
  static const poleExample = 'Nyquist: [1]/[1,0,2]; min=0.1; max=10; probe=1';
  static const cancelExample =
      'Nyquist: [-1,0,-1]/[1,0,1]; min=0.01; max=100; probe=1';
  late final samples = List<NyquistSample>.unmodifiable(
    response.samples.map(
      (p) => NyquistSample(p, NyquistCoordinate.fromExact(p.response)),
    ),
  );
  late final critical = CriticalFrequencyAnalysis.compute(response);
  late final crossovers = CrossoverAnalysis.compute(response);
  ComplexFraction? get dc => response.at(SpanFraction.zero);
  SpanFraction get infinity =>
      response.reducedNumerator.isZero ||
          response.reducedNumerator.degree < response.reducedDenominator.degree
      ? SpanFraction.zero
      : response.reducedNumerator.lead / response.reducedDenominator.lead;
  ComplexFraction? atSigned(SpanFraction w) => response.at(w);
  late final fullViewport = NyquistViewport(
    0,
    1.08 *
        samples.fold<double>(1.25, (m, p) {
          final c = p.coordinate;
          return c == null
              ? m
              : math.max(m, math.max(c.real.abs(), c.imaginary.abs()));
        }),
  );
  static const criticalViewport = NyquistViewport(-1, 1.5);
  List<NyquistSegment> segments(NyquistViewport view) {
    final result = <NyquistSegment>[];
    for (var i = 1; i < samples.length; i++) {
      final a = samples[i - 1],
          b = samples[i],
          x = a.coordinate,
          y = b.coordinate;
      // Never bridge poles or offscreen samples. Zeroes are continuous
      // complex-plane points, unlike the Bode logarithmic magnitude.
      if (!b.breakBefore &&
          x != null &&
          y != null &&
          view.includes(x) &&
          view.includes(y)) {
        result.add(NyquistSegment(a, b));
      }
    }
    return List.unmodifiable(result);
  }

  int omitted(NyquistViewport view) => samples
      .where((p) => p.coordinate == null || !view.includes(p.coordinate!))
      .length;
}
