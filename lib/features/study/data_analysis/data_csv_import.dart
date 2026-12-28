import 'data_study.dart';

/// Reviewed two-column comma-separated observations. Raw input is preserved
/// separately from editable pairs; header interpretation is an explicit choice.
class DataCsvImport {
  const DataCsvImport._(
    this.raw,
    this.hasHeader,
    this.xLabel,
    this.yLabel,
    this.pairs,
    this.study,
  );
  final String raw, xLabel, yLabel, pairs;
  final bool hasHeader;
  final DataStudy study;
  static const maxChars = 4096;
  static const maxLabel = 40;
  static const example = 'Time (s),Distance (m)\n0,0\n1,2\n2,4';
  static final _numeric = RegExp(
    r'^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?$',
  );

  factory DataCsvImport.parse(String raw, {required bool hasHeader}) {
    if (raw.length > maxChars)
      throw const FormatException(
        'Use at most 4096 characters; no rows were imported.',
      );
    final text = (raw.startsWith('\ufeff') ? raw.substring(1) : raw).replaceAll(
      '\r\n',
      '\n',
    );
    if (text.contains('\r'))
      throw const FormatException('Use LF or CRLF row endings.');
    final rows = text.split('\n');
    // A final newline is a record terminator, not a missing observation.
    if (rows.isNotEmpty && rows.last.isEmpty) rows.removeLast();
    if (rows.length > DataStudy.maxPoints + (hasHeader ? 1 : 0))
      throw const FormatException('Use at most 80 data rows.');
    if (rows.length < (hasHeader ? 3 : 2))
      throw const FormatException('Enter at least two complete data rows.');
    String xLabel = '', yLabel = '';
    final tokens = <String>[], originalTokens = <({String x, String y})>[];
    for (var i = 0; i < rows.length; i++) {
      final line = i + 1;
      final cells = _cells(rows[i], line);
      if (i == 0 && hasHeader) {
        bool validLabel(String label) =>
            label.isNotEmpty &&
            label.length <= maxLabel &&
            !RegExp(r'[\x00-\x1f\x7f]').hasMatch(label);
        if (!cells.every(validLabel))
          throw FormatException(
            'Row $line: header labels must be 1–40 characters without control characters.',
          );
        xLabel = cells[0];
        yLabel = cells[1];
        continue;
      }
      for (final token in cells) {
        final n = double.tryParse(token);
        if (!_numeric.hasMatch(token) ||
            n == null ||
            !n.isFinite ||
            n.abs() > 1e9 ||
            (n != 0 && n.abs() < 1e-9) ||
            (n == 0 &&
                RegExp(r'[1-9]').hasMatch(token.split(RegExp('[eE]')).first))) {
          throw FormatException(
            'Row $line: both cells must be finite decimal numbers, zero or magnitudes from 10⁻⁹ to 10⁹.',
          );
        }
      }
      // Tokens are validated, not evaluated as formulas or silently rounded.
      // Normalize decimal tokens to shortest round-trip representation.
      originalTokens.add((x: cells[0], y: cells[1]));
      tokens.add('(${double.parse(cells[0])},${double.parse(cells[1])})');
    }
    // Validate exact lexical identities before converting to binary64 labels.
    DataStudy.validateCoordinatePrecision(originalTokens);
    final pairs = 'Data: ${tokens.join(',')}';
    if (pairs.length > 4096)
      throw const FormatException(
        'The converted pairs exceed the analysis limit; use a smaller table.',
      );
    return DataCsvImport._(
      raw,
      hasHeader,
      xLabel,
      yLabel,
      pairs,
      DataStudy.parse(pairs),
    );
  }

  // Bounded CSV subset: quoted commas and doubled quotes are supported in
  // one-line fields. No embedded newlines, missing cells, or extra columns.
  static List<String> _cells(String row, int line) {
    Never bad() => throw FormatException(
      'Row $line: expected exactly two complete comma-separated cells, with balanced quotes.',
    );
    final cells = <String>[];
    var i = 0;
    bool space(String c) => c == ' ' || c == '\t';
    while (true) {
      while (i < row.length && space(row[i])) {
        i++;
      }
      final b = StringBuffer();
      if (i < row.length && row[i] == '"') {
        i++;
        var closed = false;
        while (i < row.length) {
          if (row[i] == '"') {
            if (i + 1 < row.length && row[i + 1] == '"') {
              b.write('"');
              i += 2;
              continue;
            }
            i++;
            closed = true;
            break;
          }
          b.write(row[i++]);
        }
        if (!closed) bad();
        while (i < row.length && space(row[i])) {
          i++;
        }
        if (i < row.length && row[i] != ',') bad();
      } else {
        while (i < row.length && row[i] != ',') {
          if (row[i] == '"') bad();
          b.write(row[i++]);
        }
      }
      final cell = b.toString().trim();
      if (cell.isEmpty) bad();
      cells.add(cell);
      if (i == row.length) break;
      if (row[i] != ',' || cells.length >= 2) bad();
      i++;
    }
    if (cells.length != 2) bad();
    return cells;
  }
}
