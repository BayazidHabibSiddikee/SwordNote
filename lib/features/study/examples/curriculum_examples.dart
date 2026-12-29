import '../../canvas/domain/note_library.dart';
import '../../science_lab/arithmetic_study.dart';
import '../../science_lab/formula_engine.dart';
import '../../science_lab/fraction_study.dart';
import '../../science_lab/bangla_numerals.dart';
import '../../science_lab/numeracy_study.dart';
import '../../science_lab/category_counts.dart';

part 'curriculum_examples_data.dart';

/// Approximate learning levels, not a claim that countries teach each topic
/// in exactly the same year. Undergraduate means introductory tertiary study.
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
  college('Undergraduate');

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
    this.hint,
    this.modelKind = ExampleModelKind.visualizationInput,
  });
  final String id, title, problem, worked, keywords;
  final ExampleLevel level;
  final ExampleSubject subject;
  final String? modelInput, modelInstruction;
  final String? hint;
  final ExampleModelKind modelKind;
  bool get hasModel => modelInput != null;
}

enum ExampleModelKind {
  visualizationInput,
  energyTransfer,
  hardyWeinberg,
  markRecapture,
  limitingReactant,
  moles,
  particleCount,
  punnettSquare,
  titration,
  transcription,
  mitosis,
  selection,
}

/// A direct bank question is not the same as a matching model. The latter
/// may be linked to many distinct worked problems with different values.
enum ExampleMatchKind {
  question('Matching question'),
  model('Matching model'),
  related('Related practice'),
  browse('Browse example');

  const ExampleMatchKind(this.label);
  final String label;
  bool get direct => this == question || this == model;
}

class CurriculumExampleMatch {
  const CurriculumExampleMatch(this.example, this.kind);
  final CurriculumExample example;
  final ExampleMatchKind kind;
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
      final pairs = c.rows.map((r) => "${r.label}=${r.count}").toList()..sort();
      return pairs.join(',');
    } on FormatException {
      return null;
    }
  }

  static String _problemKey(String text) =>
      normalizeNoteSearch(normalizeBanglaNumerals(text))
          .replaceFirst(RegExp(r'[.?!]$'), '')
          .trim();

  // For direct claims, preserve case, punctuation, exponent/subscript and
  // token boundaries. Loose normalized strings below only rank related hits.
  static String _literal(String text) => text.trim();

  // A model key is derived only from a successful parse in the same precedence
  // as the composer. Different operators, operands and physical meanings must
  // not become a direct match just because their answers coincide.
  static Object? _modelKey(String text) {
    if (CategoryCounts.looksLikeRequest(text)) {
      final key = _categoryKey(text);
      return key == null ? null : ('counts', key);
    }
    if (NumeracyStudy.looksLikeRequest(text)) {
      final key = _numeracyKey(text);
      return key == null ? null : ('numeracy', key);
    }
    if (FractionStudy.looksLikeRequest(text)) {
      final key = _fractionKey(text);
      return key == null ? null : ('fraction', key);
    }
    if (ArithmeticStudy.looksLikeRequest(text)) {
      try {
        final a = ArithmeticStudy.parse(text);
        return ('arithmetic', a.operation, a.a, a.b);
      } on FormatException {
        return null;
      }
    }
    final parser = FormulaParser();
    if (!RegExp(r'→|->|=>').hasMatch(text) && parser.looksLikeFormula(text)) {
      final m = parser.parse(text).model;
      if (m != null) return ('formula', m.scene, m.equation, m.unit);
    }
    // Other supported worksheets can be matched by their literal bank
    // request only; don't guess semantic equality from stripped text.
    return null;
  }

  static final _modelKeys = {
    for (final e in entries)
      if (e.modelInput != null) e.id: _modelKey(e.modelInput!),
  };

  /// Compatibility API for callers that need just the exercises.
  static List<CurriculumExample> find(
    String query, {
    ExampleLevel? level,
    ExampleSubject? subject,
    bool modelOnly = false,
  }) => List.unmodifiable(
    search(
      query,
      level: level,
      subject: subject,
      modelOnly: modelOnly,
    ).map((match) => match.example),
  );

  /// Search the original bank, not arbitrary written-problem solving.
  /// Direct matches are ranked before related suggestions. A blank query
  /// browses the catalog and never claims a match.
  static List<CurriculumExampleMatch> search(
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
    if (text.isEmpty) {
      return List.unmodifiable(
        filtered.map((e) => CurriculumExampleMatch(e, ExampleMatchKind.browse)),
      );
    }
    final tokens = _words(text);
    final meaningful = tokens
        .where((t) => RegExp(r'[a-z]').hasMatch(t) && t.length > 1)
        .toSet();
    final queryCompact = _compact(text);
    final queryProblem = _problemKey(text);
    final modelKey = _modelKey(text);
    final arithmetic = RegExp(
      r'^[-+]?\d+(?:\.\d+)?[+*/-]\d+(?:\.\d+)?(?:=[-+]?\d+(?:\.\d+)?)?$',
    ).hasMatch(queryCompact);
    final scores = <({CurriculumExampleMatch match, int score})>[];
    for (final e in filtered) {
      final sameQuestion = _literal(text) == _literal(e.problem);
      final sameModel =
          e.modelInput != null &&
          (_literal(text) == _literal(e.modelInput!) ||
              (modelKey != null && modelKey == _modelKeys[e.id]));
      final kind = sameQuestion
          ? ExampleMatchKind.question
          : sameModel
          ? ExampleMatchKind.model
          : ExampleMatchKind.related;
      final looseQuestion =
          queryProblem.isNotEmpty && queryProblem == _problemKey(e.problem);
      // A substring of a worked answer is at most a related practice
      // suggestion. Avoid the old case/space-stripped "exact model" shortcut.
      final relatedArithmetic =
          arithmetic &&
          RegExp(r'(^|[^0-9.])' + RegExp.escape(queryCompact) + r'([^0-9.]|$)')
              .hasMatch(_compact(e.worked));
      final title = _words(e.title),
          tags = _words(e.keywords),
          problem = _words(e.problem),
          model = _words(e.modelInput ?? '');
      final selected = meaningful.isEmpty ? tokens : meaningful;
      var score = sameQuestion
              ? 300
              : sameModel
              ? 200
              : looseQuestion
              ? 100
              : relatedArithmetic
              ? 80
              : 0,
          strong = kind.direct || looseQuestion || relatedArithmetic ? 1 : 0,
          weak = 0;
      for (final token in selected) {
        if (!RegExp(r'[a-z]').hasMatch(token) && !kind.direct) continue;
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
      if (!kind.direct && strong == 0 && weak < 2) continue;
      if (normalizeNoteSearch(e.title).contains(normalizeNoteSearch(text))) {
        score += 8;
      }
      if (score > 0) {
        scores.add((match: CurriculumExampleMatch(e, kind), score: score));
      }
    }
    scores.sort((a, b) {
      final byKind = a.match.kind.index.compareTo(b.match.kind.index);
      if (byKind != 0) return byKind;
      final byScore = b.score.compareTo(a.score);
      return byScore != 0
          ? byScore
          : entries
                .indexOf(a.match.example)
                .compareTo(entries.indexOf(b.match.example));
    });
    return List.unmodifiable(scores.map((e) => e.match));
  }
}
