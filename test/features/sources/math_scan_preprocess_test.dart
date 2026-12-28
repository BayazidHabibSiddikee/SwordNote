import 'dart:typed_data';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:swordnote/features/sources/data/math_scan_preprocess.dart';

void main() {
  test('selects ink, rescales to 96 rows and pads the tensor', () {
    final picture = img.Image(width: 200, height: 80, numChannels: 3);
    img.fill(picture, color: img.ColorRgb8(255, 255, 255));
    img.fillRect(
      picture,
      x1: 40,
      y1: 20,
      x2: 140,
      y2: 60,
      color: img.ColorRgb8(0, 0, 0),
    );
    final result = MathScanInput.fromPng(
      Uint8List.fromList(img.encodePng(picture)),
    );
    expect(result.width, inInclusiveRange(16, 2048));
    expect(result.paddedWidth % 8, 0);
    expect(result.pixels.length, 96 * result.paddedWidth);
    expect(result.pixels.reduce((a, b) => a > b ? a : b), greaterThan(.9));
    expect(result.pixels.reduce((a, b) => a < b ? a : b), lessThan(.1));
  });
  test('printed formula preparation agrees with reference cubic resize', () {
    final input = File('test/fixtures/pleias_math/printed_quadratic.png')
        .readAsBytesSync();
    final expected = img.decodePng(
      File('test/fixtures/pleias_math/printed_quadratic_reference.png')
          .readAsBytesSync(),
    )!;
    final actual = MathScanInput.fromPng(input);
    expect(actual.width, expected.width);
    var total = 0.0;
    for (var y = 0; y < 96; y++) {
      for (var x = 0; x < expected.width; x++) {
        final observed = (1 - actual.pixels[y * actual.paddedWidth + x]) * 255;
        total += (observed - expected.getPixel(x, y).r).abs();
      }
    }
    expect(total / (96 * expected.width), lessThan(.1));
  });

  test('rejects blank and malformed selections', () {
    final white = img.Image(width: 50, height: 20, numChannels: 3);
    img.fill(white, color: img.ColorRgb8(255, 255, 255));
    expect(
      () => MathScanInput.fromPng(Uint8List.fromList(img.encodePng(white))),
      throwsFormatException,
    );
    expect(() => MathScanInput.fromPng(Uint8List(0)), throwsFormatException);
  });
}
