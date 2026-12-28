/// Categorical observations have labels, not invented numeric coordinates.
/// Each row represents a nonnegative integer count on the same scale.
class CategoryCount {
  CategoryCount(this.label, this.count) {
    if (label.isEmpty ||
        label != label.trim() ||
        label.length > 40 ||
        RegExp(r'[,=;:\x00-\x1f\x7f\u200b-\u200f\u202a-\u202e\u2066-\u2069]')
            .hasMatch(label)) {
      throw const FormatException(
        'Use a short category label without separators or control characters.',
      );
    }
    if (count < 0 || count > 1000000) {
      throw const FormatException(
        'Counts must be whole numbers from 0 to 1,000,000.',
      );
    }
  }
  final String label;
  final int count;
}

class CategoryCounts {
  CategoryCounts(List<CategoryCount> rows) : rows = List.unmodifiable(rows) {
    if (rows.isEmpty || rows.length > 12) {
      throw const FormatException('Enter 1–12 categories.');
    }
    final labels = <String>{};
    for (final row in rows) {
      final key = row.label.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      if (!labels.add(key)) {
        throw const FormatException('Category labels must be unique.');
      }
    }
    if (request.length > 512) {
      throw const FormatException(
        'Keep the complete chart under 512 characters.',
      );
    }
  }

  final List<CategoryCount> rows;
  int get total => rows.fold(0, (sum, row) => sum + row.count);
  int get largest =>
      rows.map((row) => row.count).reduce((a, b) => a > b ? a : b);
  int get smallest =>
      rows.map((row) => row.count).reduce((a, b) => a < b ? a : b);
  int get gap => largest - smallest;
  List<CategoryCount> get leaders => total == 0
      ? const []
      : List.unmodifiable(rows.where((r) => r.count == largest));
  String get leaderDescription => total == 0
      ? 'No positive counts'
      : leaders.length == 1
      ? 'Largest: ${leaders.single.label} ($largest)'
      : 'Tie for largest: ${leaders.map((r) => r.label).join(', ')} ($largest each)';
  String get lines => rows.map((r) => '${r.label}=${r.count}').join(', ');
  String get request => 'Counts: $lines';
  String get summary => 'Total responses: $total';
  static const fruitExample = 'Counts: Apples=3, Bananas=5';
  static const sportsExample = 'Counts: Swimmers=12, Runners=8, Cyclists=5';
  static final _prefix = RegExp(
    r'^\s*(?:category\s+)?counts\s*:',
    caseSensitive: false,
  );
  static bool looksLikeRequest(String source) => _prefix.hasMatch(source);

  factory CategoryCounts.parse(String source) {
    if (source.length > 512 || !looksLikeRequest(source)) {
      throw const FormatException('Use Counts: Apples=3, Bananas=5.');
    }
    final body = source.replaceFirst(_prefix, '').trim();
    final rows = <CategoryCount>[];
    for (final part in body.split(',')) {
      final fields = part.split('=');
      if (fields.length != 2 ||
          !RegExp(r'^\d{1,7}$').hasMatch(fields.last.trim())) {
        throw const FormatException(
          'Use label=whole number, separated by commas.',
        );
      }
      rows.add(
        CategoryCount(fields.first.trim(), int.parse(fields.last.trim())),
      );
    }
    return CategoryCounts(rows);
  }
}
