import 'dart:ui';

/// Grid index for finding strokes that intersect the currently visible canvas.
class StrokeSpatialIndex<T extends Object> {
  StrokeSpatialIndex({this.cellSize = 1024, this.maxCellsPerItem = 512})
    : assert(cellSize > 0),
      assert(maxCellsPerItem > 0);

  final double cellSize;
  final int maxCellsPerItem;
  final Map<({int x, int y}), Set<T>> _cells = {};
  final Map<T, Set<({int x, int y})>> _itemCells = {};
  final Map<T, int> _order = {};
  final Set<T> _spanning = {};
  int _nextOrder = 0;

  int get length => _order.length;

  void addAll(Iterable<T> items, Rect Function(T item) boundsOf) {
    for (final item in items) {
      add(item, boundsOf(item));
    }
  }

  void add(T item, Rect bounds) {
    remove(item);
    final range = _range(bounds);
    _order[item] = _nextOrder++;
    if (range.cellCount > maxCellsPerItem) {
      _spanning.add(item);
      return;
    }
    final occupiedCells = <({int x, int y})>{};
    for (var x = range.left; x <= range.right; x++) {
      for (var y = range.top; y <= range.bottom; y++) {
        final cell = (x: x, y: y);
        _cells.putIfAbsent(cell, () => <T>{}).add(item);
        occupiedCells.add(cell);
      }
    }
    _itemCells[item] = occupiedCells;
  }

  void remove(T item) {
    if (_order.remove(item) == null) return;
    if (_spanning.remove(item)) return;
    for (final cell in _itemCells.remove(item) ?? const <({int x, int y})>{}) {
      final items = _cells[cell]!;
      items.remove(item);
      if (items.isEmpty) _cells.remove(cell);
    }
  }

  void clear() {
    _cells.clear();
    _itemCells.clear();
    _order.clear();
    _spanning.clear();
    _nextOrder = 0;
  }

  List<T> query(Rect visibleBounds) {
    if (visibleBounds.isEmpty || _order.isEmpty) return const [];
    final range = _range(visibleBounds);
    final candidates = <T>{..._spanning};
    if (range.cellCount > maxCellsPerItem * 4) {
      candidates.addAll(_order.keys);
    } else {
      for (var x = range.left; x <= range.right; x++) {
        for (var y = range.top; y <= range.bottom; y++) {
          final items = _cells[(x: x, y: y)];
          if (items != null) candidates.addAll(items);
        }
      }
    }
    final result = candidates.toList(growable: false)
      ..sort((left, right) => _order[left]!.compareTo(_order[right]!));
    return result;
  }

  _CellRange _range(Rect bounds) {
    final normalized = Rect.fromLTRB(
      bounds.left < bounds.right ? bounds.left : bounds.right,
      bounds.top < bounds.bottom ? bounds.top : bounds.bottom,
      bounds.left > bounds.right ? bounds.left : bounds.right,
      bounds.top > bounds.bottom ? bounds.top : bounds.bottom,
    );
    return _CellRange(
      left: (normalized.left / cellSize).floor(),
      top: (normalized.top / cellSize).floor(),
      right: (normalized.right / cellSize).floor(),
      bottom: (normalized.bottom / cellSize).floor(),
    );
  }
}

class _CellRange {
  const _CellRange({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final int left;
  final int top;
  final int right;
  final int bottom;

  int get cellCount => (right - left + 1) * (bottom - top + 1);
}
