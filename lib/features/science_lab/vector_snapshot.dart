import 'dart:convert';

import 'vector_study.dart';

/// Saved input only. Legacy 2D additive pins remain byte-for-byte v1;
/// expanded operations and higher-dimensional arrays use validated v2.
class VectorSnapshot {
  const VectorSnapshot._(this.source, this.model, this._legacy);
  final String source;
  final VectorStudy model;
  final bool _legacy;
  static const schemaVersion = 1;
  static const expandedVersion = 2;
  static const maxPayloadLength = 65536;

  factory VectorSnapshot.capture({
    required String source,
    required VectorStudy model,
  }) {
    final original = VectorStudy.parse(source);
    final legacy =
        source.length <= 512 &&
        model.dimensions == 2 &&
        model.scalar == 1 &&
        model.operation == VectorOperation.add &&
        original.dimensions == 2 &&
        original.operation == VectorOperation.add &&
        original.scalar == 1;
    return VectorSnapshot.decode(
      VectorSnapshot._(source, model, legacy).encode(),
    );
  }

  String encode() => jsonEncode({
    'version': _legacy ? schemaVersion : expandedVersion,
    'kind': _legacy ? 'vector2d' : 'vector',
    'source': source,
    if (!_legacy) 'dimension': model.dimensions,
    if (!_legacy) 'operation': model.operation.name,
    if (!_legacy) 'scalar': model.scalar.toString(),
    'components': [
      ...model.a.values,
      ...model.b.values,
    ].map((n) => n.toString()).toList(growable: false),
  });

  static VectorSnapshot decode(String payload) {
    Never invalid() => throw const FormatException(
      'Unsupported or invalid saved vector study.',
    );
    if (payload.length > maxPayloadLength) invalid();
    final data = jsonDecode(payload);
    if (data is! Map<String, dynamic> || data['version'] is! int) invalid();
    final legacy =
        data['version'] == schemaVersion && data['kind'] == 'vector2d';
    if (!legacy &&
        (data['version'] != expandedVersion || data['kind'] != 'vector'))
      invalid();
    final keys = legacy
        ? {'version', 'kind', 'source', 'components'}
        : {
            'version',
            'kind',
            'source',
            'components',
            'dimension',
            'operation',
            'scalar',
          };
    if (data.length != keys.length || !data.keys.every(keys.contains))
      invalid();
    final source = data['source'];
    if (source is! String ||
        source.length > (legacy ? 512 : VectorStudy.maxSourceLength))
      invalid();
    final original = VectorStudy.parse(source);
    if (legacy &&
        (original.dimensions != 2 ||
            original.operation != VectorOperation.add ||
            original.scalar != 1))
      invalid();

    final dimension = legacy ? 2 : data['dimension'];
    if (dimension is! int ||
        dimension < 2 ||
        dimension > VectorStudy.maxDimensions)
      invalid();
    final raw = data['components'];
    if (raw is! List || raw.length != 2 * dimension) invalid();
    double canonical(Object? component) {
      if (component is! String || component.length > 32) invalid();
      final value = double.tryParse(component);
      if (value == null ||
          !StudyVector.validComponent(value) ||
          value.toString() != component)
        invalid();
      return value;
    }

    final values = raw.map(canonical).toList();
    final scalar = legacy ? 1.0 : canonical(data['scalar']);
    final op = legacy
        ? VectorOperation.add
        : VectorOperation.values
              .where((v) => v.name == data['operation'])
              .firstOrNull;
    if (op == null) invalid();
    final model = VectorStudy(
      StudyVector.components(values.take(dimension)),
      StudyVector.components(values.skip(dimension)),
      scalar: scalar,
      operation: op,
    );
    return VectorSnapshot._(source, model, legacy);
  }
}
