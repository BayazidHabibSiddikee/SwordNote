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

  test('keeps an inserted chemistry image embedded for offline reopening', () {
    const diagram = CanvasDiagram(
      title: 'Caffeine 2D structure',
      assetPath: 'https://pubchem.ncbi.nlm.nih.gov/structure.png',
      imageBase64: 'cG5n',
      x: 10,
      y: 20,
      width: 320,
      height: 260,
    );

    final restored = CanvasDiagram.fromJson(diagram.toJson());

    expect(restored.imageBase64, 'cG5n');
    expect(restored.assetPath, diagram.assetPath);
  });
}
