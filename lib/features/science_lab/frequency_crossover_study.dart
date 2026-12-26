import 'dart:math' as math;

import 'block_algebra_study.dart';
import 'frequency_response_study.dart';
import 'nyquist_criterion_study.dart';
import 'vector_span_study.dart';

final _two = SpanFraction(BigInt.two, BigInt.one);
final _t = BlockPolynomial([SpanFraction.one, SpanFraction.zero]);
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);
BlockPolynomial _derivative(BlockPolynomial p) => p.degree == 0
    ? BlockPolynomial.zero
    : p.withCoefficients(
        List.generate(
          p.degree,
          (i) =>
              p.coefficients[i] *
              SpanFraction(BigInt.from(p.degree - i), BigInt.one),
        ),
      );
BlockPolynomial _squareFree(BlockPolynomial p) =>
    p.isZero ? p : p.exactDivide(BlockPolynomial.gcd(p, _derivative(p)));
BlockPolynomial _positiveScale(BlockPolynomial p) =>
    p.isZero ? p : p.scale(SpanFraction(p.lead.d, p.lead.n.abs()));

/// Polynomial in t=ω²: p(jω)=even(t)+jω odd(t).
({BlockPolynomial even, BlockPolynomial odd}) _parts(BlockPolynomial p) {
  final e = List.filled(p.degree ~/ 2 + 1, SpanFraction.zero);
  final o = List.filled(math.max(1, (p.degree + 1) ~/ 2), SpanFraction.zero);
  for (var i = 0; i < p.coefficients.length; i++) {
    final k = p.degree - i, h = k ~/ 2;
    final a = h.isEven
        ? p.coefficients[i]
        : SpanFraction.zero - p.coefficients[i];
    final target = k.isEven ? e : o;
    target[target.length - 1 - h] = a;
  }
  return (even: BlockPolynomial(e), odd: BlockPolynomial(o));
}

BlockPolynomial _norm(({BlockPolynomial even, BlockPolynomial odd}) p) =>
    p.even * p.even + _t * p.odd * p.odd;

/// Root intervals are exact, not decimal tolerances. A non-singleton
/// bracket contains exactly one distinct root in (lower,upper).
class CrossoverInterval {
  const CrossoverInterval(this.lower, this.upper);
  final SpanFraction lower, upper;
  bool get exact => lower == upper;
  SpanFraction get midpoint => (lower + upper) / _two;
  double get omega => math.exp(.5 * ComplexFraction.logAbs(midpoint));
  String get label => exact ? 't = $lower' : '$lower < t < $upper';
}

class _Sturm {
  _Sturm(BlockPolynomial p) : polynomial = _squareFree(p) {
    if (polynomial.isZero || polynomial.degree == 0) return;
    sequence.add(_positiveScale(polynomial));
    sequence.add(_positiveScale(_derivative(polynomial)));
    while (true) {
      final remainder = sequence[sequence.length - 2]
          .divide(sequence.last)
          .remainder;
      if (remainder.isZero) break;
      sequence.add(
        _positiveScale(remainder.scale(SpanFraction.zero - SpanFraction.one)),
      );
    }
  }
  final BlockPolynomial polynomial;
  final sequence = <BlockPolynomial>[];
  int _variation(Iterable<int> signs) {
    var last = 0, count = 0;
    for (final sign in signs) {
      if (sign == 0) continue;
      if (last != 0 && last != sign) count++;
      last = sign;
    }
    return count;
  }

  int at(SpanFraction x) => _variation(sequence.map((p) => p.at(x).n.sign));
  int get infinity => _variation(sequence.map((p) => p.lead.n.sign));
  // For square-free polynomials, variation at a root is its right limit.
  int get positiveCount => at(SpanFraction.zero) - infinity;
  int openClosed(SpanFraction a, SpanFraction b) => at(a) - at(b);
  bool rootAt(SpanFraction x) => sequence.isNotEmpty && polynomial.at(x).isZero;
  int closed(SpanFraction a, SpanFraction b) =>
      openClosed(a, b) + (rootAt(a) ? 1 : 0);

  List<CrossoverInterval> isolate(
    SpanFraction a,
    SpanFraction b, {
    _Sturm? avoid,
  }) {
    final roots = <CrossoverInterval>[];
    if (rootAt(a)) roots.add(CrossoverInterval(a, a));
    var budget = 8192;
    void split(SpanFraction lo, SpanFraction hi, int n, int depth) {
      if (n == 0) return;
      if (depth > 256 || --budget < 0)
        throw const FormatException(
          'Root isolation exceeded the exact worksheet budget; narrow the frequency range or simplify coefficients.',
        );
      if (n == 1 && rootAt(hi)) {
        roots.add(CrossoverInterval(hi, hi));
        return;
      }
      // Do not include an earlier root at the lower endpoint, or a root
      // of the sign-classification polynomial at either endpoint.
      final narrow =
          _cmp(
            (hi - lo) * SpanFraction(BigInt.from(10000000000), BigInt.one),
            lo,
          ) <=
          0;
      if (n == 1 &&
          narrow &&
          !rootAt(lo) &&
          (avoid == null || avoid.closed(lo, hi) == 0)) {
        roots.add(CrossoverInterval(lo, hi));
        return;
      }
      final mid = (lo + hi) / _two;
      final left = openClosed(lo, mid);
      if (left < 0 || left > n)
        throw const FormatException('Root-count consistency check failed.');
      split(lo, mid, left, depth + 1);
      split(mid, hi, n - left, depth + 1);
    }

    split(a, b, openClosed(a, b), 0);
    if (roots.length != closed(a, b))
      throw const FormatException('Root isolation count mismatch.');
    return List.unmodifiable(roots);
  }
}

enum CrossoverKind { unityGain, negativeReal }

enum CrossoverDirection {
  rising('Crossing: negative → positive'),
  falling('Crossing: positive → negative'),
  touchAbove('Tangency: positive on both sides'),
  touchBelow('Tangency: negative on both sides');

  const CrossoverDirection(this.label);
  final String label;
}

class CrossoverPoint {
  const CrossoverPoint({
    required this.interval,
    required this.kind,
    required this.direction,
    required this.originalUndefined,
    required this.multiplicity,
    this.phaseDegrees,
    this.gainDb,
  });
  final CrossoverInterval interval;
  final CrossoverKind kind;
  final CrossoverDirection direction;
  final int multiplicity;

  /// A canceled original denominator is singular at the algebraic root.
  final bool originalUndefined;
  final double? phaseDegrees, gainDb;
  bool get tangency => multiplicity.isEven;
}

class CrossoverAnalysis {
  CrossoverAnalysis._({
    required this.gainPolynomial,
    required this.phasePolynomial,
    required this.realPolynomial,
    required this.gainEverywhere,
    required this.phaseRealEverywhere,
    required this.globalUnityCount,
    required this.globalPhaseCandidates,
    required this.gain,
    required this.negativeReal,
    required this.positiveRealCount,
    required this.undefinedPhaseCount,
    required this.realAxisDescription,
  });
  final BlockPolynomial gainPolynomial, phasePolynomial, realPolynomial;
  final bool gainEverywhere, phaseRealEverywhere;
  final int? globalUnityCount, globalPhaseCandidates;
  final List<CrossoverPoint> gain, negativeReal;
  final int positiveRealCount, undefinedPhaseCount;
  final String? realAxisDescription;

  /// These are crossings of a mathematical reduced transfer. They do not
  /// establish a loop topology, closed-loop stability, or a unique margin.
  factory CrossoverAnalysis.compute(FrequencyResponseStudy study) {
    final n = _parts(study.reducedNumerator),
        d = _parts(study.reducedDenominator);
    final gainEq = _norm(n) - _norm(d);
    final imag = n.odd * d.even - n.even * d.odd;
    final real = n.even * d.even + _t * n.odd * d.odd;
    final lo = study.minimum * study.minimum,
        hi = study.maximum * study.maximum;
    final gainRoots = _Sturm(gainEq);
    final imagRoots = _Sturm(imag);
    final realRoots = _Sturm(real);
    // Remove all shared roots, not just one copy. At such roots the
    // imaginary and real product both vanish: phase is undefined.
    final validPhase = imag.isZero
        ? BlockPolynomial.zero
        : imagRoots.polynomial.exactDivide(
            BlockPolynomial.gcd(imagRoots.polynomial, real),
          );
    final phaseRoots = _Sturm(validPhase);
    final originalParts = _parts(study.denominator);
    final originalSingular = BlockPolynomial.gcd(
      originalParts.even,
      originalParts.odd,
    );
    // Only common roots with the equation can be original singularities.
    bool originalUndefined(BlockPolynomial equation, CrossoverInterval i) {
      final intersection = _Sturm(
        BlockPolynomial.gcd(_squareFree(equation), originalSingular),
      );
      return intersection.closed(i.lower, i.upper) > 0;
    }

    CrossoverPoint make(
      BlockPolynomial equation,
      CrossoverInterval i,
      CrossoverKind kind,
    ) {
      var multiplicity = 1;
      var derivative = _derivative(equation);
      bool vanishes(BlockPolynomial p) => i.exact
          ? p.at(i.lower).isZero
          : _Sturm(BlockPolynomial.gcd(_squareFree(equation), p))
                    .closed(i.lower, i.upper) >
                0;
      while (!derivative.isZero && vanishes(derivative)) {
        multiplicity++;
        derivative = _derivative(derivative);
      }
      final after = i.exact
          ? derivative.at(i.lower).n.sign
          : equation.at(i.upper).n.sign;
      if (after == 0)
        throw const FormatException('Could not determine crossing direction.');
      final direction = multiplicity.isEven
          ? (after > 0
                ? CrossoverDirection.touchAbove
                : CrossoverDirection.touchBelow)
          : (after > 0
                ? CrossoverDirection.rising
                : CrossoverDirection.falling);
      double? approximatePhase, approximateGain;
      try {
        final r = study.at(SpanFraction.decimal(i.omega));
        if (r != null && !r.isZero) {
          // Approximate midpoint evaluation is withheld if it fails even
          // the defining crossover condition. Exact counts remain valid.
          if (kind == CrossoverKind.unityGain && r.decibels.abs() < .01)
            approximatePhase = r.phaseDegrees;
          if (kind == CrossoverKind.negativeReal &&
              (r.phaseDegrees!.abs() - 180).abs() < .01)
            approximateGain = r.decibels;
        }
      } on FormatException {
        /* approximation is optional */
      }
      return CrossoverPoint(
        interval: i,
        kind: kind,
        direction: direction,
        multiplicity: multiplicity,
        originalUndefined: originalUndefined(equation, i),
        phaseDegrees: approximatePhase,
        gainDb: approximateGain,
      );
    }

    final gainPoints = <CrossoverPoint>[];
    if (!gainEq.isZero) {
      for (final root in gainRoots.isolate(lo, hi)) {
        gainPoints.add(make(gainEq, root, CrossoverKind.unityGain));
      }
    }
    final phasePoints = <CrossoverPoint>[];
    var positive = 0, undefined = 0;
    String? realAxisDescription;
    if (imag.isZero) {
      if (real.isZero) {
        realAxisDescription = 'Zero transfer: phase is undefined everywhere.';
      } else if (realRoots.closed(lo, hi) == 0) {
        realAxisDescription = real.at(lo).n.isNegative
            ? 'Negative real response throughout the displayed range: no isolated phase crossover.'
            : 'Positive real response throughout the displayed range: no negative-real phase crossover.';
      } else {
        realAxisDescription = 'Response is real wherever defined. It has zeros or poles in this range; negative-real intervals are not isolated phase crossovers.';
      }
    } else {
      undefined = imagRoots.closed(lo, hi) - phaseRoots.closed(lo, hi);
      // Avoid a root of real within the isolating interval to prove its sign.
      for (final root in phaseRoots.isolate(lo, hi, avoid: realRoots)) {
        final sign = real.at(root.midpoint).n.sign;
        if (sign == 0)
          throw const FormatException('Phase sign isolation failed.');
        if (sign < 0)
          phasePoints.add(make(imag, root, CrossoverKind.negativeReal));
        else
          positive++;
      }
    }
    return CrossoverAnalysis._(
      gainPolynomial: gainEq,
      phasePolynomial: imag,
      realPolynomial: real,
      gainEverywhere: gainEq.isZero,
      phaseRealEverywhere: imag.isZero,
      globalUnityCount: gainEq.isZero ? null : gainRoots.positiveCount,
      globalPhaseCandidates: imag.isZero ? null : phaseRoots.positiveCount,
      gain: List.unmodifiable(gainPoints),
      negativeReal: List.unmodifiable(phasePoints),
      positiveRealCount: positive,
      undefinedPhaseCount: undefined,
      realAxisDescription: realAxisDescription,
    );
  }
}

/// Exact reduced H(jω)=-1, independent of near-root phase/gain estimates.
class CriticalFrequencyPoint {
  const CriticalFrequencyPoint(this.interval, this.originalUndefined);
  final CrossoverInterval interval;
  final bool originalUndefined;
}

class CriticalFrequencyAnalysis {
  CriticalFrequencyAnalysis._(
    this.everywhere,
    this.globalCount,
    this.points,
    this.dcHit,
  );
  final bool everywhere;
  final int? globalCount;
  final List<CriticalFrequencyPoint> points;
  final bool dcHit;
  factory CriticalFrequencyAnalysis.compute(FrequencyResponseStudy s) {
    final sum = s.reducedNumerator + s.reducedDenominator;
    final dc = s.at(SpanFraction.zero);
    final dcHit =
        dc != null &&
        dc.real == SpanFraction.zero - SpanFraction.one &&
        dc.imaginary.isZero;
    if (sum.isZero)
      return CriticalFrequencyAnalysis._(true, null, const [], dcHit);
    final parts = _parts(sum);
    final equation = BlockPolynomial.gcd(parts.even, parts.odd);
    final roots = _Sturm(equation);
    final original = _parts(s.denominator);
    final shared = _Sturm(
      BlockPolynomial.gcd(
        roots.polynomial,
        BlockPolynomial.gcd(original.even, original.odd),
      ),
    );
    final intervals = roots.isolate(
      s.minimum * s.minimum,
      s.maximum * s.maximum,
    );
    return CriticalFrequencyAnalysis._(
      false,
      roots.positiveCount,
      List.unmodifiable(
        intervals.map(
          (i) => CriticalFrequencyPoint(i, shared.closed(i.lower, i.upper) > 0),
        ),
      ),
      dcHit,
    );
  }
}

enum FrequencyExtremumKind { peak, minimum, stationary }

class FrequencyExtremum {
  const FrequencyExtremum(
    this.interval,
    this.kind,
    this.originalUndefined,
    this.zeroNotch,
    this.gainDb,
  );
  final CrossoverInterval interval;
  final FrequencyExtremumKind kind;
  final bool originalUndefined, zeroNotch;
  final double? gainDb;
}

class HalfPowerPoint {
  const HalfPowerPoint(this.interval, this.direction, this.originalUndefined);
  final CrossoverInterval interval;
  final CrossoverDirection direction;
  final bool originalUndefined;
}

enum BandwidthStatus { finite, undefinedDc, poleInterrupts, noFiniteCutoff }

/// Resonance of a generic proper reduced rational function, not a feedback
/// or physical-system stability inference. Exact extrema and cutoff
/// classification use t=ω², not sampled plot slopes.
class ResonanceAnalysis {
  ResonanceAnalysis._({
    required this.a,
    required this.b,
    required this.stationaryPolynomial,
    required this.halfPowerPolynomial,
    required this.dcSquared,
    required this.infinitySquared,
    required this.flat,
    required this.poles,
    required this.dcPole,
    required this.globalStationaryCount,
    required this.extrema,
    required this.globalHalfPowerCount,
    required this.halfPower,
    required this.bandwidthStatus,
    required this.bandwidth,
  });
  final BlockPolynomial a, b, stationaryPolynomial;
  final BlockPolynomial? halfPowerPolynomial;
  final SpanFraction? dcSquared;
  final SpanFraction infinitySquared;
  final bool flat, dcPole;
  final int poles;
  final int? globalStationaryCount, globalHalfPowerCount;
  final List<FrequencyExtremum> extrema;
  final List<HalfPowerPoint> halfPower;
  final BandwidthStatus bandwidthStatus;
  final HalfPowerPoint? bandwidth;
  bool get unboundedGain => dcPole || poles > 0;
  static double db(SpanFraction magnitudeSquared) =>
      10 * ComplexFraction.logAbs(magnitudeSquared) / math.ln10;
  static const rcExample =
      'Resonance: [1]/[0.1,1]; min=0.1; max=1000; probe=10';
  static const peakExample =
      'Resonance: [10]/[1,2,10]; min=0.1; max=10; probe=1';
  static const allPassExample =
      'Resonance: [-1,1]/[1,1]; min=0.01; max=100; probe=1';
  static const zeroDcExample =
      'Resonance: [1,0]/[1,1]; min=0.01; max=100; probe=1';
  static const poleExample = 'Resonance: [1]/[1,0,2]; min=0.1; max=10; probe=1';
  static const tangentExample =
      'Resonance: [1,2,1]/[-1,2,1]; min=0.1; max=10; probe=1';
  static const bandGapExample =
      'Resonance: [1,0,4]/[1,2,4]; min=0.1; max=20; probe=1';

  factory ResonanceAnalysis.compute(FrequencyResponseStudy s) {
    // Norm-squared polynomials have degree ≤8; A'B−AB' can reach 15.
    // Only these internal polynomials use the explicit wider order bound.
    final a = BlockPolynomial.extended(
          _norm(_parts(s.reducedNumerator)).coefficients,
        ),
        b = BlockPolynomial.extended(
          _norm(_parts(s.reducedDenominator)).coefficients,
        );
    final a0 = a.at(SpanFraction.zero), b0 = b.at(SpanFraction.zero);
    final dc = b0.isZero ? null : a0 / b0;
    final infinity = a.isZero || a.degree < b.degree
        ? SpanFraction.zero
        : a.lead / b.lead;
    final stationary = _derivative(a) * b - a * _derivative(b);
    final poleRoots = _Sturm(b), positivePoles = poleRoots.positiveCount;
    final lo = s.minimum * s.minimum, hi = s.maximum * s.maximum;
    final originalParts = _parts(s.denominator);
    final originalSingular = BlockPolynomial.gcd(
      originalParts.even,
      originalParts.odd,
    );
    _Sturm sharedRoots(BlockPolynomial p, BlockPolynomial other) =>
        _Sturm(BlockPolynomial.gcd(_squareFree(p), other));
    bool hasRoot(_Sturm r, CrossoverInterval i) =>
        r.closed(i.lower, i.upper) > 0;
    final extrema = <FrequencyExtremum>[];
    int? stationaryCount;
    if (!stationary.isZero) {
      final sq = _squareFree(stationary);
      // Poles may appear as roots of the formal derivative numerator. Remove
      // every such distinct root before locating finite stationary points.
      final valid = sq.exactDivide(BlockPolynomial.gcd(sq, b));
      final roots = _Sturm(valid),
          cancellations = sharedRoots(valid, originalSingular),
          notches = sharedRoots(valid, a);
      stationaryCount = roots.positiveCount;
      for (final i in roots.isolate(lo, hi, avoid: poleRoots)) {
        final kind = _direction(stationary, i);
        final zero = hasRoot(notches, i), value = b.at(i.midpoint);
        double? gain;
        if (zero) {
          gain = double.negativeInfinity;
        } else if (!value.isZero) {
          try {
            final estimate = a.at(i.midpoint) / value;
            if (!estimate.n.isNegative && !estimate.isZero) gain = db(estimate);
          } on FormatException {
            /* keep exact root */
          }
        }
        extrema.add(
          FrequencyExtremum(
            i,
            kind == CrossoverDirection.falling
                ? FrequencyExtremumKind.peak
                : kind == CrossoverDirection.rising
                ? FrequencyExtremumKind.minimum
                : FrequencyExtremumKind.stationary,
            hasRoot(cancellations, i),
            zero,
            gain,
          ),
        );
      }
    }
    BlockPolynomial? halfEq;
    int? count;
    final half = <HalfPowerPoint>[];
    HalfPowerPoint? bandwidth;
    var status = BandwidthStatus.undefinedDc;
    if (dc != null && !dc.isZero) {
      halfEq = a.scale(_two * b0) - b.scale(a0);
      final roots = _Sturm(halfEq),
          cancel = sharedRoots(halfEq, originalSingular);
      count = roots.positiveCount;
      HalfPowerPoint point(CrossoverInterval i) =>
          HalfPowerPoint(i, _direction(halfEq!, i), hasRoot(cancel, i));
      for (final i in roots.isolate(lo, hi, avoid: poleRoots)) {
        half.add(point(i));
      }
      // A Cauchy bound is strictly larger than every positive real root.
      // Isolate globally to identify an endpoint even outside the plot.
      final bound = _strictRootBound(roots.polynomial);
      final global = roots
          .isolate(SpanFraction.zero, bound, avoid: poleRoots)
          .where((i) => !i.upper.isZero)
          .toList();
      if (global.length != count)
        throw const FormatException(
          "Global half-power count exceeds isolation bound.",
        );
      HalfPowerPoint? falling;
      for (final i in global) {
        final p = point(i);
        if (p.direction == CrossoverDirection.falling) {
          falling = p;
          break;
        }
      }
      if (falling != null &&
          poleRoots.openClosed(SpanFraction.zero, falling.interval.upper) ==
              0) {
        status = BandwidthStatus.finite;
        bandwidth = falling;
      } else if (positivePoles > 0) {
        status = BandwidthStatus.poleInterrupts;
      } else {
        status = BandwidthStatus.noFiniteCutoff;
      }
    }
    return ResonanceAnalysis._(
      a: a,
      b: b,
      stationaryPolynomial: stationary,
      halfPowerPolynomial: halfEq,
      dcSquared: dc,
      infinitySquared: infinity,
      flat: stationary.isZero,
      poles: positivePoles,
      dcPole: b0.isZero,
      globalStationaryCount: stationaryCount,
      extrema: List.unmodifiable(extrema),
      globalHalfPowerCount: count,
      halfPower: List.unmodifiable(half),
      bandwidthStatus: status,
      bandwidth: bandwidth,
    );
  }
  static SpanFraction _strictRootBound(BlockPolynomial p) {
    var max = SpanFraction.zero;
    for (final c in p.coefficients.skip(1)) {
      final ratio = c / p.lead, abs = SpanFraction(ratio.n.abs(), ratio.d);
      if (_cmp(abs, max) > 0) max = abs;
    }
    return max + _two;
  }

  static CrossoverDirection _direction(BlockPolynomial p, CrossoverInterval i) {
    int before, after;
    if (i.exact) {
      var d = p, multiplicity = 0;
      while (d.at(i.lower).isZero && !d.isZero) {
        d = _derivative(d);
        multiplicity++;
      }
      if (d.isZero)
        throw const FormatException('Could not classify a stationary root.');
      after = d.at(i.lower).n.sign;
      before = multiplicity.isEven ? after : -after;
    } else {
      before = p.at(i.lower).n.sign;
      after = p.at(i.upper).n.sign;
      if (before == 0 || after == 0)
        throw const FormatException(
          'Could not classify signs at isolated root.',
        );
    }
    return before == after
        ? (after > 0
              ? CrossoverDirection.touchAbove
              : CrossoverDirection.touchBelow)
        : after > 0
        ? CrossoverDirection.rising
        : CrossoverDirection.falling;
  }
}

class GainMarginCandidate {
  const GainMarginCandidate({
    required this.interval,
    required this.direction,
    required this.inView,
    required this.originalUndefined,
    required this.critical,
    required this.gainMarginDb,
  });
  final CrossoverInterval interval;
  final CrossoverDirection direction;
  final bool inView, originalUndefined, critical;
  final double? gainMarginDb;
  double? get factor {
    if (gainMarginDb == null) return null;
    final v = math.exp(gainMarginDb! * math.ln10 / 20);
    return v.isFinite && v > 0 ? v : null;
  }
}

class PhaseMarginCandidate {
  const PhaseMarginCandidate({
    required this.interval,
    required this.direction,
    required this.inView,
    required this.originalUndefined,
    required this.critical,
    required this.principalPhase,
    required this.continuousPhase,
  });
  final CrossoverInterval interval;
  final CrossoverDirection direction;
  final bool inView, originalUndefined, critical;
  final double? principalPhase, continuousPhase;

  /// Degree offset relative to the explicitly anchored −180 degree branch.
  double? get phaseMargin =>
      continuousPhase == null ? null : 180 + continuousPhase!;
}

/// Mathematical candidates for a specified abstract unity negative-feedback
/// loop. They are not a design instruction or a proof from a plotted curve.
class MarginAnalysis {
  MarginAnalysis._({
    required this.loop,
    required this.criterion,
    required this.unityContinuum,
    required this.realContinuum,
    required this.gain,
    required this.phase,
    required this.positiveReal,
    required this.excludedPhase,
    required this.dcUnity,
    required this.dcNegative,
    required this.infinityUnity,
    required this.infinityNegative,
    required this.phaseAnchor,
    required this.summaryIssue,
  });
  final FrequencyResponseStudy loop;
  final NyquistCriterionStudy criterion;
  final bool unityContinuum,
      realContinuum,
      dcUnity,
      dcNegative,
      infinityUnity,
      infinityNegative,
      phaseAnchor;
  final List<GainMarginCandidate> gain;
  final List<PhaseMarginCandidate> phase;
  final int positiveReal, excludedPhase;
  final String? summaryIssue;
  static const regularExample =
      'Margins: [2]/[1,3,3,1]; min=0.01; max=100; probe=1';
  static const wrappedExample =
      'Margins: [27]/[1,3,3,1]; min=0.1; max=10; probe=1';
  static const criticalExample =
      'Margins: [8]/[1,3,3,1]; min=0.01; max=100; probe=1';
  static const multipleExample =
      'Margins: [7.5]/[1,2,10]; min=2; max=3; probe=2';
  static const tangentExample =
      'Margins: [6]/[1,2,10]; min=0.1; max=10; probe=1';
  static const allPassExample =
      'Margins: [-1,1]/[1,1]; min=0.01; max=100; probe=1';
  static const poleExample = 'Margins: [1]/[1,0]; min=0.01; max=100; probe=1';
  bool get conventionalGainAvailable =>
      summaryIssue == null &&
      !realContinuum &&
      !unityContinuum &&
      phase.length <= 1 &&
      gain.length == 1 &&
      gain.single.direction == CrossoverDirection.rising &&
      gain.single.gainMarginDb != null &&
      gain.single.gainMarginDb! > 0 &&
      !gain.single.critical;
  bool get conventionalPhaseAvailable =>
      summaryIssue == null &&
      !unityContinuum &&
      !realContinuum &&
      gain.length <= 1 &&
      phase.length == 1 &&
      phase.single.direction == CrossoverDirection.falling &&
      !phase.single.critical &&
      phase.single.continuousPhase != null &&
      phase.single.continuousPhase! > -180 &&
      phase.single.continuousPhase! <= 0;
  double? get conventionalGainDb =>
      conventionalGainAvailable ? gain.single.gainMarginDb : null;
  double? get conventionalPhaseDegrees =>
      conventionalPhaseAvailable ? phase.single.phaseMargin : null;
  factory MarginAnalysis.compute(FrequencyResponseStudy s) {
    final criterion = NyquistCriterionStudy(s);
    criterion.verify();
    final n = _parts(s.reducedNumerator), d = _parts(s.reducedDenominator);
    final an = _norm(n), bn = _norm(d), q = an - bn;
    final i = n.odd * d.even - n.even * d.odd,
        r = n.even * d.even + _t * n.odd * d.odd;
    final gainRoots = _Sturm(q), imagRoots = _Sturm(i), realRoots = _Sturm(r);
    final validPhase = i.isZero
        ? BlockPolynomial.zero
        : imagRoots.polynomial.exactDivide(
            BlockPolynomial.gcd(imagRoots.polynomial, r),
          );
    final phaseRoots = _Sturm(validPhase);
    final shared = q.isZero
        ? validPhase
        : i.isZero
        ? BlockPolynomial.zero
        : BlockPolynomial.gcd(gainRoots.polynomial, validPhase);
    final sharedRoots = _Sturm(shared);
    final phaseAvoid = i.isZero
        ? realRoots
        : _Sturm(
            imagRoots.polynomial.exactDivide(
              BlockPolynomial.gcd(imagRoots.polynomial, gainRoots.polynomial),
            ),
          );
    final op = _parts(s.denominator);
    final originalSingular = BlockPolynomial.gcd(op.even, op.odd);
    final viewLo = s.minimum * s.minimum, viewHi = s.maximum * s.maximum;
    SpanFraction max(SpanFraction a, SpanFraction b) => _cmp(a, b) > 0 ? a : b;
    SpanFraction min(SpanFraction a, SpanFraction b) => _cmp(a, b) < 0 ? a : b;
    bool overlapRoot(_Sturm roots, CrossoverInterval x, CrossoverInterval y) {
      final lo = max(x.lower, y.lower), hi = min(x.upper, y.upper);
      return _cmp(lo, hi) <= 0 && roots.closed(lo, hi) > 0;
    }

    bool inView(_Sturm roots, CrossoverInterval x) =>
        overlapRoot(roots, x, CrossoverInterval(viewLo, viewHi));
    bool originalUndefined(_Sturm roots, CrossoverInterval x) =>
        _Sturm(BlockPolynomial.gcd(roots.polynomial, originalSingular))
            .closed(x.lower, x.upper) >
        0;
    List<CrossoverInterval> global(_Sturm roots, {_Sturm? avoid}) {
      if (roots.polynomial.isZero) return [];
      final bound = ResonanceAnalysis._strictRootBound(roots.polynomial);
      final values = roots
          .isolate(SpanFraction.zero, bound, avoid: avoid)
          .where((p) => !p.upper.isZero)
          .toList();
      if (values.length != roots.positiveCount)
        throw const FormatException(
          'Global crossover isolation could not be certified.',
        );
      return values;
    }

    double? gainDb(CrossoverInterval root) {
      final x = root.midpoint, num = an.at(x), den = bn.at(x);
      if (num.isZero || den.isZero || num.n.isNegative || den.n.isNegative)
        return null;
      return ResonanceAnalysis.db(num / den);
    }

    double? principal(CrossoverInterval root) {
      final x = root.midpoint, real = r.at(x), imag = i.at(x);
      if (real.isZero && imag.isZero) return null;
      final lr = ComplexFraction.logAbs(real),
          li = ComplexFraction.logAbs(imag) + .5 * ComplexFraction.logAbs(x),
          m = math.max(lr, li);
      return math.atan2(
            imag.n.sign * math.exp(li - m),
            real.n.sign * math.exp(lr - m),
          ) *
          180 /
          math.pi;
    }

    final dc = s.at(SpanFraction.zero);
    final dcUnity = dc != null && dc.normSquared == SpanFraction.one;
    final dcNegative = dc != null && dc.real.n.isNegative;
    final infinity =
        s.reducedNumerator.isZero ||
            s.reducedNumerator.degree < s.reducedDenominator.degree
        ? SpanFraction.zero
        : s.reducedNumerator.lead / s.reducedDenominator.lead;
    final infinityUnity =
        infinity == SpanFraction.one ||
        infinity == SpanFraction.zero - SpanFraction.one;
    final infinityNegative = infinity.n.isNegative;
    final zeroRoots = _Sturm(BlockPolynomial.gcd(n.even, n.odd));
    final poleRoots = _Sturm(BlockPolynomial.gcd(d.even, d.odd));
    final anchor =
        dc != null &&
        !dc.isZero &&
        dc.real.n.sign > 0 &&
        zeroRoots.positiveCount == 0 &&
        poleRoots.positiveCount == 0;
    final negative = <GainMarginCandidate>[];
    final classified = <({CrossoverInterval interval, int sign})>[];
    var positive = 0;
    for (final x in global(phaseRoots, avoid: realRoots)) {
      final sign = r.at(x.midpoint).n.sign;
      if (sign == 0)
        throw const FormatException('Could not certify the real-axis sign.');
      classified.add((interval: x, sign: sign));
      if (sign > 0) {
        positive++;
        continue;
      }
      final critical = q.isZero || sharedRoots.closed(x.lower, x.upper) > 0;
      final angle = principal(x), db = gainDb(x);
      final margin = critical
          ? 0.0
          : angle != null && (angle.abs() - 180).abs() < .01 && db != null
          ? -db
          : null;
      negative.add(
        GainMarginCandidate(
          interval: x,
          direction: ResonanceAnalysis._direction(i, x),
          inView: inView(phaseRoots, x),
          originalUndefined: originalUndefined(phaseRoots, x),
          critical: critical,
          gainMarginDb: margin,
        ),
      );
    }
    final phases = <PhaseMarginCandidate>[];
    for (final x in global(gainRoots, avoid: phaseAvoid)) {
      final same = classified
          .where((v) => overlapRoot(sharedRoots, v.interval, x))
          .toList();
      final isShared = same.isNotEmpty;
      final angle = isShared
          ? (same.single.sign < 0 ? -180.0 : 0.0)
          : principal(x);
      final db = gainDb(x);
      final critical =
          isShared && same.single.sign < 0 ||
          i.isZero && r.at(x.midpoint).n.isNegative;
      final accepted = critical
          ? -180.0
          : isShared || db != null && db.abs() < .01
          ? angle
          : null;
      double? continuous;
      if (anchor && !critical && accepted != null) {
        var turns = 0;
        for (final p in negative) {
          if (overlapRoot(sharedRoots, p.interval, x)) continue;
          bool earlier;
          if (_cmp(p.interval.upper, x.lower) <= 0)
            earlier = true;
          else if (_cmp(p.interval.lower, x.upper) >= 0)
            earlier = false;
          else {
            final end = min(p.interval.upper, x.lower);
            earlier =
                _cmp(p.interval.lower, end) <= 0 &&
                phaseRoots.closed(p.interval.lower, end) > 0;
            // The gain interval excludes every nonshared phase root. Shared
            // roots of other gain points cannot lie in this interval either.
            if (overlapRoot(phaseRoots, p.interval, x))
              throw const FormatException(
                'Phase branch order is ambiguous within the root isolation budget.',
              );
          }
          if (earlier) {
            if (p.direction == CrossoverDirection.rising) turns--;
            if (p.direction == CrossoverDirection.falling) turns++;
          }
        }
        continuous = accepted + 360 * turns;
      }
      phases.add(
        PhaseMarginCandidate(
          interval: x,
          direction: ResonanceAnalysis._direction(q, x),
          inView: inView(gainRoots, x),
          originalUndefined: originalUndefined(gainRoots, x),
          critical: critical,
          principalPhase: accepted,
          continuousPhase: continuous,
        ),
      );
    }
    String? summary;
    if (criterion.contourIssue != null)
      summary = criterion.contourIssue;
    else if (criterion.reducedOpen.right > 0 || !criterion.reducedStrictHurwitz)
      summary = 'The assumed reduced loop lacks a strictly stable open-loop and characteristic baseline.';
    else if (s.canceled)
      summary = 'Original factors are canceled; only reduced external candidates are shown.';
    else if (!anchor)
      summary = 'Continuous phase is not anchored to positive nonzero DC or crosses a frequency-axis zero/pole.';
    else if (s.reducedNumerator.degree >= s.reducedDenominator.degree)
      summary = 'This conservative single-margin lesson requires a strictly proper loop.';
    else if (dcUnity || dcNegative || infinityUnity || infinityNegative)
      summary = 'DC or high-frequency limit meets a boundary or negative-real direction; isolated finite points alone are insufficient.';
    return MarginAnalysis._(
      loop: s,
      criterion: criterion,
      unityContinuum: q.isZero,
      realContinuum: i.isZero,
      gain: List.unmodifiable(negative),
      phase: List.unmodifiable(phases),
      positiveReal: positive,
      excludedPhase: i.isZero
          ? 0
          : imagRoots.positiveCount - phaseRoots.positiveCount,
      dcUnity: dcUnity,
      dcNegative: dcNegative,
      infinityUnity: infinityUnity,
      infinityNegative: infinityNegative,
      phaseAnchor: anchor,
      summaryIssue: summary,
    );
  }
}
