import 'matrix_study.dart';
import 'vector_span_study.dart';

enum SystemKind { unique, infinite, inconsistent }

typedef ExactRows = List<List<SpanFraction>>;
ExactRows _freeze(ExactRows rows) =>
    List.unmodifiable(rows.map((r) => List<SpanFraction>.unmodifiable(r)));
String exactRowsText(ExactRows rows) =>
    '[${rows.map((r) => '[${r.join(', ')}]').join(', ')}]';

class RowStep {
  RowStep(this.description, ExactRows rows, {this.activeRow, this.pivotColumn})
    : rows = _freeze(rows);
  final String description;
  final ExactRows rows;
  final int? activeRow, pivotColumn;
}

/// Rectangular exact row reduction over canonical decimal input values.
/// A separate identity block tracks the row transformations for a square
/// matrix. Only the actual coefficient and optional RHS columns determine
/// rank and solution classification.
class MatrixElimination {
  MatrixElimination({required this.a, this.rhs}) {
    if (rhs != null && (rhs!.width != 1 || rhs!.height != a.height)) {
      throw const FormatException(
        'Provide one right-hand-side value per equation row.',
      );
    }
  }
  final StudyMatrix a;
  final StudyMatrix? rhs;
  static const maxSourceLength = 4096;
  static const uniqueExample = 'Eliminate: [[2,1],[1,-1]] -> [7,2]';
  static const infiniteExample = 'Eliminate: [[1,2,3],[2,4,6]] -> [4,8]';
  static const inconsistentExample = 'Eliminate: [[1,2],[2,4]] -> [3,7]';
  static const inverseExample = 'Eliminate: [[2,1],[1,1]]';
  static bool looksLikeRequest(String input) =>
      RegExp(r'^\s*eliminate\s*:', caseSensitive: false).hasMatch(input);
  static MatrixElimination parse(String input) {
    if (!looksLikeRequest(input) || input.length > maxSourceLength) {
      throw const FormatException(
        'Use Eliminate: [[2,1],[1,-1]] -> [7,2], or omit the right-hand side for matrix analysis.',
      );
    }
    final parts = input
        .replaceFirst(RegExp(r'^\s*eliminate\s*:', caseSensitive: false), '')
        .split('->');
    if (parts.length > 2)
      throw const FormatException('Use at most one right-hand side after ->.');
    return MatrixElimination(
      a: StudyMatrix.parse(parts.first),
      rhs: parts.length == 2 ? StudyMatrix.parseVector(parts.last) : null,
    );
  }

  String get request =>
      'Eliminate: ${a.literal}${rhs == null ? '' : ' -> ${rhs!.vectorLiteral}'}';
  bool get square => a.height == a.width;
  String get summary =>
      '${a.shape} · rank ${analysis.rank}${rhs == null ? '' : ' · ${analysis.kind!.name} system'}';

  late final EliminationAnalysis analysis = _solve();

  EliminationAnalysis _solve() {
    final m = a.height, n = a.width;
    final b = rhs?.exact;
    final identityStart = n + (b == null ? 0 : 1);
    final rows = List.generate(
      m,
      (i) => [
        ...a.exact[i],
        if (b != null) b[i][0],
        if (square)
          for (var j = 0; j < m; j++)
            i == j ? SpanFraction.one : SpanFraction.zero,
      ],
    );
    // Show [A|b] for systems, [A|I] for square matrix-only lessons, A otherwise.
    final visibleWidth = b != null
        ? n + 1
        : square
        ? n + m
        : n;
    final steps = <RowStep>[];
    void step(String text, {int? row, int? column}) {
      steps.add(
        RowStep(
          text,
          rows.map((r) => r.take(visibleWidth).toList()).toList(),
          activeRow: row,
          pivotColumn: column,
        ),
      );
    }

    step(
      b != null
          ? 'Start with augmented matrix [A | b].'
          : square
          ? 'Start with [A | I] to track the inverse.'
          : 'Start with coefficient matrix A.',
    );
    final pivots = <int>[];
    final pivotValues = <SpanFraction>[];
    var swaps = 0;
    var det = SpanFraction.one;
    var row = 0;
    for (var col = 0; col < n && row < m; col++) {
      var p = row;
      while (p < m && rows[p][col].isZero) {
        p++;
      }
      if (p == m) continue;
      if (p != row) {
        final temp = rows[p];
        rows[p] = rows[row];
        rows[row] = temp;
        det = SpanFraction.zero - det;
        swaps++;
        step('Swap R${row + 1} ↔ R${p + 1}.', row: row, column: col);
      }
      final pivot = rows[row][col];
      det = det * pivot;
      pivotValues.add(pivot);
      if (pivot != SpanFraction.one) {
        rows[row] = rows[row].map((q) => q / pivot).toList();
        step('R${row + 1} ← R${row + 1} ÷ ($pivot).', row: row, column: col);
      }
      for (var i = 0; i < m; i++) {
        if (i == row || rows[i][col].isZero) continue;
        final k = rows[i][col];
        rows[i] = List.generate(
          rows[i].length,
          (j) => rows[i][j] - k * rows[row][j],
        );
        step('R${i + 1} ← R${i + 1} − ($k)R${row + 1}.', row: i, column: col);
      }
      pivots.add(col);
      row++;
    }
    final rank = pivots.length;
    final inconsistent =
        b != null &&
        rows.any((r) => r.take(n).every((x) => x.isZero) && !r[n].isZero);
    // Normalize the augmented pivot and clear its column as a final RREF
    // step when the system is inconsistent. This never changes rank(A).
    if (inconsistent) {
      var p = rank;
      while (p < m && rows[p][n].isZero) {
        p++;
      }
      if (p != rank) {
        final temp = rows[p];
        rows[p] = rows[rank];
        rows[rank] = temp;
        step(
          'Swap R${rank + 1} ↔ R${p + 1} for the augmented pivot.',
          row: rank,
          column: n,
        );
      }
      final k = rows[rank][n];
      if (k != SpanFraction.one) {
        rows[rank] = rows[rank].map((x) => x / k).toList();
        step(
          'Normalize the contradictory row R${rank + 1} by $k.',
          row: rank,
          column: n,
        );
      }
      for (var i = 0; i < m; i++) {
        if (i == rank || rows[i][n].isZero) continue;
        final k = rows[i][n];
        rows[i] = List.generate(
          rows[i].length,
          (j) => rows[i][j] - k * rows[rank][j],
        );
        step('R${i + 1} ← R${i + 1} − ($k)R${rank + 1}.', row: i, column: n);
      }
    }
    final free = [
      for (var c = 0; c < n; c++)
        if (!pivots.contains(c)) c,
    ];
    final coeff = _freeze(rows.map((r) => r.take(n).toList()).toList());
    final nullBasis = <List<SpanFraction>>[];
    for (final f in free) {
      final z = List.filled(n, SpanFraction.zero);
      z[f] = SpanFraction.one;
      for (var r = 0; r < rank; r++) {
        z[pivots[r]] = SpanFraction.zero - coeff[r][f];
      }
      nullBasis.add(List.unmodifiable(z));
    }
    List<SpanFraction>? particular;
    SystemKind? kind;
    if (b != null) {
      kind = inconsistent
          ? SystemKind.inconsistent
          : rank == n
          ? SystemKind.unique
          : SystemKind.infinite;
      if (!inconsistent) {
        particular = List.filled(n, SpanFraction.zero);
        for (var r = 0; r < rank; r++) {
          particular[pivots[r]] = rows[r][n];
        }
      }
    }
    final inverse = square && rank == n
        ? _freeze(rows.map((r) => r.skip(identityStart).toList()).toList())
        : null;
    // Independent residual verification on original exact inputs.
    List<SpanFraction> apply(List<SpanFraction> v) => a.exact.map((r) {
      var sum = SpanFraction.zero;
      for (var j = 0; j < n; j++) {
        sum = sum + r[j] * v[j];
      }
      return sum;
    }).toList();
    if (particular != null) {
      final actual = apply(particular);
      for (var i = 0; i < m; i++) {
        if (actual[i] != b![i][0])
          throw const FormatException('Exact solution verification failed.');
      }
    }
    for (final z in nullBasis) {
      if (apply(z).any((x) => !x.isZero))
        throw const FormatException('Exact null-space verification failed.');
    }
    if (inverse != null) {
      for (var j = 0; j < n; j++) {
        final actual = apply(inverse.map((r) => r[j]).toList());
        for (var i = 0; i < m; i++) {
          if (actual[i] != (i == j ? SpanFraction.one : SpanFraction.zero))
            throw const FormatException('Exact inverse verification failed.');
        }
      }
    }
    return EliminationAnalysis(
      rref: coeff,
      steps: List.unmodifiable(steps),
      pivots: List.unmodifiable(pivots),
      free: List.unmodifiable(free),
      pivotValues: List.unmodifiable(pivotValues),
      swaps: swaps,
      determinant: square ? (rank == n ? det : SpanFraction.zero) : null,
      rankAugmented: b == null ? null : rank + (inconsistent ? 1 : 0),
      inverse: inverse,
      kind: kind,
      particular: particular == null ? null : List.unmodifiable(particular),
      nullBasis: List.unmodifiable(nullBasis),
    );
  }
}

class EliminationAnalysis {
  const EliminationAnalysis({
    required this.rref,
    required this.steps,
    required this.pivots,
    required this.free,
    required this.determinant,
    required this.pivotValues,
    required this.swaps,
    required this.rankAugmented,
    required this.inverse,
    required this.kind,
    required this.particular,
    required this.nullBasis,
  });
  final ExactRows rref;
  final List<RowStep> steps;
  final List<int> pivots, free;
  int get rank => pivots.length;
  int get nullity => free.length;
  final SpanFraction? determinant;
  final List<SpanFraction> pivotValues;
  final int swaps;
  String get determinantExplanation {
    if (determinant == null) return 'The determinant requires a square matrix.';
    if (determinant!.isZero)
      return 'A coefficient pivot is missing: rank < matrix size, determinant = 0.';
    return 'det(A) = (−1)^$swaps × ${pivotValues.map((v) => "($v)").join(" × ")} = $determinant';
  }

  final int? rankAugmented;
  final ExactRows? inverse;
  final SystemKind? kind;
  final List<SpanFraction>? particular;
  final List<List<SpanFraction>> nullBasis;
  String get solutionText {
    if (kind == null) return 'No right-hand side supplied.';
    if (kind == SystemKind.inconsistent)
      return 'No solution: rank([A | b]) exceeds rank(A).';
    final p = '(${particular!.join(', ')})';
    if (kind == SystemKind.unique) return 'Unique solution: x = $p';
    return 'Infinitely many solutions: x = $p${List.generate(nullBasis.length, (i) => ' + t${i + 1}(${nullBasis[i].join(', ')})').join()} (free parameters)';
  }
}
