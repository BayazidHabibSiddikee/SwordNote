import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/domain/note_library.dart';

void main() {
  test(
    'typed sections roundtrip verbatim and subjects normalize without forced taxonomy',
    () {
      final saved = StudyContent.create(
        [
          const StudySection(
            title: 'Lecture',
            text: 'F = mg\n  handwritten result stays separate',
          ),
          const StudySection(
            title: 'Connection',
            text: 'History of measurement',
          ),
        ],
        [' Physics ', 'History', 'physics', '  Philosophy  of   Science '],
      );
      final decoded = StudyContent.decode(saved.encode());
      expect(
        decoded.sections[0].text,
        'F = mg\n  handwritten result stays separate',
      );
      expect(decoded.sections[1].title, 'Connection');
      expect(decoded.subjects, ['Physics', 'History', 'Philosophy of Science']);
      expect(decoded.unavailable, isFalse);
    },
  );

  test('corrupt and unsupported data is blocked rather than overwritten', () {
    expect(StudyContent.decode(null).sections, isEmpty);
    for (final bad in [
      'no-json',
      '{"version":2,"sections":[],"subjects":[]}',
      '{"version":1,"sections":[],"subjects":[1]}',
      '{"version":1,"sections":[{"title":0,"text":"hi"}],"subjects":[]}',
    ]) {
      final content = StudyContent.decode(bad);
      expect(content.unavailable, isTrue);
      expect(content.encode, throwsFormatException);
    }
    expect(
      () => StudyContent.create([
        StudySection(title: 't', text: 'x' * 10001),
      ], []),
      throwsFormatException,
    );
    expect(() => StudyContent.create([], ['x' * 33]), throwsFormatException);
  });

  test(
    'search typed text, explicit multiple subjects and old cloud row compatibility',
    () {
      final day = DateTime(2026);
      final note = CanvasNote(
        id: 'note',
        title: 'Lecture',
        strokes: const [],
        recognizedText: 'F=mg',
        createdAt: day,
        updatedAt: day,
        studyContent: StudyContent.create(
          [
            const StudySection(
              title: 'Idea',
              text: 'Compare Renaissance and force',
            ),
          ],
          ['History', 'Physics'],
        ),
      );
      expect(noteSubjectLabels(note), ['History', 'Physics']);
      expect(
        filterNotes([note], query: 'renaissance physics').single.id,
        'note',
      );
      expect(filterNotes([note], subjectLabel: 'history'), [note]);
      expect(filterNotes([note], subject: NoteSubject.physics), [note]);
      expect(filterNotes([note], subject: NoteSubject.biology), isEmpty);
      expect(filterNotes([note], query: 'f=mg').single.id, 'note');
      expect(note.toRow().containsKey('study_payload'), isFalse);
      final cloud = note.toCloudRow('alice');
      expect(jsonEncode(cloud), isNot(contains('Renaissance')));
      expect(CanvasNote.fromCloudRow(cloud).studyContent.sections, isEmpty);
      final restored = CanvasNote.fromRow({
        ...note.toRow(),
        'study_payload': note.studyContent.encode(),
      });
      expect(
        restored.studyContent.sections.single.text,
        'Compare Renaissance and force',
      );
      expect(restored.recognizedText, 'F=mg');
    },
  );
}
