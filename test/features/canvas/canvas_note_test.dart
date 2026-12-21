import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';

void main() {
  group('CanvasStroke brush persistence', () {
    test('round trips the selected brush type', () {
      const stroke = CanvasStroke(
        points: [CanvasPoint(x: 1, y: 2, timestamp: 3)],
        colorValue: 0xff123456,
        width: 4,
        brushType: BrushType.watercolor,
      );

      final restored = CanvasStroke.fromJson(stroke.toJson());

      expect(restored.brushType, BrushType.watercolor);
      expect(restored.points.single.x, 1);
    });

    test('treats strokes saved before brush styles as pen', () {
      final restored = CanvasStroke.fromJson({
        'points': [
          {'x': 1, 'y': 2, 'timestamp': 3},
        ],
        'colorValue': 0xff123456,
        'width': 4,
      });

      expect(restored.brushType, BrushType.pen);
    });
  });
}
