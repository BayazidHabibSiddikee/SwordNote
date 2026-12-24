import 'dart:ui';

import 'package:swordnote/services/model/models.dart';

/// Immutable, locally held samples from a complete selected ink region.
/// Coordinates are translated once, so the recognizer and reference preview
/// use exactly the same geometry without altering the notebook.
class InkRegionCapture {
  final List<List<InkSample>> strokes;
  final Size writingArea;

  InkRegionCapture({
    required Iterable<Iterable<InkSample>> strokes,
    required this.writingArea,
  }) : strokes = List.unmodifiable(
         strokes.map((stroke) => List<InkSample>.unmodifiable(stroke)),
       );
}
