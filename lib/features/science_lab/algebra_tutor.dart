import 'balance_derivation.dart';
import 'bangla_numerals.dart';
import 'formula_solve.dart';
import 'written_solve_problem.dart';

/// Exact bounded learner input. No floating comparison, expression evaluation,
/// network request or ML weights are needed by the tutoring policy.
class TutorFraction {
  factory TutorFraction(BigInt n, BigInt d) {
    if (d == BigInt.zero) throw const FormatException('Zero denominator');
    if (d.isNegative) {
      n = -n;
      d = -d;
    }
    final gcd = n.gcd(d);
    return TutorFraction._(n ~/ gcd, d ~/ gcd);
  }
  const TutorFraction._(this.n, this.d);
  final BigInt n, d;
  static TutorFraction? tryParse(String raw) {
    if (raw.length > 64) return null;
    final s = normalizeBanglaNumerals(raw).trim().replaceAll('−', '-');
    final ratio = RegExp(r'^([+\-]?[0-9]{1,12})\s*/\s*([+\-]?[0-9]{1,12})$')
        .firstMatch(s);
    if (ratio != null) {
      final d = BigInt.parse(ratio[2]!);
      return d == BigInt.zero
          ? null
          : TutorFraction(BigInt.parse(ratio[1]!), d);
    }
    if (!RegExp(r'^[+\-]?(?:[0-9]{1,12}(?:\.[0-9]{1,12})?|\.[0-9]{1,12})$')
        .hasMatch(s))
      return null;
    final parts = s.split('.');
    final places = parts.length == 2 ? parts[1].length : 0;
    return TutorFraction(
      BigInt.parse(s.replaceAll('.', '')),
      BigInt.from(10).pow(places),
    );
  }

  TutorFraction operator -() => TutorFraction(-n, d);
  TutorFraction operator *(TutorFraction other) =>
      TutorFraction(n * other.n, d * other.d);
  TutorFraction operator /(TutorFraction other) =>
      TutorFraction(n * other.d, d * other.n);
  double get value => n.toDouble() / d.toDouble();
  @override
  bool operator ==(Object other) =>
      other is TutorFraction && n == other.n && d == other.d;
  @override
  int get hashCode => Object.hash(n, d);
  @override
  String toString() => d == BigInt.one ? n.toString() : '$n/$d';
}

enum TutorKind {
  collect,
  denominator,
  clear,
  discriminate,
  count,
  classify,
  roots,
  unknownQuantity,
  knownQuantities,
  rearrange,
  substitute,
  squaredQuantity,
  calculateQuantity,
  siUnit,
}

enum TutorCheck { invalid, incorrect, correct }

class TutorFeedback {
  const TutorFeedback(this.status, this.message);
  final TutorCheck status;
  final String message;
}

class TutorStep {
  TutorStep(
    this.kind,
    this.title,
    this.prompt,
    this.fields,
    this.expected, {
    this.choices = const [],
    this.unordered = false,
    required this.rule,
    required this.detail,
    this.fieldDetails = const [],
    this.exactAlternative,
  });
  final TutorKind kind;
  final String title, prompt, rule, detail;
  final List<String> fields, expected, choices, fieldDetails;
  final bool unordered;
  final String? exactAlternative;

  TutorFeedback check(List<String> inputs) {
    if (inputs.length != expected.length) {
      return const TutorFeedback(
        TutorCheck.invalid,
        'Complete every requested field.',
      );
    }
    if (choices.isNotEmpty) {
      if (!choices.contains(inputs.single)) {
        return const TutorFeedback(TutorCheck.invalid, 'Select one answer.');
      }
      return inputs.single == expected.single
          ? const TutorFeedback(
              TutorCheck.correct,
              'Correct. Continue to the next step.',
            )
          : const TutorFeedback(
              TutorCheck.incorrect,
              'Not quite. Use a hint and try again.',
            );
    }
    final actual = inputs.map(TutorFraction.tryParse).toList();
    if (actual.any((v) => v == null)) {
      return const TutorFeedback(
        TutorCheck.invalid,
        'Use an integer, decimal or fraction in every field; the denominator cannot be zero.',
      );
    }
    final target = expected.map((v) => TutorFraction.tryParse(v)!).toList();
    // A physics result may be entered as the requested rounded decimal or an
    // exactly equivalent fraction. No broad floating tolerance is applied.
    if (exactAlternative != null &&
        actual.length == 1 &&
        actual.single == TutorFraction.tryParse(exactAlternative!)) {
      return const TutorFeedback(TutorCheck.correct, 'Correct exact value.');
    }
    if (unordered) {
      final remaining = List.of(target);
      for (final a in actual) {
        if (!remaining.remove(a)) {
          return const TutorFeedback(
            TutorCheck.incorrect,
            'The complete root set is not right yet. Include each distinct root exactly once.',
          );
        }
      }
      return const TutorFeedback(TutorCheck.correct, 'Correct exact root set.');
    }
    for (var i = 0; i < target.length; i++) {
      if (actual[i] != target[i]) {
        if (target[i].n != BigInt.zero && actual[i] == -target[i]) {
          return TutorFeedback(
            TutorCheck.incorrect,
            'Check the sign of ${fields[i]}.',
          );
        }
        return TutorFeedback(
          TutorCheck.incorrect,
          kind == TutorKind.calculateQuantity
              ? 'Recheck the calculation and the requested rounding precision.'
              : 'Recheck ${fields[i]}. Use a hint if you are stuck.',
        );
      }
    }
    return const TutorFeedback(
      TutorCheck.correct,
      'Correct. Continue to the next step.',
    );
  }

  /// First hint names an operation. Later hints use the actual question and,
  /// when available, the first incorrect field. Answer reveal is a separate
  /// explicit learner action.
  String hint(int level, List<String> inputs) {
    if (level <= 1) return rule;
    if (fieldDetails.isNotEmpty && inputs.length == expected.length) {
      for (var i = 0; i < expected.length; i++) {
        if (TutorFraction.tryParse(inputs[i]) !=
            TutorFraction.tryParse(expected[i])) {
          return fieldDetails[i];
        }
      }
    }
    return detail;
  }

  String get answer =>
      [for (var i = 0; i < expected.length; i++) '${fields[i]}: ${expected[i]}']
          .join(' · ');
}

/// Tiny deterministic tutoring policy over exact algebra state, not a
/// generative model. It only tutors the validated Stage 94/95 equation subset.
abstract class PracticeTutor {
  WrittenSolveProblem get question;
  List<TutorStep> get steps;
  bool get hasRadicalRoots;
  bool get isPhysics;
  PracticeTutor? focus(Iterable<TutorKind> kinds);
}

class AlgebraTutor implements PracticeTutor {
  AlgebraTutor._(this.question, List<TutorStep> steps, this.hasRadicalRoots)
    : steps = List.unmodifiable(steps);
  final WrittenSolveProblem question;
  final List<TutorStep> steps;
  final bool hasRadicalRoots;
  @override
  bool get isPhysics => false;

  /// Focused re-practice keeps the original equation and canonical step order.
  AlgebraTutor? focus(Iterable<TutorKind> kinds) {
    final selected = kinds.toSet();
    final subset = steps.where((s) => selected.contains(s.kind)).toList();
    if (subset.isEmpty || subset.length != selected.length) return null;
    return AlgebraTutor._(
      question,
      subset,
      hasRadicalRoots && subset.any((s) => s.kind == TutorKind.count),
    );
  }

  static AlgebraTutor? fromProblem(WrittenSolveProblem? q) {
    if (q == null || !q.isBalance) return null;
    final p = q.model.exactQuadratic(q.unknown);
    final l = q.sides!.left.exactQuadratic(q.unknown);
    final r = q.sides!.right.exactQuadratic(q.unknown);
    if (p == null || l == null || r == null) return null;
    final solved = FormulaSolver.solve(
      model: q.model,
      axis: q.unknown,
      values: q.values,
      target: 0,
      lower: q.lower,
      upper: q.upper,
    );
    final worked = BalanceDerivation.tryBuild(
      problem: q,
      result: solved,
      lower: q.lower,
      upper: q.upper,
    );
    if (worked == null) return null;
    final axis = q.unknown;
    final d = p.denominator;
    final c = BigInt.from(p.scaled[0]),
        b = BigInt.from(p.scaled[1]),
        a = BigInt.from(p.scaled[2]);
    final zero = BigInt.zero;
    const labels = [
      'Quadratic coefficient (c₂)',
      'Linear coefficient (c₁)',
      'Constant (c₀)',
    ];
    String coefficient(List<double> coeff, int den, int i) =>
        TutorFraction(BigInt.from(coeff[i]), BigInt.from(den)).toString();
    final collected = [
      for (final i in [2, 1, 0]) coefficient(p.scaled, d, i),
    ];
    final integer = [
      for (final i in [2, 1, 0]) coefficient(p.scaled, 1, i),
    ];
    final steps = <TutorStep>[
      TutorStep(
        TutorKind.collect,
        'Collect the difference',
        'Subtract the right side from the left. Enter coefficients of ${axis}², $axis and the constant in that order. Use 0 for absent terms.',
        labels,
        collected,
        rule: 'Expand both sides and subtract corresponding terms. A missing term has coefficient zero.',
        detail: 'Subtract each matching coefficient on the right from the one on the left.',
        fieldDetails: [
          for (final i in [2, 1, 0])
            '${labels[2 - i]}: subtract the right coefficient (${coefficient(r.scaled, r.denominator, i)}) from the left coefficient (${coefficient(l.scaled, l.denominator, i)}).',
        ],
      ),
      if (d > 1) ...[
        TutorStep(
          TutorKind.denominator,
          'Find a common multiplier',
          'What is the smallest positive integer that clears the denominators of your collected coefficients?',
          const ['Multiplier'],
          ['$d'],
          rule: 'Use the least common multiple of the reduced fraction denominators.',
          detail:
              'Your collected coefficients are ${collected.join(', ')}. Find the least common multiple of their denominators.',
        ),
        TutorStep(
          TutorKind.clear,
          'Clear the denominators',
          'Multiply the difference by $d. Enter the new integer coefficients in the same order.',
          labels,
          integer,
          rule: 'Multiply every coefficient, including the constant, by the same positive number.',
          detail:
              'Multiply each of the collected coefficients by $d; do not change only the variable terms.',
          fieldDetails: [
            for (final (i, v) in collected.indexed)
              '${labels[i]}: multiply ($v) by $d.',
          ],
        ),
      ],
    ];
    if (a == zero && b == zero) {
      steps.add(
        TutorStep(
          TutorKind.classify,
          'Classify the equation',
          'All variable terms have canceled. What kind of equation remains?',
          const ['Classification'],
          [c == zero ? 'Identity' : 'No real solution'],
          choices: const ['Identity', 'No real solution'],
          rule: 'When the variable terms disappear, compare the remaining constant with zero.',
          detail: '0 = 0 is always true; a nonzero constant equal to zero is a contradiction.',
        ),
      );
    } else if (a == zero) {
      steps.add(
        TutorStep(
          TutorKind.roots,
          'Isolate the unknown',
          'Find the exact algebraic root (not restricted to the graph interval).',
          ['Value of $axis'],
          worked.exactRoots,
          rule: 'Subtract the constant from both sides, then divide by the nonzero linear coefficient.',
          detail:
              'The cleared coefficients give $b·$axis + ($c) = 0. Divide the negated constant by $b.',
        ),
      );
    } else {
      final delta = b * b - BigInt.from(4) * a * c;
      steps.add(
        TutorStep(
          TutorKind.discriminate,
          'Find the discriminant',
          'Calculate Δ = b² − 4ac for the cleared quadratic.',
          const ['Discriminant Δ'],
          ['$delta'],
          rule: 'Square the linear coefficient, then subtract four times the quadratic and constant coefficients.',
          detail: 'Use a = $a, b = $b, c = $c. Compute ($b)² − 4($a)($c).',
        ),
      );
      steps.add(
        TutorStep(
          TutorKind.count,
          'Count the real roots',
          'How many distinct real algebraic roots exist? Count a repeated root once.',
          const ['Distinct real roots'],
          [
            delta.isNegative
                ? '0'
                : delta == zero
                ? '1'
                : '2',
          ],
          choices: const ['0', '1', '2'],
          rule: 'Compare the discriminant with zero.',
          detail: 'A negative discriminant has no real roots, zero has one repeated root, and positive has two distinct roots.',
        ),
      );
      if (worked.exactRoots.isNotEmpty &&
          worked.exactRoots.every((v) => TutorFraction.tryParse(v) != null)) {
        steps.add(
          TutorStep(
            TutorKind.roots,
            'Find the exact roots',
            'Enter the exact real roots before applying any graph interval. Fractions are accepted; root order does not matter.',
            [
              for (var i = 0; i < worked.exactRoots.length; i++)
                '$axis root ${i + 1}',
            ],
            worked.exactRoots,
            unordered: worked.exactRoots.length > 1,
            rule: 'Use the quadratic formula: (−b ± √Δ)/(2a). A repeated root is entered only once.',
            detail:
                'Substitute b = $b, a = $a and Δ = $delta, then reduce the fractions.',
          ),
        );
      }
    }
    final radicals = worked.exactRoots.any(
      (v) => TutorFraction.tryParse(v) == null,
    );
    return AlgebraTutor._(q, steps, radicals);
  }
}
