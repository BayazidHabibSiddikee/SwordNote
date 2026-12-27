// Original synthetic ink only. No student or teacher handwriting exported.
import 'dart:convert';

import '../test/services/model/math_ocr_synthetic_fixtures.dart' as f;
import 'package:swordnote/services/model/math_symbol_ocr.dart';
import 'package:swordnote/services/model/models.dart';

void main() {
  final cases = <Map<String, Object?>>[];
  for (final (label, strokes) in [
    ('x=2+3', f.equation()),
    ('F=mg', f.physicsEquation()),
  ]) {
    for (final slope in [-.10, 0.0, .10]) {
      for (final stretch in [.9, 1.0, 1.1]) {
        final ink = [
          for (final stroke in strokes)
            [
              for (final p in stroke)
                InkSample(p.x, p.y * stretch + p.x * slope, p.timestamp),
            ],
        ];
        final baseline = const MathSymbolOcr().recognize(ink);
        cases.add({
          'expected': label,
          'slope': slope,
          'stretch': stretch,
          'ink': [
            for (final stroke in ink)
              [
                for (final p in stroke) [p.x, p.y],
              ],
          ],
          'baseline': baseline.text,
          'baseline_alternatives': baseline.alternatives,
          'baseline_declined': baseline.error != null,
        });
      }
    }
  }
  print(jsonEncode(cases));
}
