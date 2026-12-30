import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';

import 'learning_workspace_test.dart' show at, makeNote, openHost;

void main() {
  test(
    'PDF page image and handwritten marks survive notebook and archive copy',
    () async {
      final repository = await openHost();
      final original = makeNote('pdf-markup', 'Marked lecture page', 'alice');
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawRect(
        const ui.Rect.fromLTWH(0, 0, 8, 8),
        ui.Paint()..color = const ui.Color(0xffeeeeee),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(8, 8);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      picture.dispose();
      image.dispose();
      final pageImage = base64Encode(png!.buffer.asUint8List());
      final marked = CanvasNote(
        id: original.id,
        ownerUserId: original.ownerUserId,
        title: original.title,
        diagrams: [
          CanvasDiagram(
            title: 'lecture.pdf · page 2',
            assetPath: 'local:pdf-page-2',
            imageBase64: pageImage,
            x: 12,
            y: 18,
            width: 360,
            height: 480,
          ),
        ],
        strokes: [
          ...original.strokes,
          const CanvasStroke(
            points: [
              CanvasPoint(x: 40, y: 80, timestamp: 100),
              CanvasPoint(x: 110, y: 86, timestamp: 120),
            ],
            pressures: [0.7, 0.8],
            colorValue: 0xffb42318,
            width: 3,
          ),
        ],
        recognizedText: original.recognizedText,
        flashcards: original.flashcards,
        createdAt: original.createdAt,
        updatedAt: at.add(const Duration(minutes: 1)),
      );

      await repository.save(marked);
      final reopened = await repository.getById(marked.id, ownerId: 'alice');
      expect(reopened, isNotNull);
      expect(reopened!.diagrams.single.title, 'lecture.pdf · page 2');
      expect(reopened.diagrams.single.imageBase64, pageImage);
      expect(reopened.strokes, hasLength(2));

      final archive = await repository.archive.capture('alice');
      await repository.archive.restore(archive, 'bob');
      final copied = (await repository.listNotesForUser('bob')).single;
      expect(copied.id, isNot(marked.id));
      expect(copied.diagrams.single.imageBase64, pageImage);
      expect(copied.strokes, hasLength(2));
      expect(copied.strokes.last.points.last.x, 110);
    },
  );
}
