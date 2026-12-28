import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/core/theme/theme.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/presentation/canvas_screen.dart';

void main() {
  test('draws subtle 32 px grid dots on the near-black canvas', () async {
    final image = await _renderCanvas(drawGrid: true);
    final pixels = await _readPixels(image);
    addTearDown(image.dispose);

    expect(_pixelAt(pixels, 1, 1), _rgba(AppTheme.canvasBackground));
    expect(_regionHasNonBackgroundPixel(pixels, 31, 31, 33, 33), isTrue);
    expect(_regionHasNonBackgroundPixel(pixels, 16, 16, 18, 18), isFalse);
  });

  test('omits grid dots when grid drawing is disabled', () async {
    final image = await _renderCanvas(drawGrid: false);
    final pixels = await _readPixels(image);
    addTearDown(image.dispose);

    expect(_pixelAt(pixels, 1, 1), _rgba(AppTheme.canvasBackground));
    expect(_regionHasNonBackgroundPixel(pixels, 31, 31, 33, 33), isFalse);
  });
  test('viewport committed and transparent overlay composite matches original drawing order', () async {
    final transform = TransformationController(
      Matrix4.translationValues(-49990, -49990, 0),
    );
    addTearDown(transform.dispose);
    final strokes = [
      PenStroke(
        points: const [Offset(50000, 50000), Offset(50040, 50040)],
        timestamps: const [1, 2],
        pressures: const [.5, 1.5],
        color: Colors.blue,
        strokeWidth: 4,
        brushType: BrushType.marker,
        opacity: .7,
      ),
      PenStroke(
        points: const [Offset(50020, 50010)],
        timestamps: const [3],
        color: Colors.white,
        strokeWidth: 3,
        brushType: BrushType.pen,
      ),
    ];
    const active = [Offset(50040, 50000), Offset(50000, 50040)];
    const selection = Rect.fromLTWH(50005, 50005, 20, 20);
    const viewport = Size(65, 65), board = Size(100000, 100000);
    Future<ui.Image> render(bool split) async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      if (split) {
        StrokePainter(
          strokes: strokes,
          currentPoints: const [],
          viewportController: transform,
          boardSize: board,
        ).paint(canvas, viewport);
        StrokePainter(
          strokes: const [],
          currentPoints: active,
          currentPressures: const [1, 1.5],
          currentBrushType: BrushType.watercolor,
          selectionRect: selection,
          drawGrid: false,
          drawBackground: false,
          viewportController: transform,
          boardSize: board,
        ).paint(canvas, viewport);
      } else {
        StrokePainter(
          strokes: strokes,
          currentPoints: active,
          currentPressures: const [1, 1.5],
          currentBrushType: BrushType.watercolor,
          selectionRect: selection,
          viewportController: transform,
          boardSize: board,
        ).paint(canvas, viewport);
      }
      final picture = recorder.endRecording();
      try {
        return await picture.toImage(65, 65);
      } finally {
        picture.dispose();
      }
    }

    final combined = await render(false), layered = await render(true);
    addTearDown(combined.dispose);
    addTearDown(layered.dispose);
    final a = await _readPixels(combined), b = await _readPixels(layered);
    expect(b.buffer.asUint8List(), a.buffer.asUint8List());
    expect(_pixelAt(b, 1, 1), _rgba(AppTheme.canvasBackground));
    expect(_regionHasNonBackgroundPixel(b, 9, 9, 50, 50), isTrue);
  });
}

Future<ui.Image> _renderCanvas({required bool drawGrid}) async {
  final recorder = ui.PictureRecorder();
  StrokePainter(
    strokes: const [],
    currentPoints: const [],
    drawGrid: drawGrid,
  ).paint(Canvas(recorder), const Size(65, 65));
  return recorder.endRecording().toImage(65, 65);
}

Future<ByteData> _readPixels(ui.Image image) async =>
    (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;

List<int> _pixelAt(ByteData pixels, int x, int y) {
  final offset = (y * 65 + x) * 4;
  return List.generate(4, (channel) => pixels.getUint8(offset + channel));
}

List<int> _rgba(Color color) => [
  color.red,
  color.green,
  color.blue,
  color.alpha,
];

bool _regionHasNonBackgroundPixel(
  ByteData pixels,
  int left,
  int top,
  int right,
  int bottom,
) {
  final background = _rgba(AppTheme.canvasBackground);
  for (var y = top; y <= bottom; y++) {
    for (var x = left; x <= right; x++) {
      final pixel = _pixelAt(pixels, x, y);
      if (pixel[0] != background[0] ||
          pixel[1] != background[1] ||
          pixel[2] != background[2]) {
        return true;
      }
    }
  }
  return false;
}
