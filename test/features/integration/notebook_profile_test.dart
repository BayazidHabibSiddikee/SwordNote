import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/canvas/data/canvas_repository.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/presentation/canvas_screen.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/features/canvas/domain/note_library.dart';

class ProfileRepo extends CanvasRepository {
  ProfileRepo(this.note);
  final CanvasNote note;
  String? requestedOwner;
  @override
  Future<CanvasNote?> getById(String id, {String? ownerId}) async {
    requestedOwner = ownerId;
    return id == note.id && noteVisibleTo(note, ownerId) ? note : null;
  }
}

User user(String id) => User(
  id: id,
  appMetadata: {},
  userMetadata: {},
  aud: 'authenticated',
  createdAt: '2026-01-01',
);

void main() {
  testWidgets(
    'opened account notebook content is hidden when active profile changes',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final auth = StreamController<User?>();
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
}
