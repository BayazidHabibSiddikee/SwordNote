import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/archive/domain/study_archive.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/study/domain/recall_excerpt.dart';
import 'package:swordnote/features/study/domain/revision_planner.dart';

import 'learning_workspace_test.dart' show openHost, makeNote, card, at;

void main() {
  test('owner-scoped append deduplicates, preserves review history and restores exact excerpt', () async {
    final repo = await openHost();
    await repo.save(makeNote('cards', 'Notebook', 'alice'));
    await repo.saveStudyContent(
      'cards',
      'alice',
      StudyContent.create(
        [
          const StudySection(
            title: 'Physics',
            text: 'Mass and acceleration\nF = mg',
          ),
        ],
        ['Physics'],
      ),
      expected: const StudyContent.empty(),
    );
    await repo.recordCardReview(
      'cards',
      'alice',
      card,
      RecallRating.recalled,
      at,
    );
    final next = RecallExcerpt.fromSelection(
      'Mass and acceleration\nF = mg',
      22,
      28,
    ).card('What is weight?');
    final appended = await repo.appendExcerptCard('cards', 'alice', next);
    expect(appended.added, true);
    expect(appended.cards.length, 2);
    expect(appended.cards.last.back, 'F = mg');
    expect((await repo.appendExcerptCard('cards', 'alice', next)).added, false);
    await expectLater(
      repo.appendExcerptCard('cards', 'bob', next),
      throwsStateError,
    );
    await expectLater(
      repo.appendExcerptCard(
        'cards',
        'alice',
        const CanvasFlashcard(front: '', back: 'invalid'),
      ),
      throwsFormatException,
    );
    final saved = (await repo.getById('cards', ownerId: 'alice'))!;
    expect(saved.strokes.single.points.single.x, 15);
    expect(
      saved.studyContent.sections.single.text,
      'Mass and acceleration\nF = mg',
    );
    expect(saved.flashcards.length, 2);
    final reviews = await repo.listCardReviews('alice');
    expect(reviews.single.progress!.attempts, 1);
    expect(reviews.single.cardKey, reviewCardKey(card));
    final newReview = await repo.recordCardReview(
      'cards',
      'alice',
      next,
      RecallRating.recalled,
      at,
    );
    expect(newReview.attempts, 1);
    expect(newReview.dueAt, at.add(const Duration(days: 1)));
    final backup = await repo.archive.capture('alice');
    await repo.archive.restore(StudyArchive.parse(backup.bytes), 'bob');
    final restored = (await repo.listNotesForUser('bob')).single;
    expect(restored.flashcards.last.back, 'F = mg');
    expect(restored.flashcards.length, 2);
    expect((await repo.listCardReviews('bob')).length, 2);
  });
  test(
    'full or corrupt deck rejects append without overwriting stored data',
    () async {
      final repo = await openHost();
      await repo.save(makeNote('full', 'Notebook', 'alice'));
      final db = await repo.database;
      final raw = jsonEncode(
        List.generate(
          RecallExcerpt.maxCards,
          (i) => {'front': 'Question $i', 'back': 'Answer $i'},
        ),
      );
      await db.update(
        'canvas_notes',
        {'flashcards_json': raw},
        where: 'id = ?',
        whereArgs: ['full'],
      );
      const next = CanvasFlashcard(front: 'New', back: 'New answer');
      await expectLater(
        repo.appendExcerptCard('full', 'alice', next),
        throwsFormatException,
      );
      final full = (await db.query(
        'canvas_notes',
        columns: ['flashcards_json'],
        where: 'id = ?',
        whereArgs: ['full'],
      )).single;
      expect(full['flashcards_json'], raw);
      const invalid = '[{"front":"old","back":"old","unknown":true}]';
      await db.update(
        'canvas_notes',
        {'flashcards_json': invalid},
        where: 'id = ?',
        whereArgs: ['full'],
      );
      await expectLater(
        repo.appendExcerptCard('full', 'alice', next),
        throwsFormatException,
      );
      final corrupt = (await db.query(
        'canvas_notes',
        columns: ['flashcards_json'],
        where: 'id = ?',
        whereArgs: ['full'],
      )).single;
      expect(corrupt['flashcards_json'], invalid);
    },
  );
}
