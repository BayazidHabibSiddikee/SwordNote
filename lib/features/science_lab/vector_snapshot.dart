import 'dart:convert';

import 'vector_study.dart';

/// Saved data only: source, schema and exact decimal representations of four
/// bounded Cartesian components. All results and drawing geometry recomputed.
class VectorSnapshot {
  const VectorSnapshot._(this.source, this.model);
  final String source;
  final VectorStudy model;
  static const schemaVersion = 1;
  static const maxPayloadLength = 4096;

  factory VectorSnapshot.capture({
    required String source,
    required VectorStudy model,
  }) => VectorSnapshot.decode(VectorSnapshot._(source, model).encode());

  String encode() => jsonEncode({
    'version': schemaVersion,
    'kind': 'vector2d',
    'source': source,
    'components': [
      model.a.x,
      model.a.y,
      model.b.x,
      model.b.y,
    ].map((value) => value.toString()).toList(growable: false),
  });

  static VectorSnapshot decode(String payload) {
    Never invalid() => throw const FormatException(
      'Unsupported or invalid saved vector study.',
    );
    if (payload.length > maxPayloadLength) invalid();
    final data = jsonDecode(payload);
    if (data is! Map<String, dynamic> ||
        data.length != 4 ||
        data['version'] is! int ||
        data['version'] != schemaVersion ||
        data['kind'] != 'vector2d')
      invalid();
    final source = data['source'];
    if (source is! String || source.length > 512) invalid();
    VectorStudy.parse(source);
    final components = data['components'];
    if (components is! List || components.length != 4) invalid();
    final values = <double>[];
    for (final component in components) {
      if (component is! String || component.length > 32) invalid();
      final value = double.tryParse(component);
      // Only canonical round-trip decimal strings; reject hidden rounding,
      // underflow, nonfinite numbers, extra syntax and noncanonical data.
      if (value == null ||
          !StudyVector.validComponent(value) ||
          value.toString() != component)
        invalid();
      values.add(value);
    }
    return VectorSnapshot._(
      source,
      VectorStudy(
        StudyVector(values[0], values[1]),
        StudyVector(values[2], values[3]),
      ),
    );
  }
}
