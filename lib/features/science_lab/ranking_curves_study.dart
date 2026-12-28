import 'binary_classification_study.dart';
import 'vector_span_study.dart';

final _zero = SpanFraction.zero;
final _two = SpanFraction(BigInt.two, BigInt.one);
SpanFraction? _ratio(int a, int b) =>
    b == 0 ? null : SpanFraction(BigInt.from(a), BigInt.from(b));
int _cmp(SpanFraction a, SpanFraction b) => (a.n * b.d).compareTo(b.n * a.d);

/// A null threshold is a distinct sentinel meaning strictly above the
/// maximum score, not threshold 1 (which may include score 1).
class RankingOperatingPoint {
  const RankingOperatingPoint(
    this.threshold,
    this.tp,
    this.fp,
    this.positives,
    this.negatives,
  );
  final SpanFraction? threshold;
  final int tp, fp, positives, negatives;
  int get tn => negatives - fp;
  int get fn => positives - tp;
  SpanFraction? get recall => _ratio(tp, positives);
  SpanFraction? get fpr => _ratio(fp, negatives);
  SpanFraction? get precision => _ratio(tp, tp + fp);
  String get label => threshold == null
      ? 'Above maximum (none positive)'
      : 'score ≥ $threshold';
}

/// Exact grouped threshold sweep. Tied scores enter as one group.
/// ROC area uses trapezoids, AP uses recall-increment-weighted precision.
class RankingCurvesStudy {
  RankingCurvesStudy(
    Iterable<SpanFraction> scores,
    Iterable<int> actual,
    this.selected,
  ) : base = BinaryClassificationStudy(scores, actual, _zero) {
    if (selected < 0 || selected >= points.length)
      throw const FormatException(
        'Select a valid threshold index (0 is above maximum).',
      );
    // Independent pair-rank identity prevents ordering/tie errors.
    if (rocAuc != rankAuc)
      throw const FormatException('ROC area verification failed.');
  }
  final BinaryClassificationStudy base;
  final int selected;
  static const maxSourceLength = 4096;
  static const mixedExample =
      'ROC PR: scores=[9/10,4/5,3/5,1/2,2/5,1/10]; actual=[1,0,1,0,1,0]; at=3';
  static const tieExample =
      'ROC PR: scores=[9/10,1/2,1/2,1/10]; actual=[1,1,0,0]; at=2';
  static const allTieExample =
      'ROC PR: scores=[1,1,1,1]; actual=[1,0,0,0]; at=1';
  static const perfectExample =
      'ROC PR: scores=[0,1/4,3/4,1]; actual=[0,0,1,1]; at=2';
  static const reverseExample =
      'ROC PR: scores=[0,1/4,3/4,1]; actual=[1,1,0,0]; at=3';
  static const noPositiveExample =
      'ROC PR: scores=[1/10,2/10,3/10]; actual=[0,0,0]; at=0';
  static const noNegativeExample =
      'ROC PR: scores=[1/10,9/10,1]; actual=[1,1,1]; at=1';
  static bool looksLikeRequest(String s) =>
      RegExp(r'^\s*ROC PR\s*:', caseSensitive: false).hasMatch(s);
  static RankingCurvesStudy parse(String s) {
    if (s.length > maxSourceLength)
      throw const FormatException('Request too long.');
    final m = RegExp(
      r'^\s*ROC PR\s*:\s*scores\s*=\s*\[([^\[\]]+)\]\s*;\s*actual\s*=\s*\[([^\[\]]+)\]\s*;\s*at\s*=\s*(\d+)\s*$',
      caseSensitive: false,
    ).firstMatch(s);
    if (m == null)
      throw const FormatException(
        'Use ROC PR: scores=[1/4,3/4]; actual=[0,1]; at=0.',
      );
    final k = int.tryParse(m[3]!);
    if (k == null)
      throw const FormatException('Use a bounded threshold index.');
    final b = BinaryClassificationStudy.parse(
      'Classification: scores=[${m[1]}]; actual=[${m[2]}]; threshold=0',
    );
    return RankingCurvesStudy(b.scores, b.actual, k);
  }

  List<SpanFraction> get scores => base.scores;
  List<int> get actual => base.actual;
  int get positives => actual.where((a) => a == 1).length;
  int get negatives => actual.length - positives;
  SpanFraction get prevalence => _ratio(positives, actual.length)!;
  String get request =>
      'ROC PR: scores=[${scores.join(",")}]; actual=[${actual.join(",")}]; at=$selected';
  String get summary =>
      'ROC and precision–recall · ${actual.length} observations';
  late final points = () {
    final out = <RankingOperatingPoint>[
      RankingOperatingPoint(null, 0, 0, positives, negatives),
    ];
    var tp = 0, fp = 0;
    for (final score in base.distinctScores.reversed) {
      for (var i = 0; i < scores.length; i++) {
        if (scores[i] != score) continue;
        if (actual[i] == 1) {
          tp++;
        } else {
          fp++;
        }
      }
      out.add(RankingOperatingPoint(score, tp, fp, positives, negatives));
    }
    if (tp != positives || fp != negatives)
      throw const FormatException(
        'Threshold sweep did not account for every row.',
      );
    return List<RankingOperatingPoint>.unmodifiable(out);
  }();
  RankingOperatingPoint get current => points[selected];
  late final SpanFraction? rocAuc = () {
    if (positives == 0 || negatives == 0) return null;
    var area = _zero;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      area += (b.fpr! - a.fpr!) * (a.recall! + b.recall!) / _two;
    }
    return area;
  }();
  late final SpanFraction? rankAuc = () {
    if (positives == 0 || negatives == 0) return null;
    var doubledWins = 0;
    for (var i = 0; i < scores.length; i++) {
      if (actual[i] != 1) continue;
      for (var j = 0; j < scores.length; j++) {
        if (actual[j] != 0) continue;
        final c = _cmp(scores[i], scores[j]);
        if (c > 0) {
          doubledWins += 2;
        } else if (c == 0) {
          doubledWins++;
        }
      }
    }
    return _ratio(doubledWins, 2 * positives * negatives);
  }();
  late final SpanFraction? averagePrecision = () {
    if (positives == 0) return null;
    var area = _zero;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      area += (b.recall! - a.recall!) * b.precision!;
    }
    return area;
  }();
  RankingCurvesStudy withSelection(int at) =>
      RankingCurvesStudy(scores, actual, at);
}
