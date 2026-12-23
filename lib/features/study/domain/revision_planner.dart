import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';

enum RecallRating { again, recalled }

String reviewCardKey(CanvasFlashcard card) =>
    sha256.convert(utf8.encode(jsonEncode([card.front, card.back]))).toString();

class ReviewCard {
  const ReviewCard({
    required this.noteId,
    required this.noteTitle,
    required this.card,
  });
  final String noteId, noteTitle;
  final CanvasFlashcard card;
  String get key => reviewCardKey(card);
  String get identity => jsonEncode([noteId, key]);
}

class ReviewEvent {
  const ReviewEvent({
    required this.at,
    required this.rating,
    required this.dueAt,
  });
  final DateTime at, dueAt;
  final RecallRating rating;
  Map<String, Object> toJson() => {
    'at': at.millisecondsSinceEpoch,
    'rating': rating.name,
    'due': dueAt.millisecondsSinceEpoch,
  };
}

class ReviewProgress {
  const ReviewProgress.newCard()
    : attempts = 0,
      recalled = 0,
      streak = 0,
      events = const [];
  ReviewProgress._(
    this.attempts,
    this.recalled,
    this.streak,
    List<ReviewEvent> events,
  ) : events = List.unmodifiable(events);

  static const intervals = [1, 3, 7, 14, 30];
  static const maxEvents = 50;

  final int attempts, recalled, streak;
  final List<ReviewEvent> events;
  ReviewEvent? get last => events.lastOrNull;
  DateTime? get dueAt => last?.dueAt;
  bool due(DateTime now) => dueAt == null || !dueAt!.isAfter(now.toUtc());

  ReviewProgress rate(RecallRating rating, DateTime now) {
    var at = now.toUtc();
    if (last != null && at.isBefore(last!.at)) at = last!.at;
    int nextStreak = streak;
    DateTime nextDue;
    if (rating == RecallRating.again) {
      nextStreak = 0;
      nextDue = at;
    } else if (due(at)) {
      nextStreak = math.min(streak + 1, intervals.length);
      nextDue = at.add(Duration(days: intervals[nextStreak - 1]));
    } else {
      nextDue = dueAt!;
    }
    final history = [
      ...events,
      ReviewEvent(at: at, rating: rating, dueAt: nextDue),
    ];
    if (history.length > maxEvents) history.removeAt(0);
    return ReviewProgress._(
      attempts + 1,
      recalled + (rating == RecallRating.recalled ? 1 : 0),
      nextStreak,
      history,
    );
  }

  String encode() => jsonEncode({
    'version': 1,
    'attempts': attempts,
    'recalled': recalled,
    'streak': streak,
    'events': events.map((e) => e.toJson()).toList(),
  });

  static ReviewProgress? decode(Object? raw) {
    try {
      if (raw is! String || raw.length > 16000) return null;
      final data = jsonDecode(raw);
      if (data is! Map || data['version'] != 1) return null;
      final attempts = data['attempts'],
          recalled = data['recalled'],
          streak = data['streak'],
          history = data['events'];
      if (attempts is! int ||
          recalled is! int ||
          streak is! int ||
          history is! List ||
          attempts < 0 ||
          recalled < 0 ||
          recalled > attempts ||
          streak < 0 ||
          streak > intervals.length ||
          streak > recalled ||
          history.length != math.min(attempts, maxEvents))
        return null;
      final events = <ReviewEvent>[];
      for (final item in history) {
        if (item is! Map ||
            item['at'] is! int ||
            item['due'] is! int ||
            item['rating'] is! String)
          return null;
        final at = DateTime.fromMillisecondsSinceEpoch(
          item['at'] as int,
          isUtc: true,
        );
        final due = DateTime.fromMillisecondsSinceEpoch(
          item['due'] as int,
          isUtc: true,
        );
        final rating = RecallRating.values
            .where((r) => r.name == item['rating'])
            .firstOrNull;
        if (rating == null ||
            due.isBefore(at) ||
            due.difference(at) > const Duration(days: 30) ||
            (events.isNotEmpty && at.isBefore(events.last.at)) ||
            (rating == RecallRating.again && due != at))
          return null;
        events.add(ReviewEvent(at: at, rating: rating, dueAt: due));
      }
      final visibleRecalled = events
          .where((e) => e.rating == RecallRating.recalled)
          .length;
      if (visibleRecalled > recalled ||
          history.length - visibleRecalled > attempts - recalled ||
          (attempts == 0 && streak != 0) ||
          (events.lastOrNull?.rating == RecallRating.again && streak != 0))
        return null;
      return ReviewProgress._(attempts, recalled, streak, events);
    } catch (_) {
      return null;
    }
  }
}

class ReviewRecord {
  const ReviewRecord({
    required this.noteId,
    required this.cardKey,
    required this.progress,
  });
  final String noteId, cardKey;
  final ReviewProgress? progress;
  String get identity => jsonEncode([noteId, cardKey]);
}

class RevisionItem {
  const RevisionItem(
    this.card,
    this.progress, {
    this.subjects = const [],
    this.subjectsUnavailable = false,
  });
  final ReviewCard card;
  final ReviewProgress? progress;
  final List<String> subjects;
  final bool subjectsUnavailable;
}

/// Only explicit notebook labels are used; no subject inference.
class RevisionScope {
  const RevisionScope(this.key, this.label);
  final String key, label;
  static const all = RevisionScope('all', 'All subjects');
  static const unlabelled = RevisionScope('unlabelled', 'Unlabelled notebooks');
  static const unavailable = RevisionScope(
    'unavailable',
    'Subject labels unavailable',
  );
  static String subjectKey(String subject) =>
      'subject:${subject.toLowerCase()}';
}

class RevisionOverview {
  RevisionOverview(List<RevisionItem> items, DateTime now, {this.owner})
    : items = List.unmodifiable(items),
      now = now.toUtc();
  final List<RevisionItem> items;
  final DateTime now;
  final String? owner;
  static const sessionSizes = [5, 10, 20];

  List<RevisionScope> get scopes {
    final labels = <String, String>{};
    for (final item in items) {
      if (item.subjectsUnavailable) continue;
      for (final label in item.subjects) {
        labels.putIfAbsent(RevisionScope.subjectKey(label), () => label);
      }
    }
    final keys = labels.keys.toList()..sort();
    return [
      RevisionScope.all,
      for (final key in keys) RevisionScope(key, labels[key]!),
      if (items.any((i) => !i.subjectsUnavailable && i.subjects.isEmpty))
        RevisionScope.unlabelled,
      if (items.any((i) => i.subjectsUnavailable)) RevisionScope.unavailable,
    ];
  }

  RevisionOverview forScope(String key) {
    final selected = items.where((item) {
      if (key == RevisionScope.all.key) return true;
      if (key == RevisionScope.unavailable.key) return item.subjectsUnavailable;
      if (item.subjectsUnavailable) return false;
      if (key == RevisionScope.unlabelled.key) return item.subjects.isEmpty;
      return item.subjects.any((s) => RevisionScope.subjectKey(s) == key);
    });
    return RevisionOverview(selected.toList(), now, owner: owner);
  }

  List<ReviewCard> focusedDue(int limit) {
    if (!sessionSizes.contains(limit)) throw ArgumentError.value(limit);
    // Previously scheduled due items take priority over new cards, so
    // repeatedly adding new material cannot starve an overdue review.
    final ordered = due;
    ordered.sort((a, b) {
      final x = a.progress!.dueAt, y = b.progress!.dueAt;
      if (x == null && y != null) return 1;
      if (y == null && x != null) return -1;
      final order = x == null ? 0 : x.compareTo(y!);
      return order != 0 ? order : a.card.identity.compareTo(b.card.identity);
    });
    return List.unmodifiable(ordered.take(limit).map((i) => i.card));
  }

  List<RevisionItem> get due =>
      items.where((item) => item.progress?.due(now) == true).toList();
  List<RevisionItem> get upcoming => items
      .where((item) => item.progress != null && !item.progress!.due(now))
      .toList();
  int get unavailable => items.where((item) => item.progress == null).length;

  factory RevisionOverview.build(
    List<CanvasNote> notes,
    List<ReviewRecord> records,
    DateTime now, {
    String? owner,
  }) {
    final byKey = {for (final r in records) r.identity: r};
    final seen = <String>{};
    final items = <RevisionItem>[];
    for (final note in notes) {
      for (final card in note.flashcards) {
        final ref = ReviewCard(
          noteId: note.id,
          noteTitle: note.title,
          card: card,
        );
        if (!seen.add(ref.identity)) continue;
        items.add(
          RevisionItem(
            ref,
            byKey.containsKey(ref.identity)
                ? byKey[ref.identity]!.progress
                : const ReviewProgress.newCard(),
            subjects: note.studyContent.subjects,
            subjectsUnavailable: note.studyContent.unavailable,
          ),
        );
      }
    }
    items.sort((a, b) {
      final x = a.progress?.dueAt, y = b.progress?.dueAt;
      final order = x == null
          ? (y == null ? 0 : -1)
          : y == null
          ? 1
          : x.compareTo(y);
      return order != 0 ? order : a.card.identity.compareTo(b.card.identity);
    });
    return RevisionOverview(items, now, owner: owner);
  }
}
