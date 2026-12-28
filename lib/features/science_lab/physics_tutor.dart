import 'dart:math' as math;

import 'algebra_tutor.dart';
import 'formula_engine.dart';
import 'formula_solve.dart';
import 'written_solve_problem.dart';

/// Tiny deterministic tutor for the explicitly supported written SI
/// inverse problems. It never infers unknown units or missing quantities.
class PhysicsTutor implements PracticeTutor {
  PhysicsTutor._(this.question, List<TutorStep> steps)
    : steps = List.unmodifiable(steps);
  @override
  final WrittenSolveProblem question;
  @override
  final List<TutorStep> steps;
  @override
  bool get hasRadicalRoots => false;
  @override
  bool get isPhysics => true;

  @override
  PhysicsTutor? focus(Iterable<TutorKind> kinds) {
    final selected = kinds.toSet();
    final subset = steps.where((s) => selected.contains(s.kind)).toList();
    return subset.isEmpty || subset.length != selected.length
        ? null
        : PhysicsTutor._(question, subset);
  }

  /// Bounded written templates contain at most six fractional decimal
  /// places. Recover the actual given decimal unambiguously.
  static TutorFraction? _given(double value) {
    if (!value.isFinite || value < 0 || value > 999999.999999) return null;
    final text = value.toStringAsFixed(6);
    return double.parse(text) == value ? TutorFraction.tryParse(text) : null;
  }

  static BigInt _sqrtFloor(BigInt value) {
    if (value < BigInt.two) return value;
    var lo = BigInt.one, hi = BigInt.one << ((value.bitLength + 1) ~/ 2);
    while (lo < hi) {
      final m = (lo + hi + BigInt.one) >> 1;
      if (m * m <= value) {
        lo = m;
      } else {
        hi = m - BigInt.one;
      }
    }
    return lo;
  }

  static TutorFraction? _exactSqrt(TutorFraction v) {
    final n = _sqrtFloor(v.n), d = _sqrtFloor(v.d);
    return n * n == v.n && d * d == v.d ? TutorFraction(n, d) : null;
  }

  /// Nonnegative quantity rounded to nearest requested decimal, ties up.
  /// For roots, compare squares against the exact half-step using BigInt,
  /// rather than testing approximate floating-point equality.
  static String _rounded(
    TutorFraction value, {
    required bool sqrt,
    required int digits,
  }) {
    final scale = BigInt.from(10).pow(digits);
    BigInt n;
    if (sqrt) {
      final scaled = value.n * scale * scale;
      n = _sqrtFloor(scaled ~/ value.d);
      final halfway = BigInt.two * n + BigInt.one;
      if (BigInt.from(4) * scaled >= value.d * halfway * halfway)
        n += BigInt.one;
    } else {
      final scaled = value.n * scale;
      n = scaled ~/ value.d;
      if (BigInt.two * (scaled % value.d) >= value.d) n += BigInt.one;
    }
    final text = n.toString().padLeft(digits + 1, '0');
    return '${text.substring(0, text.length - digits)}.${text.substring(text.length - digits)}';
  }

  static PhysicsTutor? fromProblem(WrittenSolveProblem? q) {
    if (q == null || q.isBalance) return null;
    final scene = q.model.scene;
    final axis = q.unknown;
    // Do not repurpose arbitrary formula models as physics questions.
    final spec = switch ((scene, axis)) {
      (FormulaScene.weight, 'm') => (
        fixed: 'g',
        desired: 'Mass (m)',
        knownA: 'Weight (F)',
        knownB: 'Gravitational acceleration (g)',
        rearrangement: 'm = F/g',
        wrong1: 'm = F·g',
        wrong2: 'm = g/F',
        operation: 'Divide weight by gravitational acceleration. This leaves kilograms.',
        numerator: 'Weight F (N)',
        denominator: 'Gravitational acceleration g (m/s²)',
        squared: false,
      ),
      (FormulaScene.force, 'a') => (
        fixed: 'm',
        desired: 'Acceleration (a)',
        knownA: 'Net force (F)',
        knownB: 'Mass (m)',
        rearrangement: 'a = F/m',
        wrong1: 'a = F·m',
        wrong2: 'a = m/F',
        operation: 'Divide net force by mass. Newtons per kilogram are m/s².',
        numerator: 'Net force F (N)',
        denominator: 'Mass m (kg)',
        squared: false,
      ),
      (FormulaScene.kinetic, 'v') => (
        fixed: 'm',
        desired: 'Speed (v)',
        knownA: 'Kinetic energy (K)',
        knownB: 'Mass (m)',
        rearrangement: 'v = √(2K/m)',
        wrong1: 'v = 2K/m',
        wrong2: 'v = √(K/(2m))',
        operation: 'Multiply the energy by two, divide by mass, then take the nonnegative square root because speed is a magnitude.',
        numerator: 'Twice the energy 2K (J)',
        denominator: 'Mass m (kg)',
        squared: true,
      ),
      (FormulaScene.circuit, 'R') => (
        fixed: 'I',
        desired: 'Resistance (R)',
        knownA: 'Voltage (V)',
        knownB: 'Current (I)',
        rearrangement: 'R = V/I',
        wrong1: 'R = V·I',
        wrong2: 'R = I/V',
        operation:
            'Divide voltage by nonzero current. Volts per ampere are ohms.',
        numerator: 'Voltage V (V)',
        denominator: 'Current I (A)',
        squared: false,
      ),
      (FormulaScene.pressure, 'A') => (
        fixed: 'F',
        desired: 'Contact area (A)',
        knownA: 'Average contact pressure (P)',
        knownB: 'Normal force (F)',
        rearrangement: 'A = F/P',
        wrong1: 'A = P/F',
        wrong2: 'A = F·P',
        operation: 'Multiply both sides of P = F/A by the positive area, then divide by the nonzero pressure. Newtons per pascal are square metres.',
        numerator: 'Normal force F (N)',
        denominator: 'Pressure P (Pa)',
        squared: false,
      ),
      (FormulaScene.power, 'I') => (
        fixed: 'V',
        desired: 'Current (I)',
        knownA: 'Electrical power (P)',
        knownB: 'Voltage (V)',
        rearrangement: 'I = P/V',
        wrong1: 'I = P·V',
        wrong2: 'I = V/P',
        operation: 'Divide electrical power by nonzero voltage. Watts per volt are amperes.',
        numerator: 'Electrical power P (W)',
        denominator: 'Voltage V (V)',
        squared: false,
      ),
      (FormulaScene.density, 'V') => (
        fixed: 'm',
        desired: 'Volume (V)',
        knownA: 'Density (ρ)',
        knownB: 'Mass (m)',
        rearrangement: 'V = m/ρ',
        wrong1: 'V = ρ/m',
        wrong2: 'V = m·ρ',
        operation: 'Multiply both sides of ρ = m/V by the positive volume, then divide by the nonzero density. Kilograms divided by kilograms per cubic metre give cubic metres.',
        numerator: 'Mass m (kg)',
        denominator: 'Density ρ (kg/m³)',
        squared: false,
      ),
      (FormulaScene.momentum, 'm') => (
        fixed: 'v',
        desired: 'Mass (m)',
        knownA: 'Momentum magnitude (p)',
        knownB: 'Speed (v)',
        rearrangement: 'm = p/v',
        wrong1: 'm = p·v',
        wrong2: 'm = v/p',
        operation: 'Divide momentum magnitude by nonzero speed. The remaining unit is kilograms.',
        numerator: 'Momentum p (kg·m/s)',
        denominator: 'Speed v (m/s)',
        squared: false,
      ),
      (FormulaScene.wave, 'L') => (
        fixed: 'f',
        desired: 'Wavelength (λ)',
        knownA: 'Wave speed (v)',
        knownB: 'Frequency (f)',
        rearrangement: 'λ = v/f',
        wrong1: 'λ = v·f',
        wrong2: 'λ = f/v',
        operation: 'Divide wave speed by nonzero frequency. Metres per second divided by cycles per second give metres.',
        numerator: 'Wave speed v (m/s)',
        denominator: 'Frequency f (Hz)',
        squared: false,
      ),
      _ => null,
    };
    if (spec == null) return null;
    final fixedVariable = q.model.variables
        .where((v) => v.symbol == spec.fixed)
        .firstOrNull;
    final fixedValue = q.values[spec.fixed];
    if (fixedVariable == null || fixedValue == null || fixedValue <= 0)
      return null;
    final givenA = _given(q.target), givenB = _given(fixedValue);
    if (givenA == null || givenB == null || givenB.n == BigInt.zero)
      return null;
    // Pressure and density already have the unknown in the original
    // denominator. Their rearrangement reverses the given-output/fixed-input
    // roles; treating them as ordinary products would teach the wrong answer.
    final reciprocal =
        scene == FormulaScene.pressure || scene == FormulaScene.density;
    final divisor = reciprocal ? givenA : givenB;
    if (divisor.n == BigInt.zero) return null;
    final numerator = reciprocal
        ? givenB
        : spec.squared
        ? givenA * TutorFraction(BigInt.two, BigInt.one)
        : givenA;
    final divided = numerator / divisor;
    final exact = spec.squared ? _exactSqrt(divided) : divided;
    final value = spec.squared ? math.sqrt(divided.value) : divided.value;
    // The same original solver must verify a unique admissible candidate.
    // A degenerate zero-current case, unresolved result, or out-of-model
    // value gets no coached answer rather than a guessed physical result.
    final solved = FormulaSolver.solve(
      model: q.model,
      axis: axis,
      values: q.values,
      target: q.target,
      lower: q.lower,
      upper: q.upper,
    );
    if (solved.status != FormulaSolveStatus.unique ||
        solved.solutions.length != 1 ||
        !value.isFinite ||
        value < q.lower ||
        value > q.upper ||
        (solved.solutions.single.value - value).abs() >
            1e-10 * math.max(value.abs(), 1e-12))
      return null;
    // Use more decimal places for small nonzero quantities to avoid rounding
    // a tiny positive result to zero. The question states the precision.
    final digits = value > 0 && value < 1e-6
        ? 9
        : value > 0 && value < .001
        ? 6
        : 3;
    final rounded = _rounded(divided, sqrt: spec.squared, digits: digits);
    final exactText = exact?.toString();
    final exactAllowed =
        exactText != null && TutorFraction.tryParse(exactText) != null
        ? exactText
        : null;
    final symbol = scene == FormulaScene.wave ? 'λ' : axis;
    final unit = q.variable.unit,
        unitA = q.model.unit,
        unitB = fixedVariable.unit;
    final seed = q.source.codeUnits.fold(0, (a, b) => a + b);
    List<String> rotate(List<String> items, int salt) {
      final start = (seed + salt) % items.length;
      return [...items.skip(start), ...items.take(start)];
    }

    final steps = <TutorStep>[
      TutorStep(
        TutorKind.unknownQuantity,
        'Identify the unknown',
        'Which physical quantity is the question asking you to find?',
        const ['Unknown'],
        [spec.desired],
        choices: rotate([spec.knownA, spec.desired, spec.knownB], 0),
        rule: 'Read the question’s request, not just the values it provides.',
        detail:
            '${spec.knownA} and ${spec.knownB} are given. Identify the quantity that is missing.',
      ),
      TutorStep(
        TutorKind.knownQuantities,
        'Record the given values',
        'Enter only the two supplied numerical values, using the labelled SI units.',
        ['${spec.knownA} ($unitA)', '${spec.knownB} ($unitB)'],
        [givenA.toString(), givenB.toString()],
        rule: 'Read the amounts together with their units. Do not substitute a sample or default.',
        detail:
            'The given output uses $unitA and the other given quantity uses $unitB.',
        fieldDetails: [
          'Look for the number followed by $unitA in the original question.',
          'Look for the number followed by $unitB in the original question.',
        ],
      ),
      TutorStep(
        TutorKind.rearrange,
        'Rearrange the equation',
        'Which rearrangement isolates $symbol in ${q.model.equation}?',
        const ['Rearrangement'],
        [spec.rearrangement],
        choices: rotate([spec.wrong1, spec.wrong2, spec.rearrangement], 1),
        rule: spec.squared
            ? 'Undo multiplication by mass and one half, then undo the square.'
            : reciprocal
            ? 'Multiply both sides by the unknown positive denominator, then divide by the given nonzero output.'
            : 'Undo multiplication by dividing both sides by the known factor.',
        detail: spec.operation,
      ),
      TutorStep(
        TutorKind.substitute,
        'Substitute the known values',
        'Enter the numerator and denominator of ${spec.squared ? "the expression inside the square root" : "the rearranged division"}.',
        [spec.numerator, spec.denominator],
        [numerator.toString(), divisor.toString()],
        rule: 'Put the given quantities into the isolated expression in the correct order.',
        detail: spec.operation,
        fieldDetails: [
          spec.squared
              ? 'Use twice the given kinetic energy, not the unmodified energy.'
              : 'Use the given ${(reciprocal ? spec.knownB : spec.knownA).toLowerCase()}, not the denominator.',
          'Use the given ${(reciprocal ? spec.knownA : spec.knownB).toLowerCase()} as the divisor.',
        ],
      ),
      if (spec.squared)
        TutorStep(
          TutorKind.squaredQuantity,
          'Calculate the speed squared',
          'Evaluate 2K/m exactly (m²/s²). Use a fraction if necessary.',
          const ['v² (m²/s²)'],
          [divided.toString()],
          rule:
              'Divide the numerator by the mass before taking the square root.',
          detail:
              'Use (${numerator}) / (${givenB}). This is speed squared, not speed.',
        ),
      TutorStep(
        TutorKind.calculateQuantity,
        'Calculate the unknown',
        'Enter the numerical value in $unit rounded to the nearest ${digits} decimal places${exactAllowed != null ? ", or an exact equivalent fraction" : ""}.${spec.squared ? " Speed is nonnegative." : ""}',
        ['$symbol ($unit)'],
        [rounded],
        exactAlternative: exactAllowed,
        rule: spec.squared
            ? 'Take the nonnegative square root of speed squared.'
            : 'Evaluate the rearranged division, then round only at the end.',
        detail: spec.squared
            ? 'Take √(${divided}) and round to $digits decimal places.'
            : 'Divide (${numerator}) by (${divisor}) and round to $digits decimal places.',
      ),
      TutorStep(
        TutorKind.siUnit,
        'Check the SI unit',
        'Which SI unit belongs to the quantity you calculated?',
        const ['Final unit'],
        [unit],
        choices: rotate([unitB, unit, unitA], 2),
        rule: 'Work out the dimensions of the rearranged expression, not the units of just one input.',
        detail: spec.operation,
      ),
    ];
    // If a rare bounded problem's exact intermediate cannot be represented in
    // the tutor's numeric-input grammar, refuse it rather than creating an
    // impossible step.
    if (steps.any(
      (s) =>
          s.choices.isEmpty &&
          s.expected.any((v) => TutorFraction.tryParse(v) == null),
    ))
      return null;
    return PhysicsTutor._(q, steps);
  }
}
