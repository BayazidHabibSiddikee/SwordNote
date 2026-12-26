import 'dart:async';
import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/study/presentation/study_search_screen.dart';
import 'package:swordnote/features/canvas/presentation/canvas_screen.dart';
import 'package:swordnote/features/canvas/data/canvas_repository.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/domain/note_library.dart';
import 'package:swordnote/features/canvas/models/study_content.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/vector_snapshot.dart';
import 'package:swordnote/features/science_lab/vector_study.dart';
import 'package:swordnote/features/science_lab/visual_study_library_screen.dart';
import 'package:swordnote/features/science_lab/vector_study_screen.dart';
import 'package:swordnote/features/sources/domain/study_source.dart';
import 'package:swordnote/features/study/domain/study_search.dart';
import 'package:swordnote/features/study/domain/revision_planner.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/ui/screens/home_screen.dart';

CanvasNote note(
  String id, {
  String? owner,
  String title = 'Lab',
  String ink = '',
  StudyContent? study,
  List<CanvasFlashcard> cards = const [],
}) => CanvasNote(
  id: id,
  ownerUserId: owner,
  title: title,
  recognizedText: ink,
  studyContent: study ?? const StudyContent.empty(),
  flashcards: cards,
  strokes: const [],
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class _Repo extends CanvasRepository {
  final notes = <CanvasNote>[];
  final sources = <StudySource>[];
  final pins = <SavedFormulaPin>[];
  final pinsByNote = <String, List<SavedFormulaPin>>{};
  final scopes = <String?>[];
  final visited = <String>[];
  bool fail = false;
  Completer<List<StudySource>>? delayed;
  @override
  Future<List<CanvasNote>> listNotebookSummaries({String? ownerId}) =>
      listNotes(ownerId: ownerId);
  @override
  Future<List<CanvasNote>> listNotes({String? ownerId}) async {
    scopes.add(ownerId);
    return notes;
  }

  @override
  Future<({List<CanvasNote> notes, int total})> listStudySearchPage(
    String? ownerId, {
    required int limit,
  }) async {
    scopes.add(ownerId);
    final visible = sortedNotes(
      notes.where((n) => noteVisibleTo(n, ownerId)).toList(),
    );
    return (notes: visible.take(limit).toList(), total: visible.length);
  }

  @override
  Future<CanvasNote?> getById(String id, {String? ownerId}) async => notes
      .where(
        (n) =>
            n.id == id && (n.ownerUserId == null || n.ownerUserId == ownerId),
      )
      .firstOrNull;
  @override
  Future<List<StudySource>> listReadingSources(
    String id,
    String? ownerId,
  ) async {
    scopes.add(ownerId);
    visited.add(id);
    if (fail) throw StateError('Unreadable');
    if (delayed != null) return delayed!.future;
    return sources.where((s) => s.noteId == id).toList();
  }

  @override
  Future<List<SavedFormulaPin>> listFormulaPins(
    String id,
    String? ownerId,
  ) async {
    scopes.add(ownerId);
    return pinsByNote[id] ?? (id == 'guest' ? pins : []);
  }

  @override
  Future<List<ReviewRecord>> listCardReviews(String? ownerId) async => [];
  @override
  Future<void> save(CanvasNote note, {bool claimGuest = false}) async {}
}

void main() {
  test('Search actual typed, ink, title, prompts, sources, visual; no foreign owner or answers', () async {
    final repo = _Repo()
      ..notes.addAll([
        note(
          'guest',
          title: 'Vectors',
          ink: 'Vectors are directed',
          study: StudyContent.create(
            [
              const StudySection(
                title: 'Chapter 1',
                text: 'Vectors in engineering',
              ),
            ],
            ['Physics'],
          ),
          cards: const [
            CanvasFlashcard(front: 'Vectors?', back: 'private-answer'),
          ],
        ),
        note('own', owner: 'alice', title: 'Vectors in math'),
        note('foreign', owner: 'bob', title: 'Vectors foreign'),
      ])
      ..sources.add(
        StudySource(
          id: 'source',
          noteId: 'guest',
          draft: StudySourceDraft.create(
            title: 'Book',
            origin: 'Pasted',
            body: 'First line\nVectors are useful',
          ),
        ),
      )
      ..pins.add(
        SavedFormulaPin(
          id: 'pin',
          createdAt: DateTime(2026),
          payload: VectorSnapshot.capture(
            source: 'Vectors (3, 4) + (-1, 2)',
            model: VectorStudy.parse('Vectors (3, 4) + (-1, 2)'),
          ).encode(),
        ),
      );
    final result = (await StudySearch(repo)
        .run('vectors', 'alice', current: () => true))!;
    expect(
      result.matches.map((m) => m.kind).toSet(),
      StudyMatchKind.values.toSet(),
    );
    expect(result.matches.where((m) => m.noteId == 'foreign'), isEmpty);
    expect(
      result.matches.singleWhere((m) => m.kind == StudyMatchKind.source).label,
      'Book · line 2',
    );
    expect(result.totalNotes, 2);
    expect(repo.scopes, everyElement('alice'));
    expect(repo.visited, isNot(contains('foreign')));
    expect(
      (await StudySearch(
        repo,
      ).run('private-answer', 'alice', current: () => true))!.matches,
      isEmpty,
    );
    expect(
      (await StudySearch(repo).run(
        'vectors',
        null,
        current: () => true,
        kind: StudyMatchKind.visual,
      ))!.matches,
      hasLength(1),
    );
  });

  test(
    'Normalized late matches retain original formula glyphs in excerpts',
    () async {
      final repo = _Repo()
        ..notes.add(note('guest', ink: 'abc ' * 180 + '💚 x² − 4'));
      final result = await StudySearch(repo).run(
        'x^2 - 4',
        null,
        current: () => true,
        kind: StudyMatchKind.handwriting,
      );
      expect(result!.matches.single.excerpt, contains('💚 x² − 4'));
      expect(result.matches.single.excerpt, startsWith('…'));
      expect(result.matches.single.pinId, isNull);
    },
  );

  testWidgets(
    'Home search focuses the exact saved study, not a different pin',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _Repo()..notes.add(note('guest', title: 'Lab notebook'));
      for (final (id, source) in [
        ('first', 'Vectors (3, 4) + (-1, 2)'),
        ('second', 'Vectors (8, 9) + (1, 2)'),
      ]) {
        repo.pins.add(
          SavedFormulaPin(
            id: id,
            createdAt: DateTime(2026),
            payload: VectorSnapshot.capture(
              source: source,
              model: VectorStudy.parse(source),
            ).encode(),
          ),
        );
      }
      await tester.pumpWidget(
        ProviderScope(
          overrides: [canvasRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: StudySearchScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('study-search-query')),
        '8, 9',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('study-search-submit')));
      await tester.pumpAndSettle();
      final result = find.text('Saved visualization · Cartesian vector study');
      expect(result, findsOneWidget);
      await tester.ensureVisible(result);
      await tester.tap(result);
      await tester.pumpAndSettle();
      expect(find.byType(VisualStudyLibraryScreen), findsOneWidget);
      expect(find.text('1 of 2 saved studies'), findsOneWidget);
      final target = find.byKey(const ValueKey('saved-study-second'));
      await tester.ensureVisible(target);
      expect(target, findsOneWidget);
      expect(find.byKey(const ValueKey('saved-study-first')), findsNothing);
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(find.byType(VectorStudyScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Clear filters'));
      await tester.tap(find.text('Clear filters'));
      await tester.pumpAndSettle();
      expect(find.text('2 of 2 saved studies'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Accessible duplicate study titles identify the notebook, activate exact study, and exclude another profile',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final semantics = tester.ensureSemantics();

      final repo = _Repo()
        ..notes.addAll([
          note('a', owner: 'alice', title: 'Algebra notebook'),
          note('b', owner: 'alice', title: 'Mechanics notebook'),
          note('c', owner: 'bob', title: 'Private other notebook'),
        ]);
      for (final (id, source) in [
        ('a', 'Vectors (3, 4) + (-1, 2)'),
        ('b', 'Vectors (8, 9) + (1, 2)'),
        ('c', 'Vectors (17, 19) + (1, 2)'),
      ]) {
        repo.pinsByNote[id] = [
          SavedFormulaPin(
            id: 'pin-$id',
            createdAt: DateTime(2026),
            payload: VectorSnapshot.capture(
              source: source,
              model: VectorStudy.parse(source),
            ).encode(),
          ),
        ];
      }
      const alice = User(
        id: 'alice',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            canvasRepositoryProvider.overrideWithValue(repo),
            authUserProvider.overrideWith((ref) => Stream.value(alice)),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const StudySearchScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final query = find.byKey(const ValueKey('study-search-query'));
      final submit = find.byKey(const ValueKey('study-search-submit'));
      Future<void> reveal(Finder f) async {
        await tester.scrollUntilVisible(
          f,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
      }

      await reveal(query);
      await tester.enterText(query, 'Cartesian vector study');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      await reveal(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      final first = find.bySemanticsLabel(
        RegExp(
          r'Saved visualization: Cartesian vector study\. Notebook: Algebra notebook\..*Result 1 of 2',
          dotAll: true,
        ),
      );
      final second = find.bySemanticsLabel(
        RegExp(
          r'Saved visualization: Cartesian vector study\. Notebook: Mechanics notebook\..*Result 2 of 2',
          dotAll: true,
        ),
      );
      await reveal(first);
      expect(first, findsOneWidget);
      expect(
        tester
            .getSemantics(first)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isTrue,
      );
      await reveal(second);
      expect(second, findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Private other notebook')),
        findsNothing,
      );
      final node = tester.getSemantics(second);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(repo.scopes, everyElement('alice'));
      // The screen-reader action, not a simulated visual tap, resolves identity.
      tester.binding.pipelineOwner.semanticsOwner!.performAction(
        node.id,
        SemanticsAction.tap,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CanvasScreen>(
              find.byType(CanvasScreen, skipOffstage: false),
            )
            .noteId,
        'b',
      );
      expect(find.byType(VisualStudyLibraryScreen), findsOneWidget);
      final pin = find.byKey(const ValueKey('saved-study-pin-b'));
      await reveal(pin);
      expect(find.byKey(const ValueKey('saved-study-pin-a')), findsNothing);
      await tester.tap(pin);
      await tester.pumpAndSettle();
      final opened = tester.widget<VectorStudyScreen>(
        find.byType(VectorStudyScreen),
      );
      expect(opened.initial.a.values, [8, 9]);
      expect(opened.initial.b.values, [1, 2]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      semantics.dispose();
    },
  );

  test('Errors, bounds and cancellation are not represented as complete empty results', () async {
    final repo = _Repo()
      ..notes.addAll(List.generate(101, (i) => note('$i', title: 'Biology')));
    final found = (await StudySearch(repo).run(
      'Biology',
      null,
      kind: StudyMatchKind.notebook,
      current: () => true,
    ))!;
    expect(found.matches.length, 100);
    expect(found.scanned, 100);
    expect(found.totalNotes, 101);
    expect(found.limited, isTrue);
    final bad = _Repo()
      ..notes.add(note('guest', title: 'Biology'))
      ..fail = true;
    final partial = (await StudySearch(bad)
        .run('Biology', null, current: () => true))!;
    expect(partial.unavailable, 1);
    expect(partial.matches, isNotEmpty);
    final slow = _Repo()
      ..notes.add(note('guest'))
      ..delayed = Completer();
    var active = true;
    final pending = StudySearch(slow).run('lab', null, current: () => active);
    await Future<void>.delayed(Duration.zero);
    active = false;
    slow.delayed!.complete([]);
    expect(await pending, isNull);
  });

  testWidgets('Home search shows real source result, edits clear old matches', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = _Repo()
      ..notes.add(note('guest', title: 'History notebook'))
      ..sources.add(
        StudySource(
          id: 's',
          noteId: 'guest',
          draft: StudySourceDraft.create(
            title: 'Timeline',
            origin: 'Pasted',
            body: 'First line\nRenaissance records',
          ),
        ),
      );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [canvasRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Search study material'));
    await tester.pumpAndSettle();
    final query = find.byKey(const ValueKey('study-search-query'));
    final submit = find.byKey(const ValueKey('study-search-submit'));
    await tester.enterText(query, 'Renaissance');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('Reading source · Timeline · line 2'), findsOneWidget);
    expect(find.text('Renaissance records'), findsOneWidget);
    expect(find.text('1 match · 1 of 1 notebooks checked'), findsOneWidget);
    final resultTile = find.text('Reading source · Timeline · line 2');
    await tester.ensureVisible(resultTile);
    await tester.pumpAndSettle();
    await tester.tap(resultTile);
    await tester.pumpAndSettle();
    expect(find.byType(CanvasScreen), findsOneWidget);
    expect(
      tester.widget<CanvasScreen>(find.byType(CanvasScreen)).noteId,
      'guest',
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(query);
    await tester.pumpAndSettle();
    await tester.enterText(query, 'nothing');
    await tester.pumpAndSettle();
    expect(find.text('Renaissance records'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'large search results are lazy and readable at 320dp with 2x text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _Repo()
        ..notes.addAll(
          List.generate(
            100,
            (i) => note(
              i.toString().padLeft(3, '0'),
              title:
                  'Physics notebook ${i.toString().padLeft(3, '0')} with a descriptive title for the learner',
            ),
          ),
        );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [canvasRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const StudySearchScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final query = find.byKey(const ValueKey('study-search-query'));
      await tester.scrollUntilVisible(
        query,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(query, 'Physics');
      tester.testTextInput.hide();
      await tester.pumpAndSettle();
      final submit = find.byKey(const ValueKey('study-search-submit'));
      await tester.scrollUntilVisible(
        submit,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(submit);
      await tester.pumpAndSettle();
      final first = find.text(
        'Notebook · Physics notebook 000 with a descriptive title for the learner',
      );
      await tester.scrollUntilVisible(
        first,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(first, findsOneWidget);
      expect(tester.widget<Text>(first).maxLines, isNull);
      expect(
        find.text(
          'Notebook · Physics notebook 099 with a descriptive title for the learner',
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Account change discards in-flight previous-owner search', (
    tester,
  ) async {
    final repo = _Repo()
      ..notes.add(note('private', owner: 'alice', title: 'Secret chapter'))
      ..delayed = Completer();
    final users = StreamController<User?>();
    addTearDown(users.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          canvasRepositoryProvider.overrideWithValue(repo),
          authUserProvider.overrideWith((ref) => users.stream),
        ],
        child: const MaterialApp(home: StudySearchScreen()),
      ),
    );
    users.add(
      const User(
        id: 'alice',
        appMetadata: {},
        userMetadata: {},
        aud: 'authenticated',
        createdAt: '2026-01-01',
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('study-search-query')),
      'Secret',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('study-search-submit')));
    await tester.pump();
    expect(find.text('Cancel search'), findsOneWidget);
    users.add(null);
    await tester.pump();
    await tester.pump();
    repo.delayed!.complete([]);
    await tester.pumpAndSettle();
    expect(find.text('Secret chapter'), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('study-search-query')))
          .controller!
          .text,
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
