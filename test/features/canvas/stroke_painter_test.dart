import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/core/theme/theme.dart';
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
