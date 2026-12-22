import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/domain/stroke_spatial_index.dart';

void main() {
  group('StrokeSpatialIndex', () {
    test(
      'returns intersecting cells in insertion order without duplicates',
      () {
        final index = StrokeSpatialIndex<String>(cellSize: 100);
        index.add('first', const Rect.fromLTWH(10, 10, 150, 12));
        index.add('second', const Rect.fromLTWH(105, 15, 20, 20));
        index.add('offscreen', const Rect.fromLTWH(800, 800, 20, 20));

        expect(index.query(const Rect.fromLTWH(90, 0, 60, 100)), [
          'first',
          'second',
        ]);
      },
    );

    test('includes oversized strokes and removes them cleanly', () {
      final index = StrokeSpatialIndex<String>(
        cellSize: 10,
        maxCellsPerItem: 4,
      );
      index.add('large', const Rect.fromLTWH(0, 0, 100, 100));
      index.add('small', const Rect.fromLTWH(200, 200, 2, 2));

      expect(index.query(const Rect.fromLTWH(50, 50, 5, 5)), ['large']);
      index.remove('large');
      expect(index.query(const Rect.fromLTWH(50, 50, 5, 5)), isEmpty);
      expect(index.length, 1);
    });

    test('reindexing and clear reset query results', () {
      final index = StrokeSpatialIndex<String>(cellSize: 100);
      index.add('stroke', const Rect.fromLTWH(10, 10, 10, 10));
      index.add('stroke', const Rect.fromLTWH(300, 300, 10, 10));

      expect(index.query(const Rect.fromLTWH(0, 0, 50, 50)), isEmpty);
      expect(index.query(const Rect.fromLTWH(290, 290, 50, 50)), ['stroke']);
      index.clear();
      expect(index.query(const Rect.fromLTWH(290, 290, 50, 50)), isEmpty);
    });
  });
}
