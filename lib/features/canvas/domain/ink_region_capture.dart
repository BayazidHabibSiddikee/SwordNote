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

  /// Split clearly separated rows of writing into tight, padded regions.
  /// The captures retain source stroke order and timestamps.
  static List<InkRegionCapture> splitIntoLines(
    List<List<InkSample>> strokes, {
    required double writingHeight,
  }) {
    final rows = <_InkStrokeRow>[];
    final strokeHeights = <double>[];
    for (var i = 0; i < strokes.length; i++) {
      final stroke = strokes[i];
      if (stroke.isEmpty) continue;
      var top = stroke.first.y;
      var bottom = top;
      for (final point in stroke.skip(1)) {
        if (point.y < top) top = point.y;
        if (point.y > bottom) bottom = point.y;
      }
      final height = bottom - top;
      if (height > 1) strokeHeights.add(height);
      rows.add(_InkStrokeRow(i, top, bottom, (top + bottom) / 2));
    }
    if (rows.isEmpty) return const [];
    if (rows.length == 1) return [_captureInkLine([rows.single], strokes)];

    strokeHeights.sort();
    final typicalStrokeHeight = strokeHeights.isEmpty
        ? writingHeight * 0.15
        : strokeHeights[strokeHeights.length ~/ 2];
    final centerTolerance = math.max(8.0, typicalStrokeHeight);
    rows.sort((a, b) => a.center.compareTo(b.center));
    final grouped = <List<_InkStrokeRow>>[];
    for (final row in rows) {
      if (grouped.isEmpty) {
        grouped.add([row]);
        continue;
      }
      final current = grouped.last;
      final center = current.map((item) => item.center).reduce((a, b) => a + b) /
          current.length;
      if ((row.center - center).abs() <= centerTolerance) {
        current.add(row);
      } else {
        grouped.add([row]);
      }
    }
    grouped.sort((a, b) {
      final topA = a.map((row) => row.top).reduce(_minDouble);
      final topB = b.map((row) => row.top).reduce(_minDouble);
      return topA.compareTo(topB);
    });
    return [for (final group in grouped) _captureInkLine(group, strokes)];
  }
}

class _InkStrokeRow {
  const _InkStrokeRow(this.index, this.top, this.bottom, this.center);

  final int index;
  final double top;
  final double bottom;
  final double center;
}

InkRegionCapture _captureInkLine(
  List<_InkStrokeRow> rows,
  List<List<InkSample>> allStrokes,
) {
  final indices = rows.map((row) => row.index).toSet();
  final lineStrokes = [
    for (var i = 0; i < allStrokes.length; i++)
      if (indices.contains(i)) allStrokes[i],
  ];
  final points = lineStrokes.expand((stroke) => stroke).toList();
  final left = points.map((point) => point.x).reduce(_minDouble);
  final right = points.map((point) => point.x).reduce(_maxDouble);
  final top = points.map((point) => point.y).reduce(_minDouble);
  final bottom = points.map((point) => point.y).reduce(_maxDouble);
  const padding = 24.0;
  return InkRegionCapture(
    strokes: [
      for (final stroke in lineStrokes)
        [
          for (final point in stroke)
            InkSample(
              point.x - left + padding,
              point.y - top + padding,
              point.timestamp,
            ),
        ],
    ],
    writingArea: Size(
      right - left + padding * 2,
      bottom - top + padding * 2,
    ),
  );
}

double _minDouble(double a, double b) => a < b ? a : b;
