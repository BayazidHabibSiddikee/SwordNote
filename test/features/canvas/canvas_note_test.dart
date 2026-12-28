import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';

void main() {
  test('generated note IDs use a portable unsigned 32-bit suffix', () {
    final first = CanvasNote.createId();
    final second = CanvasNote.createId();

    expect(first, matches(RegExp(r'^\d+-[0-9a-f]+$')));
    expect(second, isNot(first));
  });

  group('CanvasStroke brush persistence', () {
    test('round trips the selected brush type', () {
      const stroke = CanvasStroke(
        points: [CanvasPoint(x: 1, y: 2, timestamp: 3)],
        pressures: [0.6],
        colorValue: 0xff123456,
        width: 4,
        brushType: BrushType.watercolor,
        opacity: 0.4,
      );

      final restored = CanvasStroke.fromJson(stroke.toJson());

      expect(restored.brushType, BrushType.watercolor);
      expect(restored.opacity, 0.4);
      expect(restored.points.single.x, 1);
      expect(restored.pressures, [0.6]);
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
      expect(restored.opacity, 1);
      expect(restored.pressures, isEmpty);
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

  test('cloud JSON round-trips note data and account ownership', () {
    const flashcard = CanvasFlashcard(
      front: 'What is acceleration?',
      back: 'Change in velocity over time.',
    );
    final note = CanvasNote(
      id: 'note-1',
      ownerUserId: 'user-1',
      title: 'Kinematics',
      recognizedText: 'acceleration is the change in velocity over time',
      flashcards: const [flashcard],
      strokes: const [
        CanvasStroke(
          points: [CanvasPoint(x: 14, y: 27, timestamp: 42)],
          pressures: [1.4],
          colorValue: 0xff123456,
          width: 2.5,
          brushType: BrushType.airbrush,
          opacity: 0.7,
        ),
      ],
      createdAt: DateTime.utc(2026, 12, 22),
      updatedAt: DateTime.utc(2026, 12, 22, 1),
    );

    final restored = CanvasNote.fromCloudRow(note.toCloudRow('user-1'));
    final localRestored = CanvasNote.fromRow(note.toRow());

    expect(restored.ownerUserId, 'user-1');
    expect(restored.title, 'Kinematics');
    expect(restored.recognizedText, note.recognizedText);
    expect(localRestored.recognizedText, note.recognizedText);
    expect(restored.flashcards.single.front, flashcard.front);
    expect(localRestored.flashcards.single.back, flashcard.back);
    expect(restored.strokes.single.points.single.timestamp, 42);
    expect(restored.strokes.single.opacity, 0.7);
    expect(restored.strokes.single.pressures, [1.4]);
    expect(localRestored.strokes.single.opacity, 0.7);
    expect(restored.updatedAt.isAtSameMomentAs(note.updatedAt), isTrue);
  });
}
