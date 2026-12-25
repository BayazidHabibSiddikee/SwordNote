import 'formula_engine.dart';
import 'formula_solve.dart';

/// The numerical result is authoritative. This bounded chart is explanatory
/// evidence, never an independent root finder or a continuity proof.
class FormulaSolveGraph {
  FormulaSolveGraph._({
    required this.result,
    required this.plot,
    required this.target,
    required this.lower,
    required this.upper,
    required this.fitted,
    required this.canFit,
    required List<FormulaSolution> visibleRoots,
  }) : visibleRoots = List.unmodifiable(visibleRoots);

  final FormulaSolveResult result;
  final FormulaPlot? plot;
  final double target, lower, upper;
  final bool fitted, canFit;
  final List<FormulaSolution> visibleRoots;
  int get hiddenRootCount => result.solutions.length - visibleRoots.length;
  bool get targetVisible =>
      plot != null && target >= plot!.minY && target <= plot!.maxY;

  factory FormulaSolveGraph.evaluate({
    required FormulaModel model,
    required String axis,
    required Map<String, double> values,
    required double target,
    required double lower,
    required double upper,
    bool fit = false,
  }) {
    final result = FormulaSolver.solve(
      model: model,
      axis: axis,
      values: values,
      target: target,
      lower: lower,
      upper: upper,
    );
    final verified =
        result.status == FormulaSolveStatus.unique ||
            result.status == FormulaSolveStatus.multiple
        ? result.solutions
        : const <FormulaSolution>[];
    final levels = [target, for (final r in verified) r.output];
    // Large numbers outside the sampler's supported output magnitude remain
    // in the text result only. Never synthesize an edge-clamped point.
    final fitsScale = levels.every((y) => y.isFinite && y.abs() <= 1e8);
    final anchors = [for (final r in verified) r.value];
    final base = result.status == FormulaSolveStatus.invalid
        ? null
        : model.plot(
            axis,
            values,
            domainMin: lower,
            domainMax: upper,
            anchorX: anchors,
          );
    bool contains(FormulaPlot p, FormulaSolution r) =>
        r.value >= p.minX &&
        r.value <= p.maxX &&
        r.output >= p.minY &&
        r.output <= p.maxY &&
        r.output.abs() <= 1e8;
    final canFit =
        base != null &&
        fitsScale &&
        (target < base.minY ||
            target > base.maxY ||
            verified.any((r) => !contains(base, r)));
    final fittedPlot = fit && canFit
        ? model.plot(
            axis,
            values,
            domainMin: lower,
            domainMax: upper,
            anchorX: anchors,
            includeY: levels,
          )
        : null;
    final plot = fittedPlot ?? base;
    final visible = plot == null
        ? <FormulaSolution>[]
        : verified.where((r) => contains(plot, r)).toList();
    return FormulaSolveGraph._(
      result: result,
      plot: plot,
      target: target,
      lower: lower,
      upper: upper,
      fitted: fittedPlot != null,
      canFit: canFit,
      visibleRoots: visible,
    );
  }
}
