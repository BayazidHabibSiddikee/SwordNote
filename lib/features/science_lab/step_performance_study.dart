import 'dart:math' as math;

import 'matrix_study.dart';
import 'transfer_response_study.dart';
import 'vector_span_study.dart';

double _d(SpanFraction f) => MatrixStudy.approximate(f);

/// Canonical zero-state step metrics for stable first/second order
/// constant-numerator systems (after exact cancellation). No inferred
/// settling from the last few plotted samples.
class StepPerformanceStudy {
  StepPerformanceStudy({
    required this.transfer,
    required this.tolerancePercent,
  }) {
    if (transfer.input != TransferInput.step ||
        transfer.initial.any((v) => v != 0) ||
        ![1, 2, 5, 10].contains(tolerancePercent)) {
      throw const FormatException(
        'Use a zero-state step and a 1, 2, 5 or 10 percent settling band.',
      );
    }
  }
  final TransferResponseStudy transfer;
  final int tolerancePercent;
  static const maxSourceLength = 1024;
  static const firstExample =
      'Performance: [1] / [1,2]; amplitude=1; t=5; tolerance=2';
  static const underExample =
      'Performance: [4] / [1,2,4]; amplitude=1; t=8; tolerance=2';
  static const criticalExample =
      'Performance: [1] / [1,2,1]; amplitude=1; t=8; tolerance=2';
  static const overExample =
      'Performance: [2] / [1,3,2]; amplitude=1; t=8; tolerance=5';
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*performance\s*:', caseSensitive: false).hasMatch(text);
  static StepPerformanceStudy parse(String text) {
    if (!looksLikeRequest(text) || text.length > maxSourceLength)
      throw const FormatException(
        'Use Performance: [1] / [1,2]; amplitude=1; t=5; tolerance=2.',
      );
    final m = RegExp(
      r'^\s*performance\s*:\s*(\[[^\[\]]+\])\s*/\s*(\[[^\[\]]+\])\s*;\s*amplitude\s*=\s*([^;]+)\s*;\s*t\s*=\s*([^;]+)\s*;\s*tolerance\s*=\s*(\d+)\s*$',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(text);
    if (m == null)
      throw const FormatException(
        'Write both descending coefficient lists, amplitude, horizon t and tolerance percent.',
      );
    final den = StudyMatrix.parseVector(m[2]!).height;
    if (den != 2 && den != 3)
      throw const FormatException(
        'First- or second-order denominator required.',
      );
    final s = TransferResponseStudy.parse(
      'Transfer: ${m[1]} / ${m[2]}; input=step; amplitude=${m[3]}; initial=[${List.filled(den - 1, 0).join(',')}]; t=${m[4]}',
    );
    return StepPerformanceStudy(
      transfer: s,
      tolerancePercent: int.parse(m[5]!),
    );
  }

  factory StepPerformanceStudy.fromTransfer(TransferResponseStudy s) =>
      StepPerformanceStudy(
        transfer: TransferResponseStudy(
          numerator: s.numerator,
          denominator: s.denominator,
          input: TransferInput.step,
          amplitude: s.input == TransferInput.free ? 1 : s.amplitude,
          initial: List.filled(s.order, 0),
          horizon: s.horizon,
        ),
        tolerancePercent: 2,
      );
  String get request =>
      'Performance: [${transfer.numerator.join(',')}] / [${transfer.denominator.join(',')}]; amplitude=${transfer.amplitude}; t=${transfer.horizon}; tolerance=$tolerancePercent';
  double get tolerance => tolerancePercent / 100;
  String? get unsupportedReason {
    if (!transfer.biboStable)
      return 'No asymptotically stable external transfer: a finite step-response limit is not guaranteed.';
    if (transfer.zeroTransfer ||
        transfer.amplitude == 0 ||
        transfer.stepFinal == null ||
        transfer.stepFinal!.isZero)
      return 'The output change is zero or undefined; normalized rise, overshoot and settling are undefined.';
    if (transfer.reducedNum.length > 1 &&
        transfer.reducedNum
            .take(transfer.reducedNum.length - 1)
            .any((v) => !v.isZero))
      return 'Nonconstant numerator (external zero) changes the canonical response. Use the transfer workbench for the actual curves; standard canonical metrics are not applied.';
    return null;
  }

  int get order => transfer.external.order;
  double? get naturalFrequency => order == 2 && transfer.external.q.n.sign > 0
      ? math.sqrt(_d(transfer.external.q))
      : null;
  double? get dampingRatio => naturalFrequency == null
      ? null
      : _d(transfer.external.p) / (2 * naturalFrequency!);
  String get regime {
    final p = transfer.external;
    if (p.order == 0) return 'Zero transfer';
    if (p.order == 1) return 'First-order';
    if (p.q.n.sign <= 0 || p.p.n.sign <= 0)
      return 'Non-asymptotic or unstable second-order';
    return p.discriminant.n.isNegative
        ? 'Underdamped'
        : p.discriminant.isZero
        ? 'Critically damped'
        : 'Overdamped';
  }

  bool get underdamped =>
      order == 2 && transfer.external.discriminant.n.isNegative;
  bool get critical => order == 2 && transfer.external.discriminant.isZero;
  double get _p => _d(transfer.external.p);
  double get _q => _d(transfer.external.q);
  double get _alpha => _p / 2;
  double get _gap => math.sqrt(_d(transfer.external.discriminant).abs());
  double get _beta => _gap / 2;
  double get _fast => (_p + _gap) / 2;
  double get _slow => _q / _fast;
  double? get timeConstant {
    if (!transfer.biboStable || order == 0) return null;
    if (order == 1) return 1 / _p;
    return underdamped || critical ? 1 / _alpha : 1 / _slow;
  }

  String get summary => '$regime · ${tolerancePercent}% band';

  // Error relative to signed final response. This normalizes negative
  // amplitude/gain consistently; numerator zeros are rejected above.
  // Stable exponential difference near coalescent real roots uses
  // expm1 divided by its argument, avoiding subtraction of near equals.
  double _oneMinusExpOverX(double x) {
    if (x.abs() < 1e-4) {
      final x2 = x * x;
      return 1 - x / 2 + x2 / 6 - x2 * x / 24 + x2 * x2 / 120;
    }
    return (1 - math.exp(-x)) / x;
  }

  double _sinc(double x) {
    if (x.abs() < 1e-4) {
      final x2 = x * x;
      return 1 - x2 / 6 + x2 * x2 / 120;
    }
    return math.sin(x) / x;
  }

  double normalizedError(double t) {
    if (t < 0 || !t.isFinite || unsupportedReason != null)
      throw const FormatException(
        'Canonical metrics require a stable nonzero constant-numerator step.',
      );
    if (t == 0) return 1;
    if (order == 1) return math.exp(-_p * t);
    if (critical) return math.exp(-_alpha * t) * (1 + _alpha * t);
    if (underdamped) {
      final z = _beta * t;
      return math.exp(-_alpha * t) * (math.cos(z) + _alpha * t * _sinc(z));
    }
    final z = _gap * t;
    return math.exp(-_slow * t) * (1 + _slow * t * _oneMinusExpOverX(z));
  }

  double normalizedResponse(double t) => 1 - normalizedError(t);

  // Threshold crossing on a known descending envelope or the first
  // monotonic rise. The upper endpoint returned satisfies the inequality,
  // to numerical rounding, rather than treating a plot sample as proof.
  double _cross(double Function(double) f, double threshold, double upper) {
    var lo = 0.0, hi = upper;
    if (f(hi) > threshold)
      throw const FormatException(
        'Could not bracket the threshold at numerical precision.',
      );
    for (var i = 0; i < 90; i++) {
      final mid = lo + (hi - lo) / 2;
      if (f(mid) > threshold)
        lo = mid;
      else
        hi = mid;
    }
    return hi;
  }

  double _bracket(
    double Function(double) f,
    double threshold,
    double seed, {
    double? ceiling,
  }) {
    var hi = ceiling == null ? seed : math.min(seed, ceiling);
    for (var i = 0; i < 120; i++) {
      if (f(hi) <= threshold) return hi;
      final next = ceiling == null ? hi * 2 : math.min(hi * 2, ceiling);
      if (next == hi || !next.isFinite) break;
      hi = next;
    }
    throw const FormatException(
      'Threshold crossing outside the numerical range.',
    );
  }

  late final StepMetrics metrics = _metrics();
  StepMetrics _metrics() {
    final reason = unsupportedReason;
    if (reason != null) return StepMetrics.unavailable(reason);
    try {
      if (order == 1) {
        final t10 = -math.log(.9) / _p,
            t90 = -math.log(.1) / _p,
            settling = -math.log(tolerance) / _p;
        return StepMetrics(
          t10: t10,
          t90: t90,
          overshootPercent: 0,
          settlingTime: settling,
          settlingBound: settling,
        );
      }
      final peak = underdamped ? math.pi / _beta : null;
      final seed = 1 / naturalFrequency!;
      double threshold(double p) => _cross(
        normalizedError,
        p,
        _bracket(normalizedError, p, seed, ceiling: peak),
      );
      final t10 = threshold(.9), t90 = threshold(.1);
      if (!underdamped) {
        final settle = threshold(tolerance);
        return StepMetrics(
          t10: t10,
          t90: t90,
          overshootPercent: 0,
          settlingTime: settle,
          settlingBound: settle,
        );
      }
      // Two independently valid bounds on |e(t)|. First uses the
      // sinusoid amplitude; second uses |sin(βt)|≤βt. The smaller
      // sufficient time remains a sufficient bound, not the first entry.
      final ratio = _alpha / _beta;
      final envelopeLog = .5 * math.log(1 + ratio * ratio);
      final sinusoidBound = (envelopeLog - math.log(tolerance)) / _alpha;
      double envelope(double t) => math.exp(-_alpha * t) * (1 + _alpha * t);
      final polyBound = _cross(
        envelope,
        tolerance,
        _bracket(envelope, tolerance, 1 / _alpha),
      );
      final bound = math.min(sinusoidBound, polyBound);
      final over = 100 * math.exp(-_alpha * peak!);
      // |e(kπ/β)|=exp(-α kπ/β). The last above-band extremum
      // uniquely locates the final crossing in its following interval.
      // Very large oscillation counts are intentionally not estimated.
      final last = -math.log(tolerance) / (_alpha * peak);
      double? settlement;
      if (last.isFinite && last <= 1e7) {
        var k = last.floor();
        while (k > 0 && math.exp(-_alpha * k * peak) <= tolerance) {
          k--;
        }
        while (math.exp(-_alpha * (k + 1) * peak) > tolerance) {
          k++;
        }
        var lo = k * peak, hi = (k + 1) * peak;
        // Verify bracket against formula before bisection. When rounding
        // makes the boundary ambiguous, preserve the envelope bound only.
        if (normalizedError(lo).abs() > tolerance &&
            normalizedError(hi).abs() <= tolerance) {
          for (var i = 0; i < 90; i++) {
            final mid = lo + (hi - lo) / 2;
            if (normalizedError(mid).abs() > tolerance)
              lo = mid;
            else
              hi = mid;
          }
          settlement = hi <= bound * (1 + 1e-9) ? hi : null;
        }
      }
      return StepMetrics(
        t10: t10,
        t90: t90,
        overshootPercent: over,
        peakTime: peak,
        settlingTime: settlement,
        settlingBound: bound,
        positiveOvershootBelowPrecision: over == 0,
      );
    } on FormatException catch (e) {
      return StepMetrics.unavailable(e.message);
    }
  }

  late final StepPlot plot = _plot();
  StepPlot _plot() {
    if (unsupportedReason != null) return StepPlot(const [], unsupportedReason);
    final horizon = transfer.horizon;
    if (horizon == 0) return const StepPlot([StepSample(0, 0)], null);
    var count = 160;
    if (underdamped) {
      count = math.max(count, (_beta * horizon * 12 / math.pi).ceil());
      if (count > 720)
        return const StepPlot(
          [],
          'The plotted interval contains too many cycles. Shorten the horizon; analytical metrics remain available.',
        );
    }
    return StepPlot(
      List.unmodifiable(
        List.generate(count + 1, (i) {
          final t = horizon * i / count;
          return StepSample(t, normalizedResponse(t));
        }),
      ),
      null,
    );
  }
}

class StepMetrics {
  const StepMetrics({
    required this.t10,
    required this.t90,
    required this.overshootPercent,
    this.peakTime,
    required this.settlingTime,
    required this.settlingBound,
    this.positiveOvershootBelowPrecision = false,
  }) : issue = null;
  const StepMetrics.unavailable(String message)
    : issue = message,
      t10 = null,
      t90 = null,
      overshootPercent = null,
      peakTime = null,
      settlingTime = null,
      settlingBound = null,
      positiveOvershootBelowPrecision = false;
  final double? t10,
      t90,
      overshootPercent,
      peakTime,
      settlingTime,
      settlingBound;
  final bool positiveOvershootBelowPrecision;
  final String? issue;
  double? get riseTime => t10 == null || t90 == null ? null : t90! - t10!;
}

class StepSample {
  const StepSample(this.time, this.normalized);
  final double time, normalized;
}

class StepPlot {
  const StepPlot(this.samples, this.issue);
  final List<StepSample> samples;
  final String? issue;
}
