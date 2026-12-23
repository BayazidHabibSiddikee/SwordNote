import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/study/domain/revision_planner.dart';

void main() {
  final now = DateTime.utc(2026, 12, 23, 23);
  test('new and missed due now, interval advances only when due', () {
    const fresh = ReviewProgress.newCard();
    expect(fresh.due(now), isTrue);
    var p = fresh.rate(RecallRating.recalled, now);
    expect(p.dueAt, now.add(const Duration(days: 1)));
    expect(p.streak, 1);
    p = p.rate(RecallRating.recalled, now.add(const Duration(hours: 1)));
    expect(p.attempts, 2);
    expect(p.streak, 1);
    expect(p.dueAt, now.add(const Duration(days: 1)));
    expect(p.due(now.add(const Duration(hours: 23))), isFalse);
    p = p.rate(RecallRating.recalled, p.dueAt!);
    expect(p.streak, 2);
    expect(p.dueAt, now.add(const Duration(days: 4)));
    p = p.rate(RecallRating.again, now.add(const Duration(days: 2)));
    expect(p.streak, 0);
    expect(p.due(now.add(const Duration(days: 2))), isTrue);
    expect(p.recalled, 3);
  });

  test(
    'UTC elapsed intervals, cap, bounded actual history and backward clock',
    () {
      var p = const ReviewProgress.newCard();
      var time = now;
      for (var i = 0; i < 60; i++) {
        p = p.rate(RecallRating.recalled, time);
        time = p.dueAt!;
      }
      expect(p.streak, 5);
      expect(p.dueAt!.difference(p.last!.at), const Duration(days: 30));
      expect(p.events.length, 50);
      expect(p.attempts, 60);
      expect(p.recalled, 60);
      final encoded = ReviewProgress.decode(p.encode())!;
      expect(encoded.attempts, 60);
      expect(encoded.dueAt, p.dueAt);
      final backwards = encoded.rate(RecallRating.again, now);
      expect(backwards.last!.at, p.last!.at);
      expect(backwards.dueAt, p.last!.at);
      expect(backwards.streak, 0);
    },
  );

  test('damaged history is not interpreted as new or mastery', () {
    expect(ReviewProgress.decode('broken'), isNull);
    final raw = jsonDecode(
      const ReviewProgress.newCard().rate(RecallRating.recalled, now).encode(),
    ) as Map;
    for (final change in [
      {'version': 2},
      {'attempts': 2},
      {'recalled': 4},
      {'streak': 99},
      {'events': []},
    ]) {
      expect(ReviewProgress.decode(jsonEncode({...raw, ...change})), isNull);
    }
  });

  test('actual cards scoped by note and exact content, duplicates collapsed and old removed hidden', () {
    const card = CanvasFlashcard(front: 'What is weight?', back: 'F=mg');
    const changed = CanvasFlashcard(
      front: 'What is weight?',
      back: 'Gravity force',
    );
    CanvasNote note(String id, List<CanvasFlashcard> cards) => CanvasNote(
      id: id,
      title: id,
      strokes: const [],
      flashcards: cards,
      createdAt: now,
      updatedAt: now,
    );
    final reviewed = const ReviewProgress.newCard().rate(
      RecallRating.recalled,
      now,
    );
    final overview = RevisionOverview.build(
      [
        note('a', [card, card, changed]),
        note('b', [card]),
      ],
      [
        ReviewRecord(
          noteId: 'a',
          cardKey: reviewCardKey(card),
          progress: reviewed,
        ),
        ReviewRecord(noteId: 'b', cardKey: reviewCardKey(card), progress: null),
        ReviewRecord(
          noteId: 'removed',
          cardKey: reviewCardKey(card),
          progress: reviewed,
        ),
      ],
      now,
    );
    expect(overview.items.length, 3);
    expect(overview.due.single.card.card.back, 'Gravity force');
    expect(overview.upcoming.single.card.noteId, 'a');
    expect(overview.unavailable, 1);
    expect(reviewCardKey(card), isNot(reviewCardKey(changed)));
  });
  test('focus uses explicit normalized labels, distinct empty and unavailable, real due only', () {
    CanvasNote note(
      String id,
      List<String> labels,
      int count, {
      bool damaged = false,
    }) => CanvasNote(
      id: id,
      title: id,
      strokes: const [],
      flashcards: List.generate(
        count,
        (i) => CanvasFlashcard(front: '$id $i', back: 'answer'),
      ),
      studyContent: damaged
          ? StudyContent.decode('invalid')
          : StudyContent.create([], labels),
      createdAt: now,
      updatedAt: now,
    );
    final a = note('a', ['Physics', 'Math'], 7);
    final b = note('b', ['physics'], 1);
    final c = note('c', [], 1);
    final d = note('d', [], 1, damaged: true);
    final history = [
      ReviewRecord(
        noteId: 'a',
        cardKey: reviewCardKey(a.flashcards[0]),
        progress: const ReviewProgress.newCard().rate(
          RecallRating.recalled,
          now,
        ),
      ),
      ReviewRecord(
        noteId: 'a',
        cardKey: reviewCardKey(a.flashcards[6]),
        progress: const ReviewProgress.newCard().rate(
          RecallRating.again,
          now.subtract(const Duration(days: 2)),
        ),
      ),
      ReviewRecord(
        noteId: 'b',
        cardKey: reviewCardKey(b.flashcards[0]),
        progress: null,
      ),
    ];
    final overview = RevisionOverview.build(
      [a, b, c, d],
      history,
      now,
      owner: 'alice',
    );
    expect(overview.scopes.map((s) => s.key), [
      'all',
      'subject:math',
      'subject:physics',
      'unlabelled',
      'unavailable',
    ]);
    final physics = overview.forScope('subject:physics');
    expect(physics.owner, 'alice');
    expect(physics.items.length, 8);
    expect(physics.due.length, 6);
    expect(physics.upcoming.length, 1);
    expect(physics.unavailable, 1);
    expect(physics.focusedDue(5).length, 5);
    expect(physics.focusedDue(5).first.card.front, 'a 6');
    expect(physics.focusedDue(5).map((c) => c.identity).toSet().length, 5);
    expect(physics.focusedDue(20).length, 6);
    expect(overview.forScope('unlabelled').due.single.card.noteId, 'c');
    expect(overview.forScope('unavailable').due.single.card.noteId, 'd');
    expect(() => physics.focusedDue(0), throwsArgumentError);
  });
}
