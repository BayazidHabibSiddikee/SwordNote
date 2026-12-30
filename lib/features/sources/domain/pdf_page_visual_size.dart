import 'dart:math' as math;
import 'dart:ui' show Size;

/// Fits a rendered PDF page into the notebook's current writable viewport.
class PdfPageVisualSize {
  const PdfPageVisualSize._();

  static Size fit({
    required double imageWidth,
    required double imageHeight,
    required Size viewport,
    double maxWidth = 560,
    double maxHeight = 760,
    double viewportWidthFraction = .88,
    double viewportHeightFraction = .82,
  }) {
    if (!imageWidth.isFinite ||
        !imageHeight.isFinite ||
        imageWidth <= 0 ||
        imageHeight <= 0 ||
        !viewport.width.isFinite ||
        !viewport.height.isFinite ||
        viewport.width <= 0 ||
        viewport.height <= 0) {
      throw const FormatException('PDF page or canvas size is invalid.');
    }

    final widthLimit = math.min(
      maxWidth,
      viewport.width * viewportWidthFraction,
    );
    final heightLimit = math.min(
      maxHeight,
      viewport.height * viewportHeightFraction,
    );
    final scale = math.min(widthLimit / imageWidth, heightLimit / imageHeight);
    if (!scale.isFinite || scale <= 0) {
      throw const FormatException('PDF page does not fit this canvas.');
    }
    return Size(imageWidth * scale, imageHeight * scale);
  }
}
