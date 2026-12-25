import 'dart:math' as math;

import 'vector_span_study.dart';
import 'vector_study.dart';

enum MatrixOperation {
  add('Add A + B', '+'),
  subtract('Subtract A − B', '-'),
  multiply('Matrix product A × B', '*'),
  vector('Matrix-vector product A × x', '*'),
  scale('Scalar product kA', 'scale'),
  transpose('Transpose Aᵀ', 'transpose'),
  transform('Linear map by A', 'transform');

  const MatrixOperation(this.label, this.token);
  final String label, token;
  bool get needsB =>
      this == add ||
      this == subtract ||
      this == multiply ||
      this == vector ||
      this == scale;
}

/// Bounded rectangular matrices. Every entry uses the same finite,
/// canonical decimal input contract as the vector workbench.
class StudyMatrix {
  StudyMatrix(Iterable<Iterable<double>> entries)
    : rows = List.unmodifiable(
        entries.map((r) => List<double>.unmodifiable(r)),
      ) {
    if (rows.isEmpty ||
        rows.length > maxSide ||
        rows.first.isEmpty ||
        rows.first.length > maxSide ||
        rows.any(
          (r) =>
              r.length != rows.first.length ||
              r.any((v) => !StudyVector.validComponent(v)),
        )) {
      throw const FormatException(
        'Use a rectangular matrix with 1–8 rows and columns and bounded finite entries.',
      );
    }
  }
  static const maxSide = 8;
  final List<List<double>> rows;
  int get height => rows.length;
  int get width => rows.first.length;
  String get shape => '$height × $width';
  String get literal => '[${rows.map((r) => '[${r.join(',')}]').join(',')}]';
  String get vectorLiteral {
    if (width != 1) throw const FormatException('Use a column vector.');
    return '[${rows.map((r) => r.single).join(',')}]';
  }

  late final exact = List<List<SpanFraction>>.unmodifiable(
    rows.map(
      (r) => List<SpanFraction>.unmodifiable(r.map(SpanFraction.decimal)),
    ),
  );

  static List<double> _row(String body) {
    final pieces = body.split(',');
    if (pieces.isEmpty || pieces.length > maxSide) {
      throw const FormatException('Use 1–8 entries per row.');
    }
    return pieces.map(VectorStudy.parseComponent).toList();
  }

  static StudyMatrix parse(String text) {
    final input = text.trim();
    if (input.length > MatrixStudy.maxSourceLength ||
        !RegExp(r'^\[\s*\[[^\[\]]+\](?:\s*,\s*\[[^\[\]]+\])*\s*\]$')
            .hasMatch(input)) {
      throw const FormatException(
        'Write a matrix as [[1,2],[3,4]], with brackets around each row.',
      );
    }
    return StudyMatrix(
      RegExp(r'\[([^\[\]]+)\]').allMatches(input).map((m) => _row(m[1]!)),
    );
  }

  static StudyMatrix parseVector(String text) {
    final m = RegExp(r'^\s*\[([^\[\]]+)\]\s*$').firstMatch(text);
    if (m == null)
      throw const FormatException('Write a column vector as [1,2].');
    return StudyMatrix(_row(m[1]!).map((v) => [v]));
  }
}

class MatrixStudy {
  MatrixStudy({required this.a, required this.operation, this.b, this.scalar}) {
    final op = operation;
    if ((op == MatrixOperation.scale) != (scalar != null) ||
        (scalar != null && !StudyVector.validComponent(scalar!)) ||
        ((op.needsB && op != MatrixOperation.scale) != (b != null))) {
      throw const FormatException(
        'Supply exactly the operands required by the selected operation.',
      );
    }
    if ((op == MatrixOperation.add || op == MatrixOperation.subtract) &&
        (a.height != b!.height || a.width != b!.width)) {
      throw const FormatException(
        'Addition and subtraction require the same row and column counts.',
      );
    }
    if ((op == MatrixOperation.multiply || op == MatrixOperation.vector) &&
        (a.width != b!.height ||
            (op == MatrixOperation.vector && b!.width != 1))) {
      throw const FormatException(
        'A columns must equal B rows (or the length of the column vector).',
      );
    }
  }

  static const maxSourceLength = 4096;
  static const productExample =
      'Matrix: [[1,2,3],[4,5,6]] * [[1,2],[0,1],[2,0]]';
  static const transformExample = 'Matrix: [[2,1],[0,1]] * [1,2]';
  final StudyMatrix a;
  final MatrixOperation operation;
  final StudyMatrix? b;
  final double? scalar;
  static bool looksLikeRequest(String text) =>
      RegExp(r'^\s*matrix\s*:', caseSensitive: false).hasMatch(text);
  static MatrixStudy parse(String text) {
    if (text.length > maxSourceLength || !looksLikeRequest(text)) {
      throw const FormatException(
        'Start with Matrix: and a complete bracketed matrix operation.',
      );
    }
    final rest = text
        .replaceFirst(RegExp(r'^\s*matrix\s*:', caseSensitive: false), '')
        .trim();
    // Consume only A's outer bracket, not a minus sign or scientific exponent inside it.
    if (!rest.startsWith('['))
      throw const FormatException('Start with matrix A.');
    var depth = 0, end = -1;
    for (var i = 0; i < rest.length; i++) {
      if (rest[i] == '[') depth++;
      if (rest[i] == ']') depth--;
      if (depth == 0) {
        end = i + 1;
        break;
      }
    }
    if (end < 0) throw const FormatException('Close matrix A with a bracket.');
    final a = StudyMatrix.parse(rest.substring(0, end));
    final tail = rest.substring(end).trim();
    if (tail == 'transpose' || tail == 'transform') {
      return MatrixStudy(
        a: a,
        operation: tail == 'transpose'
            ? MatrixOperation.transpose
            : MatrixOperation.transform,
      );
    }
    if (tail.startsWith('scale ')) {
      return MatrixStudy(
        a: a,
        operation: MatrixOperation.scale,
        scalar: VectorStudy.parseComponent(tail.substring(6)),
      );
    }
    if (tail.isEmpty || !['+', '-', '−', '*', '×'].contains(tail[0])) {
      throw const FormatException(
        'Use +, − (written -), *, scale k, transpose, or transform.',
      );
    }
    final rhs = tail.substring(1).trim();
    final token = tail[0];
    final isVector =
        (token == '*' || token == '×') && !RegExp(r'^\[\s*\[').hasMatch(rhs);
    final op = token == '+'
        ? MatrixOperation.add
        : (token == '-' || token == '−')
        ? MatrixOperation.subtract
        : isVector
        ? MatrixOperation.vector
        : MatrixOperation.multiply;
    return MatrixStudy(
      a: a,
      operation: op,
      b: isVector ? StudyMatrix.parseVector(rhs) : StudyMatrix.parse(rhs),
    );
  }

  String get request =>
      'Matrix: ${a.literal} ${operation.token}${operation == MatrixOperation.scale
          ? ' $scalar'
          : b == null
          ? ''
          : ' ${operation == MatrixOperation.vector ? b!.vectorLiteral : b!.literal}'}';

  int get resultRows =>
      operation == MatrixOperation.transpose ? a.width : a.height;
  int get resultColumns => switch (operation) {
    MatrixOperation.transpose => a.height,
    MatrixOperation.multiply || MatrixOperation.vector => b!.width,
    _ => a.width,
  };
  String get resultShape => '$resultRows × $resultColumns';
  bool get isProduct =>
      operation == MatrixOperation.multiply ||
      operation == MatrixOperation.vector;

  List<SpanFraction> products(int i, int j) => isProduct
      ? List.generate(a.width, (k) => a.exact[i][k] * b!.exact[k][j])
      : const [];
  SpanFraction entry(int i, int j) => switch (operation) {
    MatrixOperation.add => a.exact[i][j] + b!.exact[i][j],
    MatrixOperation.subtract => a.exact[i][j] - b!.exact[i][j],
    MatrixOperation.multiply || MatrixOperation.vector => products(
      i,
      j,
    ).fold(SpanFraction.zero, (sum, v) => sum + v),
    MatrixOperation.scale => a.exact[i][j] * SpanFraction.decimal(scalar!),
    MatrixOperation.transpose => a.exact[j][i],
    MatrixOperation.transform => a.exact[i][j],
  };
  late final result = List<List<SpanFraction>>.unmodifiable(
    List.generate(
      resultRows,
      (i) => List<SpanFraction>.unmodifiable(
        List.generate(resultColumns, (j) => entry(i, j)),
      ),
    ),
  );
  String get resultLiteral =>
      '[${result.map((r) => '[${r.join(', ')}]').join(', ')}]';
  String get summary =>
      '${operation.label} · A ${a.shape}${b == null ? '' : ' · B ${b!.shape}'} → $resultShape';
  String derivation(int i, int j) {
    final prefix = 'Result (${i + 1}, ${j + 1}) = ';
    final calculation = switch (operation) {
      MatrixOperation.add => '${a.exact[i][j]} + (${b!.exact[i][j]})',
      MatrixOperation.subtract => '${a.exact[i][j]} − (${b!.exact[i][j]})',
      MatrixOperation.scale =>
        '(${SpanFraction.decimal(scalar!)}) × (${a.exact[i][j]})',
      MatrixOperation.transpose => 'A(${j + 1}, ${i + 1})',
      MatrixOperation.transform => 'A(${i + 1}, ${j + 1})',
      MatrixOperation.multiply || MatrixOperation.vector => List.generate(
        a.width,
        (k) => '(${a.exact[i][k]}) × (${b!.exact[k][j]})',
      ).join(' + '),
    };
    return '$prefix$calculation = ${entry(i, j)}';
  }

  // Only diagram coordinates and approximate colors use floating point.
  static double approximate(SpanFraction f) => f.n.toDouble() / f.d.toDouble();
  double get colorScale {
    var scale = 0.0;
    for (final m in [a.exact, if (b != null) b!.exact, result]) {
      for (final row in m) {
        for (final value in row) {
          scale = math.max(scale, approximate(value).abs());
        }
      }
    }
    return scale == 0 ? 1 : scale;
  }
}
