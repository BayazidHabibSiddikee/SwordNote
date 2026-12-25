import '../../canvas/domain/note_library.dart';
import '../../science_lab/fraction_study.dart';
import '../../science_lab/bangla_numerals.dart';
import '../../science_lab/numeracy_study.dart';
import '../../science_lab/category_counts.dart';

part 'curriculum_examples_data.dart';

/// Approximate learning levels, not a claim that countries teach each topic
/// in exactly the same year. College means introductory tertiary study.
enum ExampleLevel {
  grade1('Grade 1'),
  grade2('Grade 2'),
  grade3('Grade 3'),
  grade4('Grade 4'),
  grade5('Grade 5'),
  grade6('Grade 6'),
  grade7('Grade 7'),
  grade8('Grade 8'),
  grade9('Grade 9'),
  grade10('Grade 10'),
  grade11('Grade 11'),
  grade12('Grade 12'),
  college('Intro college');

  const ExampleLevel(this.label);
  final String label;
}

enum ExampleSubject {
  mathematics('Mathematics'),
  generalScience('General science'),
  physics('Physics'),
  chemistry('Chemistry'),
  biology('Biology'),
  earthSpace('Earth & space'),
  measurementData('Measurement & data'),
  computing('Computing'),
  engineering('Engineering'),
  humanities('Humanities & language'),
  economics('Economics & society');

  const ExampleSubject(this.label);
  final String label;
}

/// Original exercise, not an excerpt from any textbook. A model request is
/// optional and always explicit: text-only examples have no launch action.
class CurriculumExample {
  const CurriculumExample({
    required this.id,
    required this.level,
    required this.subject,
    required this.title,
    required this.problem,
    required this.worked,
    required this.keywords,
    this.modelInput,
    this.modelInstruction,
  });
  final String id, title, problem, worked, keywords;
  final ExampleLevel level;
  final ExampleSubject subject;
  final String? modelInput, modelInstruction;
  bool get hasModel => modelInput != null;
}

class CurriculumExamples {
  static const entries = _curriculumExamples;
  static const _stop = {
    'a',
    'an',
    'the',
    'is',
    'are',
    'was',
    'were',
    'be',
    'to',
    'of',
    'in',
    'on',
    'at',
    'and',
    'or',
    'for',
    'with',
    'from',
    'by',
    'what',
    'which',
    'why',
    'how',
    'can',
    'could',
    'would',
    'should',
    'does',
    'do',
    'did',
    'me',
    'you',
    'your',
    'my',
    'i',
    'please',
    'show',
    'tell',
    'explain',
    'calculate',
    'find',
    'solve',
    'draw',
    'write',
    'student',
    'teacher',
    'example',
    'problem',
    'question',
    'visualize',
    'model',
    'use',
    'using',
    'about',
    'it',
    'its',
    'this',
    'that',
    'these',
    'there',
    'then',
    'if',
    'has',
    'have',
    'each',
    'much',
    'many',
  };
  static Set<String> _words(String raw) =>
      RegExp(r'[a-z0-9]+')
          .allMatches(normalizeNoteSearch(normalizeBanglaNumerals(raw)))
          .map((m) => m[0]!)
          .where((t) => !_stop.contains(t))
          .toSet();
  static String _compact(String raw) =>
      normalizeNoteSearch(normalizeBanglaNumerals(raw))
          .replaceAll(RegExp(r'\s+'), '')
          .replaceAll('×', '*')
          .replaceAll('÷', '/');

  // Preserve both operands and operation; reduced equivalent fractions are
  // not the identical exercise. Only parser-valid input qualifies.
  static (FractionOperation, int, int, int?, int?)? _fractionKey(String text) {
    if (!FractionStudy.looksLikeRequest(text)) return null;
    try {
      final f = FractionStudy.parse(text);
      return (
        f.operation,
        f.a.numerator,
        f.a.denominator,
        f.b?.numerator,
        f.b?.denominator,
      );
    } on FormatException {
      return null;
    }
  }

  static (NumeracyOperation, String, String, String?)? _numeracyKey(
    String text,
  ) {
    if (!NumeracyStudy.looksLikeRequest(text)) return null;
    try {
      final n = NumeracyStudy.parse(text);
      return (n.operation, n.a, n.b, n.c);
    } on FormatException {
      return null;
    }
  }

  static String? _categoryKey(String text) {
    if (!CategoryCounts.looksLikeRequest(text)) return null;
    try {
      final c = CategoryCounts.parse(text);
      final pairs =
          c.rows
              .map(
                (r) =>
                    "${r.label.toLowerCase().replaceAll(RegExp(r'\s+'), ' ')}=${r.count}",
              )
              .toList()
            ..sort();
      return pairs.join(',');
    } on FormatException {
      return null;
    }
  }

  static String _problemKey(String text) =>
      normalizeNoteSearch(normalizeBanglaNumerals(text))
          .replaceFirst(RegExp(r'[.?!]$'), '')
          .trim();

  /// Deterministic related-example search, not semantic question solving.
  /// Match exact model input or weighted title/keyword/phrase tokens. Do not
  /// invent a match for unrelated text or silently truncate long input.
  static List<CurriculumExample> find(
    String query, {
    ExampleLevel? level,
    ExampleSubject? subject,
    bool modelOnly = false,
  }) {
    if (query.length > 512) return const [];
    final filtered = entries.where(
      (e) =>
          (level == null || e.level == level) &&
          (subject == null || e.subject == subject) &&
          (!modelOnly || e.hasModel),
    );
    final text = query.trim();
    if (text.isEmpty) return List.unmodifiable(filtered);
    final tokens = _words(text);
    final meaningful = tokens
        .where((t) => RegExp(r'[a-z]').hasMatch(t) && t.length > 1)
        .toSet();
    final queryCompact = _compact(text);
    final queryProblem = _problemKey(text);
    final queryFraction = _fractionKey(text);
    final queryNumeracy = _numeracyKey(text);
    final categoryQuery = CategoryCounts.looksLikeRequest(text);
    final queryCategory = _categoryKey(text);
    final arithmetic = RegExp(
      r'^[-+]?\d+(?:\.\d+)?[+*/-]\d+(?:\.\d+)?(?:=[-+]?\d+(?:\.\d+)?)?$',
    ).hasMatch(queryCompact);
    final scores = <({CurriculumExample entry, int score})>[];
    for (final e in filtered) {
      final exactModel =
          e.modelInput != null &&
          (categoryQuery
              ? queryCategory != null &&
                    queryCategory == _categoryKey(e.modelInput!)
              : queryCompact == _compact(e.modelInput!));
      final exactProblem =
          queryProblem.isNotEmpty && queryProblem == _problemKey(e.problem);
      final exactFraction =
          queryFraction != null &&
          e.modelInput != null &&
          queryFraction == _fractionKey(e.modelInput!);
      final exact =
          exactProblem ||
          exactModel ||
          exactFraction ||
          (queryNumeracy != null &&
              e.modelInput != null &&
              queryNumeracy == _numeracyKey(e.modelInput!));
      final title = _words(e.title),
          tags = _words(e.keywords),
          problem = _words(e.problem),
          model = _words(e.modelInput ?? '');
      final selected = meaningful.isEmpty ? tokens : meaningful;
      final exactArithmetic =
          arithmetic &&
          RegExp(r'(^|[^0-9.])' + RegExp.escape(queryCompact) + r'([^0-9.]|$)')
              .hasMatch(_compact(e.worked));
      var score = exactProblem
              ? 300
              : exact
              ? 200
              : exactArithmetic
              ? 80
              : 0,
          strong = exact || exactArithmetic ? 1 : 0,
          weak = 0;
      for (final token in selected) {
        // Isolated numbers are not enough to retrieve unrelated word problems.
        if (!RegExp(r'[a-z]').hasMatch(token) && !exact) continue;
        if (title.contains(token)) {
          score += 7;
          strong++;
        } else if (tags.contains(token)) {
          score += 5;
          strong++;
        } else if (model.contains(token)) {
          score += 4;
          strong++;
        } else if (problem.contains(token)) {
          score++;
          weak++;
        }
      }
      if (!exact && strong == 0 && weak < 2) continue;
      if (normalizeNoteSearch(e.title).contains(normalizeNoteSearch(text)))
        score += 8;
      if (score > 0) scores.add((entry: e, score: score));
    }
    scores.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0
          ? byScore
          : entries.indexOf(a.entry).compareTo(entries.indexOf(b.entry));
    });
    return List.unmodifiable(scores.map((e) => e.entry));
  }
}
