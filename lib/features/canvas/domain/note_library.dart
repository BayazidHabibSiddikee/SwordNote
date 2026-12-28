import '../models/canvas_note.dart';

enum NoteSubject {
  physics('Physics'),
  chemistry('Chemistry'),
  math('Math'),
  biology('Biology'),
  general('General');

  const NoteSubject(this.label);
  final String label;
}

/// Inference is only a UI filter; it never writes labels into existing notes.
NoteSubject noteSubject(CanvasNote note) {
  final text =
      '${note.title}\n${note.recognizedText}\n${note.studyContent.searchableText}'
          .toLowerCase();
  final subjects = <NoteSubject>[
    if (RegExp(
          r'\b(physics|projectile|pendulum|kinetic energy|gravity|force|velocity|ohm|voltage|circuit|acceleration)\b',
        ).hasMatch(text) ||
        RegExp(r'\bf\s*=\s*m\s*[ga]\b').hasMatch(text))
      NoteSubject.physics,
    if (RegExp(
      r'\b(chemistry|molecule|stoichiometry|reaction|molecular|molar|chemical|h2o|co2|nh3|ch4)\b',
    ).hasMatch(text))
      NoteSubject.chemistry,
    if (RegExp(
          r'\b(math|maths|mathematics|calculus|algebra|eigenvalue|eigenvalues|integral|derivative|differential|polynomial|function)\b',
        ).hasMatch(text) ||
        RegExp(r'\by\s*=').hasMatch(text))
      NoteSubject.math,
    if (RegExp(
      r'\b(biology|cell|mitochondria|photosynthesis|krebs|dna)\b',
    ).hasMatch(text))
      NoteSubject.biology,
  ];
  return subjects.length == 1 ? subjects.single : NoteSubject.general;
}

List<String> noteSubjectLabels(CanvasNote note) =>
    note.studyContent.subjects.isEmpty
    ? [noteSubject(note).label]
    : note.studyContent.subjects;

String normalizeNoteSearch(String input) {
  var value = input.toLowerCase().trim();
  const sub = '₀₁₂₃₄₅₆₇₈₉', sup = '⁰¹²³⁴⁵⁶⁷⁸⁹';
  for (var i = 0; i < 10; i++) {
    value = value.replaceAll(sub[i], '$i').replaceAll(sup[i], '^$i');
  }
  return value.replaceAll('−', '-').replaceAll(RegExp(r'\s+'), ' ');
}

/// Device drafts are visible without sign-in; account-owned notes only to
/// their current owner. The SQLite store is retained and not migrated.
bool noteVisibleTo(CanvasNote note, String? ownerId) =>
    note.ownerUserId == null ||
    (ownerId != null && note.ownerUserId == ownerId);

List<CanvasNote> sortedNotes(List<CanvasNote> notes) =>
    List.of(notes)..sort((a, b) {
      final date = b.updatedAt.compareTo(a.updatedAt);
      return date == 0 ? a.id.compareTo(b.id) : date;
    });

List<CanvasNote> filterNotes(
  List<CanvasNote> notes, {
  String query = '',
  NoteSubject? subject,
  String? subjectLabel,
}) {
  final terms = normalizeNoteSearch(
    query,
  ).split(' ').where((t) => t.isNotEmpty);
  return sortedNotes(
    notes.where((note) {
      final label = subjectLabel ?? subject?.label;
      if (label != null &&
          !noteSubjectLabels(
            note,
          ).any((s) => s.toLowerCase() == label.toLowerCase()))
        return false;
      final text = normalizeNoteSearch(
        '${note.title} ${note.recognizedText} ${note.studyContent.searchableText} ${noteSubjectLabels(note).join(' ')}',
      );
      final compact = text.replaceAll(" ", "");
      return terms.every(
        (term) =>
            text.contains(term) ||
            (RegExp(r"[=^+*/0-9]").hasMatch(term) && compact.contains(term)),
      );
    }).toList(),
  );
}
