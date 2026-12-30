import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/auth/data/auth_service.dart';
import 'package:swordnote/features/auth/domain/authentication_adapter.dart';
import 'package:swordnote/features/canvas/data/canvas_repository.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/presentation/canvas_screen.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/features/canvas/domain/note_library.dart';
import 'package:swordnote/features/science_lab/formula_snapshot.dart';
import 'package:swordnote/features/science_lab/algebra_tutor.dart';
import 'package:swordnote/features/science_lab/experiment_snapshot.dart';
import 'package:swordnote/features/science_lab/practice_attempt_snapshot.dart';

import '../science_lab/chemical_composition_screen_test.dart' show reveal;

class ProfileRepo extends CanvasRepository {
  ProfileRepo(this.note);
  final CanvasNote note;
  String? requestedOwner;
  final pins = <SavedFormulaPin>[];
  @override
  Future<List<SavedFormulaPin>> listFormulaPins(
    String id,
    String? owner,
  ) async => id == note.id && owner == note.ownerUserId ? List.of(pins) : [];

  @override
  Future<void> saveExperimentPin(
    String id,
    String? owner,
    ExperimentSnapshot snapshot,
  ) async {
    throw StateError('Unexpected write during profile change');
  }

  @override
  Future<CanvasNote?> getById(String id, {String? ownerId}) async {
    requestedOwner = ownerId;
    return id == note.id && noteVisibleTo(note, ownerId) ? note : null;
  }
}

AuthenticatedUser user(String id) => AuthenticatedUser(
  id: id,
  appMetadata: {},
);

void main() {
  testWidgets(
    'Offline token refresh keeps the current private notebook available but sign-out hides it',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final events = StreamController<AuthState>.broadcast();
      addTearDown(events.close);
      AuthenticatedUser? current = user('alice');
      final repo = ProfileRepo(
        CanvasNote(
          id: 'private-note',
          ownerUserId: 'alice',
          title: 'Alice offline notebook',
          strokes: const [],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authUserProvider.overrideWith(
              (_) => localUserChanges(events.stream, () => current),
            ),
            canvasRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) {
                final ready = ref.watch(authUserProvider).asData != null;
                return Scaffold(
                  body: Center(
                    child: FilledButton(
                      onPressed: ready
                          ? () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    const CanvasScreen(noteId: 'private-note'),
                              ),
                            )
                          : null,
                      child: const Text('Open offline notebook'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open offline notebook'));
      await tester.pumpAndSettle();
      expect(find.text('Alice offline notebook'), findsOneWidget);
      events.addError(AuthRetryableFetchException(message: 'offline'));
      await tester.pumpAndSettle();
      expect(find.text('Alice offline notebook'), findsOneWidget);
      expect(find.byTooltip('Save note'), findsOneWidget);
      current = null;
      events.add(const AuthState(AuthChangeEvent.signedOut, null));
      await tester.pumpAndSettle();
      expect(find.text('Alice offline notebook'), findsNothing);
      expect(find.text('Notebook unavailable'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'opened account notebook content is hidden when active profile changes',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = StreamController<AuthenticatedUser?>();
      addTearDown(auth.close);
      final repo = ProfileRepo(
        CanvasNote(
          id: 'private-note',
          ownerUserId: 'alice',
          title: 'Alice study notebook',
          strokes: const [],
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authUserProvider.overrideWith((_) => auth.stream),
            canvasRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) {
                final ready = ref.watch(authUserProvider).asData != null;
                return Scaffold(
                  body: Center(
                    child: FilledButton(
                      onPressed: ready
                          ? () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    const CanvasScreen(noteId: 'private-note'),
                              ),
                            )
                          : null,
                      child: const Text('Open notebook'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      auth.add(user('alice'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open notebook'));
      await tester.pumpAndSettle();
      expect(repo.requestedOwner, 'alice');
      expect(find.text('Alice study notebook'), findsOneWidget);
      auth.add(user('bob'));
      await tester.pumpAndSettle();
      expect(find.text('Alice study notebook'), findsNothing);
      expect(find.text('Notebook unavailable'), findsOneWidget);
      expect(find.byTooltip('Save note'), findsNothing);
      auth.add(user('alice'));
      await tester.pumpAndSettle();
      expect(find.text('Alice study notebook'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final fromLibrary in [false, true]) {
    testWidgets(
      'private nested ${fromLibrary ? "saved retry" : "written tutor"} closes on profile switch',
      (t) async {
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final auth = StreamController<AuthenticatedUser?>();
        addTearDown(auth.close);
        const source = 'solve 2x+3=x+7';
        final repo = ProfileRepo(
          CanvasNote(
            id: 'secret-note',
            ownerUserId: 'alice',
            title: 'Private math',
            recognizedText: source,
            strokes: const [],
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        );
        repo.pins.add(
          SavedFormulaPin(
            id: 'private-attempt',
            createdAt: DateTime.utc(2026),
            payload: ExperimentSnapshot.practice(
              study: PracticeAttemptSnapshot.capture(source, [
                PracticeStepRecord(
                  kind: TutorKind.collect,
                  hints: 1,
                  revealed: false,
                  incorrect: 1,
                  invalid: 0,
                  lastWrong: ['0', '-1', '-4'],
                  answer: ['0', '1', '-4'],
                ),
                PracticeStepRecord(
                  kind: TutorKind.roots,
                  hints: 0,
                  revealed: false,
                  incorrect: 0,
                  invalid: 0,
                  lastWrong: null,
                  answer: ['4'],
                ),
              ]),
            ).encode(),
          ),
        );
        await t.pumpWidget(
          ProviderScope(
            overrides: [
              authUserProvider.overrideWith((_) => auth.stream),
              canvasRepositoryProvider.overrideWithValue(repo),
            ],
            child: MaterialApp(
              home: Consumer(
                builder: (context, ref, _) {
                  final ready = ref.watch(authUserProvider).asData != null;
                  return Scaffold(
                    body: Center(
                      child: FilledButton(
                        onPressed: ready
                            ? () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const CanvasScreen(noteId: 'secret-note'),
                                ),
                              )
                            : null,
                        child: const Text('Open private notebook'),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        );
        Future<void> tap(Finder f) async {
          await reveal(t, f);
          await t.tap(f);
          await t.pumpAndSettle();
        }

        Finder key(String s) => find.byKey(ValueKey(s));
        auth.add(user('alice'));
        await t.pumpAndSettle();
        await tap(find.text('Open private notebook'));
        if (fromLibrary) {
          await tap(find.byTooltip('Saved visualizations'));
          await tap(find.text('Algebra practice attempt'));
          await tap(key('practice-retry-difficult'));
        } else {
          await tap(find.byTooltip('Visualize recognized text'));
          await tap(key('open-written-practice'));
        }
        expect(key('tutor-source'), findsOneWidget);
        await tap(key('tutor-hint'));
        expect(key('tutor-hint-text'), findsOneWidget);
        auth.add(user('bob'));
        await t.pumpAndSettle();
        expect(key('tutor-source'), findsNothing);
        expect(find.text('Notebook unavailable'), findsOneWidget);
        expect(find.text('Private math'), findsNothing);
        auth.add(user('alice'));
        await t.pumpAndSettle();
        expect(find.text('Private math'), findsOneWidget);
        expect(repo.pins, hasLength(1));
        expect(t.takeException(), isNull);
      },
    );
  }
}
