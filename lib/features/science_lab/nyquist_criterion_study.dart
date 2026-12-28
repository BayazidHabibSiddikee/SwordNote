import 'block_algebra_study.dart';
import 'frequency_response_study.dart';
import 'routh_stability_study.dart';
import 'vector_span_study.dart';

class PolynomialRootCounts {
  const PolynomialRootCounts(this.left, this.axis, this.right);
  final int left, axis, right;
  bool get strictHurwitz => right == 0 && axis == 0;
  static PolynomialRootCounts of(BlockPolynomial p) {
    if (p.isZero)
      throw const FormatException('Zero polynomial has no finite root count.');
    if (p.degree == 0) return const PolynomialRootCounts(0, 0, 0);
    final result = RouthStabilityStudy.fromPolynomial(p).analysis;
    return PolynomialRootCounts(result.left, result.axis, result.right);
  }

  PolynomialRootCounts operator -(PolynomialRootCounts other) =>
      PolynomialRootCounts(
        left - other.left,
        axis - other.axis,
        right - other.right,
      );
  bool operator ==(Object other) =>
      other is PolynomialRootCounts &&
      left == other.left &&
      axis == other.axis &&
      right == other.right;
  @override
  int get hashCode => Object.hash(left, axis, right);
  String get summary => 'Left $left · axis $axis · right $right';
}

/// Abstract mathematics only: explicitly assume unity negative feedback
/// around a proper rational L(s). The signed winding result is derived by the
/// argument principle for 1+L, never from a finite plotted polyline.
class NyquistCriterionStudy {
  NyquistCriterionStudy(this.loop);
  final FrequencyResponseStudy loop;
  static const stableExample =
      'Nyquist criterion: [1]/[1,1]; min=0.01; max=100; probe=1';
  static const unstableExample =
      'Nyquist criterion: [-2]/[1,1]; min=0.01; max=100; probe=1';
  static const stabilizedExample =
      'Nyquist criterion: [2]/[1,-1]; min=0.01; max=100; probe=1';
  static const boundaryExample =
      'Nyquist criterion: [-1]/[1,1]; min=0.01; max=100; probe=1';
  static const axisPoleExample =
      'Nyquist criterion: [1]/[1,0]; min=0.01; max=100; probe=1';
  static const canceledExample =
      'Nyquist criterion: [1,-1]/[1,0,-1]; min=0.01; max=100; probe=1';
  static const illPosedExample =
      'Nyquist criterion: [-1,0]/[1,1]; min=0.01; max=100; probe=1';
  late final originalCharacteristic = loop.denominator + loop.numerator;
  late final reducedCharacteristic =
      loop.reducedDenominator + loop.reducedNumerator;
  bool get identicallyZero => originalCharacteristic.isZero;
  bool get wellPosed =>
      !identicallyZero &&
      originalCharacteristic.degree == loop.denominator.degree;
  late final originalOpen = PolynomialRootCounts.of(loop.denominator);
  late final originalClosed = identicallyZero
      ? null
      : PolynomialRootCounts.of(originalCharacteristic);
  late final reducedOpen = PolynomialRootCounts.of(loop.reducedDenominator);
  late final reducedClosed = identicallyZero
      ? null
      : PolynomialRootCounts.of(reducedCharacteristic);
  late final canceledRoots = PolynomialRootCounts.of(loop.common);
  SpanFraction get limitOnePlusLoop =>
      loop.reducedNumerator.isZero ||
          loop.reducedNumerator.degree < loop.reducedDenominator.degree
      ? SpanFraction.one
      : SpanFraction.one +
            loop.reducedNumerator.lead / loop.reducedDenominator.lead;

  /// The original characteristic polynomial includes any canceled factors.
  /// Check addition of counts exactly for both characteristic polynomials.
  void verify() {
    final hidden = originalOpen - reducedOpen;
    if (hidden != canceledRoots)
      throw const FormatException(
        'Exact denominator counts disagree after reduction.',
      );
    if (!identicallyZero) {
      final closed = originalClosed! - reducedClosed!;
      if (closed != canceledRoots)
        throw const FormatException(
          'Exact characteristic counts disagree after reduction.',
        );
    }
    if (wellPosed == limitOnePlusLoop.isZero)
      throw const FormatException(
        'Direct-feedthrough consistency check failed.',
      );
  }

  String? get contourIssue {
    if (identicallyZero)
      return '1+L is identically zero: unity feedback equation is singular.';
    if (!wellPosed)
      return 'Leading terms cancel: 1+L(∞)=0. Direct-feedthrough algebra is singular, so no ordinary Nyquist verdict.';
    if (reducedOpen.axis > 0 && reducedClosed!.axis > 0)
      return 'Reduced open-loop poles and characteristic roots lie on the imaginary axis; the simple contour is invalid.';
    if (reducedOpen.axis > 0)
      return 'Reduced open-loop poles lie on the imaginary axis (including DC). An indented contour is required.';
    if (reducedClosed!.axis > 0)
      return 'The reduced characteristic polynomial has imaginary-axis roots: the curve hits −1 on the contour.';
    return null;
  }

  /// Right-half-plane contour is clockwise: traverse −j∞→+j∞ and return on
  /// the right semicircle. Clockwise winding = Z − P (counterclockwise P − Z).
  int? get clockwise =>
      contourIssue == null ? reducedClosed!.right - reducedOpen.right : null;
  int? get counterclockwise => clockwise == null ? null : -clockwise!;
  bool get originalAxisCancellation => canceledRoots.axis > 0;
  bool get reducedStrictHurwitz =>
      wellPosed && (reducedClosed?.strictHurwitz ?? false);
  bool get originalStrictHurwitz =>
      wellPosed && (originalClosed?.strictHurwitz ?? false);
  String get interpretation {
    if (!wellPosed)
      return 'Ill-posed abstract feedback equation. Polynomial roots are not a closed-loop stability verdict.';
    if (reducedClosed!.axis > 0)
      return 'Reduced characteristic polynomial has boundary roots, not strictly Hurwitz.';
    if (reducedClosed!.right > 0)
      return 'Reduced characteristic polynomial has right-half-plane roots.';
    return 'Reduced characteristic polynomial is strictly Hurwitz.';
  }
}
