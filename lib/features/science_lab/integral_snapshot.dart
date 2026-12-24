import 'dart:convert';

import 'formula_change.dart';
import 'formula_integral.dart';
import 'formula_snapshot.dart';

/// The saved worksheet contains source and learner inputs, never a cached
/// result or executable renderer. The result is recomputed and validated.
class IntegralStudySnapshot {
  IntegralStudySnapshot._(
    this.formula,
    this.start,
    this.end,
    this.rectangles,
    this.estimate,
  );
  final FormulaSnapshot formula;
  final double start, end;
  final int rectangles;
  final IntegralEstimate estimate;
  FormulaChangeAnalyzer get relationship => FormulaChangeAnalyzer(
    model: formula.model,
    axis: formula.axis,
    values: formula.values,
    min: formula.domainMin,
    max: formula.domainMax,
  );
  String get unit => FormulaIntegralAnalyzer(relationship).areaUnit;

  factory IntegralStudySnapshot.capture({
    required FormulaSnapshot formula,
    required double start,
    required double end,
    required int rectangles,
  }) {
    final relationship = FormulaChangeAnalyzer(
      model: formula.model,
      axis: formula.axis,
      values: formula.values,
      min: formula.domainMin,
      max: formula.domainMax,
    );
    final estimate = FormulaIntegralAnalyzer(relationship)
        .estimate(start, end, rectangles: rectangles);
    if (estimate == null)
      throw const FormatException('Invalid or unresolved saved integral.');
    return IntegralStudySnapshot._(formula, start, end, rectangles, estimate);
  }

  /// Strict nested formula schema, including original interpretation.
  static FormulaSnapshot decodeFormula(Object? payload) {
    if (payload is! String ||
        payload.length > FormulaSnapshot.maxPayloadLength) {
      throw const FormatException('Invalid saved integral formula.');
    }
    final map = jsonDecode(payload);
    const keys = {
      'version',
      'kind',
      'source',
      'equation',
      'scene',
      'unit',
      'output',
      'values',
      'axis',
      'domainMin',
      'domainMax',
    };
    if (map is! Map<String, dynamic> ||
        map.length != keys.length ||
        !keys.every(map.containsKey) ||
        map['version'] is! int) {
      throw const FormatException('Invalid saved integral formula.');
    }
    return FormulaSnapshot.decode(payload);
  }
}
