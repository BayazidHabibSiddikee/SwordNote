import 'dart:math' as math;

import 'algebra_tutor.dart';
import 'hint_model_weights.dart';

/// Learned ranking of possible numeric mistake patterns. This is not a
/// language model, grade, diagnostic certainty, or new calculation engine.
enum HintIntent { sign, reorder, reciprocal, scale, precision, recalculate }

class AdaptiveHint {
  const AdaptiveHint(this.intent, this.text);
  final HintIntent intent;
  final String text;
}

/// 12 → 16 ReLU → 6 logits, quantized trained weights. Input values exist
/// only during inference; no learner data or prediction is persisted.
abstract final class HintModel {
  static int get parameterCount => HintModelWeights.parameterCount;

  /// Feature schema mirrors tools/train_hint_model.py. The mismatch index is
  /// determined with exact fractions, never floating comparison. Passing
  /// rounded floating values to the model cannot change the grade.
  static List<double> features(
    List<double> actual,
    List<double> target,
    int i,
  ) {
    final a = actual[i], t = target[i];
    double similarity(double x, double y) =>
        1 /
        (1 + 20 * (x - y).abs() / math.max(math.max(x.abs(), y.abs()), 1e-12));
    var r = 0.0,
        reciprocal = 0.0,
        factor2 = 0.0,
        factor10 = 0.0,
        sameMagnitude = 0.0;
    if (a != 0 && t != 0) {
      r = math.log(a.abs()) - math.log(t.abs());
      reciprocal = math.exp(-3 * (math.log(a.abs()) + math.log(t.abs())).abs());
      factor2 = math.exp(-6 * (r.abs() - math.log(2)).abs());
      factor10 = math.exp(-6 * (r.abs() - math.log(10)).abs());
      sameMagnitude = math.exp(-4 * r.abs());
    }
    var cross = 0.0, mutual = 0.0;
    for (var j = 0; j < target.length; j++) {
      if (j == i || target[j] == target[i]) continue;
      final match = similarity(a, target[j]);
      cross = math.max(cross, match);
      mutual = math.max(mutual, match * similarity(actual[j], t));
    }
    return [
      a * t < 0
          ? -1
          : a * t > 0
          ? 1
          : 0,
      (r / 4).clamp(-1.0, 1.0),
      sameMagnitude,
      reciprocal,
      factor2,
      factor10,
      cross,
      mutual,
      similarity(a, t),
      a == 0 ? 1 : 0,
      t == 0 ? 1 : 0,
      (target.length - 1) / 2,
    ];
  }

  /// Raw logits used by the deployment-parity checks. Not probabilities.
  static List<double> scores(List<double> x) {
    if (x.length != HintModelWeights.inputs || x.any((v) => !v.isFinite)) {
      return const [];
    }
    final h = List<double>.generate(HintModelWeights.hidden, (j) {
      var s = HintModelWeights.b1[j].toDouble();
      for (var i = 0; i < x.length; i++) {
        s += x[i] * HintModelWeights.w1[i * HintModelWeights.hidden + j];
      }
      return math.max(0.0, s * HintModelWeights.s1);
    });
    return List<double>.generate(HintModelWeights.outputs, (k) {
      var s = HintModelWeights.b2[k].toDouble();
      for (var j = 0; j < h.length; j++) {
        s += h[j] * HintModelWeights.w2[j * HintModelWeights.outputs + k];
      }
      return s * HintModelWeights.s2;
    });
  }

  /// Only a validated incorrect numeric submission may reach the model.
  /// Choices, incomplete/invalid input, unordered roots and correct answers
  /// deliberately use the existing exact tutor, not this learned classifier.
  static AdaptiveHint? advise(TutorStep step, List<String> entries) {
    if (step.choices.isNotEmpty ||
        step.unordered ||
        step.check(entries).status != TutorCheck.incorrect)
      return null;
    final parsed = entries.map(TutorFraction.tryParse).toList();
    final expected = step.expected.map(TutorFraction.tryParse).toList();
    if (parsed.any((e) => e == null) || expected.any((e) => e == null))
      return null;
    final actual = parsed.cast<TutorFraction>(),
        target = expected.cast<TutorFraction>();
    final alternative = step.exactAlternative == null
        ? null
        : TutorFraction.tryParse(step.exactAlternative!);
    if (alternative != null && target.length == 1) target[0] = alternative;
    final i = List.generate(
      target.length,
      (i) => i,
    ).firstWhere((i) => actual[i] != target[i], orElse: () => -1);
    if (i < 0) return null;
    final values = actual.map((v) => v.value).toList();
    final targets = target.map((v) => v.value).toList();
    final logits = scores(features(values, targets, i));
    if (logits.length != HintIntent.values.length) return null;
    final ranked = List.generate(logits.length, (i) => i)
      ..sort((a, b) => logits[b].compareTo(logits[a]));
    if (logits[ranked[0]] - logits[ranked[1]] < HintModelWeights.margin)
      return null;
    final intent = HintIntent.values[ranked.first];
    final a = actual[i], t = target[i];
    final field = step.fields[i];
    // A model suggestion is never itself evidence. Stronger statements
    // require exact consistency with the checked mistake. Otherwise return
    // no extra hint; the original operation/field hint remains available.
    switch (intent) {
      case HintIntent.sign:
        if (a.n == BigInt.zero ||
            t.n == BigInt.zero ||
            a.n.isNegative == t.n.isNegative)
          return null;
        return AdaptiveHint(
          intent,
          'Recheck the sign of $field before changing its magnitude. Track the signs through the operation.',
        );
      case HintIntent.reorder:
        final swapped = List.generate(
          target.length,
          (j) => j,
        ).any((j) => j != i && actual[j] == t && a == target[j] && a != t);
        if (!swapped) return null;
        return AdaptiveHint(
          intent,
          'Check the order of the entries. Match each supplied quantity or coefficient to its own label instead of exchanging fields.',
        );
      case HintIntent.reciprocal:
        if (a.n == BigInt.zero || t.n == BigInt.zero || a.n * t.n != a.d * t.d)
          return null;
        return AdaptiveHint(
          intent,
          'Recheck the fraction orientation for $field. Identify which quantity belongs above and which belongs below the fraction bar.',
        );
      case HintIntent.scale:
        if (a.n == BigInt.zero || t.n == BigInt.zero) return null;
        final ratio = a / t;
        if (!const ['2', '1/2', '10', '1/10'].contains(ratio.toString()))
          return null;
        return AdaptiveHint(
          intent,
          'Check whether a numerical multiplier or divisor was missed for $field. Apply the operation to the whole expression before rounding.',
        );
      case HintIntent.precision:
        final relative =
            (values[i] - targets[i]).abs() /
            math.max(values[i].abs(), targets[i].abs());
        if (!relative.isFinite || relative > .03) return null;
        return AdaptiveHint(
          intent,
          'Recheck precision for $field. Keep fractions exact during intermediate steps and round only if the current question requests it.',
        );
      case HintIntent.recalculate:
        return AdaptiveHint(
          intent,
          'Recompute $field one operation at a time. Compare the intermediate values with the rearranged expression or the collected coefficients.',
        );
    }
  }
}
