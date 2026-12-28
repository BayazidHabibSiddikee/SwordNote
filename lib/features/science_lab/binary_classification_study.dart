import 'exact_control_coefficient.dart';
import 'vector_span_study.dart';

final _zero = SpanFraction.zero, _one = SpanFraction.one;
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);
SpanFraction? _ratio(int a, int b) =>
    b == 0 ? null : SpanFraction(BigInt.from(a), BigInt.from(b));

enum ClassificationCell { tp, tn, fp, fn }

String classificationCellLabel(ClassificationCell cell) => switch (cell) {
  ClassificationCell.tp => 'True positive',
  ClassificationCell.tn => 'True negative',
  ClassificationCell.fp => 'False positive',
  ClassificationCell.fn => 'False negative',
};

class ClassifiedObservation {
  const ClassifiedObservation(
    this.index,
    this.score,
    this.actual,
    this.predicted,
  );
  final int index, actual, predicted;
  final SpanFraction score;
  ClassificationCell get cell => actual == 1
      ? (predicted == 1 ? ClassificationCell.tp : ClassificationCell.fn)
      : (predicted == 1 ? ClassificationCell.fp : ClassificationCell.tn);
}

class BinaryClassificationStudy {
  BinaryClassificationStudy(
    Iterable<SpanFraction> scores,
    Iterable<int> actual,
    this.threshold,
  ) : scores = List.unmodifiable(scores),
      actual = List.unmodifiable(actual) {
    if (this.scores.length < 2 ||
        this.scores.length > 80 ||
        this.actual.length != this.scores.length ||
        this.actual.any((v) => v != 0 && v != 1) ||
        [...this.scores, threshold].any(
          (v) =>
              _cmp(v, _zero) < 0 ||
              _cmp(v, _one) > 0 ||
              v.n.toString().length > 12 ||
              v.d.toString().length > 12,
        )) {
      throw const FormatException(
        'Use 2–80 matching scores and binary labels (0 or 1), scores and threshold in [0,1], fractions with at most 12 digits per part.',
      );
    }
  }
  final List<SpanFraction> scores;
  final List<int> actual;
  final SpanFraction threshold;
  static const maxSourceLength = 4096;
  static const mixedExample =
      'Classification: scores=[9/10,4/5,3/5,1/2,2/5,1/10]; actual=[1,0,1,0,1,0]; threshold=1/2';
  static const tieExample =
      'Classification: scores=[1/2,1/2,1/4,3/4]; actual=[1,0,0,1]; threshold=1/2';
  static const noneExample =
      'Classification: scores=[9/10,4/5,3/5,1/2,2/5,1/10]; actual=[1,0,1,0,1,0]; threshold=1';
  static const negativeExample =
      'Classification: scores=[1/10,2/10,3/10]; actual=[0,0,0]; threshold=1/2';
  static const positiveExample =
      'Classification: scores=[1/10,9/10,1]; actual=[1,1,1]; threshold=1';
  static const perfectExample =
      'Classification: scores=[0,1/4,3/4,1]; actual=[0,0,1,1]; threshold=1/2';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*classification\s*:', caseSensitive: false).hasMatch(s);
  static BinaryClassificationStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*classification\s*:\s*scores\s*=\s*\[([^\[\]]+)\]\s*;\s*actual\s*=\s*\[([^\[\]]+)\]\s*;\s*threshold\s*=\s*([^;]+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use Classification: scores=[1/4,3/4]; actual=[0,1]; threshold=1/2.',
      );
    int label(String s) {
      final v = s.trim();
      if (v != '0' && v != '1')
        throw const FormatException('Actual labels must be 0 or 1.');
      return int.parse(v);
    }

    return BinaryClassificationStudy(
      m[1]!.split(',').map(parseExactControlCoefficient),
      m[2]!.split(',').map(label),
      parseExactControlCoefficient(m[3]!),
    );
  }

  String get request =>
      'Classification: scores=[${scores.join(",")}]; actual=[${actual.join(",")}]; threshold=$threshold';
  String get summary => 'Binary classification · ${scores.length} observations';
  late final rows = List<ClassifiedObservation>.unmodifiable(
    List.generate(
      scores.length,
      (i) => ClassifiedObservation(
        i,
        scores[i],
        actual[i],
        _cmp(scores[i], threshold) >= 0 ? 1 : 0,
      ),
    ),
  );
  int count(ClassificationCell cell) =>
      rows.where((r) => r.cell == cell).length;
  late final tp = count(ClassificationCell.tp),
      tn = count(ClassificationCell.tn),
      fp = count(ClassificationCell.fp),
      fn = count(ClassificationCell.fn);
  int get positives => tp + fn;
  int get negatives => tn + fp;
  SpanFraction get accuracy => _ratio(tp + tn, rows.length)!;
  SpanFraction? get precision => _ratio(tp, tp + fp);
  SpanFraction? get recall => _ratio(tp, tp + fn);
  SpanFraction? get specificity => _ratio(tn, tn + fp);
  SpanFraction? get falsePositiveRate => _ratio(fp, tn + fp);
  SpanFraction? get f1 => _ratio(2 * tp, 2 * tp + fp + fn);
  SpanFraction? get balancedAccuracy => recall == null || specificity == null
      ? null
      : (recall! + specificity!) / SpanFraction(BigInt.two, BigInt.one);
  late final distinctScores = List<SpanFraction>.unmodifiable(
    scores.toSet().toList()..sort(_cmp),
  );
  BinaryClassificationStudy withThreshold(SpanFraction t) =>
      BinaryClassificationStudy(scores, actual, t);
}
