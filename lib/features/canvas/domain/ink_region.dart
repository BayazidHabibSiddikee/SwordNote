import 'dart:ui';

/// Select whole, ordered pen strokes; do not crop a character or resample ink.
/// A crossing stroke is reported even when neither end lies in the rectangle.
class InkRegionSelection {
  final List<int> indices;
  final bool hasCrossingStroke;

  const InkRegionSelection(this.indices, this.hasCrossingStroke);

  static InkRegionSelection fromStrokes(
    Rect region,
    Iterable<List<Offset>> strokes,
  ) {
    final indices = <int>[];
    var crossing = false;
    var index = 0;
    bool inside(Offset point) =>
        point.dx >= region.left &&
        point.dx <= region.right &&
        point.dy >= region.top &&
        point.dy <= region.bottom;
    for (final points in strokes) {
      if (points.isNotEmpty) {
        if (points.every(inside)) {
          indices.add(index);
        } else if (points.any(inside)) {
          crossing = true;
        } else {
          for (var i = 1; i < points.length; i++) {
            if (_segmentIntersects(region, points[i - 1], points[i])) {
              crossing = true;
              break;
            }
          }
        }
      }
      index++;
    }
    return InkRegionSelection(List.unmodifiable(indices), crossing);
  }

  // Parametric clipping of a line segment to a closed axis-aligned rectangle.
  // Unlike a bounding-box overlap, this does not select nearby diagonal ink.
  static bool _segmentIntersects(Rect rect, Offset a, Offset b) {
    var lo = 0.0;
    var hi = 1.0;
    bool clip(double start, double delta, double min, double max) {
      if (delta == 0) return start >= min && start <= max;
      final first = (min - start) / delta;
      final last = (max - start) / delta;
      final enter = first < last ? first : last;
      final exit = first > last ? first : last;
      if (enter > lo) lo = enter;
      if (exit < hi) hi = exit;
      return lo <= hi;
    }

    return clip(a.dx, b.dx - a.dx, rect.left, rect.right) &&
        clip(a.dy, b.dy - a.dy, rect.top, rect.bottom);
  }
}
