import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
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
    final raw =
        jsonDecode(
              const ReviewProgress.newCard()
                  .rate(RecallRating.recalled, now)
                  .encode(),
            )
            as Map;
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

  test(
    'actual cards scoped by note and exact content, duplicates collapsed and old removed hidden',
    () {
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
          ReviewRecord(
            noteId: 'b',
            cardKey: reviewCardKey(card),
            progress: null,
          ),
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
    },
  );
}
