import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/study/domain/study_search.dart';

import 'learning_workspace_test.dart' show openHost, makeNote;

void main() {
  test('bounded SQLite search projection skips ink and embedded images, preserves scope and deterministic ordering', () async {
    final repo = await openHost();
    final db = await repo.database;
    for (var i = 0; i < 120; i++) {
      final id = 'note-${i.toString().padLeft(3, '0')}';
      final row = makeNote(id, 'Lesson $i', 'alice').toRow();
      // Identical timestamps deliberately exercise deterministic tie sorting.
      // Raw ink cannot be decoded; search must never read it.
      row['strokes_json'] = 'invalid ink ' + 'x' * 12000;
      row['elements_json'] = 'invalid image ' + 'x' * 12000;
      row['recognized_text'] = i == 0 ? 'late formula x² − 4' : 'ordinary note';
      await db.insert('canvas_notes', row);
    }
    await repo.save(makeNote('guest', 'Guest notebook', null));
    await repo.save(makeNote('foreign', 'Foreign notebook', 'bob'));
    final page = await repo.listStudySearchPage('alice', limit: 100);
    expect(page.total, 121);
    expect(page.notes.length, 100);
    expect(page.notes.first.id, 'guest');
    expect(page.notes.last.id, 'note-098');
    expect(
      page.notes.every((n) => n.strokes.isEmpty && n.diagrams.isEmpty),
      isTrue,
    );
    expect(page.notes.any((n) => n.id == 'foreign'), isFalse);
    final match = await StudySearch(repo).run(
      'x^2 - 4',
      'alice',
      current: () => true,
      kind: StudyMatchKind.handwriting,
    );
    expect(match!.matches.single.noteId, 'note-000');
    expect(match.matches.single.excerpt, 'late formula x² − 4');
    expect(match.scanned, 100);
    expect(match.totalNotes, 121);
    expect(match.limited, isTrue);
    final bob = await repo.listStudySearchPage('bob', limit: 100);
    expect(bob.notes.map((n) => n.id).toSet(), {'guest', 'foreign'});
    expect(bob.total, 2);
    final guest = await repo.listStudySearchPage(null, limit: 100);
    expect(guest.notes.single.id, 'guest');
    expect(guest.total, 1);
    final raw = await db.rawQuery(
      'SELECT strokes_json, elements_json FROM canvas_notes WHERE id = ?',
      ['note-000'],
    );
    expect(raw.single['strokes_json'], startsWith('invalid ink'));
    expect(raw.single['elements_json'], startsWith('invalid image'));
    await expectLater(
      repo.listStudySearchPage('alice', limit: 101),
      throwsArgumentError,
    );
  });
}
