import 'formula_engine.dart';
import 'formula_solve_graph.dart';
import 'bangla_numerals.dart';

enum SolveProbeStatus { invalid, undefined, finite }

/// One independent evaluation in the existing bounded interval. It is not
/// an additional inferred root or a numerical sign-crossing solver.
class SolveProbe {
  const SolveProbe._(
    this.status,
    this.x,
    this.output,
    this.difference,
    this.verifiedRoot,
  );
  final SolveProbeStatus status;
  final double? x, output, difference;
  final bool verifiedRoot;
  factory SolveProbe.evaluate({
    required FormulaSolveGraph graph,
    required FormulaModel model,
    required String axis,
    required Map<String, double> values,
    required String input,
  }) {
    const invalid = SolveProbe._(
      SolveProbeStatus.invalid,
      null,
      null,
      null,
      false,
    );
    final raw = normalizeBanglaNumerals(input).trim().replaceAll('−', '-');
    // A verified root can be far smaller than the target editor's lower
    // magnitude limit. Accept its exact round-trippable value, but reject
    // overflow, nonzero underflow to zero, and arbitrary expressions.
    if (raw.length > 64 ||
        !RegExp(
          r'^[+\-]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?$',
        ).hasMatch(raw))
      return invalid;
    final x = double.tryParse(raw);
    if (x == null ||
        !x.isFinite ||
        (x == 0 &&
            RegExp(r'[1-9]').hasMatch(raw.split(RegExp('[eE]')).first)) ||
        x < graph.lower ||
        x > graph.upper)
      return invalid;
    final y = model.evaluate({...values, axis: x});
    if (y == null)
      return SolveProbe._(SolveProbeStatus.undefined, x, null, null, false);
    final difference = y - graph.target;
    return SolveProbe._(
      SolveProbeStatus.finite,
      x,
      y,
      difference.isFinite ? difference : null,
      graph.result.solutions.any((r) => r.value == x && r.output == y),
    );
  }
  bool visibleIn(FormulaPlot? plot) =>
      plot != null &&
      output != null &&
      x != null &&
      x! >= plot.minX &&
      x! <= plot.maxX &&
      output! >= plot.minY &&
      output! <= plot.maxY &&
      output!.abs() <= 1e8;
}
