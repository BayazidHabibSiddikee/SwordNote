import 'formula_snapshot.dart';
import 'formula_solve.dart';
import 'written_solve_problem.dart';

/// Exact learner inputs only; outcomes are recomputed on capture and decode.
class SolveStudySnapshot {
  SolveStudySnapshot._(
    this.formula,
    this.unknown,
    this.target,
    this.lower,
    this.upper,
    this.result,
    this.question,
  );
  final FormulaSnapshot formula;
  final String unknown;
  final double target, lower, upper;
  final FormulaSolveResult result;
  final String? question;
  String get source => question ?? formula.source;
  bool get isBalance =>
      question != null &&
      WrittenSolveProblem.tryParse(question!)?.isBalance == true;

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
    String? question,
  }) {
    if (question != null) {
      final written = WrittenSolveProblem.tryParse(question);
      if (written == null ||
          written.formulaSource != formula.source ||
          written.model.equation != formula.model.equation ||
          written.unknown != unknown ||
          (written.isBalance && target != 0) ||
          written.values.entries.any(
            (entry) => formula.values[entry.key] != entry.value,
          )) {
        throw const FormatException(
          'Saved question no longer matches its interpreted formula.',
        );
      }
    }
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
    return SolveStudySnapshot._(
      formula,
      unknown,
      target,
      lower,
      upper,
      result,
      question,
    );
  }
}
