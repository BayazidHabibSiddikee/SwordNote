import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/ai/data/note_context_retriever.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';

CanvasNote note(String id, String title, String text) => CanvasNote(
  id: id,
  title: title,
  recognizedText: text,
  strokes: const [],
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

void main() {
  test('selects saved recognized text relevant to a canvas question', () {
    const retriever = NoteContextRetriever(maxNotes: 2);
    final context = retriever.build(
      question: 'How does acceleration relate to velocity?',
      currentNoteId: 'current',
      currentTitle: 'Today',
      currentText: 'Review motion equations.',
      savedNotes: [
        note('chem', 'Organic chemistry', 'Benzene has a stable ring.'),
        note(
          'kin',
          'Kinematics',
          'Acceleration is change in velocity over time.',
        ),
      ],
    );

    expect(context, contains('Note: Today'));
    expect(context, contains('Note: Kinematics'));
    expect(context, isNot(contains('Organic chemistry')));
  });

  test(
    'does not duplicate the current note and applies context size limit',
    () {
      const retriever = NoteContextRetriever(maxCharacters: 45);
      final context = retriever.build(
        question: 'Explain momentum',
        currentNoteId: 'current',
        currentTitle: 'Current note',
        currentText: 'Momentum is mass times velocity.',
        savedNotes: [
          note('current', 'Current note', 'Duplicate current content.'),
          note('saved', 'Momentum', 'Momentum equals mass times velocity.'),
        ],
      );

      expect(context.length, lessThanOrEqualTo(45));
      expect('Current note'.allMatches(context).length, 1);
    },
  );
}
