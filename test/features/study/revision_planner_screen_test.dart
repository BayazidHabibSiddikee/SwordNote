import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/canvas/data/canvas_repository.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/study/domain/revision_planner.dart';
import 'package:swordnote/features/study/presentation/revision_planner_screen.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/providers/revision_providers.dart';
import 'package:swordnote/ui/screens/home_screen.dart';

class ReviewRepository extends CanvasRepository {
  ReviewRepository(this.notes);
  final List<CanvasNote> notes;
  final Map<String, ReviewRecord> records = {};
  bool fail = false;
  @override
  Future<List<CanvasNote>> listNotes({String? ownerId}) async => notes;
  @override
  Future<List<ReviewRecord>> listCardReviews(String? ownerId) async =>
      records.values.toList();
  @override
  Future<ReviewProgress> recordCardReview(
    String noteId,
    String? ownerId,
    CanvasFlashcard card,
    RecallRating rating,
    DateTime at,
  ) async {
    if (fail) {
      fail = false;
      throw StateError('storage error');
    }
    final ref = ReviewCard(noteId: noteId, noteTitle: '', card: card);
    final current =
        records[ref.identity]?.progress ?? const ReviewProgress.newCard();
    final next = current.rate(rating, at);
    records[ref.identity] = ReviewRecord(
      noteId: noteId,
      cardKey: ref.key,
      progress: next,
    );
    return next;
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 23, 23);
  CanvasNote note(String id, String title, CanvasFlashcard card) => CanvasNote(
    id: id,
    title: title,
    strokes: const [],
    flashcards: [card],
    createdAt: now,
    updatedAt: now,
  );
  testWidgets('Home refreshes due cards when app resumes', (tester) async {
    final repository = ReviewRepository([
      note(
        'a',
        'Physics',
        const CanvasFlashcard(front: 'Weight?', back: 'F=mg'),
      ),
    ]);
    await repository.recordCardReview(
      'a',
      null,
      repository.notes.single.flashcards.single,
      RecallRating.recalled,
      now,
    );
    var current = now;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          canvasRepositoryProvider.overrideWithValue(repository),
          reviewClockProvider.overrideWithValue(() => current),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Revision planner'));
    await tester.pumpAndSettle();
    expect(find.text('0 due now · 1 scheduled later'), findsOneWidget);
    current = now.add(const Duration(days: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('1 due now · 0 scheduled later'), findsOneWidget);
  });

  testWidgets(
    'Home real due planner records ratings, retries failed writes and refreshes due count',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repository = ReviewRepository([
        note(
          'a',
          'Physics',
          const CanvasFlashcard(front: 'Weight?', back: 'F=mg'),
        ),
        note(
          'b',
          'Maths',
          const CanvasFlashcard(front: 'Derivative?', back: '2x'),
        ),
      ]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            canvasRepositoryProvider.overrideWithValue(repository),
            reviewClockProvider.overrideWithValue(() => now),
          ],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final planner = find.text('Revision planner');
      await tester.ensureVisible(planner);
      await tester.pumpAndSettle();
      expect(find.text('2 due now · 0 scheduled later'), findsOneWidget);
      await tester.tap(planner);
      await tester.pumpAndSettle();
      expect(find.text('2 due now'), findsOneWidget);
      await tester.tap(find.text('Start due review'));
      await tester.pumpAndSettle();
      expect(find.text('Weight?'), findsOneWidget);
      expect(find.text('F=mg'), findsNothing);
      await tester.tap(find.text('Reveal answer'));
      await tester.pumpAndSettle();
      repository.fail = true;
      await tester.tap(find.text('I recalled it'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Rating was not saved'), findsOneWidget);
      expect(repository.records, isEmpty);
      expect(find.text('Weight?'), findsOneWidget);
      await tester.tap(find.text('I recalled it'));
      await tester.pumpAndSettle();
      expect(repository.records.values.single.progress!.attempts, 1);
      expect(find.text('Derivative?'), findsOneWidget);
      await tester.tap(find.text('Reveal answer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Practice again'));
      await tester.pumpAndSettle();
      expect(find.text('Recalled: 1 · Practice again: 1'), findsOneWidget);
      await tester.tap(find.text('Back to deck'));
      await tester.pumpAndSettle();
      expect(find.text('1 due now'), findsOneWidget);
      expect(find.text('Scheduled later'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('1 due now · 1 scheduled later'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'future due item refreshes from injected clock without new rating',
    (tester) async {
      final repository = ReviewRepository([
        note(
          'a',
          'Physics',
          const CanvasFlashcard(front: 'Weight?', back: 'F=mg'),
        ),
      ]);
      final card = repository.notes.single.flashcards.single;
      await repository.recordCardReview(
        'a',
        null,
        card,
        RecallRating.recalled,
        now,
      );
      var current = now;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            canvasRepositoryProvider.overrideWithValue(repository),
            reviewClockProvider.overrideWithValue(() => current),
          ],
          child: const MaterialApp(home: RevisionPlannerScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('0 due now'), findsOneWidget);
      current = now.add(const Duration(days: 1));
      await tester.tap(find.byTooltip('Refresh review schedule'));
      await tester.pumpAndSettle();
      expect(find.text('1 due now'), findsOneWidget);
      expect(repository.records.values.single.progress!.attempts, 1);
    },
  );
}
