import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/domain/note_library.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';

CanvasNote note(
  String id,
  String title,
  String text,
  int hour, {
  String? owner,
}) => CanvasNote(
  id: id,
  ownerUserId: owner,
  title: title,
  strokes: const [],
  recognizedText: text,
  createdAt: DateTime.utc(2026, 12, 23),
  updatedAt: DateTime.utc(2026, 12, 23, hour),
);
void main() {
  final p = note('p', 'Weight and force', 'F = mg', 12);
  final c = note('c', 'Molecular bonds', 'H₂O', 11, owner: 'a');
  final m = note('m', 'Calculus', 'y = x²', 10, owner: 'b');
  final all = [m, c, p];
  test('local subject grouping and stable recency do not alter notes', () {
    expect(noteSubject(p), NoteSubject.physics);
    expect(noteSubject(c), NoteSubject.chemistry);
    expect(noteSubject(m), NoteSubject.math);
    expect(sortedNotes(all).map((n) => n.id), ['p', 'c', 'm']);
    expect(all.map((n) => n.id), ['m', 'c', 'p']);
    expect(noteSubject(note('x', 'Unlabeled', '', 0)), NoteSubject.general);
  });
  test(
    'search uses title and recognized text, including mathematical notation',
    () {
      expect(filterNotes(all, query: 'h2o').single.id, 'c');
      expect(filterNotes(all, query: 'y=x^2').single.id, 'm');
      expect(filterNotes(all, query: 'weight mg').single.id, 'p');
      expect(filterNotes(all, subject: NoteSubject.chemistry).single.id, 'c');
      expect(filterNotes(all, query: 'none'), isEmpty);
    },
  );
  test(
    'private account notes are not included for other accounts or signed out',
    () {
      expect(all.where((n) => noteVisibleTo(n, null)).map((n) => n.id), ['p']);
      expect(all.where((n) => noteVisibleTo(n, 'a')).map((n) => n.id), [
        'c',
        'p',
      ]);
      expect(all.where((n) => noteVisibleTo(n, 'b')).map((n) => n.id), [
        'm',
        'p',
      ]);
    },
  );
}
