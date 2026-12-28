import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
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

import '../science_lab/chemical_composition_screen_test.dart' show reveal;

class ReviewRepository extends CanvasRepository {
  ReviewRepository(this.notes);
  final List<CanvasNote> notes;
  final Map<String, ReviewRecord> records = {};
  bool fail = false;
  @override
  Future<List<CanvasNote>> listNotebookSummaries({String? ownerId}) => listNotes(ownerId: ownerId);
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
  testWidgets('Home reviews up to five due cards, then refreshes the count', (
    t,
  ) async {
    final repository = ReviewRepository([
      for (var i = 1; i <= 6; i++)
        note('$i', 'Note $i', CanvasFlashcard(front: 'Q$i', back: 'A$i')),
    ]);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          canvasRepositoryProvider.overrideWithValue(repository),
          reviewClockProvider.overrideWithValue(() => now),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await t.pumpAndSettle();
    await reveal(t, find.text('Review 5 cards'));
    await t.tap(find.text('Review 5 cards'));
    await t.pumpAndSettle();
    for (var i = 0; i < 5; i++) {
      await t.tap(find.text('Reveal answer'));
      await t.pumpAndSettle();
      await t.tap(find.text('I recalled it'));
      await t.pumpAndSettle();
    }
    expect(repository.records, hasLength(5));
    await t.tap(find.text('Back to Home'));
    await t.pumpAndSettle();
    expect(find.text('1 due now · 5 scheduled later'), findsOneWidget);
    expect(find.text('Review 1 card'), findsOneWidget);
  });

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
    expect(find.text('Review 1 card'), findsNothing);
    expect(find.text('Physics'), findsOneWidget);
    expect(find.text('Recent notes'), findsNothing);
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
      await tester.ensureVisible(find.text('Start due review'));
      await tester.pumpAndSettle();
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
      await tester.tap(find.text('Back to planner'));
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
  testWidgets('Home opens focused subject round of five actual due cards', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final physics = CanvasNote(
      id: 'physics',
      title: 'Mechanics',
      strokes: const [],
      flashcards: List.generate(
        7,
        (i) => CanvasFlashcard(front: 'Physics $i', back: 'Answer $i'),
      ),
      studyContent: StudyContent.create([], ['Physics', 'Engineering']),
      createdAt: now,
      updatedAt: now,
    );
    final chem = CanvasNote(
      id: 'chem',
      title: 'Chemistry',
      strokes: const [],
      flashcards: const [
        CanvasFlashcard(front: 'Chemistry question', back: 'Other answer'),
      ],
      studyContent: StudyContent.create([], ['Chemistry']),
      createdAt: now,
      updatedAt: now,
    );
    final repo = ReviewRepository([physics, chem]);
    await repo.recordCardReview(
      'physics',
      null,
      physics.flashcards.first,
      RecallRating.recalled,
      now,
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          canvasRepositoryProvider.overrideWithValue(repo),
          reviewClockProvider.overrideWithValue(() => now),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Revision planner'));
    await t.tap(find.text('Revision planner'));
    await t.pumpAndSettle();
    final dropdown = find.byKey(const ValueKey('revision-subject'));
    await t.ensureVisible(dropdown);
    await t.tap(dropdown);
    await t.pumpAndSettle();
    await t.tap(find.text('Physics').last);
    await t.pumpAndSettle();
    expect(t.widget<DropdownButton<String>>(dropdown).value, 'subject:physics');
    await reveal(t, find.text('6 due now'));
    expect(find.text('6 due now'), findsOneWidget);
    final size = find.byKey(const ValueKey('revision-size-5'));
    await t.ensureVisible(size);
    await t.tap(size);
    await t.pumpAndSettle();
    await reveal(t, find.text('5 cards in this session · 1 other due card.'));
    expect(
      find.text('5 cards in this session · 1 other due card.'),
      findsOneWidget,
    );
    final start = find.text('Start due review');
    await t.ensureVisible(start);
    await t.pumpAndSettle();
    await t.tap(start);
    await t.pumpAndSettle();
    expect(find.text('Card 1 of 5'), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      expect(find.text('Card ${i + 1} of 5'), findsOneWidget);
      expect(find.text('Chemistry question'), findsNothing);
      expect(find.text('Physics 0'), findsNothing);
      await t.tap(find.text('Reveal answer'));
      await t.pumpAndSettle();
      await t.tap(find.text('I recalled it'));
      await t.pumpAndSettle();
    }
    expect(find.text('Recalled: 5 · Practice again: 0'), findsOneWidget);
    await t.tap(find.text('Back to planner'));
    await t.pumpAndSettle();
    await reveal(t, find.text('1 due now'));
    expect(find.text('1 due now'), findsOneWidget);
    expect(repo.records.values.where((r) => r.noteId == 'physics').length, 6);
    expect(repo.records.values.where((r) => r.noteId == 'chem'), isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('switching account mid-session permanently hides old cards', (
    t,
  ) async {
    final users = StreamController<User?>();
    addTearDown(users.close);
    const alice = User(
      id: 'alice',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-12-24',
    );
    const bob = User(
      id: 'bob',
      appMetadata: {},
      userMetadata: {},
      aud: 'authenticated',
      createdAt: '2026-12-24',
    );
    final repo = ReviewRepository([
      CanvasNote(
        id: 'private',
        ownerUserId: 'alice',
        title: 'Private',
        strokes: const [],
        flashcards: const [
          CanvasFlashcard(front: 'Private question', back: 'Private answer'),
        ],
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          authUserProvider.overrideWith((_) => users.stream),
          canvasRepositoryProvider.overrideWithValue(repo),
          reviewClockProvider.overrideWithValue(() => now),
        ],
        child: const MaterialApp(home: RevisionPlannerScreen()),
      ),
    );
    users.add(alice);
    await t.pumpAndSettle();
    final start = find.text('Start due review');
    await t.ensureVisible(start);
    await t.pumpAndSettle();
    await t.tap(start);
    await t.pumpAndSettle();
    expect(find.text('Private question'), findsOneWidget);
    users.add(bob);
    await t.pumpAndSettle();
    expect(find.text('Private question'), findsNothing);
    expect(find.textContaining('Profile changed'), findsOneWidget);
    users.add(alice);
    await t.pumpAndSettle();
    expect(find.text('Private question'), findsNothing);
    expect(repo.records, isEmpty);
  });
}
