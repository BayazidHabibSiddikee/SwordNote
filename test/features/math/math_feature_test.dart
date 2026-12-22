import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/math/math_feature.dart';

void main() {
  group('MathFeature graphing recognized LaTeX', () {
    final feature = MathFeature();

    test('graphs braced powers from Mathpix output', () {
      final graph = feature.graphRecognizedText(r'y = x^{2}');

      expect(graph, isNotNull);
      expect(graph!.chart.spots.firstWhere((spot) => spot.x == 2).y, 4);
    });

    test('graphs a fraction containing a braced power', () {
      final graph = feature.graphRecognizedText(r'y = \frac{x^{2}}{2}');

      expect(graph, isNotNull);
      expect(graph!.chart.spots.firstWhere((spot) => spot.x == 2).y, 2);
    });

    test('graphs common LaTeX functions', () {
      final graph = feature.graphRecognizedText(r'y = \sin(x)');

      expect(graph, isNotNull);
      expect(graph!.chart.spots.firstWhere((spot) => spot.x == 0).y, 0);
    });
  });
}
