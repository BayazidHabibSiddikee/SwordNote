import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as image;

/// Prepares a single selected formula using the specialist's 96-pixel input.
class MathScanInput {
  MathScanInput(this.pixels, this.width, this.paddedWidth);
  final Float32List pixels;
  final int width, paddedWidth;

  static MathScanInput fromPng(Uint8List png) {
    image.Image? decoded;
    try {
      decoded = image.decodePng(png);
    } on image.ImageException {
      throw const FormatException('Could not read the selected image.');
    }
    if (decoded == null ||
        decoded.width < 1 ||
        decoded.height < 1 ||
        decoded.width > 1600 ||
        decoded.height > 1600) {
      throw const FormatException('Could not read the selected image.');
    }
    final gray = image.grayscale(decoded.convert(numChannels: 3));
    final histogram = List<int>.filled(256, 0);
    for (final pixel in gray) {
      histogram[pixel.r.toInt().clamp(0, 255)]++;
    }
    final total = gray.width * gray.height;
    var sum = 0;
    for (var i = 0; i < 256; i++) {
      sum += i * histogram[i];
    }
    var backgroundCount = 0, backgroundSum = 0;
    var best = -1.0, threshold = 0;
    for (var i = 0; i < 256; i++) {
      backgroundCount += histogram[i];
      if (backgroundCount == 0) continue;
      final foregroundCount = total - backgroundCount;
      if (foregroundCount == 0) break;
      backgroundSum += i * histogram[i];
      final difference =
          backgroundSum / backgroundCount -
          (sum - backgroundSum) / foregroundCount;
      final variance =
          backgroundCount * foregroundCount * difference * difference;
      if (variance > best) {
        best = variance;
        threshold = i;
      }
    }
    var left = gray.width, right = -1, top = gray.height, bottom = -1;
    if (best >= 0) {
      for (var y = 0; y < gray.height; y++) {
        for (var x = 0; x < gray.width; x++) {
          if (gray.getPixel(x, y).r <= threshold) {
            left = math.min(left, x);
            right = math.max(right, x);
            top = math.min(top, y);
            bottom = math.max(bottom, y);
          }
        }
      }
    }
    if (right < left || bottom < top) {
      throw const FormatException('No equation was found in this region.');
    }
    left = math.max(0, left - 4);
    top = math.max(0, top - 4);
    right = math.min(gray.width - 1, right + 4);
    bottom = math.min(gray.height - 1, bottom + 4);
    final crop = image.copyCrop(
      gray,
      x: left,
      y: top,
      width: right - left + 1,
      height: bottom - top + 1,
    );
    final width = (crop.width * 96 / crop.height).round().clamp(16, 2048);
    final padded = ((width + 7) ~/ 8) * 8;
    final pixels = Float32List(96 * padded);
    if (crop.height > 96) {
      final resized = image.copyResize(
        crop,
        width: width,
        height: 96,
        interpolation: image.Interpolation.average,
      );
      for (var y = 0; y < 96; y++) {
        for (var x = 0; x < width; x++) {
          pixels[y * padded + x] = 1 - resized.getPixel(x, y).r / 255.0;
        }
      }
    } else {
      // Match the model's cubic resize coordinates and edge replication.
      double weight(double distance) {
        const a = -.75;
        final x = distance.abs();
        if (x <= 1) return (a + 2) * x * x * x - (a + 3) * x * x + 1;
        if (x < 2) return a * x * x * x - 5 * a * x * x + 8 * a * x - 4 * a;
        return 0;
      }

      for (var y = 0; y < 96; y++) {
        final sourceY = (y + .5) * crop.height / 96 - .5;
        final y0 = sourceY.floor();
        for (var x = 0; x < width; x++) {
          final sourceX = (x + .5) * crop.width / width - .5;
          final x0 = sourceX.floor();
          var value = 0.0;
          for (var j = -1; j <= 2; j++) {
            final yy = (y0 + j).clamp(0, crop.height - 1);
            final wy = weight(sourceY - (y0 + j));
            for (var i = -1; i <= 2; i++) {
              final xx = (x0 + i).clamp(0, crop.width - 1);
              value +=
                  crop.getPixel(xx, yy).r * wy * weight(sourceX - (x0 + i));
            }
          }
          pixels[y * padded + x] = 1 - value.round().clamp(0, 255) / 255.0;
        }
      }
    }
    return MathScanInput(pixels, width, padded);
  }
}
