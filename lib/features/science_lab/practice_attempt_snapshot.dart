import 'algebra_tutor.dart';
import 'physics_tutor.dart';
import 'written_solve_problem.dart';

/// One completed step's learner evidence. Invalid free text is deliberately
/// not retained; only its count is recorded. Valid numeric/choice submissions
/// are stored exactly and checked again against the tutor on decode.
class PracticeStepRecord {
  PracticeStepRecord({
    required this.kind,
    required this.hints,
    required this.revealed,
    required this.incorrect,
    required this.invalid,
    required List<String>? lastWrong,
    required List<String>? answer,
  }) : lastWrong = lastWrong == null ? null : List.unmodifiable(lastWrong),
       answer = answer == null ? null : List.unmodifiable(answer);

  static const maxChecks = 999;
  final TutorKind kind;
  final int hints, incorrect, invalid;
  final bool revealed;
  final List<String>? lastWrong, answer;
  bool get helped => hints > 0 || revealed;
  bool get struggled => helped || incorrect > 0 || invalid > 0;

  Map<String, Object?> encode() => {
    'step': kind.name,
    'hints': hints,
    'revealed': revealed,
    'incorrect': incorrect,
    'invalid': invalid,
    'lastWrong': lastWrong,
    'answer': answer,
  };

  static PracticeStepRecord decode(Object? raw) {
    Never invalid() =>
        throw const FormatException('Invalid saved practice step.');
    if (raw is! Map<String, dynamic> ||
        raw.length != 7 ||
        !raw.keys.every(
          {
            'step',
            'hints',
            'revealed',
            'incorrect',
            'invalid',
            'lastWrong',
            'answer',
          }.contains,
        ))
      invalid();
    final kind = TutorKind.values
        .where((k) => k.name == raw['step'])
        .firstOrNull;
    final hints = raw['hints'],
        revealed = raw['revealed'],
        wrong = raw['incorrect'],
        bad = raw['invalid'];
    if (kind == null ||
        hints is! int ||
        hints < 0 ||
        hints > 2 ||
        revealed is! bool ||
        wrong is! int ||
        wrong < 0 ||
        wrong > maxChecks ||
        bad is! int ||
        bad < 0 ||
        bad > maxChecks)
      invalid();
    List<String>? entries(Object? value) {
      if (value == null) return null;
      if (value is! List ||
          value.isEmpty ||
          value.length > 3 ||
          value.any((v) => v is! String || v.length > 64))
        invalid();
      return value.cast<String>();
    }

    return PracticeStepRecord(
      kind: kind,
      hints: hints,
      revealed: revealed,
      incorrect: wrong,
      invalid: bad,
      lastWrong: entries(raw['lastWrong']),
      answer: entries(raw['answer']),
    );
  }
}

/// Reconstructed from the exact original question and versioned learner
/// records, not a stored score, generated answer, or untrusted hint text.
class PracticeAttemptSnapshot {
  PracticeAttemptSnapshot._(this.tutor, List<PracticeStepRecord> records)
    : records = List.unmodifiable(records);
  final PracticeTutor tutor;
  bool get isPhysics => tutor.isPhysics;
  final List<PracticeStepRecord> records;
  String get source => tutor.question.source;
  bool get isFocused => records.length != tutor.steps.length;
  int get helped => records.where((r) => r.helped).length;
  int get independent => records.length - helped;
  int get struggled => records.where((r) => r.struggled).length;
  TutorStep stepFor(TutorKind kind) =>
      tutor.steps.firstWhere((s) => s.kind == kind);
  List<TutorKind> get difficultKinds => [
    for (final r in records)
      if (r.struggled) r.kind,
  ];
  List<Map<String, Object?>> encode() =>
      records.map((r) => r.encode()).toList();

  static PracticeAttemptSnapshot capture(
    String source,
    List<PracticeStepRecord> records, {
    bool physics = false,
  }) =>
      decode(source, records.map((r) => r.encode()).toList(), physics: physics);

  static PracticeAttemptSnapshot decode(
    String source,
    Object? value, {
    bool physics = false,
  }) {
    Never invalid() =>
        throw const FormatException('Invalid saved practice attempt.');
    final question = WrittenSolveProblem.tryParse(source);
    final PracticeTutor? tutor = physics
        ? PhysicsTutor.fromProblem(question)
        : AlgebraTutor.fromProblem(question);
    if (tutor == null ||
        value is! List ||
        value.isEmpty ||
        value.length > tutor.steps.length)
      invalid();
    final records = <PracticeStepRecord>[];
    var previous = -1;
    for (final raw in value) {
      final r = PracticeStepRecord.decode(raw);
      final index = tutor.steps.indexWhere((s) => s.kind == r.kind);
      if (index <= previous) invalid();
      previous = index;
      final step = tutor.steps[index];
      if ((r.incorrect > 0) != (r.lastWrong != null) ||
          (r.lastWrong != null &&
              step.check(r.lastWrong!).status != TutorCheck.incorrect) ||
          (r.answer == null && !r.revealed) ||
          (r.answer != null &&
              step.check(r.answer!).status != TutorCheck.correct))
        invalid();
      records.add(r);
    }
    return PracticeAttemptSnapshot._(tutor, records);
  }

  List<String> get reportLines => [
    isFocused ? 'Focused practice attempt' : 'Full practice attempt',
    '${records.length} completed step(s), $independent without hints or reveal, $helped with help.',
    '$struggled step(s) had mistakes or assistance; this is not a mastery score.',
    for (final r in records) ...[
      '${stepFor(r.kind).title}: ${r.incorrect} incorrect, ${r.invalid} invalid checks, hint level ${r.hints}${r.revealed ? ', answer revealed' : ''}.',
      if (r.lastWrong != null)
        'Last incorrect answer: ${r.lastWrong!.join(' · ')}',
      if (r.answer != null) 'Checked correct answer: ${r.answer!.join(' · ')}',
      if (r.answer == null)
        'Continued with revealed answer; no correct submission recorded.',
    ],
  ];
}
