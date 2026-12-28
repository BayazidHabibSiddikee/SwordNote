import 'dart:math';

import 'dc_circuit_study.dart';

enum DcExamTarget {
  resistance,
  current,
  firstVoltage,
  secondCurrent,
  power,
  missingResistance,
  supplyVoltage,
  resistanceFromGraph,
}

/// An offline question whose numeric answer comes from the same ideal
/// circuit model used in the interactive explorer.
class DcExamQuestion {
  DcExamQuestion(this.circuit, this.target) {
    if (target == DcExamTarget.missingResistance && circuit.voltage == 0) {
      throw ArgumentError('A nonzero supply is needed to infer resistance.');
    }
  }
  final DcCircuitStudy circuit;
  final DcExamTarget target;

  String get quantity => switch (target) {
    DcExamTarget.resistance => 'equivalent resistance',
    DcExamTarget.current => 'total current',
    DcExamTarget.firstVoltage => 'voltage across R₁',
    DcExamTarget.secondCurrent => 'current through R₂',
    DcExamTarget.power => 'total power',
    DcExamTarget.missingResistance => 'unknown resistance R₂',
    DcExamTarget.supplyVoltage => 'supply voltage',
    DcExamTarget.resistanceFromGraph => 'equivalent resistance from the graph',
  };
  String get unit => switch (target) {
    DcExamTarget.resistance ||
    DcExamTarget.missingResistance ||
    DcExamTarget.resistanceFromGraph => 'Ω',
    DcExamTarget.current || DcExamTarget.secondCurrent => 'A',
    DcExamTarget.firstVoltage || DcExamTarget.supplyVoltage => 'V',
    DcExamTarget.power => 'W',
  };
  double get answer => switch (target) {
    DcExamTarget.resistance => circuit.equivalentResistance,
    DcExamTarget.current => circuit.totalCurrent,
    DcExamTarget.firstVoltage => circuit.first.voltage,
    DcExamTarget.secondCurrent => circuit.second.current,
    DcExamTarget.power => circuit.totalPower,
    DcExamTarget.missingResistance => circuit.r2,
    DcExamTarget.supplyVoltage => circuit.voltage,
    DcExamTarget.resistanceFromGraph => circuit.equivalentResistance,
  };
  bool get hasGraph => target == DcExamTarget.resistanceFromGraph;
  double get graphCurrent => 12 / circuit.equivalentResistance;
  String get currentGiven => number(circuit.totalCurrent);

  String get prompt {
    final c = circuit;
    if (target == DcExamTarget.missingResistance) {
      return 'A ${c.topology.name} circuit has R₁ = ${number(c.r1)} Ω, '
          'unknown R₂ and a supply of ${number(c.voltage)} V. '
          'The total current is approximately $currentGiven A. Find R₂ in Ω.';
    }
    if (target == DcExamTarget.supplyVoltage) {
      return 'R₁ = ${number(c.r1)} Ω and R₂ = ${number(c.r2)} Ω are in '
          '${c.topology.name}. Total current is approximately $currentGiven A. '
          'Find the supply voltage in V.';
    }
    if (hasGraph) {
      return 'The ideal current–voltage graph passes through (0 V, 0 A) '
          'and (12 V, approximately ${number(graphCurrent)} A). '
          'Find the equivalent resistance in Ω.';
    }
    return 'Two resistors, R₁ = ${number(circuit.r1)} Ω and R₂ = ${number(circuit.r2)} Ω, '
        'are connected in ${circuit.topology.name} across ${number(circuit.voltage)} V. '
        'Find the $quantity in $unit.';
  }

  String get resistanceRule =>
      circuit.isSeries ? 'Rₑq = R₁ + R₂' : 'Rₑq = R₁R₂ / (R₁ + R₂)';
  String get method => switch (target) {
    DcExamTarget.resistance => resistanceRule,
    DcExamTarget.current => '$resistanceRule; then I = V / Rₑq',
    DcExamTarget.firstVoltage =>
      circuit.isSeries
          ? '$resistanceRule; then I = V / Rₑq and V₁ = IR₁'
          : 'Both branches have the supply voltage: V₁ = V',
    DcExamTarget.secondCurrent =>
      circuit.isSeries
          ? '$resistanceRule; then I₂ = I = V / Rₑq'
          : 'Both branches have the supply voltage: I₂ = V / R₂',
    DcExamTarget.power => '$resistanceRule; then I = V / Rₑq and P = VI',
    DcExamTarget.missingResistance =>
      circuit.isSeries
          ? 'Rₑq = V/I; then R₂ = Rₑq − R₁'
          : 'I₂ = I − V/R₁; then R₂ = V/I₂',
    DcExamTarget.supplyVoltage => '$resistanceRule; then V = IRₑq',
    DcExamTarget.resistanceFromGraph =>
      'Slope = ΔI/ΔV = 1/Rₑq; take its reciprocal.',
  };
  List<String> get hints => [
    if (hasGraph)
      'The vertical axis is current and the horizontal axis is voltage.'
    else if (circuit.isSeries)
      'In a series circuit, current is the same through both resistors.'
    else
      'In a parallel circuit, each branch has the same voltage.',
    method,
  ];
  List<String> get solution {
    final s = circuit;
    final v = number(s.voltage), a = number(s.r1), b = number(s.r2);
    final r = number(s.equivalentResistance), i = number(s.totalCurrent);
    if (target == DcExamTarget.missingResistance) {
      return [
        if (s.isSeries) ...[
          'Rₑq = V/I ≈ $v / $i = $r Ω',
          'R₂ = Rₑq − R₁ ≈ $r − $a Ω',
        ] else ...[
          'I₁ = V/R₁ ≈ $v / $a = ${number(s.first.current)} A',
          'I₂ = I − I₁ ≈ $i − ${number(s.first.current)} = ${number(s.second.current)} A',
          'R₂ = V/I₂ ≈ $v / ${number(s.second.current)} Ω',
        ],
        'Answer: $b Ω',
      ];
    }
    if (target == DcExamTarget.supplyVoltage) {
      return ['$resistanceRule ≈ $r Ω', 'V = IRₑq ≈ $i × $r V', 'Answer: $v V'];
    }
    if (hasGraph) {
      return [
        'Slope = ΔI/ΔV ≈ ${number(graphCurrent)} / 12 A/V',
        'Rₑq = 1/slope ≈ 12 / ${number(graphCurrent)} Ω',
        'Answer: $r Ω',
      ];
    }
    return [
      circuit.isSeries
          ? 'Rₑq = $a + $b = $r Ω'
          : 'Rₑq = ($a × $b) / ($a + $b) = $r Ω',
      if (target != DcExamTarget.resistance) 'I = $v / $r ≈ $i A',
      if (target == DcExamTarget.firstVoltage)
        circuit.isSeries ? 'V₁ = I × R₁ ≈ $i × $a V' : 'V₁ = $v V',
      if (target == DcExamTarget.secondCurrent)
        circuit.isSeries ? 'I₂ = I ≈ $i A' : 'I₂ = $v / $b A',
      if (target == DcExamTarget.power) 'P = V × I ≈ $v × $i W',
      'Answer: ${number(answer)} $unit',
    ];
  }

  static String number(double x) => x == x.roundToDouble()
      ? x.toStringAsFixed(0)
      : double.parse(x.toStringAsPrecision(6)).toString();

  /// Numeric SI answer only. Accept decimals and one simple fraction; reject
  /// nonfinite values, wrong units, negative values and division by zero.
  double? parseAnswer(String raw) {
    if (raw.length > 64) return null;
    final parts = raw.trim().split('/');
    if (parts.length > 2) return null;
    final n = double.tryParse(parts.first.trim());
    final d = parts.length == 2 ? double.tryParse(parts.last.trim()) : 1.0;
    if (n == null ||
        d == null ||
        !n.isFinite ||
        !d.isFinite ||
        n < 0 ||
        d <= 0) {
      return null;
    }
    final x = n / d;
    return x.isFinite ? x : null;
  }

  bool accepts(double value) =>
      value.isFinite &&
      value >= 0 &&
      (answer == 0 ? value == 0 : (value - answer).abs() <= answer.abs() * .01);

  static List<DcExamQuestion> get challengeBank => [
    DcExamQuestion(
      DcCircuitStudy(voltage: 12, r1: 3, r2: 9, topology: DcTopology.series),
      DcExamTarget.missingResistance,
    ),
    DcExamQuestion(
      DcCircuitStudy(voltage: 6, r1: 3, r2: 6, topology: DcTopology.parallel),
      DcExamTarget.missingResistance,
    ),
    DcExamQuestion(
      DcCircuitStudy(voltage: 8, r1: 2, r2: 6, topology: DcTopology.series),
      DcExamTarget.supplyVoltage,
    ),
    DcExamQuestion(
      DcCircuitStudy(voltage: 9, r1: 3, r2: 6, topology: DcTopology.parallel),
      DcExamTarget.supplyVoltage,
    ),
    DcExamQuestion(
      DcCircuitStudy(voltage: 6, r1: 2, r2: 4, topology: DcTopology.series),
      DcExamTarget.resistanceFromGraph,
    ),
    DcExamQuestion(
      DcCircuitStudy(voltage: 6, r1: 3, r2: 6, topology: DcTopology.parallel),
      DcExamTarget.resistanceFromGraph,
    ),
  ];

  static List<DcExamQuestion> get bank => [
    DcExamQuestion(
      DcCircuitStudy(voltage: 6, r1: 2, r2: 4, topology: DcTopology.series),
      DcExamTarget.resistance,
    ),
    DcExamQuestion(
      DcCircuitStudy(voltage: 9, r1: 3, r2: 6, topology: DcTopology.parallel),
      DcExamTarget.resistance,
    ),
    DcExamQuestion(
      DcCircuitStudy(voltage: 8, r1: 4, r2: 8, topology: DcTopology.series),
      DcExamTarget.current,
    ),
    DcExamQuestion(
      DcCircuitStudy(voltage: 12, r1: 2, r2: 6, topology: DcTopology.series),
      DcExamTarget.firstVoltage,
    ),
    DcExamQuestion(
      DcCircuitStudy(voltage: 6, r1: 2, r2: 4, topology: DcTopology.parallel),
      DcExamTarget.secondCurrent,
    ),
    DcExamQuestion(
      DcCircuitStudy(voltage: 6, r1: 3, r2: 6, topology: DcTopology.parallel),
      DcExamTarget.power,
    ),
  ];
}

enum DcExamOutcome { independent, withHelp, revealed }

/// No double scoring or skipping: an answer can be retried before completion.
class DcExamSession {
  DcExamSession({List<DcExamQuestion>? questions})
    : questions = List.unmodifiable(questions ?? DcExamQuestion.bank) {
    if (this.questions.isEmpty) {
      throw ArgumentError('A practice session needs at least one question.');
    }
  }

  final List<DcExamQuestion> questions;

  /// Keeps the concepts and difficulty while changing the numbers. Rejects
  /// candidates where the preceding answer would still be accepted, including
  /// equivalent circuits with different component values.
  DcExamSession fresh({Random? random}) {
    final rng = random ?? Random();
    return DcExamSession(
      questions: [for (final previous in questions) _variant(previous, rng)],
    );
  }

  static DcExamQuestion _variant(DcExamQuestion previous, Random random) {
    final candidates = <DcExamQuestion>[];
    for (var v = 2; v <= 12; v += 2) {
      for (var a = 2; a <= 12; a += 2) {
        for (var b = 3; b <= 15; b += 3) {
          final candidate = DcExamQuestion(
            DcCircuitStudy(
              voltage: v.toDouble(),
              r1: a.toDouble(),
              r2: b.toDouble(),
              topology: previous.circuit.topology,
            ),
            previous.target,
          );
          if (!candidate.accepts(previous.answer) &&
              !previous.accepts(candidate.answer)) {
            candidates.add(candidate);
          }
        }
      }
    }
    return candidates[random.nextInt(candidates.length)];
  }

  int index = 0;
  int hintsShown = 0;
  int incorrect = 0;
  final outcomes = <DcExamOutcome>[];
  bool get finished => index == questions.length;
  bool get resolved => !finished && outcomes.length > index;
  DcExamQuestion get question => questions[index];

  void hint() {
    if (!finished && !resolved && hintsShown < question.hints.length)
      hintsShown++;
  }

  bool check(double value) {
    if (finished || resolved || !value.isFinite || value < 0) return false;
    if (!question.accepts(value)) {
      incorrect++;
      return false;
    }
    outcomes.add(
      hintsShown == 0 && incorrect == 0
          ? DcExamOutcome.independent
          : DcExamOutcome.withHelp,
    );
    return true;
  }

  void reveal() {
    if (!finished && !resolved) outcomes.add(DcExamOutcome.revealed);
  }

  void next() {
    if (!resolved) return;
    index++;
    hintsShown = 0;
    incorrect = 0;
  }

  int count(DcExamOutcome outcome) =>
      outcomes.where((x) => x == outcome).length;
}
