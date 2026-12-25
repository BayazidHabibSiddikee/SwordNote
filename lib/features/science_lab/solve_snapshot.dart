import 'formula_snapshot.dart';
import 'formula_solve.dart';

/// Exact learner inputs only; outcomes are recomputed on capture and decode.
class SolveStudySnapshot {
  SolveStudySnapshot._(
    this.formula,
    this.unknown,
    this.target,
    this.lower,
    this.upper,
    this.result,
  );
  final FormulaSnapshot formula;
  final String unknown;
  final double target, lower, upper;
  final FormulaSolveResult result;

  static bool canSave(FormulaSolveStatus status) => switch (status) {
    FormulaSolveStatus.unique ||
    FormulaSolveStatus.multiple ||
    FormulaSolveStatus.none ||
    FormulaSolveStatus.identity => true,
    _ => false,
  };

  factory SolveStudySnapshot.capture({
    required FormulaSnapshot formula,
    required String unknown,
    required double target,
    required double lower,
    required double upper,
  }) {
    final result = FormulaSolver.solve(
      model: formula.model,
      axis: unknown,
      values: formula.values,
      target: target,
      lower: lower,
      upper: upper,
    );
    if (!canSave(result.status)) {
      throw const FormatException('Invalid or unresolved solving study.');
    }
    return SolveStudySnapshot._(formula, unknown, target, lower, upper, result);
  }
}
