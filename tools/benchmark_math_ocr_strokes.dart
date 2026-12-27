// Deterministic, synthetic stroke robustness benchmark. Not a writer dataset.
import 'dart:convert';

import 'package:swordnote/services/model/math_symbol_ocr.dart';
import 'package:swordnote/services/model/models.dart';

import '../test/services/model/math_ocr_synthetic_fixtures.dart' as f;

List<List<InkSample>> transform(
  List<List<InkSample>> ink, {
  double slope = 0,
  double slant = 0,
  double yScale = 1,
  double xScale = 1,
}) => [
  for (final stroke in ink)
    [
      for (final p in stroke)
        InkSample(
          p.x * xScale + slant * p.y,
          p.y * yScale + slope * p.x,
          p.timestamp,
        ),
    ],
];

void main() {
  var exact = 0, retained = 0, declined = 0, wrong = 0;
  final cases = <Map<String, Object?>>[];
  for (final expanded in [false, true]) {
    for (final slope in [
      -.20,
      -.16,
      -.12,
      -.08,
      -.04,
      0.0,
      .04,
      .08,
      .12,
      .16,
      .20,
    ]) {
      for (final slant in [-.08, 0.0, .08]) {
        for (final yScale in [.85, 1.0, 1.15]) {
          final result = const MathSymbolOcr().recognize(
            transform(f.equation(), slope: slope, slant: slant, yScale: yScale),
            expanded: expanded,
          );
          final expected = result.text == 'x=2+3';
          final found = expected || result.alternatives.contains('x=2+3');
          if (expected) exact++;
          if (found) retained++;
          if (result.error != null) declined++;
          if (result.error == null && !found) wrong++;
          cases.add({
            'expanded': expanded,
            'slope': slope,
            'slant': slant,
            'yScale': yScale,
            'top': result.text,
            'retained': found,
            'declined': result.error != null,
          });
        }
      }
    }
  }
  print(
    jsonEncode({
      'cases': cases.length,
      'exact': exact,
      'retained': retained,
      'declined': declined,
      'wrongAccepted': wrong,
      'details': cases,
    }),
  );
}
