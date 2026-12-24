import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/domain/ink_region.dart';

void main() {
  const region = Rect.fromLTWH(10, 10, 20, 20);

  test(
    'Select whole ordered strokes and boundary dots, not adjacent lines',
    () {
      final selected = InkRegionSelection.fromStrokes(region, [
        [const Offset(2, 2)],
        [const Offset(10, 10), const Offset(20, 25)],
        [const Offset(30, 30)],
        [],
        [const Offset(40, 10), const Offset(45, 20)],
      ]);
      expect(selected.indices, [1, 2]);
      expect(selected.hasCrossingStroke, isFalse);
    },
  );

  test('Detect a partial stroke and a crossing without inside samples', () {
    for (final stroke in [
      [const Offset(15, 15), const Offset(40, 15)],
      [const Offset(0, 20), const Offset(40, 20)],
      [const Offset(20, 40), const Offset(20, 0)],
    ]) {
      final selected = InkRegionSelection.fromStrokes(region, [stroke]);
      expect(selected.indices, isEmpty);
      expect(selected.hasCrossingStroke, isTrue);
    }
  });

  test('Do not mistake diagonal bounding-box overlap for crossing', () {
    final selected = InkRegionSelection.fromStrokes(region, [
      [const Offset(0, 15), const Offset(15, 0)],
      [const Offset(35, 40), const Offset(40, 35)],
    ]);
    expect(selected.indices, isEmpty);
    expect(selected.hasCrossingStroke, isFalse);
  });
}
