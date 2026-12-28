import 'dart:math' as math;
import 'formula_engine.dart';

class FormulaPairProbe {
  const FormulaPairProbe(this.x, this.a, this.b);
  final double x;
  final double? a, b;
  double? get difference {
    if (a == null || b == null) return null;
    final delta = b! - a!;
    return delta.isFinite ? delta : null;
  }
}

/// Compares validated formula models without inferring dimensions or mutating
/// either scenario. The second scenario must share the actual selected axis.
class FormulaComparison {
  FormulaComparison({
    required this.primary,
    required this.secondary,
    required this.axis,
    required Map<String, double> firstValues,
    required Map<String, double> secondValues,
    required this.requestedMin,
    required this.requestedMax,
  }) : firstValues = Map.unmodifiable(firstValues),
       secondValues = Map.unmodifiable(secondValues);

  final FormulaModel primary, secondary;
  final String axis;
  final double requestedMin, requestedMax;
  final Map<String, double> firstValues, secondValues;

  FormulaVariable? get firstAxis =>
      primary.variables.where((v) => v.symbol == axis).firstOrNull;
  FormulaVariable? get secondAxis =>
      secondary.variables.where((v) => v.symbol == axis).firstOrNull;

  static bool _validInputs(FormulaModel model, Map<String, double> values) =>
      model.variables.every((v) {
        final x = values[v.symbol];
        return x != null && x.isFinite && x >= v.min && x <= v.max;
      });

  double get min =>
      math.max(requestedMin, math.max(firstAxis!.min, secondAxis!.min));
  double get max =>
      math.min(requestedMax, math.min(firstAxis!.max, secondAxis!.max));

  String? get issue {
    final a = firstAxis, b = secondAxis;
    if (a == null || b == null)
      return 'Both formulas must contain the selected axis $axis.';
    if (a.unit != b.unit ||
        primary.unit != secondary.unit ||
        (primary.scene == FormulaScene.generic) !=
            (secondary.scene == FormulaScene.generic)) {
      return 'Input and output units must match, or both formulas must be pure mathematics with unspecified units.';
    }
    if (!requestedMin.isFinite ||
        !requestedMax.isFinite ||
        requestedMin < a.min ||
        requestedMax > a.max ||
        requestedMax - requestedMin < 1e-6 ||
        max - min < 1e-6) {
      return 'No shared finite graph domain.';
    }
    if (!_validInputs(primary, firstValues) ||
        !_validInputs(secondary, secondValues)) {
      return 'Check the finite input values and allowed ranges of both scenarios.';
    }
    return null;
  }

  FormulaPairProbe? probe(double x) {
    if (issue != null || !x.isFinite || x < min || x > max) return null;
    return FormulaPairProbe(
      x,
      primary.evaluate({...firstValues, axis: x}),
      secondary.evaluate({...secondValues, axis: x}),
    );
  }

  SharedFormulaPlot? plot() {
    if (issue != null) return null;
    final a = primary.plot(
      axis,
      firstValues,
      domainMin: min,
      domainMax: max,
      sampleCount: 161,
    );
    final b = secondary.plot(
      axis,
      secondValues,
      domainMin: min,
      domainMax: max,
      sampleCount: 161,
    );
    if (a == null && b == null) return null;
    return SharedFormulaPlot(
      a,
      b,
      min,
      max,
      math.min(a?.minY ?? b!.minY, b?.minY ?? a!.minY),
      math.max(a?.maxY ?? b!.maxY, b?.maxY ?? a!.maxY),
    );
  }
}

class SharedFormulaPlot {
  const SharedFormulaPlot(
    this.a,
    this.b,
    this.minX,
    this.maxX,
    this.minY,
    this.maxY,
  );
  final FormulaPlot? a, b;
  final double minX, maxX, minY, maxY;
  bool contains(FormulaPoint? p) =>
      p != null && p.x >= minX && p.x <= maxX && p.y >= minY && p.y <= maxY;
}
