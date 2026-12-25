import 'dart:math' as math;
import 'dart:ui';

import 'package:swordnote/services/model/models.dart';

/// Immutable, locally held samples from whole-note or complete selected ink.
/// Coordinates are translated once, so the recognizer and reference preview
/// use exactly the same geometry without altering the notebook.
class InkRegionCapture {
  static const notebookPadding = 24.0;
  final List<List<InkSample>> strokes;
  final Size writingArea;

  InkRegionCapture({
    required Iterable<Iterable<InkSample>> strokes,
    required this.writingArea,
  }) : strokes = List.unmodifiable(
         strokes.map((stroke) => List<InkSample>.unmodifiable(stroke)),
       );

  /// The production notebook writing area: bounding box plus 24 logical
  /// pixels on all sides, without rescaling, clipping or modifying timestamps.
  /// A stationary dot has a 48×48 writing area. Collect the iterable once.
  factory InkRegionCapture.notebook(Iterable<Iterable<InkSample>> input) {
    final source = [for (final stroke in input) List<InkSample>.of(stroke)];
    final points = source.expand((stroke) => stroke).toList(growable: false);
    if (points.isEmpty || points.any((p) => !p.x.isFinite || !p.y.isFinite)) {
      throw const FormatException('Write a valid ink sample first.');
    }
    final bounds = Rect.fromLTRB(
      points.map((p) => p.x).reduce(math.min),
      points.map((p) => p.y).reduce(math.min),
      points.map((p) => p.x).reduce(math.max),
      points.map((p) => p.y).reduce(math.max),
    ).inflate(notebookPadding);
    if (!bounds.width.isFinite ||
        !bounds.height.isFinite ||
        bounds.width <= 0 ||
        bounds.height <= 0) {
      throw const FormatException('Writing area is outside valid bounds.');
    }
    return InkRegionCapture(
      strokes: [
        for (final stroke in source)
          [
            for (final p in stroke)
              InkSample(p.x - bounds.left, p.y - bounds.top, p.timestamp),
          ],
      ],
      writingArea: bounds.size,
    );
  }
}
