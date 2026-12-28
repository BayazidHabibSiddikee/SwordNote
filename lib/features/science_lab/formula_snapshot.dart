import 'dart:convert';

import 'formula_engine.dart';
import 'written_physics_problem.dart';
import 'vector_snapshot.dart';
import 'chemistry_snapshot.dart';
import 'experiment_snapshot.dart';

/// Versioned, bounded data; no source code or renderer is serialized.
class FormulaSnapshot {
  FormulaSnapshot._({
    required this.source,
    required this.model,
    required Map<String, double> values,
    required this.axis,
    required this.domainMin,
    required this.domainMax,
  }) : values = Map.unmodifiable(values);

  static const schemaVersion = 1;
  static const maxPayloadLength = 4096;
  final String source;
  final FormulaModel model;
  final Map<String, double> values;
  final String axis;
  final double domainMin, domainMax;

  factory FormulaSnapshot.capture({
    required String source,
    required FormulaModel model,
    required Map<String, double> values,
    required String axis,
    required double domainMin,
    required double domainMax,
  }) => FormulaSnapshot.decode(
    jsonEncode({
      'version': schemaVersion,
      'kind': 'formula',
      'source': source,
      'equation': model.equation,
      'scene': model.scene.name,
      'unit': model.unit,
      'output': model.output,
      'values': values,
      'axis': axis,
      'domainMin': domainMin,
      'domainMax': domainMax,
    }),
  );

  static FormulaSnapshot decode(String payload) {
    void invalid() =>
        throw const FormatException('Unsupported or invalid saved formula.');
    if (payload.length > maxPayloadLength) invalid();
    final data = jsonDecode(payload);
    if (data is! Map<String, dynamic> ||
        data['version'] != schemaVersion ||
        data['kind'] != 'formula') {
      throw const FormatException('Unsupported saved formula version.');
    }
    final source = data['source'];
    if (source is! String || source.isEmpty || source.length > 512) {
      throw const FormatException('Invalid saved formula source.');
    }
    final model =
        WrittenPhysicsProblem.tryParse(source)?.model ??
        FormulaParser().parse(source).model;
    if (model == null ||
        model.equation != data['equation'] ||
        model.scene.name != data['scene'] ||
        model.output != data['output'] ||
        model.unit != data['unit']) {
      throw const FormatException('Saved interpretation no longer matches.');
    }
    final rawValues = data['values'];
    if (rawValues is! Map<String, dynamic> ||
        rawValues.length != model.variables.length) {
      throw const FormatException('Invalid saved variables.');
    }
    final values = <String, double>{};
    for (final variable in model.variables) {
      final raw = rawValues[variable.symbol];
      if (raw is! num ||
          !raw.isFinite ||
          raw < variable.min ||
          raw > variable.max) {
        throw const FormatException(
          'Saved variable is outside the model bounds.',
        );
      }
      values[variable.symbol] = raw.toDouble();
    }
    final axis = data['axis'];
    final min = data['domainMin'];
    final max = data['domainMax'];
    final variable = model.variables.where((v) => v.symbol == axis).firstOrNull;
    if (axis is! String ||
        variable == null ||
        min is! num ||
        max is! num ||
        !min.isFinite ||
        !max.isFinite ||
        min < variable.min ||
        max > variable.max ||
        max - min < 1e-6) {
      throw const FormatException('Invalid saved graph domain.');
    }
    if (model.evaluate(values) == null &&
        model.plot(
              axis,
              values,
              domainMin: min.toDouble(),
              domainMax: max.toDouble(),
            ) ==
            null) {
      throw const FormatException(
        'Saved formula has no usable result or graph.',
      );
    }
    return FormulaSnapshot._(
      source: source,
      model: model,
      values: values,
      axis: axis,
      domainMin: min.toDouble(),
      domainMax: max.toDouble(),
    );
  }

  String encode() => jsonEncode({
    'version': schemaVersion,
    'kind': 'formula',
    'source': source,
    'equation': model.equation,
    'scene': model.scene.name,
    'unit': model.unit,
    'output': model.output,
    'values': values,
    'axis': axis,
    'domainMin': domainMin,
    'domainMax': domainMax,
  });
}

class SavedFormulaPin {
  const SavedFormulaPin({
    required this.id,
    required this.payload,
    required this.createdAt,
  });
  final String id, payload;
  final DateTime createdAt;

  ExperimentSnapshot? get experimentSnapshot {
    try {
      return ExperimentSnapshot.decode(payload);
    } on FormatException {
      return null;
    }
  }

  ChemistrySnapshot? get chemistrySnapshot {
    try {
      return ChemistrySnapshot.decode(payload);
    } on FormatException {
      return null;
    }
  }

  VectorSnapshot? get vectorSnapshot {
    try {
      return VectorSnapshot.decode(payload);
    } on FormatException {
      return null;
    }
  }

  FormulaSnapshot? get snapshot {
    try {
      return FormulaSnapshot.decode(payload);
    } on FormatException {
      return null;
    }
  }
}
