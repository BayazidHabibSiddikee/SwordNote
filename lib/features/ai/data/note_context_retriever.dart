import '../../canvas/models/canvas_note.dart';

/// Selects relevant recognized text locally before an AI request is made.
class NoteContextRetriever {
  const NoteContextRetriever({this.maxNotes = 4, this.maxCharacters = 10000});

  final int maxNotes;
  final int maxCharacters;

  String build({
    required String question,
    required String currentNoteId,
    required String currentTitle,
    required String currentText,
    required List<CanvasNote> savedNotes,
  }) {
    final queryTerms = _terms(question);
    final candidates =
        savedNotes
            .where(
              (note) =>
                  note.id != currentNoteId &&
                  note.recognizedText.trim().isNotEmpty,
            )
            .map((note) => (note: note, score: _score(note, queryTerms)))
            .where((candidate) => candidate.score > 0)
            .toList()
          ..sort((left, right) => right.score.compareTo(left.score));

    final selected = <({String title, String text})>[
      if (currentText.trim().isNotEmpty)
        (title: currentTitle, text: currentText.trim()),
      ...candidates
          .take(maxNotes)
          .map(
            (candidate) => (
              title: candidate.note.title,
              text: candidate.note.recognizedText.trim(),
            ),
          ),
    ];
    if (selected.isEmpty) return '';

    final sections = <String>[];
    var remaining = maxCharacters;
    for (final note in selected) {
      if (remaining <= 0) break;
      final prefix = 'Note: ${note.title}\n';
      final available = remaining - prefix.length;
      if (available <= 0) break;
      final text = note.text.length <= available
          ? note.text
          : '${note.text.substring(0, available - 1)}…';
      final section = '$prefix$text';
      sections.add(section);
      remaining -= section.length + 2;
    }
    return sections.join('\n\n');
  }

  double _score(CanvasNote note, Set<String> queryTerms) {
    if (queryTerms.isEmpty) return 0;
    final title = _terms(note.title);
    final body = _terms(note.recognizedText);
    var score = 0.0;
    for (final term in queryTerms) {
      if (title.contains(term)) score += 3;
      if (body.contains(term)) score += 1;
    }
    return score;
  }

  Set<String> _terms(String text) => RegExp(
    r"[\p{L}\p{N}]+",
    unicode: true,
  ).allMatches(text.toLowerCase()).map((match) => match[0]!).toSet();
}
